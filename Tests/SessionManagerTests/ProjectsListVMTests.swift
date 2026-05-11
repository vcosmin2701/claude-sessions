import Testing
import Foundation
@testable import SessionManager

@MainActor
struct ProjectsListVMTests {
    private func sample(_ name: String, count: Int, daysAgo: Int) -> Project {
        Project(
            id: "-Users-foo-\(name)",
            decodedPath: "/Users/foo/\(name)",
            displayName: name,
            sessionCount: count,
            lastModifiedAt: Date(timeIntervalSinceNow: TimeInterval(-daysAgo * 86_400))
        )
    }

    @Test func filterIsSubstringCaseInsensitive() {
        let vm = ProjectsListVM()
        vm.projects = [sample("yori", count: 1, daysAgo: 1),
                       sample("Lumen", count: 1, daysAgo: 2),
                       sample("blitz-ios", count: 1, daysAgo: 3)]
        vm.filterText = "LU"
        #expect(vm.visibleProjects.map(\.displayName) == ["Lumen"])
    }

    @Test func sortByLastModifiedDescendingIsDefault() {
        let vm = ProjectsListVM()
        vm.projects = [sample("a", count: 1, daysAgo: 3),
                       sample("b", count: 1, daysAgo: 1),
                       sample("c", count: 1, daysAgo: 2)]
        #expect(vm.visibleProjects.map(\.displayName) == ["b", "c", "a"])
    }

    @Test func sortBySessionCountDescending() {
        let vm = ProjectsListVM()
        vm.projects = [sample("a", count: 5, daysAgo: 3),
                       sample("b", count: 1, daysAgo: 1),
                       sample("c", count: 9, daysAgo: 2)]
        vm.sortMode = .sessionCount
        #expect(vm.visibleProjects.map(\.displayName) == ["c", "a", "b"])
    }
}
