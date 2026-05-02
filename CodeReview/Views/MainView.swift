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

// MARK: - Review detail (tab container — phases 5 & 6 fill the tabs)

struct ReviewDetailView: View {
    let meta: ReviewMetadata
    let repo: Repository
    @Environment(ReviewStore.self) private var store
    @Environment(ReviewRunner.self) private var runner

    var body: some View {
        TabView {
            SummaryPlaceholder(meta: meta)
                .tabItem { Label("Summary", systemImage: "doc.text.magnifyingglass") }
                .tag(0)

            CodePlaceholder(meta: meta)
                .tabItem { Label("Code", systemImage: "chevron.left.forwardslash.chevron.right") }
                .tag(1)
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
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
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
}

// MARK: - Placeholder tabs

struct SummaryPlaceholder: View {
    let meta: ReviewMetadata

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "doc.text.magnifyingglass")
                .font(.system(size: 48))
                .foregroundStyle(.secondary)
            Text("Summary — Phase 5")
                .font(.title3)
                .foregroundStyle(.secondary)
            Text("ID: \(meta.id)")
                .font(.caption.monospaced())
                .foregroundStyle(.tertiary)
                .textSelection(.enabled)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct CodePlaceholder: View {
    let meta: ReviewMetadata

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "square.split.2x1")
                .font(.system(size: 48))
                .foregroundStyle(.secondary)
            Text("Side-by-side diff viewer — Phase 6")
                .font(.title3)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
