import SwiftUI

struct ReviewSummaryView: View {
    let meta: ReviewMetadata
    let repo: Repository
    let onSelectFile: (FileRef) -> Void

    @Environment(ReviewStore.self) private var store
    @Environment(ReviewRunner.self) private var runner

    @State private var parsed: ParsedReview?

    var body: some View {
        Group {
            switch meta.status {
            case .pending:
                statusPlaceholder(
                    image: "clock",
                    title: "Not Yet Run",
                    message: "Run review to generate summary."
                )
            case .running:
                VStack(spacing: 16) {
                    ProgressView()
                        .controlSize(.large)
                    Text("Running with \(meta.aiTool.capitalized)…")
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            case .failed:
                statusPlaceholder(
                    image: "xmark.circle.fill",
                    title: "Review Failed",
                    message: runner.lastError[meta.id] ?? "Re-run to try again."
                )
            case .completed:
                if let parsed {
                    SummaryContent(parsed: parsed, meta: meta, onSelectFile: onSelectFile)
                } else {
                    fallbackPlaceholder
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(nsColor: .windowBackgroundColor))
        .onAppear { reloadParsed() }
        .onChange(of: meta.id) { reloadParsed() }
        .onChange(of: meta.completedAt) { reloadParsed() }
    }

    private func reloadParsed() {
        parsed = store.loadParsedReview(for: meta)
    }

    private func statusPlaceholder(image: String, title: String, message: String) -> some View {
        VStack(spacing: 12) {
            Image(systemName: image)
                .font(.system(size: 48))
                .foregroundStyle(.secondary)
            Text(title)
                .font(.title3.bold())
                .foregroundStyle(.secondary)
            Text(message)
                .font(.body)
                .foregroundStyle(.tertiary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 400)
                .textSelection(.enabled)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var fallbackPlaceholder: some View {
        VStack(spacing: 16) {
            Image(systemName: "doc.text.magnifyingglass")
                .font(.system(size: 48))
                .foregroundStyle(.secondary)
            Text("Parsed Output Unavailable")
                .font(.title3.bold())
                .foregroundStyle(.secondary)
            Text("The parsed review could not be loaded.")
                .foregroundStyle(.tertiary)
            Button("Show in Finder") {
                let dir = store.reviewDirectory(for: meta.repoSlug, reviewID: meta.id)
                NSWorkspace.shared.activateFileViewerSelecting([dir])
            }
            .buttonStyle(.bordered)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Summary content

private struct SummaryContent: View {
    let parsed: ParsedReview
    let meta: ReviewMetadata
    let onSelectFile: (FileRef) -> Void

    var body: some View {
        VStack(spacing: 0) {
            ReviewMetadataHeader(meta: meta)
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    if !parsed.summary.isEmpty {
                        ReviewSummarySection(title: "Summary", systemImage: "text.alignleft") {
                            MarkdownText(text: parsed.summary)
                        }
                    }
                    if !parsed.strengths.isEmpty {
                        ReviewSummarySection(title: "Strengths", systemImage: "checkmark.circle.fill") {
                            strengthsList
                        }
                    }
                    if !parsed.issues.isEmpty {
                        ReviewSummarySection(title: "Issues", systemImage: "exclamationmark.triangle.fill") {
                            issuesList
                        }
                    }
                    if !parsed.recommendations.isEmpty {
                        ReviewSummarySection(title: "Recommendations", systemImage: "lightbulb.fill") {
                            recommendationsList
                        }
                    }
                }
                .padding(20)
                .frame(maxWidth: 900, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private var strengthsList: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(parsed.strengths.indices, id: \.self) { idx in
                HStack(alignment: .top, spacing: 8) {
                    Text("•").foregroundStyle(.secondary)
                    MarkdownText(text: parsed.strengths[idx])
                }
            }
        }
    }

    private var issuesList: some View {
        LazyVStack(spacing: 10) {
            ForEach(parsed.issues.sorted { $0.severity.priority < $1.severity.priority }) { issue in
                IssueCard(issue: issue, onSelectFile: onSelectFile)
            }
        }
    }

    private var recommendationsList: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(parsed.recommendations.indices, id: \.self) { idx in
                HStack(alignment: .top, spacing: 8) {
                    Text("•").foregroundStyle(.secondary)
                    MarkdownText(text: parsed.recommendations[idx])
                }
            }
        }
    }
}
