import SwiftUI

struct ReviewSummaryView: View {
    let meta: ReviewMetadata
    let repo: Repository
    let parsed: ParsedReview?
    let onSelectFile: (FileRef) -> Void

    @Environment(ReviewStore.self) private var store
    @Environment(ReviewRunner.self) private var runner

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
                RunningProgressView(meta: meta)
            case .failed:
                FailedReviewView(meta: meta, repo: repo)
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

// MARK: - Running state

private struct RunningProgressView: View {
    let meta: ReviewMetadata
    @Environment(ReviewRunner.self) private var runner
    @State private var isAtBottom = true

    var body: some View {
        VStack(spacing: 0) {
            runningHeader
            Divider()
            outputLog
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var runningHeader: some View {
        HStack(spacing: 12) {
            ProgressView()
                .controlSize(.small)
            VStack(alignment: .leading, spacing: 2) {
                Text("Running with \(meta.aiTool.capitalized)…")
                    .font(.headline)
                if let started = runner.startedAt[meta.id] {
                    TimelineView(.periodic(from: started, by: 1)) { context in
                        let elapsed = Int(context.date.timeIntervalSince(started))
                        Text(formatElapsed(elapsed))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }
                }
            }
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    @ViewBuilder
    private var outputLog: some View {
        let output = runner.liveOutput[meta.id] ?? ""
        ZStack(alignment: .bottomTrailing) {
            if output.isEmpty {
                Text("Waiting for output…")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .padding(12)
                    .background(Color(nsColor: .textBackgroundColor))
            } else {
                LiveOutputTextView(output: output, isAtBottom: $isAtBottom)
            }

            if !output.isEmpty, !isAtBottom {
                Button {
                    isAtBottom = true
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.down")
                        Text("Jump to bottom")
                    }
                    .font(.caption.bold())
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .padding(12)
            }
        }
    }

    private func formatElapsed(_ seconds: Int) -> String {
        let mins = seconds / 60
        let secs = seconds % 60
        return mins > 0 ? "\(mins)m \(secs)s elapsed" : "\(secs)s elapsed"
    }
}

// MARK: - Failed state

private struct FailedReviewView: View {
    let meta: ReviewMetadata
    let repo: Repository
    @Environment(ReviewStore.self) private var store
    @Environment(ReviewRunner.self) private var runner
    @State private var showOutput = false

    private var errorMessage: String {
        meta.errorMessage ?? runner.lastError[meta.id] ?? "Unknown error"
    }

    private var rawOutput: String? {
        store.loadRawOutput(for: meta)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                titleRow
                errorDetailRow
                if let output = rawOutput, !output.isEmpty {
                    outputSection(output: output)
                }
                actionButtons
            }
            .padding(24)
            .frame(maxWidth: 700, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var titleRow: some View {
        HStack(spacing: 12) {
            Image(systemName: "xmark.circle.fill")
                .font(.system(size: 32))
                .foregroundStyle(.red)
            VStack(alignment: .leading, spacing: 4) {
                Text("Review Failed")
                    .font(.title2.bold())
                HStack(spacing: 8) {
                    Text(meta.aiTool.capitalized)
                        .font(.caption)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.secondary.opacity(0.15))
                        .clipShape(RoundedRectangle(cornerRadius: 4))
                    if let code = meta.exitCode {
                        Text("exit \(code)")
                            .font(.caption)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.red.opacity(0.1))
                            .foregroundStyle(.red)
                            .clipShape(RoundedRectangle(cornerRadius: 4))
                    }
                }
            }
        }
    }

    private var errorDetailRow: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Error")
                .font(.caption.bold())
                .foregroundStyle(.secondary)
                .textCase(.uppercase)
            Text(errorMessage.isEmpty ? "No error detail available." : errorMessage)
                .font(.body)
                .foregroundStyle(.primary)
                .textSelection(.enabled)
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.red.opacity(0.06))
                .clipShape(RoundedRectangle(cornerRadius: 8))
        }
    }

