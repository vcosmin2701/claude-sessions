import Foundation

enum SessionParser {
    /// Streams a JSONL Claude Code session file as user/assistant `Message`s,
    /// skipping events that aren't text-bearing user or assistant turns.
    /// Malformed lines are skipped silently.
    static func parse(_ url: URL) -> AsyncThrowingStream<Message, Error> {
        AsyncThrowingStream { continuation in
            Task.detached {
                do {
                    let handle = try FileHandle(forReadingFrom: url)
                    defer { try? handle.close() }
                    for try await line in handle.bytes.lines {
                        guard let event = try? SessionEvent.decode(line: line) else { continue }
                        guard let text = event.text, !text.isEmpty else { continue }
                        let role: Role
                        switch event.kind {
                        case .userMessage: role = .user
                        case .assistantMessage: role = .assistant
                        case .other: continue
                        }
                        let message = Message(
                            id: UUID(),
                            role: role,
                            text: text,
                            timestamp: event.timestamp ?? .distantPast
                        )
                        continuation.yield(message)
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
        }
    }
}
