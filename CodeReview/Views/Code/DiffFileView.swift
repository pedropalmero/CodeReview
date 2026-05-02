import SwiftUI

struct DiffFileHeaderView: View {
    let file: DiffFile

    static let approximateHeight: CGFloat = 40

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: fileIcon)
                .foregroundStyle(statusColor)
            Text(file.path)
                .font(.system(.body, design: .monospaced).weight(.semibold))
                .foregroundStyle(.primary)
                .lineLimit(1)
                .truncationMode(.middle)
            Spacer()
            if file.additions > 0 {
                Text("+\(file.additions)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.green)
            }
            if file.deletions > 0 {
                Text("-\(file.deletions)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.red)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(nsColor: .controlBackgroundColor))
        .overlay(alignment: .leading) {
            Rectangle()
                .fill(statusColor)
                .frame(width: 3)
        }
        .overlay(alignment: .top) { Divider() }
        .overlay(alignment: .bottom) { Divider() }
        .shadow(color: .black.opacity(0.08), radius: 1, y: 1)
    }

    private var fileIcon: String {
        switch file.status {
        case .added: return "plus.square.fill"
        case .deleted: return "minus.square.fill"
        case .renamed: return "arrow.triangle.2.circlepath.square.fill"
        case .modified: return "square.and.pencil"
        }
    }

    private var statusColor: Color {
        switch file.status {
        case .added: return .green
        case .deleted: return .red
        case .renamed: return .blue
        case .modified: return .orange
        }
    }
}
