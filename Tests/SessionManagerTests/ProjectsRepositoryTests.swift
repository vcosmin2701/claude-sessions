import Testing
import Foundation
@testable import SessionManager

struct ProjectsRepositoryTests {
    @Test func listsDirectoriesWithSessionCounts() async throws {
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmp) }

        let projA = tmp.appendingPathComponent("-Users-foo-projA")
        let projB = tmp.appendingPathComponent("-Users-foo-projB")
        try FileManager.default.createDirectory(at: projA, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: projB, withIntermediateDirectories: true)
        try "".write(to: projA.appendingPathComponent("\(UUID().uuidString).jsonl"),
                     atomically: true, encoding: .utf8)
        try "".write(to: projA.appendingPathComponent("\(UUID().uuidString).jsonl"),
                     atomically: true, encoding: .utf8)
        try "".write(to: projB.appendingPathComponent("\(UUID().uuidString).jsonl"),
                     atomically: true, encoding: .utf8)

        let repo = ProjectsRepository(rootDirectory: tmp)
        let projects = try await repo.listProjects()
        #expect(projects.count == 2)
        let byID = Dictionary(uniqueKeysWithValues: projects.map { ($0.id, $0) })
        #expect(byID["-Users-foo-projA"]?.sessionCount == 2)
        #expect(byID["-Users-foo-projB"]?.sessionCount == 1)
        #expect(byID["-Users-foo-projA"]?.displayName == "projA")
        #expect(byID["-Users-foo-projA"]?.decodedPath == "/Users/foo/projA")
    }

    @Test func returnsEmptyWhenRootMissing() async throws {
        let bogus = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let repo = ProjectsRepository(rootDirectory: bogus)
        let projects = try await repo.listProjects()
        #expect(projects.isEmpty)
    }

    @Test func skipsProjectsWithNoTopLevelSessions() async throws {
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmp) }

        let active = tmp.appendingPathComponent("-Users-foo-active")
        let inactive = tmp.appendingPathComponent("-Users-foo-inactive")
        try FileManager.default.createDirectory(at: active, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: inactive.appendingPathComponent("memory"),
                                                withIntermediateDirectories: true)
        try "".write(to: active.appendingPathComponent("\(UUID().uuidString).jsonl"),
                     atomically: true, encoding: .utf8)

        let repo = ProjectsRepository(rootDirectory: tmp)
        let projects = try await repo.listProjects()
        #expect(projects.map(\.id) == ["-Users-foo-active"])
    }
}
