import Foundation
import Observation

@MainActor
@Observable
final class TranscriptVM {
    enum LoadingState: Equatable {
        case idle
        case loading
        case loaded
        case error(String)
    }

    var session: Session?
    var messages: [Message] = []
    var loadingState: LoadingState = .idle

    func load(_ session: Session) async {
        self.session = session
        self.messages = []
        self.loadingState = .loading
        do {
            for try await message in SessionParser.parse(session.fileURL) {
                self.messages.append(message)
            }
            self.loadingState = .loaded
        } catch {
            self.loadingState = .error(error.localizedDescription)
        }
    }

    func clear() {
        session = nil
        messages = []
        loadingState = .idle
    }
}
