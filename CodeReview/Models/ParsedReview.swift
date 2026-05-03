import Foundation

struct ParsedReview: Codable, Sendable {
    var summary: String
    var strengths: [String]
    var issues: [ReviewIssue]
    var recommendations: [String]
}

struct ReviewIssue: Codable, Identifiable, Sendable {
    let id: UUID
    var title: String
    var severity: IssueSeverity
    var body: String
    var file: String?
    var line: Int?

    init(
        id: UUID = UUID(),
        title: String,
        severity: IssueSeverity,
        body: String,
        file: String? = nil,
        line: Int? = nil
    ) {
        self.id = id
        self.title = title
        self.severity = severity
        self.body = body
        self.file = file
        self.line = line
    }
}

enum IssueSeverity: String, Codable, CaseIterable, Sendable {
    case blocking
    case high
    case medium
    case low
    case suggestion

    var label: String { rawValue.capitalized }

    var priority: Int {
        switch self {
        case .blocking: return 0
        case .high: return 1
        case .medium: return 2
        case .low: return 3
        case .suggestion: return 4
        }
    }
}

struct FileRef: Codable, Identifiable, Equatable, Hashable, Sendable {
    let id: UUID
    var path: String
    var line: Int?

    init(id: UUID = UUID(), path: String, line: Int? = nil) {
        self.id = id
        self.path = path
        self.line = line
    }
}

extension ReviewIssue {
    var copyText: String {
        var lines: [String] = ["[\(severity.label)] \(title)"]
        if let location = fileLineCopyText {
            lines.append("File: \(location)")
        }
        if !body.isEmpty {
            lines.append("")
            lines.append(body)
        }
        return lines.joined(separator: "\n")
    }

    var fileLineCopyText: String? {
        guard let file else { return nil }
        if let line { return "\(file):\(line)" }
        return file
    }
}

extension ParsedReview {
    var summarySectionCopyText: String { summary }

    var strengthsCopyText: String {
        strengths.map { "• \($0)" }.joined(separator: "\n")
    }

    var recommendationsCopyText: String {
        recommendations.map { "• \($0)" }.joined(separator: "\n")
    }

    var issuesCopyText: String {
        issues.map { $0.copyText }.joined(separator: "\n\n---\n\n")
    }

    var fullSummaryText: String {
        var parts: [String] = []
        if !summary.isEmpty {
            parts.append("## Summary\n\n\(summary)")
        }
        if !strengths.isEmpty {
            parts.append("## Strengths\n\n" + strengths.map { "- \($0)" }.joined(separator: "\n"))
        }
        if !issues.isEmpty {
            let issueLines = issues.map { issue in
                var line = "- [\(issue.severity.label)] \(issue.title)"
                if !issue.body.isEmpty {
                    line += "\n  \(issue.body)"
                }
                if let file = issue.file {
                    line += "\n  (File: \(file)" + (issue.line.map { ", Line: \($0)" } ?? "") + ")"
                }
                return line
            }
            parts.append("## Issues\n\n" + issueLines.joined(separator: "\n\n"))
        }
        if !recommendations.isEmpty {
            parts.append(
                "## Recommendations\n\n" + recommendations.map { "- \($0)" }.joined(separator: "\n")
            )
        }
        return parts.joined(separator: "\n\n")
    }
}
