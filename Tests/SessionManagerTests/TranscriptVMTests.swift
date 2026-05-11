import Testing
import Foundation
@testable import SessionManager

@MainActor
struct TranscriptVMTests {
    @Test func loadsMessagesFromFixture() async throws {
        let url = Bundle.module.url(forResource: "simple.jsonl", withExtension: nil, subdirectory: "Fixtures")!
        let session = Session(
            id: UUID(),
            fileURL: url,
            startedAt: .now,
            lastModifiedAt: .now,
            messageCount: 2,
            model: "claude-opus-4-7",
            gitBranch: "main",
            claudeVersion: "2.1.119",
            firstUserMessagePreview: "hello"
        )
        let vm = TranscriptVM()
        await vm.load(session)
        #expect(vm.loadingState == .loaded)
        #expect(vm.messages.count == 2)
        #expect(vm.messages.first?.role == .user)
    }
}
