import Foundation
import Observation

@Observable
@MainActor
final class ReviewRunner {
    private(set) var runningIDs: Set<String> = []
    private(set) var lastError: [String: String] = [:]

    private let store: ReviewStore
    private let registry: @Sendable (String) -> (any AIToolAdapter)?

    init(
        store: ReviewStore,
        registry: @escaping @Sendable (String) -> (any AIToolAdapter)? = ToolRegistry.adapter(for:)
    ) {
        self.store = store
        self.registry = registry
    }

    func run(meta: ReviewMetadata, repo: Repository) async {
        guard !runningIDs.contains(meta.id) else { return }
        runningIDs.insert(meta.id)
        defer { runningIDs.remove(meta.id) }

        guard let adapter = registry(meta.aiTool) else {
            markFailed(meta: meta, repo: repo, prompt: "", diff: "", errorMessage: "\(meta.aiTool) is not available")
            return
        }

        guard let diff = store.loadDiff(for: meta) else {
            markFailed(meta: meta, repo: repo, prompt: "", diff: "", errorMessage: "diff missing")
            return
        }

        let guidelines = readGuidelines(repo)
        let prompt = PromptBuilder.build(metadata: meta, diff: diff, projectGuidelines: guidelines)

        var runningMeta = meta
        runningMeta.status = .running
        try? store.saveReviewArtifacts(
            metadata: runningMeta, prompt: prompt, rawOutput: "", parsed: nil, diff: diff
        )
        try? store.updateReviewMetadata(runningMeta, for: repo)

        do {
            let raw = try await adapter.run(prompt: prompt, cwd: URL(fileURLWithPath: meta.repositoryPath))
            let parsed = ReviewParser.parse(raw)
            var completedMeta = meta
            completedMeta.status = .completed
            completedMeta.completedAt = Date()
            try? store.saveReviewArtifacts(
                metadata: completedMeta, prompt: prompt, rawOutput: raw, parsed: parsed, diff: diff
            )
            try? store.updateReviewMetadata(completedMeta, for: repo)
        } catch {
            let stderr: String
            if case AIToolError.nonZeroExit(_, _, let stderrOutput) = error {
                stderr = stderrOutput
            } else {
                stderr = ""
            }
            let msg = stderr.isEmpty ? error.localizedDescription : stderr
            markFailed(meta: meta, repo: repo, prompt: prompt, diff: diff, errorMessage: msg)
        }
    }

    // MARK: - Helpers

    private func markFailed(
        meta: ReviewMetadata, repo: Repository, prompt: String, diff: String, errorMessage: String
    ) {
        var failedMeta = meta
        failedMeta.status = .failed
        failedMeta.completedAt = Date()
        try? store.saveReviewArtifacts(
            metadata: failedMeta, prompt: prompt, rawOutput: "", parsed: nil, diff: diff
        )
        try? store.updateReviewMetadata(failedMeta, for: repo)
        lastError[meta.id] = errorMessage
    }

    private func readGuidelines(_ repo: Repository) -> String? {
        let root = URL(fileURLWithPath: repo.path)
        for name in ["CLAUDE.md", "AGENTS.md"] {
            let url = root.appendingPathComponent(name)
            if let contents = try? String(contentsOf: url, encoding: .utf8),
                !contents.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return contents
            }
        }
        return nil
    }
}
