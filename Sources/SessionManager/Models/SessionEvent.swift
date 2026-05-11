import Foundation

struct SessionEvent: Sendable {
    enum Kind: Sendable {
        case userMessage
        case assistantMessage
        case other
    }

    let kind: Kind
    let timestamp: Date?
    let text: String?
    let model: String?
    let gitBranch: String?
    let version: String?

    static func decode(line: String) throws -> SessionEvent? {
        let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let data = trimmed.data(using: .utf8) else {
            return nil
        }
        guard let raw = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }

        let type = raw["type"] as? String ?? ""
        let timestamp = (raw["timestamp"] as? String).flatMap(Self.parseDate(_:))
        let gitBranch = raw["gitBranch"] as? String
        let version = raw["version"] as? String

        switch type {
        case "user":
            let text = Self.extractUserText(from: raw["message"])
            return SessionEvent(
                kind: .userMessage,
                timestamp: timestamp,
                text: text,
                model: nil,
                gitBranch: gitBranch,
                version: version
            )
        case "assistant":
            let message = raw["message"] as? [String: Any]
            let model = message?["model"] as? String
            let text = Self.extractAssistantText(from: message)
            return SessionEvent(
                kind: .assistantMessage,
                timestamp: timestamp,
                text: text,
                model: model,
                gitBranch: gitBranch,
                version: version
            )
        default:
            return SessionEvent(
                kind: .other,
                timestamp: timestamp,
                text: nil,
                model: nil,
                gitBranch: gitBranch,
                version: version
            )
        }
    }

    private static func parseDate(_ string: String) -> Date? {
        let withFractional = ISO8601DateFormatter()
        withFractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = withFractional.date(from: string) { return date }
        let plain = ISO8601DateFormatter()
        plain.formatOptions = [.withInternetDateTime]
        return plain.date(from: string)
    }

    private static func extractUserText(from message: Any?) -> String? {
        guard let message = message as? [String: Any] else { return nil }
        if let str = message["content"] as? String { return str }
        if let blocks = message["content"] as? [[String: Any]] {
            return collectText(from: blocks)
        }
        return nil
    }

    private static func extractAssistantText(from message: [String: Any]?) -> String? {
        guard let blocks = message?["content"] as? [[String: Any]] else { return nil }
        let text = collectText(from: blocks)
        return text.isEmpty ? nil : text
    }

    private static func collectText(from blocks: [[String: Any]]) -> String {
        let parts: [String] = blocks.compactMap { block in
            guard (block["type"] as? String) == "text",
                  let text = block["text"] as? String else { return nil }
            return text
        }
        return parts.joined(separator: "\n\n")
    }
}
