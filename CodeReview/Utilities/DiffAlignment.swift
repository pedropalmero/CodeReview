import Foundation

struct AlignedRow: Sendable {
    enum Side: Sendable {
        case content(String, lineNumber: Int)
        case padding
    }

    var left: Side
    var right: Side
    var isContext: Bool
}

struct AlignedDiff: Sendable {
    let rows: [AlignedRow]
    let leftText: String
    let rightText: String
    let leftKinds: [DiffLine.LineType?]
    let rightKinds: [DiffLine.LineType?]
}

enum DiffAlignment {
    static func align(file: DiffFile) -> AlignedDiff {
        var rows: [AlignedRow] = []
        for hunk in file.hunks {
            rows += alignedRows(for: hunk)
        }
        return buildDiff(from: rows)
    }

    private static func alignedRows(for hunk: DiffHunk) -> [AlignedRow] {
        var rows: [AlignedRow] = []
        var pending: [DiffLine] = []

        for line in hunk.lines {
            switch line.type {
            case .context:
                rows += flushed(&pending)
                rows.append(
                    AlignedRow(
                        left: .content(line.content, lineNumber: line.oldNumber ?? 0),
                        right: .content(line.content, lineNumber: line.newNumber ?? 0),
                        isContext: true
                    ))
            case .deletion, .addition:
                pending.append(line)
            case .noNewline:
                rows += flushed(&pending)
            }
        }
        rows += flushed(&pending)
        return rows
    }

    private static func flushed(_ pending: inout [DiffLine]) -> [AlignedRow] {
        let deletions = pending.filter { $0.type == .deletion }
        let additions = pending.filter { $0.type == .addition }
        let pairCount = max(deletions.count, additions.count)
        var rows: [AlignedRow] = []
        for idx in 0..<pairCount {
            let del = idx < deletions.count ? deletions[idx] : nil
            let add = idx < additions.count ? additions[idx] : nil
            let left: AlignedRow.Side = del.map { .content($0.content, lineNumber: $0.oldNumber ?? 0) } ?? .padding
            let right: AlignedRow.Side = add.map { .content($0.content, lineNumber: $0.newNumber ?? 0) } ?? .padding
            rows.append(AlignedRow(left: left, right: right, isContext: false))
        }
        pending.removeAll()
        return rows
    }

    private static func buildDiff(from rows: [AlignedRow]) -> AlignedDiff {
        var leftLines: [String] = []
        var rightLines: [String] = []
        var leftKinds: [DiffLine.LineType?] = []
        var rightKinds: [DiffLine.LineType?] = []

        for row in rows {
            switch row.left {
            case .content(let text, _):
                leftLines.append(text)
                leftKinds.append(row.isContext ? .context : .deletion)
            case .padding:
                leftLines.append("")
                leftKinds.append(nil)
            }
            switch row.right {
            case .content(let text, _):
                rightLines.append(text)
                rightKinds.append(row.isContext ? .context : .addition)
            case .padding:
                rightLines.append("")
                rightKinds.append(nil)
            }
        }

        return AlignedDiff(
            rows: rows,
            leftText: leftLines.joined(separator: "\n"),
            rightText: rightLines.joined(separator: "\n"),
            leftKinds: leftKinds,
            rightKinds: rightKinds
        )
    }
}
