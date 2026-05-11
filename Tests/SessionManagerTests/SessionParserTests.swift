import Testing
import Foundation
@testable import SessionManager

struct SessionParserTests {
    private func fixtureURL(_ name: String) -> URL {
        Bundle.module.url(forResource: name, withExtension: nil, subdirectory: "Fixtures")!
    }

    @Test func parsesSimpleFixtureIntoTwoMessages() async throws {
        let url = fixtureURL("simple.jsonl")
        var messages: [Message] = []
        for try await message in SessionParser.parse(url) {
            messages.append(message)
        }
        #expect(messages.count == 2)
        #expect(messages[0].role == .user)
        #expect(messages[0].text == "hello")
        #expect(messages[1].role == .assistant)
        #expect(messages[1].text == "hi there")
    }

    @Test func skipsMalformedLines() async throws {
        let url = fixtureURL("malformed.jsonl")
        var messages: [Message] = []
        for try await message in SessionParser.parse(url) {
            messages.append(message)
        }
        #expect(messages.count == 1)
        #expect(messages[0].text == "hello")
    }

    @Test func handlesEmptyFile() async throws {
        let url = fixtureURL("empty.jsonl")
        var messages: [Message] = []
        for try await message in SessionParser.parse(url) {
            messages.append(message)
        }
        #expect(messages.isEmpty)
    }
}
