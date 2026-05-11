import SwiftUI

struct TranscriptView: View {
    @Bindable var vm: TranscriptVM

    var body: some View {
        Group {
            switch vm.loadingState {
            case .idle:
                ContentUnavailableView("No session selected", systemImage: "bubble.left.and.bubble.right")
            case .loading:
                ProgressView().controlSize(.small)
            case .loaded:
                transcript
            case .error(let message):
                ContentUnavailableView("Couldn't load session", systemImage: "exclamationmark.triangle", description: Text(message))
            }
        }
        .navigationTitle(vm.session.map(sessionTitle) ?? "Transcript")
        .navigationSubtitle(vm.session.map(sessionSubtitle) ?? "")
    }

    private var transcript: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 12) {
                ForEach(vm.messages) { MessageBubble(message: $0) }
            }
            .padding(16)
        }
    }

    private func sessionTitle(_ session: Session) -> String {
        session.firstUserMessagePreview
    }

    private func sessionSubtitle(_ session: Session) -> String {
        var parts: [String] = []
        if let model = session.model { parts.append(model) }
        if let branch = session.gitBranch { parts.append(branch) }
        parts.append("\(session.messageCount) msgs")
        return parts.joined(separator: " · ")
    }
}
