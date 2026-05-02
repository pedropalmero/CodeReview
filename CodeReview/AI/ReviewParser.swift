import Foundation

enum ReviewParser {
    static func parse(_ raw: String) -> ParsedReview {
        let sections = splitSections(raw)
        return ParsedReview(
            summary: (sections["summary"] ?? "").trimmingCharacters(in: .whitespacesAndNewlines),
            strengths: extractBullets(from: sections["strengths"] ?? ""),
            issues: extractIssues(from: sections["issues"] ?? ""),
            recommendations: extractBullets(from: sections["recommendations"] ?? "")
        )
    }

    // MARK: - Section splitting

    private static let sectionRegex: NSRegularExpression = {
        // swiftlint:disable:next force_try
        try! NSRegularExpression(
            pattern: #"^#{1,4}\s+(Summary|Strengths|Issues|Recommendations)\b"#,
            options: [.caseInsensitive, .anchorsMatchLines]
        )
    }()

    private static func splitSections(_ raw: String) -> [String: String] {
        let lines = raw.components(separatedBy: "\n")
        var sections: [String: String] = [:]
        var currentKey: String?
        var currentLines: [String] = []

        for line in lines {
            let range = NSRange(line.startIndex..., in: line)
            if let match = sectionRegex.firstMatch(in: line, range: range) {
                if let key = currentKey {
                    sections[key] = currentLines.joined(separator: "\n")
                        .trimmingCharacters(in: .whitespacesAndNewlines)
                }
                let keyRange = match.range(at: 1)
                currentKey = (line as NSString).substring(with: keyRange).lowercased()
                currentLines = []
            } else {
                currentLines.append(line)
            }
        }

        if let key = currentKey {
            sections[key] = currentLines.joined(separator: "\n")
                .trimmingCharacters(in: .whitespacesAndNewlines)
        }

        return sections
    }

    // MARK: - Bullets

    private static func extractBullets(from raw: String) -> [String] {
        raw.components(separatedBy: "\n")
            .compactMap { line -> String? in
                let trimmed = line.trimmingCharacters(in: .whitespaces)
                guard trimmed.hasPrefix("- ") || trimmed.hasPrefix("* ") else { return nil }
                let text = String(trimmed.dropFirst(2)).trimmingCharacters(in: .whitespaces)
                return text.isEmpty ? nil : text
            }
    }

    // MARK: - Issues

    private static let issueHeadingRegex: NSRegularExpression = {
        // swiftlint:disable:next force_try
        try! NSRegularExpression(
            pattern: #"^#{2,5}\s+(?:Issue\s+\d+:\s*|\d+\.\s*)(.+)$"#,
            options: [.caseInsensitive, .anchorsMatchLines]
        )
    }()

    private static func extractIssues(from raw: String) -> [ReviewIssue] {
        let lines = raw.components(separatedBy: "\n")
        var blocks: [(title: String, lines: [String])] = []
        var currentTitle: String?
        var currentLines: [String] = []

        for line in lines {
            let range = NSRange(line.startIndex..., in: line)
            if let match = issueHeadingRegex.firstMatch(in: line, range: range) {
                if let title = currentTitle {
                    blocks.append((title: title, lines: currentLines))
                }
                let titleRange = match.range(at: 1)
                currentTitle = (line as NSString).substring(with: titleRange)
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                currentLines = []
            } else {
                currentLines.append(line)
            }
        }

        if let title = currentTitle {
            blocks.append((title: title, lines: currentLines))
        }

        return blocks.map { parseIssue(title: $0.title, lines: $0.lines) }
    }

    private static func parseIssue(title: String, lines: [String]) -> ReviewIssue {
        var severity: IssueSeverity = .medium
        var file: String?
        var line: Int?
        var bodyLines: [String] = []

        for rawLine in lines {
            let trimmed = rawLine.trimmingCharacters(in: .whitespaces)
            let lower = trimmed.lowercased()

            if lower.hasPrefix("**severity**") {
                if let colonIdx = trimmed.firstIndex(of: ":") {
                    let value = String(trimmed[trimmed.index(after: colonIdx)...])
                        .trimmingCharacters(in: .whitespacesAndNewlines)
                    let word = value.components(separatedBy: .whitespaces).first ?? ""
                    severity = IssueSeverity(rawValue: word.lowercased()) ?? .medium
                }
            } else if lower.hasPrefix("**file**") {
                if let colonIdx = trimmed.firstIndex(of: ":") {
                    let value = String(trimmed[trimmed.index(after: colonIdx)...])
                        .trimmingCharacters(in: .whitespacesAndNewlines)
                    if let lastColon = value.lastIndex(of: ":"),
                        let lineNum = Int(value[value.index(after: lastColon)...]),
                        lineNum > 0 {
                        file = String(value[..<lastColon]).trimmingCharacters(in: .whitespaces)
                        line = lineNum
                    } else {
                        file = value.isEmpty ? nil : value
                    }
                }
            } else {
                bodyLines.append(rawLine)
            }
        }

        return ReviewIssue(
            title: title,
            severity: severity,
            body: bodyLines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines),
            file: file,
            line: line
        )
    }
}
