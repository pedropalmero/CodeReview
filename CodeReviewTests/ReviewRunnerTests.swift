import Foundation
import Testing

@testable import CodeReview

// MARK: - Shared test adapters

private struct MockAdapter: AIToolAdapter {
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

private struct ChunkingAdapter: AIToolAdapter {
    let id: String = "mock"
    let displayName: String = "Mock"
    let isAvailable: Bool = true
    let chunks: [String]
    let shouldFail: Bool

    func run(
        prompt: String, cwd: URL, onChunk: @escaping @Sendable (String) -> Void
    ) async throws -> String {
        var full = ""
        for chunk in chunks {
            onChunk(chunk)
            full += chunk
        }
        if shouldFail {
            throw AIToolError.nonZeroExit(tool: "mock", status: 1, stderr: "err")
        }
        return full
    }
}

private struct YieldingAdapter: AIToolAdapter {
    let id: String = "mock"
    let displayName: String = "Mock"
    let isAvailable: Bool = true

    func run(
        prompt: String, cwd: URL, onChunk: @escaping @Sendable (String) -> Void
    ) async throws -> String {
        await Task.yield()
        return goodOutput
    }
}

private final class RecordingNotifier: ReviewCompletionNotifying, @unchecked Sendable {
    private let lock = NSLock()
    private var metadata: [ReviewMetadata] = []

    func reviewDidFinish(metadata: ReviewMetadata, repo: Repository) {
        lock.withLock { self.metadata.append(metadata) }
    }

    var statuses: [ReviewStatus] {
        lock.withLock { metadata.map(\.status) }
    }
}

private struct ThrowAfterYieldAdapter: AIToolAdapter {
    let id: String = "mock"
    let displayName: String = "Mock"
    let isAvailable: Bool = true

    func run(
        prompt: String, cwd: URL, onChunk: @escaping @Sendable (String) -> Void
    ) async throws -> String {
        await Task.yield()
        throw AIToolError.nonZeroExit(tool: "mock", status: 1, stderr: "fail fast")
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
        let error = AIToolError.nonZeroExit(tool: "mock", status: 1, stderr: "oops")
        let runner = ReviewRunner(
            store: store,
            registry: { _ in MockAdapter(response: .failure(error)) }
        )

        await runner.run(meta: meta, repo: repo)

        let updated = store.reviewsByRepo[repo.id]?.first(where: { $0.id == meta.id })
        #expect(updated?.status == .failed)
        #expect(runner.lastError[meta.id] != nil)
        let dir = store.reviewDirectory(for: repo.slug, reviewID: meta.id)
        #expect(!FileManager.default.fileExists(atPath: dir.appendingPathComponent("parsed.json").path))
    }

    @Test func runPersistsErrorMessageAndExitCodeOnFailure() async throws {
        let (store, tmp) = makeStore()
        defer { _ = tmp }
        let repo = makeRepo(store: store)
        let meta = try makePendingReview(store: store, repo: repo)
        let failure = AIToolError.nonZeroExit(tool: "mock", status: 42, stderr: "fatal error")
        let runner = ReviewRunner(
            store: store,
            registry: { _ in MockAdapter(response: .failure(failure)) }
        )

        await runner.run(meta: meta, repo: repo)

        let updated = store.reviewsByRepo[repo.id]?.first(where: { $0.id == meta.id })
        #expect(updated?.status == .failed)
        #expect(updated?.errorMessage == "fatal error")
        #expect(updated?.exitCode == 42)
    }

    @Test func runPersistsNonEmptyRawOutputOnFailure() async throws {
        let (store, tmp) = makeStore()
        defer { _ = tmp }
        let repo = makeRepo(store: store)
        let meta = try makePendingReview(store: store, repo: repo)
        let chunks = ["chunk1", "chunk2", "chunk3"]
        let adapter = ChunkingAdapter(chunks: chunks, shouldFail: true)
        let runner = ReviewRunner(
            store: store,
            registry: { _ in adapter },
            liveOutputFlushInterval: .seconds(60),
            liveOutputLimit: 5
        )

        await runner.run(meta: meta, repo: repo)

        let dir = store.reviewDirectory(for: repo.slug, reviewID: meta.id)
        let rawOutput = try? String(
            contentsOf: dir.appendingPathComponent("raw_output.md"), encoding: .utf8
        )
        #expect(rawOutput == chunks.joined())
    }

    // MARK: - Streaming

    @Test func runClearsLiveOutputAfterCompletion() async throws {
        let (store, tmp) = makeStore()
        defer { _ = tmp }
        let repo = makeRepo(store: store)
        let meta = try makePendingReview(store: store, repo: repo)
        let runner = ReviewRunner(
            store: store,
            registry: { _ in MockAdapter(response: .success(goodOutput)) }
        )

        await runner.run(meta: meta, repo: repo)

        #expect(runner.liveOutput[meta.id] == nil)
        #expect(runner.startedAt[meta.id] == nil)
    }

    @Test func runWritesAccumulatedChunksToRawOutputOnSuccess() async throws {
        let (store, tmp) = makeStore()
        defer { _ = tmp }
        let repo = makeRepo(store: store)
        let meta = try makePendingReview(store: store, repo: repo)
        let chunks = ["hello ", "world"]
        let adapter = ChunkingAdapter(chunks: chunks, shouldFail: false)
        let runner = ReviewRunner(store: store, registry: { _ in adapter })

        await runner.run(meta: meta, repo: repo)

        let dir = store.reviewDirectory(for: repo.slug, reviewID: meta.id)
        let raw = try? String(contentsOf: dir.appendingPathComponent("raw_output.md"), encoding: .utf8)
        #expect(raw == chunks.joined())
    }

    @Test func runNotifiesWhenReviewCompletes() async throws {
        let (store, tmp) = makeStore()
        defer { _ = tmp }
        let repo = makeRepo(store: store)
        let meta = try makePendingReview(store: store, repo: repo)
        let notifier = RecordingNotifier()
        let runner = ReviewRunner(
            store: store,
            registry: { _ in MockAdapter(response: .success(goodOutput)) },
            notifier: notifier
        )

        await runner.run(meta: meta, repo: repo)

        #expect(notifier.statuses == [.completed])
    }

    @Test func runNotifiesWhenReviewFails() async throws {
        let (store, tmp) = makeStore()
        defer { _ = tmp }
        let repo = makeRepo(store: store)
        let meta = try makePendingReview(store: store, repo: repo)
        let error = AIToolError.nonZeroExit(tool: "mock", status: 1, stderr: "oops")
        let notifier = RecordingNotifier()
        let runner = ReviewRunner(
            store: store,
            registry: { _ in MockAdapter(response: .failure(error)) },
            notifier: notifier
        )

        await runner.run(meta: meta, repo: repo)

        #expect(notifier.statuses == [.failed])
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
        let runner = ReviewRunner(store: store, registry: { _ in ThrowAfterYieldAdapter() })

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
        let runner = ReviewRunner(store: store, registry: { _ in YieldingAdapter() })

        let task1 = Task { await runner.run(meta: meta, repo: repo) }
        await Task.yield()

        await runner.run(meta: meta, repo: repo)
        await task1.value

        let updated = store.reviewsByRepo[repo.id]?.first(where: { $0.id == meta.id })
        #expect(updated?.status == .completed)
        #expect(runner.runningIDs.isEmpty)
    }
}
