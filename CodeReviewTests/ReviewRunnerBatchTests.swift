import Foundation
import Testing

@testable import CodeReview

private struct BatchMockAdapter: AIToolAdapter {
    let id: String = "mock"
    let displayName: String = "Mock"
    let isAvailable: Bool = true
    let response: Result<String, Error>

    func run(
        prompt: String, cwd: URL, onChunk: @escaping @Sendable (String) -> Void
    ) async throws -> String {
        try response.get()
    }
}

private final class BatchRecordingNotifier: ReviewCompletionNotifying, @unchecked Sendable {
    private let lock = NSLock()
    private var metadata: [ReviewMetadata] = []

    func reviewDidFinish(metadata: ReviewMetadata, repo: Repository) {
        lock.withLock { self.metadata.append(metadata) }
    }

    var statuses: [ReviewStatus] {
        lock.withLock { metadata.map(\.status) }
    }
}

private let batchGoodOutput = """
    ### Summary
    Looks good overall.

    ### Strengths
    - Clean code

    ### Issues

    ### Recommendations
    - Keep it up
    """

@Suite("ReviewRunner batch isolation")
@MainActor
struct ReviewRunnerBatchTests {

    private func makeStore() -> (ReviewStore, TempDirectory) {
        let tmp = TempDirectory()
        return (ReviewStore(dataRoot: tmp.url), tmp)
    }

    private func makeRepo(store: ReviewStore) -> Repository {
        let repo = Repository(name: "MyApp", path: "/Users/dev/myapp")
        store.addRepository(repo)
        return repo
    }

    private func makePendingBatch(
        store: ReviewStore, repo: Repository, count: Int = 3
    ) throws -> [ReviewMetadata] {
        let now = Date()
        let metas = (0..<count).map { _ in
            ReviewMetadata(
                id: ReviewMetadata.makeID(),
                repositoryName: repo.name,
                repositoryPath: repo.path,
                scope: .branch(head: "feature", base: "main"),
                aiTool: "mock",
                status: .pending,
                createdAt: now,
                completedAt: nil
            )
        }
        try store.createPendingReviews(for: repo, metadatas: metas, diff: "+ batch diff")
        return metas
    }

    @Test func runningBothSiblingReviewsCompletesEach() async throws {
        let (store, tmp) = makeStore()
        defer { _ = tmp }
        let repo = makeRepo(store: store)
        let batch = try makePendingBatch(store: store, repo: repo, count: 2)
        let notifier = BatchRecordingNotifier()
        let runner = ReviewRunner(
            store: store,
            registry: { _ in BatchMockAdapter(response: .success(batchGoodOutput)) },
            notifier: notifier
        )

        await runner.run(meta: batch[0], repo: repo)
        await runner.run(meta: batch[1], repo: repo)

        #expect(notifier.statuses.count == 2)
        #expect(notifier.statuses.allSatisfy { $0 == .completed })
    }

    @Test func runningOneReviewInBatchLeavesSiblingsPending() async throws {
        let (store, tmp) = makeStore()
        defer { _ = tmp }
        let repo = makeRepo(store: store)
        let batch = try makePendingBatch(store: store, repo: repo, count: 3)
        let runner = ReviewRunner(
            store: store,
            registry: { _ in BatchMockAdapter(response: .success(batchGoodOutput)) }
        )

        await runner.run(meta: batch[1], repo: repo)

        let reviews = store.reviewsByRepo[repo.id] ?? []
        let statusFor: (String) -> ReviewStatus? = { id in reviews.first { $0.id == id }?.status }
        #expect(statusFor(batch[0].id) == .pending)
        #expect(statusFor(batch[1].id) == .completed)
        #expect(statusFor(batch[2].id) == .pending)
    }
}
