import Testing
import Foundation
@testable import SessionManager

struct SessionIndexerTests {
    @Test func indexesSimpleFixture() async throws {
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmp) }

        let sessionID = UUID()
        let file = tmp.appendingPathComponent("\(sessionID.uuidString).jsonl")
        let lines = [
            #"{"type":"user","timestamp":"2026-04-27T04:58:26.000Z","gitBranch":"main","version":"2.1.119","message":{"role":"user","content":"first message preview"}}"#,
            #"{"type":"assistant","timestamp":"2026-04-27T04:58:27.000Z","message":{"role":"assistant","model":"claude-opus-4-7","content":[{"type":"text","text":"reply"}]}}"#
        ]
        try lines.joined(separator: "\n").write(to: file, atomically: true, encoding: .utf8)

        let sessions = try await SessionIndexer.index(projectDir: tmp)
        #expect(sessions.count == 1)
        let session = sessions[0]
        #expect(session.id == sessionID)
        #expect(session.messageCount == 2)
        #expect(session.firstUserMessagePreview == "first message preview")
        #expect(session.model == "claude-opus-4-7")
        #expect(session.gitBranch == "main")
        #expect(session.claudeVersion == "2.1.119")
    }

    @Test func ignoresNonJsonlFiles() async throws {
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmp) }
        try "not a session".write(
            to: tmp.appendingPathComponent("readme.txt"),
            atomically: true, encoding: .utf8
        )
        let sessions = try await SessionIndexer.index(projectDir: tmp)
        #expect(sessions.isEmpty)
    }

    @Test func truncatesLongPreview() async throws {
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmp) }
        let long = String(repeating: "a", count: 500)
        let line = #"{"type":"user","timestamp":"2026-04-27T04:58:26.000Z","message":{"role":"user","content":"\#(long)"}}"#
        let file = tmp.appendingPathComponent("\(UUID().uuidString).jsonl")
        try line.write(to: file, atomically: true, encoding: .utf8)

        let sessions = try await SessionIndexer.index(projectDir: tmp)
        #expect(sessions.count == 1)
        #expect(sessions[0].firstUserMessagePreview.count <= 120)
    }
}
