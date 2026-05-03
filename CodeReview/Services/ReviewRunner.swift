import Foundation
import Observation
import UserNotifications

protocol ReviewCompletionNotifying: Sendable {
    func reviewDidFinish(metadata: ReviewMetadata, repo: Repository)
}

struct UserNotificationReviewCompletionNotifier: ReviewCompletionNotifying {
    func reviewDidFinish(metadata: ReviewMetadata, repo: Repository) {
        Task {
            let center = UNUserNotificationCenter.current()
            let authorized = await requestAuthorizationIfNeeded(center: center)
            guard authorized else { return }

            let content = UNMutableNotificationContent()
            content.title = metadata.status == .completed ? "Review Completed" : "Review Failed"
            content.subtitle = repo.name
            content.body = body(for: metadata)
            content.sound = .default

            let request = UNNotificationRequest(
                identifier: "\(metadata.id)-\(metadata.status.rawValue)",
                content: content,
                trigger: nil
            )
            try? await center.add(request)
        }
    }

    private func requestAuthorizationIfNeeded(center: UNUserNotificationCenter) async -> Bool {
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional:
            return true
        case .notDetermined:
            return (try? await center.requestAuthorization(options: [.alert, .sound])) == true
        case .denied:
            return false
        @unknown default:
            return false
        }
    }

    private func body(for metadata: ReviewMetadata) -> String {
        switch metadata.scope {
        case .branch(let head, let base):
            return "\(head) → \(base)"
        case .githubPR(_, let number, let repo):
            return "\(repo) #\(number)"
        }
    }
}

private final class LiveOutputBuffer: @unchecked Sendable {
    private let lock = NSLock()
    private var fullChunks: [String] = []
    private var pendingChunks: [String] = []
    private var flushScheduled = false

    func append(_ chunk: String) -> Bool {
        lock.withLock {
            fullChunks.append(chunk)
            pendingChunks.append(chunk)
            guard !flushScheduled else { return false }
            flushScheduled = true
            return true
        }
    }

    func drainPending() -> String {
        lock.withLock {
            let output = pendingChunks.joined()
            pendingChunks.removeAll(keepingCapacity: true)
            flushScheduled = false
            return output
        }
    }

    var fullOutput: String {
        lock.withLock { fullChunks.joined() }
    }
}

@Observable
@MainActor
final class ReviewRunner {
    private(set) var runningIDs: Set<String> = []
    private(set) var lastError: [String: String] = [:]
    private(set) var liveOutput: [String: String] = [:]
    private(set) var startedAt: [String: Date] = [:]

    private let store: ReviewStore
    private let registry: @Sendable (String) -> (any AIToolAdapter)?
    private let notifier: any ReviewCompletionNotifying
    private let liveOutputFlushInterval: Duration
    private let liveOutputLimit: Int
    @ObservationIgnored private var outputBuffers: [String: LiveOutputBuffer] = [:]
    @ObservationIgnored private var flushTasks: [String: Task<Void, Never>] = [:]

    init(
        store: ReviewStore,
        registry: @escaping @Sendable (String) -> (any AIToolAdapter)? = ToolRegistry.adapter(for:),
        notifier: any ReviewCompletionNotifying = UserNotificationReviewCompletionNotifier(),
        liveOutputFlushInterval: Duration = .milliseconds(300),
        liveOutputLimit: Int = 80_000
    ) {
        self.store = store
        self.registry = registry
        self.notifier = notifier
        self.liveOutputFlushInterval = liveOutputFlushInterval
        self.liveOutputLimit = liveOutputLimit
    }

    func run(meta: ReviewMetadata, repo: Repository) async {
        guard !runningIDs.contains(meta.id) else { return }
        let outputBuffer = LiveOutputBuffer()
        runningIDs.insert(meta.id)
        liveOutput[meta.id] = ""
        outputBuffers[meta.id] = outputBuffer
        startedAt[meta.id] = Date()
        defer {
            flushLiveOutput(for: meta.id, buffer: outputBuffer)
            clearRunningState(for: meta.id)
        }

        guard let adapter = registry(meta.aiTool) else {
            let failed = markFailed(
                meta: meta, repo: repo, prompt: "", diff: "",
                failure: .init(errorMessage: "\(meta.aiTool) is not available", exitCode: nil, rawOutput: "")
            )
            notifier.reviewDidFinish(metadata: failed, repo: repo)
            return
        }
        guard let diff = store.loadDiff(for: meta) else {
            let failed = markFailed(
                meta: meta, repo: repo, prompt: "", diff: "",
                failure: .init(errorMessage: "diff missing", exitCode: nil, rawOutput: "")
            )
            notifier.reviewDidFinish(metadata: failed, repo: repo)
            return
        }

        let guidelines = readGuidelines(repo)
        let prompt = PromptBuilder.build(metadata: meta, diff: diff, projectGuidelines: guidelines)
        markRunning(meta: meta, repo: repo, prompt: prompt, diff: diff)

        let onChunk = makeChunkHandler(reviewID: meta.id, buffer: outputBuffer)
        let cwd = URL(fileURLWithPath: meta.repositoryPath)
        do {
            let raw = try await adapter.run(prompt: prompt, cwd: cwd, onChunk: onChunk)
            let completed = markCompleted(meta: meta, repo: repo, prompt: prompt, raw: raw, diff: diff)
            notifier.reviewDidFinish(metadata: completed, repo: repo)
        } catch {
            let rawOutput = outputBuffer.fullOutput
            let (msg, code) = failureInfo(from: error)
            let failed = markFailed(
                meta: meta, repo: repo, prompt: prompt, diff: diff,
                failure: .init(errorMessage: msg, exitCode: code, rawOutput: rawOutput)
            )
            notifier.reviewDidFinish(metadata: failed, repo: repo)
        }
    }

