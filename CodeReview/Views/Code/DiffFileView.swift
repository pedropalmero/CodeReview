import SwiftUI

struct DiffFileView: View {
    let file: DiffFile
    private let aligned: AlignedDiff

    init(file: DiffFile) {
        self.file = file
        self.aligned = DiffAlignment.align(file: file)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            fileHeader
            DiffSideBySideEditor(
                aligned: aligned,
                language: LanguageDetector.language(for: file.path)
            )
            .frame(height: DiffSideBySideEditor.contentHeight(for: aligned))
        }
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private var fileHeader: some View {
        HStack(spacing: 8) {
            Image(systemName: fileIcon)
                .foregroundStyle(statusColor)
            Text(file.path)
                .font(.system(.callout, design: .monospaced))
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
        .padding(.vertical, 8)
        .background(Color(nsColor: .windowBackgroundColor))
        .overlay(alignment: .bottom) {
            Divider()
        }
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
