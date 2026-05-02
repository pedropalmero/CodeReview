import Foundation
import Testing

@testable import CodeReview

@Suite("ReviewStore delete review")
@MainActor
struct ReviewStoreDeletionTests {

    @Test func deleteReviewRemovesDirectoryAndInMemoryEntry() throws {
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
        try store.deleteReview(meta, for: repo)
        let dir = store.reviewDirectory(for: repo.slug, reviewID: meta.id)
        #expect(!FileManager.default.fileExists(atPath: dir.path))
        #expect(store.reviewsByRepo[repo.id]?.contains(where: { $0.id == meta.id }) == false)
    }

    @Test func deleteReviewIsIdempotentWhenDirectoryMissing() throws {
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
        let dir = store.reviewDirectory(for: repo.slug, reviewID: meta.id)
        try FileManager.default.removeItem(at: dir)
        try store.deleteReview(meta, for: repo)
        #expect(store.reviewsByRepo[repo.id]?.contains(where: { $0.id == meta.id }) == false)
    }

    @Test func deleteReviewLeavesOtherReviewsIntact() throws {
        let tmp = TempDirectory()
        let store = ReviewStore(dataRoot: tmp.url)
        let repo = Repository(name: "MyApp", path: "/Users/dev/myapp")
        store.addRepository(repo)
        let meta1 = ReviewMetadata(
            id: "review-20240101-120000-aaa111",
            repositoryName: repo.name,
            repositoryPath: repo.path,
            scope: .branch(head: "feature", base: "main"),
            aiTool: "claude",
            status: .pending,
            createdAt: Date(),
            completedAt: nil
        )
        let meta2 = ReviewMetadata(
            id: "review-20240101-120000-bbb222",
            repositoryName: repo.name,
            repositoryPath: repo.path,
            scope: .branch(head: "hotfix", base: "main"),
            aiTool: "claude",
            status: .pending,
            createdAt: Date(),
            completedAt: nil
        )
        try store.createPendingReview(for: repo, metadata: meta1, diff: "")
        try store.createPendingReview(for: repo, metadata: meta2, diff: "")
        try store.deleteReview(meta1, for: repo)
        let dir1 = store.reviewDirectory(for: repo.slug, reviewID: meta1.id)
        let dir2 = store.reviewDirectory(for: repo.slug, reviewID: meta2.id)
        #expect(!FileManager.default.fileExists(atPath: dir1.path))
        #expect(FileManager.default.fileExists(atPath: dir2.path))
        #expect(store.reviewsByRepo[repo.id]?.contains(where: { $0.id == meta1.id }) == false)
        #expect(store.reviewsByRepo[repo.id]?.contains(where: { $0.id == meta2.id }) == true)
    }
}
