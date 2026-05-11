import Foundation

enum SessionIndexer {
    static let previewLimit = 120

    static func index(projectDir: URL) async throws -> [Session] {
        let fm = FileManager.default
        guard let entries = try? fm.contentsOfDirectory(
            at: projectDir,
            includingPropertiesForKeys: [.contentModificationDateKey],
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }

        var sessions: [Session] = []
        for url in entries where url.pathExtension == "jsonl" {
            if let session = try await indexSession(at: url) {
                sessions.append(session)
            }
        }
        return sessions
    }

    private static func indexSession(at url: URL) async throws -> Session? {
        let uuidPart = url.deletingPathExtension().lastPathComponent
        guard let id = UUID(uuidString: uuidPart) else { return nil }

        let attrs = try FileManager.default.attributesOfItem(atPath: url.path)
        let mtime = (attrs[.modificationDate] as? Date) ?? Date()

        var startedAt: Date?
        var firstUserPreview: String?
        var messageCount = 0
        var lastModel: String?
        var lastBranch: String?
        var lastVersion: String?

        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        for try await line in handle.bytes.lines {
            guard let event = try? SessionEvent.decode(line: line) else { continue }
            if startedAt == nil, let ts = event.timestamp { startedAt = ts }
            if let branch = event.gitBranch { lastBranch = branch }
            if let version = event.version { lastVersion = version }
            switch event.kind {
            case .userMessage:
                if let text = event.text, !text.isEmpty {
                    messageCount += 1
                    if firstUserPreview == nil {
                        firstUserPreview = String(text.prefix(previewLimit))
                    }
                }
            case .assistantMessage:
                if let text = event.text, !text.isEmpty {
                    messageCount += 1
                    if let model = event.model { lastModel = model }
                }
            case .other:
                continue
            }
        }

        return Session(
            id: id,
            fileURL: url,
            startedAt: startedAt ?? mtime,
            lastModifiedAt: mtime,
            messageCount: messageCount,
            model: lastModel,
            gitBranch: lastBranch,
            claudeVersion: lastVersion,
            firstUserMessagePreview: firstUserPreview ?? "(no user message yet)"
        )
    }
}
