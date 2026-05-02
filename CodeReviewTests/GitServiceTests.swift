import Foundation
import Testing

@testable import CodeReview

// MARK: - Helpers

private actor CallLog {
    var calls: [[String]] = []

    func record(_ args: [String]) {
        calls.append(args)
    }
}

private func stubRunner(response: String) -> GitRunner {
    GitRunner { _ in response }
}

private func stubRunner(handler: @escaping @Sendable ([String]) async throws -> String) -> GitRunner {
    GitRunner(run: handler)
}

// MARK: - Tests

@Suite("GitService")
struct GitServiceTests {

    @Test func currentBranchTrimsOutput() async throws {
        let service = GitService(runner: stubRunner(response: "main\n"))
        let branch = try await service.currentBranch()
        #expect(branch == "main")
    }

    @Test func currentBranchPassesExpectedArgs() async throws {
        let log = CallLog()
        let service = GitService(
            runner: stubRunner { args in
                await log.record(args)
                return "main\n"
            })
        _ = try await service.currentBranch()
        let calls = await log.calls
        #expect(calls.first == ["rev-parse", "--abbrev-ref", "HEAD"])
    }

    @Test func localBranchesParsesNameAndCurrentMarker() async throws {
        let output = "main|||*\nfeature/foo|||\n"
        let service = GitService(runner: stubRunner(response: output))
        let branches = try await service.localBranches()
        #expect(branches.count == 2)
        let main = try #require(branches.first(where: { $0.name == "main" }))
        #expect(main.isCurrent)
        let feature = try #require(branches.first(where: { $0.name == "feature/foo" }))
        #expect(!feature.isCurrent)
    }

    @Test func localBranchesReturnsEmptyForEmptyOutput() async throws {
        let service = GitService(runner: stubRunner(response: ""))
        let branches = try await service.localBranches()
        #expect(branches.isEmpty)
    }

    @Test func defaultRemoteBranchReturnsSymbolicRefStripped() async throws {
        let service = GitService(runner: stubRunner(response: "origin/main\n"))
        let branch = await service.defaultRemoteBranch()
        #expect(branch == "main")
    }

    @Test func defaultRemoteBranchFallsBackToMainWhenSymbolicRefFails() async throws {
        let branchOutput = "main|||\nfeature|||*\n"
        let service = GitService(
            runner: stubRunner { args in
                if args.first == "symbolic-ref" { throw ShellError(command: "git", status: 128, stderr: "") }
                return branchOutput
            })
        let branch = await service.defaultRemoteBranch()
        #expect(branch == "main")
    }

    @Test func defaultRemoteBranchPicksFirstAvailableCandidate() async throws {
        let branchOutput = "master|||\nfeature|||*\n"
        let service = GitService(
            runner: stubRunner { args in
                if args.first == "symbolic-ref" { throw ShellError(command: "git", status: 128, stderr: "") }
                return branchOutput
            })
        let branch = await service.defaultRemoteBranch()
        #expect(branch == "master")
    }

    @Test func defaultRemoteBranchReturnsLiteralMainAsLastResort() async throws {
        let service = GitService(
            runner: stubRunner { _ in
                throw ShellError(command: "git", status: 128, stderr: "")
            })
        let branch = await service.defaultRemoteBranch()
        #expect(branch == "main")
    }

    @Test func recentCommitsParsesPipeSeparatedFormat() async throws {
        let hash = "abc1234567890abcdef1234567890abcdef123456"
        let output = "\(hash)|||Add feature|||Alice|||2024-01-15T12:00:00+00:00\n"
        let service = GitService(runner: stubRunner(response: output))
        let commits = try await service.recentCommits(branch: "main")
        #expect(commits.count == 1)
        let commit = try #require(commits.first)
        #expect(commit.id == hash)
        #expect(commit.shortHash == String(hash.prefix(8)))
        #expect(commit.subject == "Add feature")
        #expect(commit.author == "Alice")
    }

    @Test func recentCommitsSkipsMalformedLines() async throws {
        let output = "onlyonepart\n"
        let service = GitService(runner: stubRunner(response: output))
        let commits = try await service.recentCommits(branch: "main")
        #expect(commits.isEmpty)
    }

    @Test func recentCommitsUsesIso8601Date() async throws {
        let hash = "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
        let output = "\(hash)|||subject|||author|||2024-06-01T00:00:00+00:00\n"
        let service = GitService(runner: stubRunner(response: output))
        let commits = try await service.recentCommits(branch: "main")
        let date = try #require(commits.first?.date)
        let calendar = Calendar(identifier: .gregorian)
        let components = calendar.dateComponents([.year, .month, .day], from: date)
        #expect(components.year == 2024)
        #expect(components.month == 6)
        #expect(components.day == 1)
    }

    @Test func diffPassesThreeDotRange() async throws {
        let log = CallLog()
        let service = GitService(
            runner: stubRunner { args in
                await log.record(args)
                return ""
            })
        _ = try await service.diff(head: "feature", base: "main")
        let calls = await log.calls
        #expect(calls.first?.contains("main...feature") == true)
    }

    @Test func changedFilesParsesAddedModifiedDeletedRenamed() async throws {
        let output =
            "A\tSources/New.swift\nM\tSources/Old.swift\n"
            + "D\tSources/Gone.swift\nR100\tSources/Before.swift\tSources/After.swift\n"
        let service = GitService(runner: stubRunner(response: output))
        let files = try await service.changedFiles(head: "feature", base: "main")
        #expect(files.count == 4)
        #expect(files.first(where: { $0.status == .added })?.path == "Sources/New.swift")
        #expect(files.first(where: { $0.status == .modified })?.path == "Sources/Old.swift")
        #expect(files.first(where: { $0.status == .deleted })?.path == "Sources/Gone.swift")
        let renamed = try #require(files.first(where: { $0.status == .renamed }))
        #expect(renamed.path == "Sources/After.swift")
        #expect(renamed.oldPath == "Sources/Before.swift")
    }

    @Test func changedFilesIgnoresUnknownStatusCodes() async throws {
        let output = "X\tUnknown.swift\nM\tKnown.swift\n"
        let service = GitService(runner: stubRunner(response: output))
        let files = try await service.changedFiles(head: "feature", base: "main")
        #expect(files.count == 1)
        #expect(files[0].path == "Known.swift")
    }

    @Test func commitCountParsesInt() async throws {
        let service = GitService(runner: stubRunner(response: "7\n"))
        let count = try await service.commitCount(head: "feature", base: "main")
        #expect(count == 7)
    }

    @Test func commitCountReturnsZeroOnUnparseableOutput() async throws {
        let service = GitService(runner: stubRunner(response: "not-a-number\n"))
        let result = try await service.commitCount(head: "feature", base: "main")
        #expect(result == 0)
    }

    @Test func isValidRepoTrueWhenDotGitExists() throws {
        let tmp = TempDirectory()
        let dotGit = tmp.url.appendingPathComponent(".git")
        try FileManager.default.createDirectory(at: dotGit, withIntermediateDirectories: true)
        #expect(GitService.isValidRepo(at: tmp.url.path))
    }

    @Test func isValidRepoFalseWhenDirectoryMissing() {
        #expect(!GitService.isValidRepo(at: "/tmp/nonexistent-repo-\(UUID().uuidString)"))
    }
}
