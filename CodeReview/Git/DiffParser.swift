import Foundation

struct DiffParser {

    /// Parse a `git diff --no-color` unified diff string into structured DiffFile values.
    static func parse(_ unified: String) -> [DiffFile] {
        var result: [DiffFile] = []
        var file: DiffFile?
        var hunk: DiffHunk?
        var oldNum = 0
        var newNum = 0

        func flushHunk() {
            guard let h = hunk else { return }
            file?.hunks.append(h)
            hunk = nil
        }

        func flushFile() {
            flushHunk()
            if let f = file { result.append(f) }
            file = nil
        }

        let lines = unified.components(separatedBy: "\n")
        var i = 0

        while i < lines.count {
            let line = lines[i]
            defer { i += 1 }

            // ── New diff section ────────────────────────────────────────────
            if line.hasPrefix("diff --git ") {
                flushFile()
                file = DiffFile(path: extractBPath(from: line), status: .modified)
                oldNum = 0; newNum = 0
                continue
            }

            guard file != nil else { continue }

            // ── File metadata (before first hunk) ───────────────────────────
            if hunk == nil {
                if line.hasPrefix("new file mode") {
                    file?.status = .added
                } else if line.hasPrefix("deleted file mode") {
                    file?.status = .deleted
                } else if line.hasPrefix("rename from ") {
                    file?.oldPath = String(line.dropFirst("rename from ".count))
                } else if line.hasPrefix("rename to ") {
                    file?.status = .renamed
                    file?.path = String(line.dropFirst("rename to ".count))
                }
                // Skip index/mode/similarity lines
                if line.hasPrefix("index ") || line.hasPrefix("old mode") ||
                   line.hasPrefix("new mode") || line.hasPrefix("similarity") ||
                   line.hasPrefix("Binary files") {
                    continue
                }
            }

            // ── Old / new path headers ───────────────────────────────────────
            if line.hasPrefix("--- ") {
                // "--- a/path" or "--- /dev/null"
                let raw = String(line.dropFirst(4))
                if raw != "/dev/null" {
                    let clean = raw.hasPrefix("a/") ? String(raw.dropFirst(2)) : raw
                    if file?.oldPath == nil { file?.oldPath = clean }
                }
                continue
            }
            if line.hasPrefix("+++ ") {
                let raw = String(line.dropFirst(4))
                if raw != "/dev/null" {
                    let clean = raw.hasPrefix("b/") ? String(raw.dropFirst(2)) : raw
                    file?.path = clean
                }
                continue
            }

            // ── Hunk header ─────────────────────────────────────────────────
            if line.hasPrefix("@@ ") {
                flushHunk()
                if let (os, oc, ns, nc) = parseHunkHeader(line) {
                    oldNum = os; newNum = ns
                    hunk = DiffHunk(header: line, oldStart: os, oldCount: oc, newStart: ns, newCount: nc, lines: [])
                }
                continue
            }

            // ── Diff lines ──────────────────────────────────────────────────
            guard hunk != nil else { continue }

            if line.hasPrefix("+") {
                hunk?.lines.append(DiffLine(type: .addition, content: String(line.dropFirst()), oldNumber: nil, newNumber: newNum))
                file?.additions += 1
                newNum += 1
            } else if line.hasPrefix("-") {
                hunk?.lines.append(DiffLine(type: .deletion, content: String(line.dropFirst()), oldNumber: oldNum, newNumber: nil))
                file?.deletions += 1
                oldNum += 1
            } else if line.hasPrefix(" ") {
                hunk?.lines.append(DiffLine(type: .context, content: String(line.dropFirst()), oldNumber: oldNum, newNumber: newNum))
                oldNum += 1; newNum += 1
            } else if line.hasPrefix("\\") {
                hunk?.lines.append(DiffLine(type: .noNewline, content: line, oldNumber: nil, newNumber: nil))
            }
        }

        flushFile()
        return result
    }

    // MARK: - Helpers

    private static func extractBPath(from line: String) -> String {
        // "diff --git a/foo/bar b/foo/bar"
        // The b/ part is the last space-separated token starting with "b/"
        // But paths can contain spaces, so we use the known "a/..." prefix to split
        let prefix = "diff --git "
        guard line.hasPrefix(prefix) else { return "" }
        let rest = String(line.dropFirst(prefix.count))  // "a/foo b/foo"
        // Find " b/" to split
        if let bRange = rest.range(of: " b/") {
            return String(rest[rest.index(after: bRange.lowerIndex)...].dropFirst(2))
        }
        // Fallback: last token without "b/"
        return rest.components(separatedBy: " ").last ?? ""
    }

    private static func parseHunkHeader(_ line: String) -> (Int, Int, Int, Int)? {
        // @@ -oldStart[,oldCount] +newStart[,newCount] @@
        let pattern = #"^@@ -(\d+)(?:,(\d+))? \+(\d+)(?:,(\d+))? @@"#
        guard
            let regex = try? NSRegularExpression(pattern: pattern),
            let m = regex.firstMatch(in: line, range: NSRange(line.startIndex..., in: line))
        else { return nil }

        func cap(_ n: Int) -> Int? {
            let r = m.range(at: n)
            guard r.location != NSNotFound, let range = Range(r, in: line) else { return nil }
            return Int(line[range])
        }
        return (cap(1) ?? 0, cap(2) ?? 1, cap(3) ?? 0, cap(4) ?? 1)
    }
}

// Helper to get the lower bound index from a String.Index safely
private extension Range where Bound == String.Index {
    var lowerIndex: String.Index { lowerBound }
}
