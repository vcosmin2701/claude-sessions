import Foundation

enum Role: String, Sendable, Hashable, Codable {
    case user
    case assistant
}

struct Message: Identifiable, Sendable, Hashable {
    let id: UUID
    let role: Role
    let text: String
    let timestamp: Date
}
