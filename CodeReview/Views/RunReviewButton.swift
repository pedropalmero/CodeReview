import SwiftUI

struct RunReviewButton: View {
    let meta: ReviewMetadata
    let repo: Repository
    @Environment(ReviewRunner.self) private var runner

    private var isRunning: Bool {
        runner.runningIDs.contains(meta.id)
    }

    var body: some View {
        if isRunning {
            HStack(spacing: 6) {
                ProgressView()
                    .controlSize(.small)
                Text("Running…")
                    .foregroundStyle(.secondary)
            }
        } else {
            Button(meta.status == .completed ? "Re-run" : "Run Review") {
                Task { await runner.run(meta: meta, repo: repo) }
            }
            .help(runner.lastError[meta.id].map { "Last error: \($0)" } ?? "")
        }
    }
}
