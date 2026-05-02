import Foundation
import Testing

@testable import CodeReview

@Suite("ReviewStore")
@MainActor
struct ReviewStoreTests {

    @Test func initWithEmptyDataRootCreatesDirectoryStructure() {
        let tmp = TempDirectory()
        _ = ReviewStore(dataRoot: tmp.url)
        #expect(FileManager.default.fileExists(atPath: tmp.url.path))
        let reviewsDir = tmp.url.appendingPathComponent("reviews").path
        #expect(FileManager.default.fileExists(atPath: reviewsDir))
    }

    @Test func addRepositoryPersistsToRepositoriesJson() throws {
        let tmp = TempDirectory()
        let store = ReviewStore(dataRoot: tmp.url)
        let repo = Repository(name: "MyApp", path: "/Users/dev/myapp")
        store.addRepository(repo)
        let repoFile = tmp.url.appendingPathComponent("repositories.json")
        #expect(FileManager.default.fileExists(atPath: repoFile.path))
        let data = try Data(contentsOf: repoFile)
        let decoded = try JSONDecoder.isoDecoder.decode([Repository].self, from: data)
        #expect(decoded.first?.id == repo.id)
    }

    @Test func addRepositoryRejectsDuplicatePath() {
        let tmp = TempDirectory()
        let store = ReviewStore(dataRoot: tmp.url)
        let repo = Repository(name: "MyApp", path: "/Users/dev/myapp")
        store.addRepository(repo)
        store.addRepository(Repository(name: "Other", path: "/Users/dev/myapp"))
        #expect(store.repositories.count == 1)
    }

    @Test func removeRepositoryClearsInMemoryReviews() {
        let tmp = TempDirectory()
        let store = ReviewStore(dataRoot: tmp.url)
        let repo = Repository(name: "MyApp", path: "/Users/dev/myapp")
        store.addRepository(repo)
        store.removeRepository(repo)
        #expect(store.repositories.isEmpty)
        #expect(store.reviewsByRepo[repo.id] == nil)
    }

    @Test func loadRepositoriesRoundTripsAfterReinit() {
        let tmp = TempDirectory()
        let store = ReviewStore(dataRoot: tmp.url)
        let repo = Repository(name: "MyApp", path: "/Users/dev/myapp")
        store.addRepository(repo)
        let store2 = ReviewStore(dataRoot: tmp.url)
        #expect(store2.repositories.count == 1)
        #expect(store2.repositories.first?.id == repo.id)
    }

    @Test func reviewDirectoryComposesSlugAndID() {
        let tmp = TempDirectory()
        let store = ReviewStore(dataRoot: tmp.url)
        let dir = store.reviewDirectory(for: "my-app", reviewID: "review-20240101-000000-abc123")
        #expect(dir.path.contains("my-app"))
        #expect(dir.path.contains("review-20240101-000000-abc123"))
    }

    @Test func createPendingReviewWritesReviewJsonAndDiffPatch() throws {
        let tmp = TempDirectory()
        let store = ReviewStore(dataRoot: tmp.url)
        let repo = Repository(name: "MyApp", path: "/Users/dev/myapp")
        store.addRepository(repo)
        let meta = ReviewMetadata(
            id: "review-20240101-120000-abc123",
            repositoryName: repo.name,
            repositoryPath: repo.path,
            scope: .branch(head: "feature", base: "main"),
            aiTool: "claude",
            status: .pending,
            createdAt: Date(),
            completedAt: nil
        )
        try store.createPendingReview(for: repo, metadata: meta, diff: "diff content")
        let dir = store.reviewDirectory(for: repo.slug, reviewID: meta.id)
        #expect(FileManager.default.fileExists(atPath: dir.appendingPathComponent("review.json").path))
        #expect(FileManager.default.fileExists(atPath: dir.appendingPathComponent("diff.patch").path))
    }

    @Test func createPendingReviewUpdatesLastReviewDate() throws {
        let tmp = TempDirectory()
        let store = ReviewStore(dataRoot: tmp.url)
        let repo = Repository(name: "MyApp", path: "/Users/dev/myapp")
        store.addRepository(repo)
        let meta = ReviewMetadata(
            id: "review-20240101-120000-abc123",
            repositoryName: repo.name,
            repositoryPath: repo.path,
            scope: .branch(head: "feature", base: "main"),
            aiTool: "claude",
            status: .pending,
            createdAt: Date(timeIntervalSince1970: 1_700_000_000),
            completedAt: nil
        )
        try store.createPendingReview(for: repo, metadata: meta, diff: "")
        #expect(store.repositories.first?.lastReviewDate != nil)
    }

