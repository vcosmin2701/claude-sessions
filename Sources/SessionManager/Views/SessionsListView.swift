import SwiftUI

struct SessionsListView: View {
    @Bindable var vm: SessionsListVM

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                TextField("Search sessions", text: $vm.searchText)
                    .textFieldStyle(.plain)
                if !vm.searchText.isEmpty {
                    Button {
                        vm.searchText = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(.quaternary.opacity(0.5))

            List(selection: $vm.selectedSessionID) {
                ForEach(vm.visibleSessions) { session in
                    SessionRow(session: session)
                        .tag(session.id as UUID?)
                }
            }
        }
        .toolbar {
            ToolbarItem(placement: .automatic) {
                Menu {
                    Picker("Sort by", selection: $vm.sortMode) {
                        Text("Last modified").tag(SessionSortMode.lastModified)
                        Text("Message count").tag(SessionSortMode.messageCount)
                    }
                } label: {
                    Image(systemName: "arrow.up.arrow.down")
                }
            }
        }
        .overlay {
            if vm.isLoading && vm.sessions.isEmpty {
                ProgressView()
                    .controlSize(.small)
            } else if vm.sessions.isEmpty {
                ContentUnavailableView("No sessions", systemImage: "doc.text")
            } else if vm.visibleSessions.isEmpty {
                ContentUnavailableView.search
            }
        }
        .navigationTitle("Sessions")
    }
}
