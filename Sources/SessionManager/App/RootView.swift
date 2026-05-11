import SwiftUI

struct RootView: View {
    @Bindable var projectsVM: ProjectsListVM
    @Bindable var sessionsVM: SessionsListVM
    @Bindable var transcriptVM: TranscriptVM

    @State private var rootWatcher: DirectoryWatcher?
    @State private var projectWatcher: DirectoryWatcher?

    var body: some View {
        NavigationSplitView {
            ProjectsListView(vm: projectsVM)
                .frame(minWidth: 200, idealWidth: 220)
        } content: {
            SessionsListView(vm: sessionsVM)
                .frame(minWidth: 280, idealWidth: 320)
        } detail: {
            TranscriptView(vm: transcriptVM)
                .frame(minWidth: 380)
        }
        .task { startRootWatcher() }
        .onDisappear {
            rootWatcher?.stop()
            projectWatcher?.stop()
        }
        .onChange(of: projectsVM.selectedProjectID) { _, newValue in
            handleProjectChange(newValue)
        }
        .onChange(of: sessionsVM.selectedSessionID) { _, newValue in
            handleSessionChange(newValue)
        }
    }

    private func startRootWatcher() {
        let root = ProjectsRepository.default.rootDirectory
        let watcher = DirectoryWatcher(url: root)
        watcher.start()
        rootWatcher = watcher
        Task { @MainActor in
            for await _ in watcher.events {
                await projectsVM.refresh()
            }
        }
    }

    private func handleProjectChange(_ id: String?) {
        projectWatcher?.stop()
        projectWatcher = nil
        sessionsVM.sessions = []
        sessionsVM.selectedSessionID = nil
        transcriptVM.clear()

        guard let id,
              let project = projectsVM.projects.first(where: { $0.id == id })
        else { return }

        let dir = ProjectsRepository.default.rootDirectory.appendingPathComponent(project.id, isDirectory: true)
        sessionsVM.isLoading = true
        Task { await sessionsVM.refresh(projectDirectory: dir) }

        let watcher = DirectoryWatcher(url: dir)
        watcher.start()
        projectWatcher = watcher
        Task { @MainActor in
            for await _ in watcher.events {
                await sessionsVM.refresh(projectDirectory: dir)
            }
        }
    }

    private func handleSessionChange(_ id: UUID?) {
        guard let id, let session = sessionsVM.sessions.first(where: { $0.id == id }) else {
            transcriptVM.clear()
            return
        }
        Task {
            await transcriptVM.load(session)
            if case .loaded = transcriptVM.loadingState {
                sessionsVM.transcriptCache[session.id] = transcriptVM.messages
            }
        }
    }
}