    // MARK: - Helpers

    private struct FailureContext {
        let errorMessage: String
        let exitCode: Int32?
        let rawOutput: String
    }

    private func clearRunningState(for id: String) {
        flushTasks[id]?.cancel()
        flushTasks.removeValue(forKey: id)
        outputBuffers.removeValue(forKey: id)
        runningIDs.remove(id)
        liveOutput.removeValue(forKey: id)
        startedAt.removeValue(forKey: id)
    }

    private func makeChunkHandler(reviewID: String, buffer: LiveOutputBuffer) -> @Sendable (String) -> Void {
        { [weak self, buffer] chunk in
            let shouldScheduleFlush = buffer.append(chunk)
            guard shouldScheduleFlush else { return }
            Task { @MainActor [weak self] in
                self?.scheduleLiveOutputFlush(for: reviewID, buffer: buffer)
            }
        }
    }

    private func scheduleLiveOutputFlush(for reviewID: String, buffer: LiveOutputBuffer) {
        guard flushTasks[reviewID] == nil else { return }
        let interval = liveOutputFlushInterval
        flushTasks[reviewID] = Task { [weak self] in
            try? await Task.sleep(for: interval)
            guard !Task.isCancelled else { return }
            self?.flushLiveOutput(for: reviewID, buffer: buffer)
        }
    }

    private func flushLiveOutput(for reviewID: String, buffer: LiveOutputBuffer) {
        flushTasks[reviewID] = nil
        let chunk = buffer.drainPending()
        guard !chunk.isEmpty else { return }
        liveOutput[reviewID] = visibleOutput(appending: chunk, to: liveOutput[reviewID] ?? "")
    }

    private func visibleOutput(appending chunk: String, to existing: String) -> String {
        let truncationPrefix = "[Showing latest command output]\n"
        let current =
            existing.hasPrefix(truncationPrefix) ? String(existing.dropFirst(truncationPrefix.count)) : existing
        let combined = current + chunk
        guard combined.count > liveOutputLimit else { return combined }
        return truncationPrefix + String(combined.suffix(liveOutputLimit))
    }

    private func markRunning(meta: ReviewMetadata, repo: Repository, prompt: String, diff: String) {
        var updated = meta
        updated.status = .running
        try? store.saveReviewArtifacts(metadata: updated, prompt: prompt, rawOutput: "", parsed: nil, diff: diff)
        try? store.updateReviewMetadata(updated, for: repo)
    }

    private func markCompleted(
        meta: ReviewMetadata, repo: Repository, prompt: String, raw: String, diff: String
    ) -> ReviewMetadata {
        let parsed = ReviewParser.parse(raw)
        var updated = meta
        updated.status = .completed
        updated.completedAt = Date()
        try? store.saveReviewArtifacts(metadata: updated, prompt: prompt, rawOutput: raw, parsed: parsed, diff: diff)
        try? store.updateReviewMetadata(updated, for: repo)
        return updated
    }

    private func markFailed(
        meta: ReviewMetadata, repo: Repository, prompt: String, diff: String, failure: FailureContext
    ) -> ReviewMetadata {
        var updated = meta
        updated.status = .failed
        updated.completedAt = Date()
        updated.errorMessage = failure.errorMessage
        updated.exitCode = failure.exitCode
        try? store.saveReviewArtifacts(
            metadata: updated, prompt: prompt, rawOutput: failure.rawOutput, parsed: nil, diff: diff
        )
        try? store.updateReviewMetadata(updated, for: repo)
        lastError[meta.id] = failure.errorMessage
        return updated
    }

    private func failureInfo(from error: Error) -> (message: String, exitCode: Int32?) {
        if case AIToolError.nonZeroExit(_, let status, let stderr) = error {
            return (stderr.isEmpty ? error.localizedDescription : stderr, status)
        }
        return (error.localizedDescription, nil)
    }

    private func readGuidelines(_ repo: Repository) -> String? {
        let root = URL(fileURLWithPath: repo.path)
        for name in ["CLAUDE.md", "AGENTS.md"] {
            let url = root.appendingPathComponent(name)
            if let contents = try? String(contentsOf: url, encoding: .utf8) {
                let trimmed = contents.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmed.isEmpty else { continue }
                return contents
            }
        }
        return nil
    }
}
