import Foundation
import Testing

@testable import CodeReview

// MARK: - Test adapters

private struct MockAdapter: AIToolAdapter {
    let id: String = "mock"
    let displayName: String = "Mock"
    let isAvailable: Bool = true
    let response: Result<String, Error>

    func run(prompt: String, cwd: URL) async throws -> String {
        try response.get()
    }
}

private let goodOutput = """
    ### Summary
    Looks good overall.

    ### Strengths
    - Clean code

    ### Issues

    ### Recommendations
    - Keep it up
    """

// MARK: - Suite

@Suite("ReviewRunner")
@MainActor
struct ReviewRunnerTests {

    private func makeStore() -> (ReviewStore, TempDirectory) {
        let tmp = TempDirectory()
        let store = ReviewStore(dataRoot: tmp.url)
        return (store, tmp)
    }

    private func makeRepo(store: ReviewStore) -> Repository {
        let repo = Repository(name: "MyApp", path: "/Users/dev/myapp")
        store.addRepository(repo)
        return repo
    }

    private func makePendingReview(
        store: ReviewStore, repo: Repository, diff: String = "+ hello"
    ) throws -> ReviewMetadata {
        let meta = ReviewMetadata(
            id: ReviewMetadata.makeID(),
            repositoryName: repo.name,
            repositoryPath: repo.path,
            scope: .branch(head: "feature", base: "main"),
            aiTool: "mock",
            status: .pending,
            createdAt: Date(),
            completedAt: nil
        )
        try store.createPendingReview(for: repo, metadata: meta, diff: diff)
        return meta
    }

    // MARK: - Happy path

    @Test func runMarksReviewCompletedAndPersistsArtifacts() async throws {
        let (store, tmp) = makeStore()
        defer { _ = tmp }
        let repo = makeRepo(store: store)
        let meta = try makePendingReview(store: store, repo: repo)
        let runner = ReviewRunner(
            store: store,
            registry: { _ in MockAdapter(response: .success(goodOutput)) }
        )

        await runner.run(meta: meta, repo: repo)

        let updated = store.reviewsByRepo[repo.id]?.first(where: { $0.id == meta.id })
        #expect(updated?.status == .completed)
        #expect(updated?.completedAt != nil)

        let dir = store.reviewDirectory(for: repo.slug, reviewID: meta.id)
        #expect(FileManager.default.fileExists(atPath: dir.appendingPathComponent("review.json").path))
        #expect(FileManager.default.fileExists(atPath: dir.appendingPathComponent("prompt.md").path))
        #expect(FileManager.default.fileExists(atPath: dir.appendingPathComponent("raw_output.md").path))
        #expect(FileManager.default.fileExists(atPath: dir.appendingPathComponent("diff.patch").path))
        #expect(FileManager.default.fileExists(atPath: dir.appendingPathComponent("parsed.json").path))
    }

    @Test func runStoresParsedResultOnDisk() async throws {
        let (store, tmp) = makeStore()
        defer { _ = tmp }
        let repo = makeRepo(store: store)
        let meta = try makePendingReview(store: store, repo: repo)
        let runner = ReviewRunner(
            store: store,
            registry: { _ in MockAdapter(response: .success(goodOutput)) }
        )

        await runner.run(meta: meta, repo: repo)

        let parsed = store.loadParsedReview(for: store.reviewsByRepo[repo.id]!.first!)
        #expect(parsed?.summary.isEmpty == false)
    }

    // MARK: - Adapter missing

    @Test func runMarksFailedWhenAdapterMissing() async throws {
        let (store, tmp) = makeStore()
        defer { _ = tmp }
        let repo = makeRepo(store: store)
        let meta = try makePendingReview(store: store, repo: repo)
        let runner = ReviewRunner(store: store, registry: { _ in nil })

        await runner.run(meta: meta, repo: repo)

        let updated = store.reviewsByRepo[repo.id]?.first(where: { $0.id == meta.id })
        #expect(updated?.status == .failed)
        #expect(runner.lastError[meta.id] != nil)

        let dir = store.reviewDirectory(for: repo.slug, reviewID: meta.id)
        #expect(!FileManager.default.fileExists(atPath: dir.appendingPathComponent("parsed.json").path))
    }

    // MARK: - Adapter throws

