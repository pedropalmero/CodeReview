import Foundation

struct DiffParser {

    /// Parse a `git diff --no-color` unified diff string into structured DiffFile values.
    static func parse(_ unified: String) -> [DiffFile] {
        var parser = Parser()
        return parser.run(unified)
    }
}

// MARK: - Private implementation

private struct Parser {
    var result: [DiffFile] = []
    var currentFile: DiffFile?
    var currentHunk: DiffHunk?
    var oldLineNum = 0
    var newLineNum = 0

    mutating func run(_ unified: String) -> [DiffFile] {
        for line in unified.components(separatedBy: "\n") {
            processLine(line)
        }
        flushFile()
        return result
    }

    mutating func processLine(_ line: String) {
        if line.hasPrefix("diff --git ") {
            flushFile()
            currentFile = DiffFile(path: DiffParser.extractBPath(from: line), status: .modified)
            oldLineNum = 0
            newLineNum = 0
            return
        }
        guard currentFile != nil else { return }
        if line.hasPrefix("@@ ") {
            flushHunk()
            applyHunkHeader(line)
        } else if currentHunk != nil {
            applyDiffLine(line)
        } else {
            applyFileMetadata(line)
        }
    }

    mutating func applyFileMetadata(_ line: String) {
        if line.hasPrefix("new file mode") {
            currentFile?.status = .added
        } else if line.hasPrefix("deleted file mode") {
            currentFile?.status = .deleted
        } else if line.hasPrefix("rename from ") {
            currentFile?.oldPath = String(line.dropFirst("rename from ".count))
        } else if line.hasPrefix("rename to ") {
            currentFile?.status = .renamed
            currentFile?.path = String(line.dropFirst("rename to ".count))
        } else if line.hasPrefix("--- ") {
            applyOldPath(line)
        } else if line.hasPrefix("+++ ") {
            applyNewPath(line)
        }
        // index / old mode / new mode / similarity / Binary files lines are skipped
    }

    mutating func applyOldPath(_ line: String) {
        let raw = String(line.dropFirst(4))
        guard raw != "/dev/null" else { return }
        let clean = raw.hasPrefix("a/") ? String(raw.dropFirst(2)) : raw
        if currentFile?.oldPath == nil { currentFile?.oldPath = clean }
    }

    mutating func applyNewPath(_ line: String) {
        let raw = String(line.dropFirst(4))
        guard raw != "/dev/null" else { return }
        let clean = raw.hasPrefix("b/") ? String(raw.dropFirst(2)) : raw
        currentFile?.path = clean
    }

    mutating func applyHunkHeader(_ line: String) {
        guard let range = DiffParser.parseHunkHeader(line) else { return }
        oldLineNum = range.oldStart
        newLineNum = range.newStart
        currentHunk = DiffHunk(
            header: line,
            oldStart: range.oldStart, oldCount: range.oldCount,
            newStart: range.newStart, newCount: range.newCount,
            lines: []
        )
    }

    mutating func applyDiffLine(_ line: String) {
        let content = String(line.dropFirst())
        if line.hasPrefix("+") {
            currentHunk?.lines.append(
                DiffLine(type: .addition, content: content, oldNumber: nil, newNumber: newLineNum))
            currentFile?.additions += 1
            newLineNum += 1
        } else if line.hasPrefix("-") {
            currentHunk?.lines.append(
                DiffLine(type: .deletion, content: content, oldNumber: oldLineNum, newNumber: nil))
            currentFile?.deletions += 1
            oldLineNum += 1
        } else if line.hasPrefix(" ") {
            currentHunk?.lines.append(
                DiffLine(type: .context, content: content, oldNumber: oldLineNum, newNumber: newLineNum))
            oldLineNum += 1
            newLineNum += 1
        } else if line.hasPrefix("\\") {
            currentHunk?.lines.append(
                DiffLine(type: .noNewline, content: line, oldNumber: nil, newNumber: nil))
        }
    }

    mutating func flushHunk() {
        guard let hunk = currentHunk else { return }
        currentFile?.hunks.append(hunk)
        currentHunk = nil
    }

    mutating func flushFile() {
        flushHunk()
        if let file = currentFile { result.append(file) }
        currentFile = nil
    }
}

// MARK: - Static helpers

private struct HunkRange {
    let oldStart: Int
    let oldCount: Int
    let newStart: Int
    let newCount: Int
}

extension DiffParser {
    fileprivate static func extractBPath(from line: String) -> String {
        // "diff --git a/foo/bar b/foo/bar"
        // Paths can contain spaces, so split on " b/" to find the destination path
        let prefix = "diff --git "
        guard line.hasPrefix(prefix) else { return "" }
        let rest = String(line.dropFirst(prefix.count))  // "a/foo b/foo"
        if let bRange = rest.range(of: " b/") {
            return String(rest[rest.index(after: bRange.lowerBound)...].dropFirst(2))
        }
        return rest.components(separatedBy: " ").last ?? ""
    }

    fileprivate static func parseHunkHeader(_ line: String) -> HunkRange? {
        // @@ -oldStart[,oldCount] +newStart[,newCount] @@
        let pattern = #"^@@ -(\d+)(?:,(\d+))? \+(\d+)(?:,(\d+))? @@"#
        guard
            let regex = try? NSRegularExpression(pattern: pattern),
            let match = regex.firstMatch(in: line, range: NSRange(line.startIndex..., in: line))
        else { return nil }

        func cap(_ groupIndex: Int) -> Int? {
            let nsRange = match.range(at: groupIndex)
            guard nsRange.location != NSNotFound, let range = Range(nsRange, in: line) else { return nil }
            return Int(line[range])
        }
        return HunkRange(
            oldStart: cap(1) ?? 0,
            oldCount: cap(2) ?? 1,
            newStart: cap(3) ?? 0,
            newCount: cap(4) ?? 1
        )
    }
}