    @Test func createPendingReviewInsertsAtTopOfReviewsByRepo() throws {
        let tmp = TempDirectory()
        let store = ReviewStore(dataRoot: tmp.url)
        let repo = Repository(name: "MyApp", path: "/Users/dev/myapp")
        store.addRepository(repo)
        let meta = ReviewMetadata(
            id: "review-20240101-120000-abc123",
            repositoryName: repo.name,
            repositoryPath: repo.path,
            scope: .branch(head: "feature", base: "main"),
            aiTool: "claude",
            status: .pending,
            createdAt: Date(),
            completedAt: nil
        )
        try store.createPendingReview(for: repo, metadata: meta, diff: "")
        #expect(store.reviewsByRepo[repo.id]?.first?.id == meta.id)
    }

    @Test func updateReviewMetadataRewritesJsonAndUpdatesMemory() throws {
        let tmp = TempDirectory()
        let store = ReviewStore(dataRoot: tmp.url)
        let repo = Repository(name: "MyApp", path: "/Users/dev/myapp")
        store.addRepository(repo)
        var meta = ReviewMetadata(
            id: "review-20240101-120000-abc123",
            repositoryName: repo.name,
            repositoryPath: repo.path,
            scope: .branch(head: "feature", base: "main"),
            aiTool: "claude",
            status: .pending,
            createdAt: Date(),
            completedAt: nil
        )
        try store.createPendingReview(for: repo, metadata: meta, diff: "")
        meta.status = .completed
        try store.updateReviewMetadata(meta, for: repo)
        #expect(store.reviewsByRepo[repo.id]?.first?.status == .completed)
        let dir = store.reviewDirectory(for: repo.slug, reviewID: meta.id)
        let data = try Data(contentsOf: dir.appendingPathComponent("review.json"))
        let decoded = try JSONDecoder.isoDecoder.decode(ReviewMetadata.self, from: data)
        #expect(decoded.status == .completed)
    }

    @Test func saveReviewArtifactsWritesAllFiles() throws {
        let tmp = TempDirectory()
        let store = ReviewStore(dataRoot: tmp.url)
        let meta = ReviewMetadata(
            id: "review-20240101-120000-abc123",
            repositoryName: "MyApp",
            repositoryPath: "/Users/dev/myapp",
            scope: .branch(head: "feature", base: "main"),
            aiTool: "claude",
            status: .completed,
            createdAt: Date(),
            completedAt: Date()
        )
        let parsed = ParsedReview(
            summary: "OK",
            strengths: [],
            issues: [],
            recommendations: []
        )
        try store.saveReviewArtifacts(
            metadata: meta,
            prompt: "please review",
            rawOutput: "LGTM",
            parsed: parsed,
            diff: "diff content"
        )
        let dir = store.reviewDirectory(for: meta.repoSlug, reviewID: meta.id)
        #expect(FileManager.default.fileExists(atPath: dir.appendingPathComponent("review.json").path))
        #expect(FileManager.default.fileExists(atPath: dir.appendingPathComponent("prompt.md").path))
        #expect(FileManager.default.fileExists(atPath: dir.appendingPathComponent("raw_output.md").path))
        #expect(FileManager.default.fileExists(atPath: dir.appendingPathComponent("diff.patch").path))
        #expect(FileManager.default.fileExists(atPath: dir.appendingPathComponent("parsed.json").path))
    }

    @Test func saveReviewArtifactsSkipsParsedJsonWhenNil() throws {
        let tmp = TempDirectory()
        let store = ReviewStore(dataRoot: tmp.url)
        let meta = ReviewMetadata(
            id: "review-20240101-120000-abc123",
            repositoryName: "MyApp",
            repositoryPath: "/Users/dev/myapp",
            scope: .branch(head: "feature", base: "main"),
            aiTool: "claude",
            status: .completed,
            createdAt: Date(),
            completedAt: Date()
        )
        try store.saveReviewArtifacts(metadata: meta, prompt: "", rawOutput: "", parsed: nil, diff: "")
        let dir = store.reviewDirectory(for: meta.repoSlug, reviewID: meta.id)
        #expect(!FileManager.default.fileExists(atPath: dir.appendingPathComponent("parsed.json").path))
    }

