import Foundation

struct DiffFile: Codable, Identifiable, Hashable, Sendable {
    let id: UUID
    var path: String
    var oldPath: String?
    var status: FileStatus
    var additions: Int
    var deletions: Int
    var hunks: [DiffHunk]

    init(
        id: UUID = UUID(),
        path: String,
        oldPath: String? = nil,
        status: FileStatus,
        additions: Int = 0,
        deletions: Int = 0,
        hunks: [DiffHunk] = []
    ) {
        self.id = id
        self.path = path
        self.oldPath = oldPath
        self.status = status
        self.additions = additions
        self.deletions = deletions
        self.hunks = hunks
    }

    enum FileStatus: String, Codable, Sendable {
        case added, modified, deleted, renamed
    }
}

struct DiffHunk: Codable, Hashable, Sendable {
    var header: String
    var oldStart: Int
    var oldCount: Int
    var newStart: Int
    var newCount: Int
    var lines: [DiffLine]
}

struct DiffLine: Codable, Hashable, Sendable {
    var type: LineType
    var content: String
    var oldNumber: Int?
    var newNumber: Int?

    enum LineType: String, Codable, Sendable {
        case context, addition, deletion, noNewline
    }
}
