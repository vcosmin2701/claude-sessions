import SwiftUI

struct ProjectsListView: View {
    @Bindable var vm: ProjectsListVM

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                TextField("Filter projects", text: $vm.filterText)
                    .textFieldStyle(.plain)
                if !vm.filterText.isEmpty {
                    Button {
                        vm.filterText = ""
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

            List(selection: $vm.selectedProjectID) {
                ForEach(vm.visibleProjects) { project in
                    ProjectRow(project: project)
                        .tag(project.id as String?)
                }
            }
            .listStyle(.sidebar)
        }
        .toolbar {
            ToolbarItem(placement: .automatic) {
                Menu {
                    Picker("Sort by", selection: $vm.sortMode) {
                        Text("Last modified").tag(ProjectSortMode.lastModified)
                        Text("Session count").tag(ProjectSortMode.sessionCount)
                    }
                } label: {
                    Image(systemName: "arrow.up.arrow.down")
                }
            }
        }
        .overlay {
            if let message = vm.errorMessage {
                ContentUnavailableView("No projects", systemImage: "tray", description: Text(message))
            } else if vm.projects.isEmpty {
                ContentUnavailableView("No projects", systemImage: "tray")
            } else if vm.visibleProjects.isEmpty {
                ContentUnavailableView.search
            }
        }
        .navigationTitle("Projects")
    }
}
