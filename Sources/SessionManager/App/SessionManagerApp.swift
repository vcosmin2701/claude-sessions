import SwiftUI

@main
struct SessionManagerApp: App {
    @State private var projectsVM = ProjectsListVM()
    @State private var sessionsVM = SessionsListVM()
    @State private var transcriptVM = TranscriptVM()

    var body: some Scene {
        Window("Claude Code Sessions", id: "main") {
            RootView(
                projectsVM: projectsVM,
                sessionsVM: sessionsVM,
                transcriptVM: transcriptVM
            )
            .frame(minWidth: 900, minHeight: 560)
            .task { await projectsVM.refresh() }
        }
    }
}
