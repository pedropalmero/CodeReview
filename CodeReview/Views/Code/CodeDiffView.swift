import SwiftUI

struct CodeDiffView: View {
    let meta: ReviewMetadata
    let repo: Repository

    @Environment(AppState.self) private var appState
    @Environment(ReviewStore.self) private var store

    @State private var files: [DiffFile] = []
    @State private var isLoading = false
    @State private var selectedFileID: String?

    private var loadKey: String { "\(meta.id)-\(meta.status)" }

    var body: some View {
        Group {
            if isLoading {
                VStack(spacing: 16) {
                    ProgressView()
                        .controlSize(.large)
                    Text("Loading code changes…")
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if files.isEmpty {
                emptyDiffState
            } else {
                diffContent
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(nsColor: .windowBackgroundColor))
        .task(id: loadKey) { await loadDiff() }
        .onChange(of: meta.id) { selectedFileID = nil }
        .onChange(of: appState.pendingFileFocus) { _, ref in
            guard let ref else { return }
            if let match = files.first(where: { $0.path == ref.path }) {
                selectedFileID = match.id
            }
            appState.pendingFileFocus = nil
        }
    }

    @ViewBuilder
    private var emptyDiffState: some View {
        switch meta.status {
        case .pending:
            statusPlaceholder(
                image: "doc.badge.ellipsis",
                title: "Diff Unavailable",
                message: "The diff.patch file could not be loaded."
            )
        case .running:
            statusPlaceholder(
                image: "arrow.trianglehead.2.clockwise",
                title: "Review Running",
                message: "Diff will appear when the review completes."
            )
        case .failed:
            statusPlaceholder(
                image: "xmark.circle.fill",
                title: "Review Failed",
                message: "The diff.patch file could not be loaded."
            )
        case .completed:
            statusPlaceholder(
                image: "doc.badge.ellipsis",
                title: "Diff Unavailable",
                message: "The diff.patch file could not be loaded."
            )
        }
    }

    private var diffContent: some View {
        HSplitView {
            DiffFileListView(files: files, selectedFileID: $selectedFileID)
                .frame(minWidth: 180, idealWidth: 220, maxWidth: 320)

            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(files) { file in
                            DiffFileView(file: file)
                                .id(file.id)
                            Divider()
                        }
                    }
                }
                .onChange(of: selectedFileID) { _, id in
                    guard let id else { return }
                    withAnimation {
                        proxy.scrollTo(id, anchor: .top)
                    }
                }
            }
        }
    }

    private func loadDiff() async {
        isLoading = true
        let raw = store.loadDiff(for: meta) ?? ""
        let result = await Task.detached(priority: .userInitiated) {
            DiffParser.parse(raw)
        }.value
        files = result
        isLoading = false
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
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
