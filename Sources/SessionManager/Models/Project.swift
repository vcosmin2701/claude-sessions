import Foundation

struct Project: Identifiable, Sendable, Hashable {
    let id: String
    let decodedPath: String
    let displayName: String
    let sessionCount: Int
    let lastModifiedAt: Date
}
