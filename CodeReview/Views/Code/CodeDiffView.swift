import Foundation
import Observation
import SwiftUI

typealias CodeDiffReader = @Sendable (URL) async -> String?

struct CodeDiffLoadKey: Hashable, Sendable {
    let reviewID: String
    let status: ReviewStatus
    let completedAt: Date?

    init(metadata: ReviewMetadata) {
        self.reviewID = metadata.id
        self.status = metadata.status
        self.completedAt = metadata.completedAt
    }
}

struct AlignedFile: Identifiable, Sendable {
    let file: DiffFile
    let aligned: AlignedDiff
    let lineNumberWidth: CGFloat
    let renderData: DiffFileRenderData

    var id: String { file.id }
}

@MainActor
@Observable
final class CodeDiffViewModel {
    private(set) var entries: [AlignedFile] = []
    private(set) var isLoading = false
    var selectedFileID: String?

    private var loadedKey: CodeDiffLoadKey?
    private var loadingKey: CodeDiffLoadKey?

    func loadIfNeeded(
        key: CodeDiffLoadKey,
        diffURL: URL,
        reader: @escaping CodeDiffReader = { url in await CodeDiffFileReader.readDiff(at: url) }
    ) async {
        if loadedKey == key || loadingKey == key { return }
        loadingKey = key
        if entries.isEmpty { isLoading = true }

        let raw = await reader(diffURL) ?? ""
        let result = await CodeDiffFileBuilder.entries(from: raw)

        guard loadingKey == key else { return }
        entries = result
        loadedKey = key
        loadingKey = nil
        isLoading = false
    }

    func resetForReviewChange() {
        entries = []
        isLoading = false
        selectedFileID = nil
        loadedKey = nil
        loadingKey = nil
    }

    func selectFile(_ fileID: String) {
        selectedFileID = fileID
    }
}

enum CodeDiffFileReader {
    static func readDiff(at url: URL) async -> String? {
        await Task.detached(priority: .userInitiated) {
            try? String(contentsOf: url, encoding: .utf8)
        }.value
    }
}

enum CodeDiffFileBuilder {
    static func entries(from raw: String) async -> [AlignedFile] {
        await Task.detached(priority: .userInitiated) {
            buildEntries(from: raw)
        }.value
    }

    static func buildEntries(from raw: String) -> [AlignedFile] {
        DiffParser.parse(raw).map { file -> AlignedFile in
            let aligned = DiffAlignment.align(file: file)
            let width = DiffRowMetrics.lineNumberWidth(for: aligned.rows)
            let renderData = DiffFileRenderData.make(from: aligned, lineNumberWidth: width)
            return AlignedFile(file: file, aligned: aligned, lineNumberWidth: width, renderData: renderData)
        }
    }
}

private struct GutterComputeKey: Equatable {
    let reviewID: String
    let status: ReviewStatus
    let completedAt: Date?
    let issueCount: Int
    let fileCount: Int
}

struct CodeDiffView: View {
    let meta: ReviewMetadata
    let repo: Repository
    let parsed: ParsedReview?
    let viewModel: CodeDiffViewModel
    @Binding var pendingIssueFocus: IssueRef?

    @Environment(AppState.self) private var appState
    @Environment(ReviewStore.self) private var store

    @State private var scrollRequest: String?
    @State private var scrollRequestNonce = UUID()
    @State private var isScrollReaderReady = false
    @State private var gutterIndicators: [String: [GutterIndicator]] = [:]

    private var loadKey: CodeDiffLoadKey { CodeDiffLoadKey(metadata: meta) }

    private var issueNavigationItems: [IssueNavigationItem] {
        IssueNavigator.items(files: viewModel.entries, issues: parsed?.issues ?? [])
    }

    private var gutterComputeKey: GutterComputeKey {
        GutterComputeKey(
            reviewID: meta.id,
            status: meta.status,
            completedAt: meta.completedAt,
            issueCount: parsed?.issues.count ?? 0,
            fileCount: viewModel.entries.count
        )
    }

