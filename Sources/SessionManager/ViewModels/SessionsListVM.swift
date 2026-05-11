import Foundation
import Observation

enum SessionSortMode: Sendable {
    case lastModified
    case messageCount
}

@MainActor
@Observable
final class SessionsListVM {
    var sessions: [Session] = []
    var searchText: String = ""
    var sortMode: SessionSortMode = .lastModified
    var selectedSessionID: UUID?
    var errorMessage: String?
    var isLoading: Bool = false

    /// Cached transcripts so search can scan loaded sessions.
    var transcriptCache: [UUID: [Message]] = [:]

    var visibleSessions: [Session] {
        let filtered: [Session]
        if searchText.isEmpty {
            filtered = sessions
        } else {
            let needle = searchText.lowercased()
            filtered = sessions.filter { session in
                if session.firstUserMessagePreview.lowercased().contains(needle) { return true }
                if let cached = transcriptCache[session.id] {
                    return cached.contains { $0.text.lowercased().contains(needle) }
                }
                return false
            }
        }
        switch sortMode {
        case .lastModified:
            return filtered.sorted { $0.lastModifiedAt > $1.lastModifiedAt }
        case .messageCount:
            return filtered.sorted { $0.messageCount > $1.messageCount }
        }
    }

    func refresh(projectDirectory: URL) async {
        isLoading = true
        defer { isLoading = false }
        do {
            sessions = try await SessionIndexer.index(projectDir: projectDirectory)
            errorMessage = nil
        } catch {
            errorMessage = "Couldn't read sessions: \(error.localizedDescription)"
        }
    }
}
