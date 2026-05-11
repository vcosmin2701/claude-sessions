import Testing
import Foundation
@testable import SessionManager

@MainActor
struct SessionsListVMTests {
    private func sample(_ preview: String, count: Int, daysAgo: Int) -> Session {
        Session(
            id: UUID(),
            fileURL: URL(fileURLWithPath: "/tmp/\(UUID().uuidString).jsonl"),
            startedAt: Date(timeIntervalSinceNow: TimeInterval(-daysAgo * 86_400)),
            lastModifiedAt: Date(timeIntervalSinceNow: TimeInterval(-daysAgo * 86_400)),
            messageCount: count,
            model: "claude-opus-4-7",
            gitBranch: "main",
            claudeVersion: "2.1.119",
            firstUserMessagePreview: preview
        )
    }

    @Test func searchMatchesPreview() {
        let vm = SessionsListVM()
        vm.sessions = [sample("fix the bug", count: 1, daysAgo: 1),
                       sample("ship the thing", count: 2, daysAgo: 2)]
        vm.searchText = "bug"
        #expect(vm.visibleSessions.count == 1)
    }

    @Test func defaultSortIsLastModifiedDescending() {
        let vm = SessionsListVM()
        let a = sample("a", count: 1, daysAgo: 3)
        let b = sample("b", count: 1, daysAgo: 1)
        vm.sessions = [a, b]
        #expect(vm.visibleSessions.map(\.firstUserMessagePreview) == ["b", "a"])
    }

    @Test func sortByMessageCountDescending() {
        let vm = SessionsListVM()
        vm.sessions = [sample("low", count: 1, daysAgo: 1),
                       sample("high", count: 10, daysAgo: 5)]
        vm.sortMode = .messageCount
        #expect(vm.visibleSessions.map(\.firstUserMessagePreview) == ["high", "low"])
    }

    @Test func refreshClearsIsLoadingWhenComplete() async throws {
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmp) }

        let vm = SessionsListVM()
        #expect(vm.isLoading == false)
        vm.isLoading = true
        await vm.refresh(projectDirectory: tmp)
        #expect(vm.isLoading == false)
    }
}