    @Test func runMarksFailedWhenAdapterThrows() async throws {
        let (store, tmp) = makeStore()
        defer { _ = tmp }
        let repo = makeRepo(store: store)
        let meta = try makePendingReview(store: store, repo: repo)
        let runner = ReviewRunner(
            store: store,
            registry: { _ in
                MockAdapter(response: .failure(AIToolError.nonZeroExit(tool: "mock", status: 1, stderr: "oops")))
            }
        )

        await runner.run(meta: meta, repo: repo)

        let updated = store.reviewsByRepo[repo.id]?.first(where: { $0.id == meta.id })
        #expect(updated?.status == .failed)
        #expect(runner.lastError[meta.id] != nil)

        let dir = store.reviewDirectory(for: repo.slug, reviewID: meta.id)
        #expect(!FileManager.default.fileExists(atPath: dir.appendingPathComponent("parsed.json").path))
    }

    // MARK: - Diff missing

    @Test func runMarksFailedWhenDiffMissing() async throws {
        let (store, tmp) = makeStore()
        defer { _ = tmp }
        let repo = makeRepo(store: store)

        let meta = ReviewMetadata(
            id: ReviewMetadata.makeID(),
            repositoryName: repo.name,
            repositoryPath: repo.path,
            scope: .branch(head: "feature", base: "main"),
            aiTool: "mock",
            status: .pending,
            createdAt: Date(),
            completedAt: nil
        )

        // Register in memory without writing diff.patch to disk
        var reviews = store.reviewsByRepo[repo.id] ?? []
        reviews.insert(meta, at: 0)
        store.reviewsByRepo[repo.id] = reviews

        let runner = ReviewRunner(
            store: store,
            registry: { _ in MockAdapter(response: .success(goodOutput)) }
        )

        await runner.run(meta: meta, repo: repo)

        let updated = store.reviewsByRepo[repo.id]?.first(where: { $0.id == meta.id })
        #expect(updated?.status == .failed)
        #expect(runner.lastError[meta.id] != nil)
    }

    // MARK: - Prompt persisted before adapter call

    @Test func runPersistsPromptBeforeAdapterCall() async throws {
        let (store, tmp) = makeStore()
        defer { _ = tmp }
        let repo = makeRepo(store: store)
        let meta = try makePendingReview(store: store, repo: repo)

        struct ThrowAfterYieldAdapter: AIToolAdapter {
            let id: String = "mock"
            let displayName: String = "Mock"
            let isAvailable: Bool = true
            func run(prompt: String, cwd: URL) async throws -> String {
                await Task.yield()
                throw AIToolError.nonZeroExit(tool: "mock", status: 1, stderr: "fail fast")
            }
        }

        let runner = ReviewRunner(
            store: store,
            registry: { _ in ThrowAfterYieldAdapter() }
        )

        await runner.run(meta: meta, repo: repo)

        let dir = store.reviewDirectory(for: repo.slug, reviewID: meta.id)
        #expect(FileManager.default.fileExists(atPath: dir.appendingPathComponent("prompt.md").path))
    }

    // MARK: - Idempotency under concurrent calls

    @Test func runIsIdempotentWhileInProgress() async throws {
        let (store, tmp) = makeStore()
        defer { _ = tmp }
        let repo = makeRepo(store: store)
        let meta = try makePendingReview(store: store, repo: repo)

        // An adapter that genuinely suspends, allowing concurrent calls to interleave
        struct YieldingAdapter: AIToolAdapter {
            let id: String = "mock"
            let displayName: String = "Mock"
            let isAvailable: Bool = true
            func run(prompt: String, cwd: URL) async throws -> String {
                await Task.yield()  // suspend → lets second call start on main actor
                return goodOutput
            }
        }

        let runner = ReviewRunner(
            store: store,
            registry: { _ in YieldingAdapter() }
        )

        // Start first run; after one yield task1 inserts meta.id into runningIDs,
        // then suspends at adapter.run() — giving the main actor back.
        let task1 = Task { await runner.run(meta: meta, repo: repo) }
        await Task.yield()  // let task1 run up to its suspension point

        // Second call: meta.id is now in runningIDs → exits immediately without mutation
        await runner.run(meta: meta, repo: repo)

        // The second call returned while task1 is still "running" in the store sense.
        // After task1 finishes, status should be .completed (only one save happened).
        await task1.value

        let updated = store.reviewsByRepo[repo.id]?.first(where: { $0.id == meta.id })
        #expect(updated?.status == .completed)
        #expect(runner.runningIDs.isEmpty)
    }
}