    private func outputSection(output: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Button {
                withAnimation(.easeInOut(duration: 0.15)) { showOutput.toggle() }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: showOutput ? "chevron.down" : "chevron.right")
                        .font(.caption.bold())
                    Text("Output Log")
                        .font(.caption.bold())
                        .textCase(.uppercase)
                }
                .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)

            if showOutput {
                ScrollView {
                    Text(output)
                        .font(.system(.caption, design: .monospaced))
                        .foregroundStyle(.primary)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(10)
                }
                .frame(maxHeight: 300)
                .background(Color(nsColor: .textBackgroundColor))
                .clipShape(RoundedRectangle(cornerRadius: 8))
            }
        }
    }

    private var actionButtons: some View {
        HStack(spacing: 10) {
            Button("Show in Finder") {
                let dir = store.reviewDirectory(for: meta.repoSlug, reviewID: meta.id)
                NSWorkspace.shared.activateFileViewerSelecting([dir])
            }
            .buttonStyle(.bordered)

            if let output = rawOutput, !output.isEmpty {
                Button("Copy Log") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(output, forType: .string)
                }
                .buttonStyle(.bordered)
            }
        }
    }
}

// MARK: - Summary content

private struct SummaryContent: View {
    let parsed: ParsedReview
    let meta: ReviewMetadata
    let onSelectFile: (FileRef) -> Void

    @Environment(AppState.self) private var appState

    var body: some View {
        VStack(spacing: 0) {
            ReviewMetadataHeader(meta: meta)
                .overlay(alignment: .trailing) {
                    Button("Copy Summary") {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(parsed.fullSummaryText, forType: .string)
                    }
                    .buttonStyle(.borderless)
                    .padding(.trailing, 12)
                }
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 28) {
                        if !parsed.summary.isEmpty {
                            ReviewSummarySection(
                                title: "Summary",
                                systemImage: "text.alignleft",
                                copyText: parsed.summarySectionCopyText
                            ) {
                                MarkdownText(text: parsed.summary)
                            }
                        }
                        if !parsed.strengths.isEmpty {
                            ReviewSummarySection(
                                title: "Strengths",
                                systemImage: "checkmark.circle.fill",
                                copyText: parsed.strengthsCopyText
                            ) {
                                strengthsList
                            }
                        }
                        if !parsed.issues.isEmpty {
                            ReviewSummarySection(
                                title: "Issues",
                                systemImage: "exclamationmark.triangle.fill",
                                copyText: parsed.issuesCopyText
                            ) {
                                issuesList
                            }
                        }
                        if !parsed.recommendations.isEmpty {
                            ReviewSummarySection(
                                title: "Recommendations",
                                systemImage: "lightbulb.fill",
                                copyText: parsed.recommendationsCopyText
                            ) {
                                recommendationsList
                            }
                        }
                    }
                    .padding(20)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .task(id: appState.pendingIssueFocus) {
                    guard appState.pendingIssueFocus != nil else { return }
                    appState.pendingIssueFocus = nil
                    await Task.yield()
                    withAnimation(.easeInOut(duration: 0.25)) {
                        proxy.scrollTo("summary-document-top", anchor: .top)
                    }
                }
            }
        }
    }

    private var strengthsList: some View {
        MarkdownText(text: parsed.strengthsCopyText)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var issuesList: some View {
        LazyVStack(spacing: 10) {
            ForEach(sortedIssues, id: \.0.scrollAnchor) { ref, issue in
                IssueCard(issue: issue, onSelectFile: onSelectFile)
                    .id(ref.scrollAnchor)
            }
        }
    }

    private var sortedIssues: [(IssueRef, ReviewIssue)] {
        parsed.issues.enumerated()
            .map { index, issue in
                (IssueRef(file: issue.file, line: issue.line, title: issue.title, index: index), issue)
            }
            .sorted { $0.1.severity.priority < $1.1.severity.priority }
    }

    private var recommendationsList: some View {
        MarkdownText(text: parsed.recommendationsCopyText)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}
