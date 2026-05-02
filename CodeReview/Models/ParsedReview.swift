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
