import SwiftUI

struct SessionRow: View {
    let session: Session

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(session.firstUserMessagePreview)
                .font(.body)
                .lineLimit(2)
            HStack(spacing: 6) {
                Text(session.lastModifiedAt.formatted(.relative(presentation: .named)))
                Text("·")
                Text("\(session.messageCount) msgs")
                if let branch = session.gitBranch {
                    Text("·")
                    Text(branch)
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            .lineLimit(1)
        }
        .padding(.vertical, 2)
    }
}
