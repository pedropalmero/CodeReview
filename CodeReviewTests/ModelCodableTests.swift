import Foundation
import Testing

@testable import CodeReview

@Suite("Model Codable round-trip")
struct ModelCodableTests {

    @Test func repositoryRoundTripsThroughIsoCoders() throws {
        let original = Repository(name: "MyApp", path: "/Users/dev/myapp")
        let data = try JSONEncoder.isoEncoder.encode(original)
        let decoded = try JSONDecoder.isoDecoder.decode(Repository.self, from: data)
        #expect(decoded.id == original.id)
        #expect(decoded.name == original.name)
        #expect(decoded.path == original.path)
        #expect(decoded.defaultBaseBranch == original.defaultBaseBranch)
    }

    @Test func reviewMetadataBranchScopeRoundTrips() throws {
        let meta = ReviewMetadata(
            id: "review-20240101-120000-abc123",
            repositoryName: "MyApp",
            repositoryPath: "/Users/dev/myapp",
            scope: .branch(head: "feature/x", base: "main"),
            aiTool: "claude",
            status: .completed,
            createdAt: Date(timeIntervalSince1970: 1_700_000_000),
            completedAt: Date(timeIntervalSince1970: 1_700_001_000)
        )
        let data = try JSONEncoder.isoEncoder.encode(meta)
        let decoded = try JSONDecoder.isoDecoder.decode(ReviewMetadata.self, from: data)
        #expect(decoded.id == meta.id)
        #expect(decoded.scope == .branch(head: "feature/x", base: "main"))
        #expect(decoded.status == .completed)
        #expect(decoded.completedAt != nil)
    }

    @Test func reviewMetadataGithubPRScopeRoundTrips() throws {
        let meta = ReviewMetadata(
            id: "review-20240101-120000-abc123",
            repositoryName: "MyApp",
            repositoryPath: "/Users/dev/myapp",
            scope: .githubPR(url: "https://github.com/owner/repo/pull/42", number: 42, repo: "owner/repo"),
            aiTool: "claude",
            status: .pending,
            createdAt: Date(timeIntervalSince1970: 1_700_000_000),
            completedAt: nil
        )
        let data = try JSONEncoder.isoEncoder.encode(meta)
        let decoded = try JSONDecoder.isoDecoder.decode(ReviewMetadata.self, from: data)
        let expectedScope = ReviewScope.githubPR(
            url: "https://github.com/owner/repo/pull/42", number: 42, repo: "owner/repo")
        #expect(decoded.scope == expectedScope)
    }

    @Test func parsedReviewRoundTripsWithIssuesAndRecommendations() throws {
        let original = ParsedReview(
            summary: "Looks good",
            strengths: ["Clean code", "Good tests"],
            issues: [
                ReviewIssue(
                    title: "Potential nil crash",
                    severity: .high,
                    body: "Force unwrap on line 12",
                    file: "Sources/App.swift",
                    line: 12
                )
            ],
            recommendations: ["Add more tests"]
        )
        let data = try JSONEncoder.isoEncoder.encode(original)
        let decoded = try JSONDecoder.isoDecoder.decode(ParsedReview.self, from: data)
        #expect(decoded.summary == original.summary)
        #expect(decoded.strengths == original.strengths)
        #expect(decoded.recommendations == original.recommendations)
        #expect(decoded.issues.count == 1)
        #expect(decoded.issues[0].severity == .high)
        #expect(decoded.issues[0].file == "Sources/App.swift")
        #expect(decoded.issues[0].line == 12)
    }

    @Test func diffFileRoundTripsWithHunks() throws {
        let hunk = DiffHunk(
            header: "@@ -1,3 +1,4 @@",
            oldStart: 1, oldCount: 3,
            newStart: 1, newCount: 4,
            lines: [
                DiffLine(type: .context, content: "hello", oldNumber: 1, newNumber: 1),
                DiffLine(type: .addition, content: "world", oldNumber: nil, newNumber: 2),
                DiffLine(type: .deletion, content: "old", oldNumber: 2, newNumber: nil)
            ]
        )
        let original = DiffFile(path: "Sources/App.swift", status: .modified, hunks: [hunk])
        let data = try JSONEncoder.isoEncoder.encode(original)
        let decoded = try JSONDecoder.isoDecoder.decode(DiffFile.self, from: data)
        #expect(decoded.path == original.path)
        #expect(decoded.status == .modified)
        #expect(decoded.hunks.count == 1)
        #expect(decoded.hunks[0].lines.count == 3)
    }

    @Test func reviewMetadataDecodesLegacyJsonMissingNewFields() throws {
        // JSON written before errorMessage/exitCode were added should decode without error
        let json = """
            {
                "aiTool": "claude",
                "completedAt": "2024-01-01T12:16:40Z",
                "createdAt": "2024-01-01T12:00:00Z",
                "id": "review-20240101-120000-abc123",
                "repositoryName": "MyApp",
                "repositoryPath": "/Users/dev/myapp",
                "scope": {"branch": {"base": "main", "head": "feature/x"}},
                "status": "failed"
            }
            """
        let decoded = try JSONDecoder.isoDecoder.decode(ReviewMetadata.self, from: Data(json.utf8))
        #expect(decoded.status == .failed)
        #expect(decoded.errorMessage == nil)
        #expect(decoded.exitCode == nil)
    }

    @Test func reviewMetadataPersistsAndReloadsErrorFields() throws {
        var meta = ReviewMetadata(
            id: "review-20240101-120000-abc123",
            repositoryName: "MyApp",
            repositoryPath: "/Users/dev/myapp",
            scope: .branch(head: "feature/x", base: "main"),
            aiTool: "claude",
            status: .failed,
            createdAt: Date(timeIntervalSince1970: 1_700_000_000),
            completedAt: Date(timeIntervalSince1970: 1_700_001_000)
        )
        meta.errorMessage = "tool exited with error"
        meta.exitCode = 42

        let data = try JSONEncoder.isoEncoder.encode(meta)
        let decoded = try JSONDecoder.isoDecoder.decode(ReviewMetadata.self, from: data)
        #expect(decoded.errorMessage == "tool exited with error")
        #expect(decoded.exitCode == 42)
    }

    @Test func diffLinePreservesOptionalLineNumbers() throws {
        let addLine = DiffLine(type: .addition, content: "new", oldNumber: nil, newNumber: 5)
        let delLine = DiffLine(type: .deletion, content: "old", oldNumber: 3, newNumber: nil)
        let data = try JSONEncoder.isoEncoder.encode([addLine, delLine])
        let decoded = try JSONDecoder.isoDecoder.decode([DiffLine].self, from: data)
        #expect(decoded[0].oldNumber == nil)
        #expect(decoded[0].newNumber == 5)
        #expect(decoded[1].oldNumber == 3)
        #expect(decoded[1].newNumber == nil)
    }
}
