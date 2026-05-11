import Foundation

/// File-system change watcher.
///
/// `@unchecked Sendable` is safe under the following call discipline:
/// `start()` and `stop()` are only invoked from `@MainActor` contexts
/// (RootView), and the internal serial queue owns all mutations to
/// `source`, `fd`, and `debounceItem`. Re-entrant start/stop cycles
/// from other actors would violate this and require a lock.
///
/// Watches a directory for any write-class change and exposes a debounced
/// AsyncStream that ticks once per burst (250ms quiescence).
final class DirectoryWatcher: @unchecked Sendable {
    private let url: URL
    private let queue = DispatchQueue(label: "DirectoryWatcher", qos: .utility)
    private var source: DispatchSourceFileSystemObject?
    private var fd: Int32 = -1

    let events: AsyncStream<Void>
    private let continuation: AsyncStream<Void>.Continuation
    private var debounceItem: DispatchWorkItem?

    init(url: URL) {
        self.url = url
        var continuation: AsyncStream<Void>.Continuation!
        self.events = AsyncStream { continuation = $0 }
        self.continuation = continuation
    }

    deinit { stop() }

    func start() {
        guard source == nil else { return }
        let fd = open(url.path, O_EVTONLY)
        guard fd >= 0 else { return }
        self.fd = fd
        let src = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: fd,
            eventMask: [.write, .extend, .rename, .delete],
            queue: queue
        )
        src.setEventHandler { [weak self] in self?.scheduleDebouncedTick() }
        src.setCancelHandler { [weak self] in
            guard let self else { return }
            if self.fd >= 0 { close(self.fd) }
            self.fd = -1
        }
        src.resume()
        self.source = src
    }

    func stop() {
        source?.cancel()
        source = nil
        continuation.finish()
    }

    private func scheduleDebouncedTick() {
        debounceItem?.cancel()
        let item = DispatchWorkItem { [weak self] in
            self?.continuation.yield()
        }
        debounceItem = item
        queue.asyncAfter(deadline: .now() + .milliseconds(250), execute: item)
    }
}
