import SwiftUI

struct AlignedFile: Identifiable, Sendable {
    let file: DiffFile
    let aligned: AlignedDiff
    let lineNumberWidth: CGFloat

    var id: String { file.id }
}

enum DiffDisplayItem: Identifiable, Sendable {
    case header(file: DiffFile)
    case row(fileID: String, index: Int, row: AlignedRow, lineNumberWidth: CGFloat)

    var id: String {
        switch self {
        case .header(let file): return "h-\(file.id)"
        case .row(let fileID, let index, _, _): return "r-\(fileID)-\(index)"
        }
    }
}

struct CodeDiffView: View {
    let meta: ReviewMetadata
    let repo: Repository

    @Environment(AppState.self) private var appState
    @Environment(ReviewStore.self) private var store

    @State private var entries: [AlignedFile] = []
    @State private var items: [DiffDisplayItem] = []
    @State private var isLoading = false
    @State private var selectedFileID: String?
    @State private var scrollTargetID: String?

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
            } else if entries.isEmpty {
                emptyDiffState
            } else {
                diffContent
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(nsColor: .windowBackgroundColor))
        .task(id: loadKey) { await loadDiff() }
        .onChange(of: appState.pendingFileFocus?.id) { resolvePendingFocus() }
        .onChange(of: meta.id) {
            selectedFileID = nil
            scrollTargetID = nil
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
            DiffFileListView(
                files: entries.map(\.file),
                selectedFileID: $selectedFileID
            )
            .frame(minWidth: 180, idealWidth: 220, maxWidth: 320)

            ScrollView(.vertical) {
                LazyVStack(spacing: 0) {
                    ForEach(items) { item in
                        switch item {
                        case .header(let file):
                            DiffFileHeaderView(file: file)
                                .id(file.id)
                        case .row(_, _, let row, let width):
                            DiffRowView(row: row, lineNumberWidth: width)
                        }
                    }
                }
                .scrollTargetLayout()
                .frame(maxWidth: .infinity, alignment: .topLeading)
            }
            .scrollPosition(id: $scrollTargetID, anchor: .top)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .onChange(of: selectedFileID) { _, id in
                guard let id else { return }
                let target = Self.headerItemID(for: id)
                guard scrollTargetID != target else { return }
                scrollTargetID = target
            }
        }
    }

    private func loadDiff() async {
        isLoading = true
        let raw = store.loadDiff(for: meta) ?? ""
        let result = await Task.detached(priority: .userInitiated) {
            let files = DiffParser.parse(raw)
            let entries = files.map { file -> AlignedFile in
                let aligned = DiffAlignment.align(file: file)
                let width = DiffRowMetrics.lineNumberWidth(for: aligned.rows)
                return AlignedFile(file: file, aligned: aligned, lineNumberWidth: width)
            }
            let items = entries.flatMap { entry -> [DiffDisplayItem] in
                var out: [DiffDisplayItem] = [.header(file: entry.file)]
                out.reserveCapacity(entry.aligned.rows.count + 1)
                for (index, row) in entry.aligned.rows.enumerated() {
                    out.append(
                        .row(
                            fileID: entry.file.id,
                            index: index,
                            row: row,
                            lineNumberWidth: entry.lineNumberWidth
                        ))
                }
                return out
            }
            return (entries, items)
        }.value
        entries = result.0
        items = result.1
        isLoading = false
        resolvePendingFocus()
    }

    private func resolvePendingFocus() {
        guard !isLoading, let ref = appState.pendingFileFocus, !entries.isEmpty else { return }
        let wanted = Self.normalizePath(ref.path)
        guard let match = entries.first(where: { Self.normalizePath($0.file.path) == wanted }) else {
            return
        }
        selectedFileID = match.id
        scrollTargetID = Self.headerItemID(for: match.id)
        appState.pendingFileFocus = nil
    }

    static func headerItemID(for fileID: String) -> String { "h-\(fileID)" }

    static func normalizePath(_ raw: String) -> String {
        var path = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if path.hasPrefix("`"), path.hasSuffix("`"), path.count >= 2 {
            path.removeFirst()
            path.removeLast()
        }
        if path.hasPrefix("./") {
            path.removeFirst(2)
        }
        if path.hasPrefix("a/") || path.hasPrefix("b/") {
            path.removeFirst(2)
        }
        return path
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
