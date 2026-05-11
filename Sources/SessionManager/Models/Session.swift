import Foundation

struct Session: Identifiable, Sendable, Hashable {
    let id: UUID
    let fileURL: URL
    let startedAt: Date
    let lastModifiedAt: Date
    let messageCount: Int
    let model: String?
    let gitBranch: String?
    let claudeVersion: String?
    let firstUserMessagePreview: String
}
