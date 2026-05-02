import SwiftUI

struct DiffFileListView: View {
    let files: [DiffFile]
    let selectedFileID: String?
    let onSelectFile: (String) -> Void

    var body: some View {
        List(files) { file in
            Button {
                onSelectFile(file.id)
            } label: {
                HStack(spacing: 6) {
                    Circle()
                        .fill(statusColor(for: file.status))
                        .frame(width: 8, height: 8)
                    Text(file.path)
                        .font(.system(.caption, design: .monospaced))
                        .lineLimit(1)
                        .truncationMode(.head)
                    Spacer(minLength: 0)
                    statsLabel(file: file)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .listRowBackground(rowBackground(for: file))
        }
        .listStyle(.sidebar)
    }

    private func statusColor(for status: DiffFile.FileStatus) -> Color {
        switch status {
        case .added: return .green
        case .deleted: return .red
        case .renamed: return .blue
        case .modified: return .orange
        }
    }

    private func statsLabel(file: DiffFile) -> some View {
        HStack(spacing: 2) {
            if file.additions > 0 {
                Text("+\(file.additions)")
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.green)
            }
            if file.deletions > 0 {
                Text("-\(file.deletions)")
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.red)
            }
        }
    }

    private func rowBackground(for file: DiffFile) -> Color {
        file.id == selectedFileID ? Color.accentColor.opacity(0.18) : Color.clear
    }
}