    var body: some View {
        Group {
            if viewModel.isLoading && viewModel.entries.isEmpty {
                VStack(spacing: 16) {
                    ProgressView()
                        .controlSize(.large)
                    Text("Loading code changes…")
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if viewModel.entries.isEmpty {
                emptyDiffState
            } else {
                diffContent
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(nsColor: .windowBackgroundColor))
        .task(id: loadKey) {
            let url = store.reviewDirectory(for: meta.repoSlug, reviewID: meta.id)
                .appendingPathComponent("diff.patch")
            await viewModel.loadIfNeeded(key: loadKey, diffURL: url)
            resolvePendingFocus()
            resolvePendingIssueFocus()
        }
        .onChange(of: appState.pendingFileFocus?.id) { resolvePendingFocus() }
        .onChange(of: pendingIssueFocus?.scrollAnchor) { resolvePendingIssueFocus() }
        .onChange(of: meta.id) {
            viewModel.resetForReviewChange()
            scrollRequest = nil
            scrollRequestNonce = UUID()
            isScrollReaderReady = false
            gutterIndicators = [:]
            pendingIssueFocus = nil
        }
        .task(id: gutterComputeKey) {
            let issues = parsed?.issues ?? []
            let files = viewModel.entries
            gutterIndicators = IssueGutterMapper.map(files: files, issues: issues)
            resolvePendingIssueFocus()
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
                files: viewModel.entries.map(\.file),
                selectedFileID: viewModel.selectedFileID,
                onSelectFile: requestFileScroll
            )
            .frame(minWidth: 180, idealWidth: 220, maxWidth: 320)

            ScrollViewReader { proxy in
                ScrollView(.vertical) {
                    VStack(spacing: 0) {
                        ForEach(viewModel.entries) { entry in
                            VStack(spacing: 0) {
                                DiffFileHeaderView(file: entry.file)
                                SelectableDiffFileView(
                                    renderData: entry.renderData,
                                    leftIndicators: gutterIndicators[entry.id]?.filter { $0.side == .left } ?? [],
                                    rightIndicators: gutterIndicators[entry.id]?.filter { $0.side == .right } ?? [],
                                    issueAnchors: issueNavigationItems.filter { $0.fileID == entry.id },
                                    onOpenInSummary: { ref in
                                        appState.pendingIssueFocus = ref
                                        appState.selectedTab = .summary
                                    }
                                )
                            }
                            .id(entry.id)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .topLeading)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .onAppear {
                    isScrollReaderReady = true
                    resolvePendingFocus()
                    resolvePendingIssueFocus()
                }
                .onDisappear {
                    isScrollReaderReady = false
                }
                .task(id: scrollRequestNonce) {
                    guard let targetID = scrollRequest else { return }
                    await Task.yield()
                    guard !Task.isCancelled, scrollRequest == targetID else { return }
                    withAnimation(.easeInOut(duration: 0.2)) {
                        proxy.scrollTo(targetID, anchor: .top)
                    }
                }
            }
        }
    }

    private func requestFileScroll(to targetID: String) {
        requestScroll(to: targetID, selectedFileID: targetID)
    }

    private func requestScroll(to targetID: String, selectedFileID: String) {
        viewModel.selectFile(selectedFileID)
        scrollRequest = targetID
        scrollRequestNonce = UUID()
    }

    private func resolvePendingFocus() {
        guard
            isScrollReaderReady,
            !viewModel.isLoading,
            let ref = appState.pendingFileFocus,
            !viewModel.entries.isEmpty
        else { return }
        let wanted = Self.normalizePath(ref.path)
        guard let match = viewModel.entries.first(where: { Self.normalizePath($0.file.path) == wanted }) else {
            return
        }
        requestScroll(to: match.id, selectedFileID: match.id)
        appState.pendingFileFocus = nil
    }

    private func resolvePendingIssueFocus() {
        guard
            isScrollReaderReady,
            !viewModel.isLoading,
            let ref = pendingIssueFocus,
            !viewModel.entries.isEmpty
        else { return }
        guard let item = issueNavigationItems.first(where: { $0.ref == ref }) else {
            pendingIssueFocus = nil
            return
        }
        requestScroll(to: item.ref.scrollAnchor, selectedFileID: item.fileID)
        pendingIssueFocus = nil
    }

    static func normalizePath(_ raw: String) -> String {
        var path = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if path.hasPrefix("`"), path.hasSuffix("`"), path.count >= 2 {
            path.removeFirst()
            path.removeLast()
        }
        if path.hasPrefix("./") { path.removeFirst(2) }
        if path.hasPrefix("a/") || path.hasPrefix("b/") { path.removeFirst(2) }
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
