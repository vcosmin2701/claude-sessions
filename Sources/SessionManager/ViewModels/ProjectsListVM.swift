import Foundation
import Observation

enum ProjectSortMode: Sendable {
    case lastModified
    case sessionCount
}

@MainActor
@Observable
final class ProjectsListVM {
    var projects: [Project] = []
    var filterText: String = ""
    var sortMode: ProjectSortMode = .lastModified
    var selectedProjectID: String?
    var errorMessage: String?

    private let repository: ProjectsRepository

    init(repository: ProjectsRepository = .default) {
        self.repository = repository
    }

    var visibleProjects: [Project] {
        let filtered: [Project]
        if filterText.isEmpty {
            filtered = projects
        } else {
            let needle = filterText.lowercased()
            filtered = projects.filter { $0.displayName.lowercased().contains(needle)
                                       || $0.decodedPath.lowercased().contains(needle) }
        }
        switch sortMode {
        case .lastModified:
            return filtered.sorted { $0.lastModifiedAt > $1.lastModifiedAt }
        case .sessionCount:
            return filtered.sorted { $0.sessionCount > $1.sessionCount }
        }
    }

    func refresh() async {
        do {
            projects = try await repository.listProjects()
            errorMessage = nil
        } catch {
            errorMessage = "Couldn't read projects: \(error.localizedDescription)"
        }
    }
}
