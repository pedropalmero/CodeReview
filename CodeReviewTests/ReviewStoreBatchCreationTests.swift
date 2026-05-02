import Foundation
import Testing

@testable import CodeReview

@Suite("ReviewStore batch creation")
@MainActor
struct ReviewStoreBatchCreationTests {

    private func makeStore() -> (ReviewStore, TempDirectory) {
        let tmp = TempDirectory()
        return (ReviewStore(dataRoot: tmp.url), tmp)
    }

    private func makeRepo(store: ReviewStore) -> Repository {
        let repo = Repository(name: "MyApp", path: "/Users/dev/myapp")
        store.addRepository(repo)
        return repo
    }

    private func makeMeta(
        id: String,
        tool: String,
        repo: Repository,
        createdAt: Date = Date()
    ) -> ReviewMetadata {
        ReviewMetadata(
            id: id,
            repositoryName: repo.name,
            repositoryPath: repo.path,
            scope: .branch(head: "feature", base: "main"),
            aiTool: tool,
            status: .pending,
            createdAt: createdAt,
            completedAt: nil
        )
    }

    @Test func createPendingReviewsWritesAllReviewArtifacts() throws {
        let (store, tmp) = makeStore()
        defer { _ = tmp }
        let repo = makeRepo(store: store)
        let metas = [
            makeMeta(id: "id-a", tool: "claude", repo: repo),
            makeMeta(id: "id-b", tool: "codex", repo: repo),
            makeMeta(id: "id-c", tool: "amp", repo: repo)
        ]

        try store.createPendingReviews(for: repo, metadatas: metas, diff: "diff content")

        for meta in metas {
            let dir = store.reviewDirectory(for: repo.slug, reviewID: meta.id)
            #expect(FileManager.default.fileExists(atPath: dir.appendingPathComponent("review.json").path))
            #expect(FileManager.default.fileExists(atPath: dir.appendingPathComponent("diff.patch").path))
        }
    }

    @Test func createPendingReviewsWritesIdenticalDiffToEachReview() throws {
        let (store, tmp) = makeStore()
        defer { _ = tmp }
        let repo = makeRepo(store: store)
        let metas = [
            makeMeta(id: "id-a", tool: "claude", repo: repo),
            makeMeta(id: "id-b", tool: "codex", repo: repo)
        ]
        let diff = "shared diff content"

        try store.createPendingReviews(for: repo, metadatas: metas, diff: diff)

        for meta in metas {
            #expect(store.loadDiff(for: meta) == diff)
        }
    }

    @Test func createPendingReviewsWithEmptyMetadatasIsNoOp() throws {
        let (store, tmp) = makeStore()
        defer { _ = tmp }
        let repo = makeRepo(store: store)

        try store.createPendingReviews(for: repo, metadatas: [], diff: "diff")

        #expect(store.reviewsByRepo[repo.id]?.isEmpty == true)
    }

    @Test func createPendingReviewsInsertsAllAtTopInOrder() throws {
        let (store, tmp) = makeStore()
        defer { _ = tmp }
        let repo = makeRepo(store: store)
        let metas = [
            makeMeta(id: "id-a", tool: "claude", repo: repo),
            makeMeta(id: "id-b", tool: "codex", repo: repo),
            makeMeta(id: "id-c", tool: "amp", repo: repo)
        ]

        try store.createPendingReviews(for: repo, metadatas: metas, diff: "")

        let stored = store.reviewsByRepo[repo.id] ?? []
        #expect(stored.count == 3)
        #expect(stored[0].id == "id-a")
        #expect(stored[1].id == "id-b")
        #expect(stored[2].id == "id-c")
    }

    @Test func createPendingReviewsUpdatesLastReviewDate() throws {
        let (store, tmp) = makeStore()
        defer { _ = tmp }
        let repo = makeRepo(store: store)
        let batchDate = Date(timeIntervalSince1970: 1_700_000_000)
        let metas = [
            makeMeta(id: "id-a", tool: "claude", repo: repo, createdAt: batchDate),
            makeMeta(id: "id-b", tool: "codex", repo: repo, createdAt: batchDate)
        ]

        try store.createPendingReviews(for: repo, metadatas: metas, diff: "")

        #expect(store.repositories.first?.lastReviewDate == batchDate)
    }

    @Test func createPendingReviewsIsAdditiveAcrossCalls() throws {
        let (store, tmp) = makeStore()
        defer { _ = tmp }
        let repo = makeRepo(store: store)
        let first = [
            makeMeta(id: "id-a", tool: "claude", repo: repo),
            makeMeta(id: "id-b", tool: "codex", repo: repo)
        ]
        let second = [makeMeta(id: "id-c", tool: "amp", repo: repo)]

        try store.createPendingReviews(for: repo, metadatas: first, diff: "")
        try store.createPendingReviews(for: repo, metadatas: second, diff: "")

        let stored = store.reviewsByRepo[repo.id] ?? []
        #expect(stored.count == 3)
        #expect(stored[0].id == "id-c")
        #expect(stored[1].id == "id-a")
        #expect(stored[2].id == "id-b")
    }
}
