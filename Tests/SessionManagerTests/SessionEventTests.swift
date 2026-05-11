import Testing
import Foundation
@testable import SessionManager

struct SessionEventTests {
    @Test func decodesUserTextMessage() throws {
        let json = #"""
        {"type":"user","timestamp":"2026-04-27T04:58:25.595Z","sessionId":"S","cwd":"/x","gitBranch":"main","version":"2.1.119","message":{"role":"user","content":"hello"}}
        """#
        let event = try SessionEvent.decode(line: json)
        #expect(event?.kind == .userMessage)
        #expect(event?.text == "hello")
        #expect(event?.gitBranch == "main")
        #expect(event?.version == "2.1.119")
    }

    @Test func decodesAssistantTextBlocks() throws {
        let json = #"""
        {"type":"assistant","timestamp":"2026-04-27T04:59:00Z","message":{"role":"assistant","model":"claude-opus-4-7","content":[{"type":"text","text":"hi"},{"type":"text","text":"there"}]}}
        """#
        let event = try SessionEvent.decode(line: json)
        #expect(event?.kind == .assistantMessage)
        #expect(event?.text == "hi\n\nthere")
        #expect(event?.model == "claude-opus-4-7")
    }

    @Test func skipsAssistantNonTextBlocks() throws {
        let json = #"""
        {"type":"assistant","timestamp":"2026-04-27T04:59:00Z","message":{"role":"assistant","content":[{"type":"tool_use","id":"x","name":"Bash","input":{}},{"type":"text","text":"only this"}]}}
        """#
        let event = try SessionEvent.decode(line: json)
        #expect(event?.text == "only this")
    }

    @Test func decodesUnknownTypeAsMetadata() throws {
        let json = #"""
        {"type":"file-history-snapshot","timestamp":"2026-04-27T04:58:25.595Z","version":"2.1.119"}
        """#
        let event = try SessionEvent.decode(line: json)
        #expect(event?.kind == .other)
        #expect(event?.text == nil)
        #expect(event?.version == "2.1.119")
    }

    @Test func malformedLineReturnsNil() throws {
        #expect(try SessionEvent.decode(line: "not json at all") == nil)
        #expect(try SessionEvent.decode(line: "") == nil)
    }
}
