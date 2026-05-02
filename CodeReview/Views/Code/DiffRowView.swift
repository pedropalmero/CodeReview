import SwiftUI

struct DiffRowView: View {
    let row: AlignedRow
    let lineNumberWidth: CGFloat

    static let rowHeight: CGFloat = 18

    var body: some View {
        HStack(spacing: 0) {
            side(row.left, isLeft: true)
            Divider()
            side(row.right, isLeft: false)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: Self.rowHeight)
    }

    @ViewBuilder
    private func side(_ side: AlignedRow.Side, isLeft: Bool) -> some View {
        HStack(spacing: 0) {
            Text(lineNumberText(for: side))
                .font(.system(.caption, design: .monospaced).monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(width: lineNumberWidth, alignment: .trailing)
                .padding(.horizontal, 6)
            Text(contentText(for: side))
                .font(.system(.body, design: .monospaced))
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, 4)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(background(for: side, isLeft: isLeft))
    }

    private func lineNumberText(for side: AlignedRow.Side) -> String {
        switch side {
        case .content(_, let lineNumber):
            return lineNumber > 0 ? String(lineNumber) : ""
        case .padding:
            return ""
        }
    }

    private func contentText(for side: AlignedRow.Side) -> String {
        switch side {
        case .content(let text, _):
            return text
        case .padding:
            return ""
        }
    }

    private func background(for side: AlignedRow.Side, isLeft: Bool) -> Color {
        switch side {
        case .padding:
            return Color.gray.opacity(0.08)
        case .content:
            guard !row.isContext else { return .clear }
            return isLeft
                ? Color.red.opacity(0.18)
                : Color.green.opacity(0.18)
        }
    }
}

enum DiffRowMetrics {
    static func lineNumberWidth(for rows: [AlignedRow]) -> CGFloat {
        var maxNumber = 0
        for row in rows {
            if case .content(_, let num) = row.left { maxNumber = max(maxNumber, num) }
            if case .content(_, let num) = row.right { maxNumber = max(maxNumber, num) }
        }
        let digits = max(2, String(maxNumber).count)
        return CGFloat(digits) * 8 + 4
    }
}
