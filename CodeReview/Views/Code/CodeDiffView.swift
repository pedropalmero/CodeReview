import SwiftUI

struct CodeDiffView: View {
    let meta: ReviewMetadata
    let repo: Repository

    @Environment(AppState.self) private var appState
    @Environment(ReviewStore.self) private var store

    @State private var files: [DiffFile] = []
    @State private var selectedFileID: UUID?

    var body: some View {
        Group {
            switch meta.status {
            case .pending:
                statusPlaceholder(
                    image: "clock",
                    title: "Not Yet Run",
                    message: "Run the review to load the diff."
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
                    message: "Re-run to try again."
                )
            case .completed:
                if files.isEmpty {
                    statusPlaceholder(
                        image: "doc.badge.ellipsis",
                        title: "Diff Unavailable",
                        message: "The diff.patch file could not be loaded."
                    )
                } else {
                    diffContent
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(nsColor: .windowBackgroundColor))
        .onAppear { loadDiff() }
        .onChange(of: meta.id) {
            selectedFileID = nil
            loadDiff()
        }
        .onChange(of: appState.pendingFileFocus) { _, ref in
            guard let ref else { return }
            if let match = files.first(where: { $0.path == ref.path }) {
                selectedFileID = match.id
            }
            appState.pendingFileFocus = nil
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

    private func loadDiff() {
        guard meta.status == .completed else {
            files = []
            return
        }
        let raw = store.loadDiff(for: meta) ?? ""
        files = DiffParser.parse(raw)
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
