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
    @State private var selectedIssueRef: IssueRef?
    @State private var pendingCodeIssueFocus: IssueRef?

    private var parsedLoadKey: ParsedLoadKey {
        ParsedLoadKey(reviewID: meta.id, completedAt: meta.completedAt)
    }

    private var issueNavigationItems: [IssueNavigationItem] {
        IssueNavigator.items(files: codeDiffViewModel.entries, issues: parsed?.issues ?? [])
    }

    private var issueNavigationIDs: [String] {
        issueNavigationItems.map(\.id)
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

            CodeDiffView(
                meta: meta,
                repo: repo,
                parsed: parsed,
                viewModel: codeDiffViewModel,
                pendingIssueFocus: $pendingCodeIssueFocus
            )
            .tabItem { Label("Code", systemImage: "chevron.left.forwardslash.chevron.right") }
            .tag(ReviewTab.code)
        }
        .navigationTitle(meta.scopeDescription)
        .navigationSubtitle(subtitle(for: meta))
        .toolbar {
            if appState.selectedTab == .code {
                ToolbarItemGroup(placement: .primaryAction) {
                    issueNavigationToolbar
                }
            }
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
            selectedIssueRef = nil
            pendingCodeIssueFocus = nil
        }
        .onChange(of: issueNavigationIDs) {
            guard let selectedIssueRef else { return }
            if !issueNavigationItems.contains(where: { $0.ref == selectedIssueRef }) {
                self.selectedIssueRef = nil
            }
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

    private var issueNavigationToolbar: some View {
        HStack(spacing: 6) {
            Button {
                navigateToPreviousIssue()
            } label: {
                Image(systemName: "chevron.up")
            }
            .help("Previous Issue")
            .disabled(issueNavigationItems.isEmpty)

            Menu {
                ForEach(issueNavigationItems) { item in
                    Button {
                        navigateToIssue(item)
                    } label: {
                        Label {
                            Text(issueMenuTitle(for: item))
                        } icon: {
                            Image(systemName: item.ref == selectedIssueRef ? "checkmark" : "exclamationmark.triangle")
                        }
                    }
                }
            } label: {
                Label("Issues", systemImage: "exclamationmark.triangle")
            }
            .help("Review Issues")
            .disabled(issueNavigationItems.isEmpty)

            Button {
                navigateToNextIssue()
            } label: {
                Image(systemName: "chevron.down")
            }
            .help("Next Issue")
            .disabled(issueNavigationItems.isEmpty)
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

    private func issueMenuTitle(for item: IssueNavigationItem) -> String {
        "\(item.locationLabel) | \(item.issue.severity.label) | \(item.issue.title)"
    }

    private func navigateToPreviousIssue() {
        guard let item = IssueNavigator.previousItem(in: issueNavigationItems, before: selectedIssueRef) else { return }
        navigateToIssue(item)
    }

    private func navigateToNextIssue() {
        guard let item = IssueNavigator.nextItem(in: issueNavigationItems, after: selectedIssueRef) else { return }
        navigateToIssue(item)
    }

    private func navigateToIssue(_ item: IssueNavigationItem) {
        selectedIssueRef = item.ref
        pendingCodeIssueFocus = item.ref
        appState.selectedTab = .code
    }

    private func deleteReview() {
        appState.selectedReviewID = nil
        try? store.deleteReview(meta, for: repo)
    }
}
