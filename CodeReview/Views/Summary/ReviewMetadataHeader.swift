import SwiftUI

struct ReviewMetadataHeader: View {
    let meta: ReviewMetadata

    var body: some View {
        HStack(spacing: 10) {
            Label(meta.repositoryName, systemImage: "folder.fill")
                .font(.subheadline.bold())
            separator
            Text(meta.scopeDescription)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            separator
            Label(meta.aiTool.capitalized, systemImage: "cpu")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            separator
            Text(meta.createdAt, style: .date)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            separator
            StatusBadge(status: meta.status)
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Color(nsColor: .controlBackgroundColor))
        .overlay(alignment: .bottom) {
            Divider()
        }
    }

    private var separator: some View {
        Divider().frame(height: 16)
    }
}
