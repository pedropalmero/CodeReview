import SwiftUI

struct MainView: View {
    @Environment(AppState.self) private var appState
    @Environment(ReviewStore.self) private var store

    var body: some View {
        if let reviewID = appState.selectedReviewID,
            let (meta, repo) = findReview(id: reviewID) {
            ReviewDetailView(meta: meta, repo: repo)
        } else {
            EmptyStateView()
        }
    }

    private func findReview(id: String) -> (ReviewMetadata, Repository)? {
        for repo in store.repositories {
            if let meta = (store.reviewsByRepo[repo.id] ?? []).first(where: { $0.id == id }) {
                return (meta, repo)
            }
        }
        return nil
    }
}

// MARK: - Empty state

struct EmptyStateView: View {
    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "chevron.left.forwardslash.chevron.right")
                .font(.system(size: 56))
                .foregroundStyle(.secondary)
            Text("No Review Selected")
                .font(.title2.bold())
                .foregroundStyle(.secondary)
            Text("Add a repository and create a review to get started.")
                .font(.body)
                .foregroundStyle(.tertiary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(nsColor: .windowBackgroundColor))
    }
}

// MARK: - Review detail (tab container)

private struct ParsedLoadKey: Hashable {
    let reviewID: String
    let completedAt: Date?
}

struct ReviewDetailView: View {
    let meta: ReviewMetadata
    let repo: Repository
    @Environment(AppState.self) private var appState
    @Environment(ReviewStore.self) private var store
    @State private var codeDiffViewModel = CodeDiffViewModel()
    @State private var showDeleteConfirmation = false
    @State private var parsed: ParsedReview?

    private var parsedLoadKey: ParsedLoadKey {
        ParsedLoadKey(reviewID: meta.id, completedAt: meta.completedAt)
    }

    var body: some View {
        @Bindable var appState = appState
        TabView(selection: $appState.selectedTab) {
            ReviewSummaryView(
                meta: meta, repo: repo,
                parsed: parsed,
                onSelectFile: { ref in
                    appState.pendingFileFocus = ref
                    appState.selectedTab = .code
                }
            )
            .tabItem { Label("Summary", systemImage: "doc.text.magnifyingglass") }
            .tag(ReviewTab.summary)

            CodeDiffView(meta: meta, repo: repo, parsed: parsed, viewModel: codeDiffViewModel)
                .tabItem { Label("Code", systemImage: "chevron.left.forwardslash.chevron.right") }
                .tag(ReviewTab.code)
        }
        .navigationTitle(meta.scopeDescription)
        .navigationSubtitle(subtitle(for: meta))
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                RunReviewButton(meta: meta, repo: repo)
            }
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Button("Open in Finder") { openInFinder() }
                    Divider()
                    Button("Delete Review", role: .destructive) { showDeleteConfirmation = true }
                        .disabled(appState.reviewRunner.runningIDs.contains(meta.id))
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
        .task(id: parsedLoadKey) {
            parsed = nil
            parsed = store.loadParsedReview(for: meta)
        }
        .onChange(of: meta.id) {
            appState.selectedTab = .summary
            appState.pendingFileFocus = nil
            appState.pendingIssueFocus = nil
        }
        .confirmationDialog(
            "Delete Review?",
            isPresented: $showDeleteConfirmation,
            titleVisibility: .visible
        ) {
            Button("Delete", role: .destructive) { deleteReview() }
        } message: {
            Text("This cannot be undone.")
        }
    }

    private func subtitle(for meta: ReviewMetadata) -> String {
        let tool = meta.aiTool.capitalized
        let date = meta.createdAt.formatted(.relative(presentation: .named))
        return "\(tool) · \(date)"
    }

    private func openInFinder() {
        let dir = store.reviewDirectory(for: repo.slug, reviewID: meta.id)
        NSWorkspace.shared.activateFileViewerSelecting([dir])
    }

    private func deleteReview() {
        appState.selectedReviewID = nil
        try? store.deleteReview(meta, for: repo)
    }
}
