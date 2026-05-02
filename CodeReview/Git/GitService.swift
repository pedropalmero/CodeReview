import Foundation

// MARK: - Value types

struct GitBranch: Identifiable, Hashable, Sendable {
    var id: String { name }
    var name: String
    var isCurrent: Bool
}

struct GitCommit: Identifiable, Sendable {
    var id: String  // full hash
    var shortHash: String { String(id.prefix(8)) }
    var subject: String
    var author: String
    var date: Date
}

struct ChangedFile: Sendable {
    let path: String
    let oldPath: String?
    let status: DiffFile.FileStatus
}

// MARK: - GitService

struct GitService: Sendable {
    let repoPath: String

    // MARK: - Branch info

    func currentBranch() async throws -> String {
        let out = try await git("rev-parse", "--abbrev-ref", "HEAD")
        return out.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func localBranches() async throws -> [GitBranch] {
        let out = try await git("branch", "--format=%(refname:short)|||%(HEAD)")
        return out.components(separatedBy: "\n")
            .filter { !$0.isEmpty }
            .map { line in
                let parts = line.components(separatedBy: "|||")
                let name = parts[0].trimmingCharacters(in: .whitespacesAndNewlines)
                let isCurrent = parts.count > 1 && parts[1].trimmingCharacters(in: .whitespaces) == "*"
                return GitBranch(name: name, isCurrent: isCurrent)
            }
    }

    func defaultRemoteBranch() async -> String {
        // Try to detect via symbolic-ref
        if let ref = try? await git("symbolic-ref", "--short", "refs/remotes/origin/HEAD") {
            let trimmed = ref.trimmingCharacters(in: .whitespacesAndNewlines)
            // Returns "origin/main" — strip the remote prefix
            if let slash = trimmed.firstIndex(of: "/") {
                return String(trimmed[trimmed.index(after: slash)...])
            }
        }
        // Fall back to detecting from existing local branches
        if let branches = try? await localBranches() {
            for name in ["main", "master", "develop", "trunk"] where branches.contains(where: { $0.name == name }) {
                return name
            }
        }
        return "main"
    }

    // MARK: - Commits

    func recentCommits(branch: String, limit: Int = 30) async throws -> [GitCommit] {
        let fmt = "%H|||%s|||%an|||%aI"
        let out = try await git("log", "--format=\(fmt)", "-\(limit)", branch)
        let iso = ISO8601DateFormatter()
        return out.components(separatedBy: "\n")
            .filter { !$0.isEmpty }
            .compactMap { line -> GitCommit? in
                let parts = line.components(separatedBy: "|||")
                guard parts.count >= 4 else { return nil }
                return GitCommit(
                    id: parts[0],
                    subject: parts[1],
                    author: parts[2],
                    date: iso.date(from: parts[3]) ?? Date()
                )
            }
    }

    // MARK: - Diff operations

    /// Returns the unified diff between base and head (three-dot merge-base diff).
    func diff(head: String, base: String) async throws -> String {
        try await git("diff", "--no-color", "\(base)...\(head)")
    }

    /// Returns file paths and their status between base and head.
    func changedFiles(head: String, base: String) async throws -> [ChangedFile] {
        let out = try await git("diff", "--name-status", "\(base)...\(head)")
        return out.components(separatedBy: "\n")
            .filter { !$0.isEmpty }
            .compactMap { line -> ChangedFile? in
                let parts = line.components(separatedBy: "\t")
                guard parts.count >= 2 else { return nil }
                let code = parts[0].prefix(1)
                switch code {
                case "A": return ChangedFile(path: parts[1], oldPath: nil, status: .added)
                case "D": return ChangedFile(path: parts[1], oldPath: nil, status: .deleted)
                case "M": return ChangedFile(path: parts[1], oldPath: nil, status: .modified)
                case "R" where parts.count >= 3: return ChangedFile(path: parts[2], oldPath: parts[1], status: .renamed)
                default: return nil
                }
            }
    }

    /// Number of commits in head that are not in base.
    func commitCount(head: String, base: String) async throws -> Int {
        let out = try await git("rev-list", "--count", "\(base)...\(head)")
        return Int(out.trimmingCharacters(in: .whitespacesAndNewlines)) ?? 0
    }

    // MARK: - Validation

    static func isValidRepo(at path: String) -> Bool {
        FileManager.default.fileExists(
            atPath: URL(fileURLWithPath: path).appendingPathComponent(".git").path
        )
    }

    // MARK: - Private helpers

    private func git(_ args: String...) async throws -> String {
        let path = repoPath
        let argList = args
        return try await Task.detached(priority: .userInitiated) {
            try Process.run("/usr/bin/git", arguments: ["-C", path] + argList)
        }.value
    }
}