    @Test func loadParsedReviewReturnsNilIfMissing() {
        let tmp = TempDirectory()
        let store = ReviewStore(dataRoot: tmp.url)
        let meta = ReviewMetadata(
            id: "review-20240101-120000-abc123",
            repositoryName: "MyApp",
            repositoryPath: "/Users/dev/myapp",
            scope: .branch(head: "feature", base: "main"),
            aiTool: "claude",
            status: .pending,
            createdAt: Date(),
            completedAt: nil
        )
        #expect(store.loadParsedReview(for: meta) == nil)
    }

    @Test func loadParsedReviewRoundTripsAfterSave() throws {
        let tmp = TempDirectory()
        let store = ReviewStore(dataRoot: tmp.url)
        let meta = ReviewMetadata(
            id: "review-20240101-120000-abc123",
            repositoryName: "MyApp",
            repositoryPath: "/Users/dev/myapp",
            scope: .branch(head: "feature", base: "main"),
            aiTool: "claude",
            status: .completed,
            createdAt: Date(),
            completedAt: Date()
        )
        let parsed = ParsedReview(
            summary: "Round-trip test",
            strengths: ["Good"],
            issues: [],
            recommendations: ["Keep it up"]
        )
        try store.saveReviewArtifacts(metadata: meta, prompt: "", rawOutput: "", parsed: parsed, diff: "")
        let loaded = store.loadParsedReview(for: meta)
        #expect(loaded?.summary == "Round-trip test")
        #expect(loaded?.strengths == ["Good"])
    }

    @Test func loadDiffReturnsContentsOfDiffPatch() throws {
        let tmp = TempDirectory()
        let store = ReviewStore(dataRoot: tmp.url)
        let meta = ReviewMetadata(
            id: "review-20240101-120000-abc123",
            repositoryName: "MyApp",
            repositoryPath: "/Users/dev/myapp",
            scope: .branch(head: "feature", base: "main"),
            aiTool: "claude",
            status: .completed,
            createdAt: Date(),
            completedAt: Date()
        )
        try store.saveReviewArtifacts(metadata: meta, prompt: "", rawOutput: "", parsed: nil, diff: "diff content here")
        #expect(store.loadDiff(for: meta) == "diff content here")
    }
}

// MARK: - Scope query tests

@Suite("ReviewStore scope queries")
@MainActor
struct ReviewStoreScopeQueryTests {

    @Test func reviewsMatchingScopeReturnsOnlyMatchingBranchReviews() throws {
        let tmp = TempDirectory()
        let store = ReviewStore(dataRoot: tmp.url)
        let repo = Repository(name: "MyApp", path: "/Users/dev/myapp")
        store.addRepository(repo)

        func makeMeta(head: String, base: String) -> ReviewMetadata {
            ReviewMetadata(
                id: ReviewMetadata.makeID(),
                repositoryName: repo.name,
                repositoryPath: repo.path,
                scope: .branch(head: head, base: base),
                aiTool: "claude",
                status: .pending,
                createdAt: Date(),
                completedAt: nil
            )
        }

        let target = makeMeta(head: "feature", base: "main")
        let other = makeMeta(head: "hotfix", base: "main")
        try store.createPendingReview(for: repo, metadata: target, diff: "")
        try store.createPendingReview(for: repo, metadata: other, diff: "")

        let matches = store.reviews(for: repo, matching: .branch(head: "feature", base: "main"))
        #expect(matches.count == 1)
        #expect(matches[0].id == target.id)
    }

    @Test func reviewsMatchingScopeCountsMultipleReviewsForSameBranches() throws {
        let tmp = TempDirectory()
        let store = ReviewStore(dataRoot: tmp.url)
        let repo = Repository(name: "MyApp", path: "/Users/dev/myapp")
        store.addRepository(repo)

        for _ in 0..<3 {
            let meta = ReviewMetadata(
                id: ReviewMetadata.makeID(),
                repositoryName: repo.name,
                repositoryPath: repo.path,
                scope: .branch(head: "feature", base: "main"),
                aiTool: "claude",
                status: .pending,
                createdAt: Date(),
                completedAt: nil
            )
            try store.createPendingReview(for: repo, metadata: meta, diff: "")
        }

        let matches = store.reviews(for: repo, matching: .branch(head: "feature", base: "main"))
        #expect(matches.count == 3)
    }
}
