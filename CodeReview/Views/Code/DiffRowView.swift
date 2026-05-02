import CoreFoundation

enum DiffRowMetrics {
    static let rowHeight: CGFloat = 18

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
