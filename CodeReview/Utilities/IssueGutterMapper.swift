import Foundation

struct IssueRef: Hashable, Sendable {
    let file: String?
    let line: Int?
    let title: String
    let index: Int

    var scrollAnchor: String { "\(file ?? "")|\(line ?? 0)|\(title)|\(index)" }
}

enum GutterSide: Sendable {
    case left, right
}

struct IndicatorItem: Sendable {
    let ref: IssueRef
    let issue: ReviewIssue
}

struct GutterIndicator: Identifiable, Sendable {
    let rowIndex: Int
    let side: GutterSide
    let items: [IndicatorItem]

    var id: String { "\(rowIndex)-\(side == .left ? "l" : "r")" }
}

enum IssueGutterMapper {
    private struct GroupedEntry {
        var rowIndex: Int
        var side: GutterSide
        var items: [IndicatorItem]
    }

    static func map(files: [AlignedFile], issues: [ReviewIssue]) -> [String: [GutterIndicator]] {
        guard !issues.isEmpty, !files.isEmpty else { return [:] }

        let refs = issues.enumerated().map { index, issue in
            (ref: IssueRef(file: issue.file, line: issue.line, title: issue.title, index: index), issue: issue)
        }

        var result: [String: [GutterIndicator]] = [:]

        for alignedFile in files {
            let fileNorm = normalizePath(alignedFile.file.path)
            let oldNorm = alignedFile.file.oldPath.map { normalizePath($0) }

            let matching = refs.filter { _, issue in
                guard let issueFile = issue.file, issue.line != nil else { return false }
                let norm = normalizePath(issueFile)
                return norm == fileNorm || norm == oldNorm
            }
            guard !matching.isEmpty else { continue }

            var grouped: [String: GroupedEntry] = [:]

            for (ref, issue) in matching {
                guard let issueLine = issue.line else { continue }
                for (rowIndex, row) in alignedFile.aligned.rows.enumerated() {
                    if case .content(_, let number) = row.right, number == issueLine {
                        let key = "\(rowIndex)-r"
                        var entry = grouped[key] ?? GroupedEntry(rowIndex: rowIndex, side: .right, items: [])
                        entry.items.append(IndicatorItem(ref: ref, issue: issue))
                        grouped[key] = entry
                        break
                    } else if case .content(_, let number) = row.left, number == issueLine,
                        case .padding = row.right {
                        let key = "\(rowIndex)-l"
                        var entry = grouped[key] ?? GroupedEntry(rowIndex: rowIndex, side: .left, items: [])
                        entry.items.append(IndicatorItem(ref: ref, issue: issue))
                        grouped[key] = entry
                        break
                    }
                }
            }

            result[alignedFile.id] = grouped.values
                .sorted { $0.rowIndex < $1.rowIndex }
                .map { GutterIndicator(rowIndex: $0.rowIndex, side: $0.side, items: $0.items) }
        }

        return result
    }

    static func normalizePath(_ raw: String) -> String {
        var path = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if path.hasPrefix("`"), path.hasSuffix("`"), path.count >= 2 {
            path.removeFirst()
            path.removeLast()
        }
        if path.hasPrefix("./") { path.removeFirst(2) }
        if path.hasPrefix("a/") || path.hasPrefix("b/") { path.removeFirst(2) }
        return path
    }
}
