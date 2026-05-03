import AppKit
import SwiftUI

struct SidebarView: View {
    @Environment(AppState.self) private var appState
    @Environment(ReviewStore.self) private var store
    @State private var showAddRepository = false
    @State private var repoForNewReview: Repository?
    @State private var reviewPendingDeletion: (meta: ReviewMetadata, repo: Repository)?

    var body: some View {
        @Bindable var appState = appState
        List(selection: $appState.selectedReviewID) {
            ForEach(store.repositories) { repo in
                Section {
                    repoSection(for: repo)
                } header: {
                    RepositoryHeader(repo: repo, onNewReview: { repoForNewReview = repo })
                }
            }
        }
        .listStyle(.sidebar)
        .navigationTitle("Code Review")
        .confirmationDialog(
            "Delete Review?",
            isPresented: Binding(
                get: { reviewPendingDeletion != nil },
                set: { if !$0 { reviewPendingDeletion = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("Delete", role: .destructive) {
                if let (meta, repo) = reviewPendingDeletion {
                    executeDelete(meta, in: repo)
                }
            }
        } message: {
            Text("This cannot be undone.")
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    showAddRepository = true
                } label: {
                    Label("Add Repository", systemImage: "folder.badge.plus")
                }
                .help("Add a repository")
            }
        }
        .sheet(isPresented: $showAddRepository) {
            AddRepositorySheet()
                .environment(store)
        }
        .sheet(item: $repoForNewReview) { repo in
            NewReviewSheet(
                repo: repo,
                onCancel: { repoForNewReview = nil },
                onCreated: { newID in
                    appState.selectedReviewID = newID
                    repoForNewReview = nil
                }
            )
            .environment(store)
            .environment(appState)
            .environment(appState.settings)
        }
    }

    @ViewBuilder
    private func repoSection(for repo: Repository) -> some View {
        let groups = SidebarReviewGrouper.group(store.reviewsByRepo[repo.id] ?? [])
        ForEach(groups) { group in
            if group.reviews.count == 1, let only = group.reviews.first {
                ReviewRow(meta: only)
                    .tag(only.id)
                    .contextMenu { deleteButton(for: only, in: repo) }
            } else {
                ScopeDisclosure(group: group, onDelete: { meta in reviewPendingDeletion = (meta, repo) })
            }
        }
        Button {
            repoForNewReview = repo
        } label: {
            Label("New Review", systemImage: "plus")
                .font(.subheadline)
                .foregroundStyle(Color.accentColor)
        }
        .buttonStyle(.plain)
        .padding(.vertical, 2)
    }

    @ViewBuilder
    private func deleteButton(for meta: ReviewMetadata, in repo: Repository) -> some View {
        Button(role: .destructive) {
            reviewPendingDeletion = (meta, repo)
        } label: {
            Label("Delete Review", systemImage: "trash")
        }
        .disabled(appState.reviewRunner.runningIDs.contains(meta.id))
    }

    private func executeDelete(_ meta: ReviewMetadata, in repo: Repository) {
        if appState.selectedReviewID == meta.id {
            appState.selectedReviewID = nil
        }
        try? store.deleteReview(meta, for: repo)
    }
}

// MARK: - Repository header

struct RepositoryHeader: View {
    @Environment(ReviewStore.self) private var store
    let repo: Repository
    let onNewReview: () -> Void

    var body: some View {
        HStack {
            Image(systemName: "folder.fill")
                .foregroundStyle(Color.accentColor)
            Text(repo.name)
                .font(.headline)
            Spacer()
            Menu {
                Button {
                    onNewReview()
                } label: {
                    Label("New Review", systemImage: "plus")
                }
                Divider()
                Button(role: .destructive) {
                    store.removeRepository(repo)
                } label: {
                    Label("Remove Repository", systemImage: "trash")
                }
            } label: {
                Image(systemName: "ellipsis.circle")
                    .foregroundStyle(.secondary)
            }
            .menuStyle(.borderlessButton)
            .frame(width: 20)
        }
    }
}

// MARK: - Review row

struct ReviewRow: View {
    let meta: ReviewMetadata

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 6) {
                AIToolBadge(tool: meta.aiTool)
                Spacer()
                StatusBadge(status: meta.status)
            }
            Text(meta.scopeDescription)
                .font(.subheadline)
                .lineLimit(1)
            Text(meta.createdAt, style: .relative)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 2)
    }
}

struct AIToolBadge: View {
    let tool: String

    var body: some View {
        Text(tool.capitalized)
            .font(.caption.bold())
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Color.accentColor.opacity(0.12))
            .foregroundStyle(Color.accentColor)
            .clipShape(RoundedRectangle(cornerRadius: 4))
    }
}

struct StatusBadge: View {
    let status: ReviewStatus

    var body: some View {
        Text(status.rawValue.capitalized)
            .font(.caption2)
            .padding(.horizontal, 5)
            .padding(.vertical, 1)
            .background(status.color.opacity(0.15))
            .foregroundStyle(status.color)
            .clipShape(Capsule())
    }
}

// MARK: - Review grouping

struct ReviewGroup: Identifiable {
    let scope: ReviewScope
    let reviews: [ReviewMetadata]

    var id: ReviewScope { scope }
    var newestDate: Date { reviews.first?.createdAt ?? .distantPast }

    var scopeDescription: String {
        switch scope {
        case .branch(let head, let base): return "\(head) → \(base)"
        case .githubPR(_, let number, let repo): return "\(repo) #\(number)"
        }
    }
}

enum SidebarReviewGrouper {
    static func group(_ reviews: [ReviewMetadata]) -> [ReviewGroup] {
        var order: [ReviewScope] = []
        var bucket: [ReviewScope: [ReviewMetadata]] = [:]
        for review in reviews {
            if bucket[review.scope] == nil { order.append(review.scope) }
            bucket[review.scope, default: []].append(review)
        }
        return order.map { ReviewGroup(scope: $0, reviews: bucket[$0] ?? []) }
    }
}

private struct ScopeDisclosure: View {
    @Environment(AppState.self) private var appState
    let group: ReviewGroup
    let onDelete: (ReviewMetadata) -> Void
    @State private var isExpanded = true

    var body: some View {
        DisclosureGroup(isExpanded: $isExpanded) {
            ForEach(group.reviews) { meta in
                ReviewRow(meta: meta)
                    .tag(meta.id)
                    .contextMenu {
                        Button(role: .destructive) {
                            onDelete(meta)
                        } label: {
                            Label("Delete Review", systemImage: "trash")
                        }
                        .disabled(appState.reviewRunner.runningIDs.contains(meta.id))
                    }
            }
        } label: {
            ScopeGroupHeader(group: group)
        }
    }
}

private struct ScopeGroupHeader: View {
    let group: ReviewGroup

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 6) {
                Text(group.scopeDescription)
                    .font(.subheadline.weight(.medium))
                    .lineLimit(1)
                Spacer(minLength: 4)
                Text("\(group.reviews.count)")
                    .font(.caption.bold())
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.secondary.opacity(0.15))
                    .clipShape(Capsule())
            }
            Text(group.newestDate, style: .relative)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 2)
    }
}

// MARK: - Add repository sheet

struct AddRepositorySheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(ReviewStore.self) private var store
    @State private var repoPath = ""
    @State private var baseBranch = "main"
    @State private var errorMessage: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Add Repository")
                .font(.title2.bold())

            VStack(alignment: .leading, spacing: 8) {
                Text("Path").font(.headline)
                HStack {
                    TextField("/path/to/your/repo", text: $repoPath)
                        .textFieldStyle(.roundedBorder)
                    Button("Browse…") {
                        browseForDirectory()
                    }
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Default base branch").font(.headline)
                TextField("main", text: $baseBranch)
                    .textFieldStyle(.roundedBorder)
                    .frame(maxWidth: 160)
            }

            if let error = errorMessage {
                Label(error, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.red)
                    .font(.caption)
            }

            Spacer()

            HStack {
                Spacer()
                Button("Cancel") { dismiss() }
                    .keyboardShortcut(.escape)
                Button("Add Repository") { addRepository() }
                    .keyboardShortcut(.return)
                    .buttonStyle(.borderedProminent)
                    .disabled(repoPath.isEmpty)
            }
        }
        .padding(24)
        .frame(minWidth: 460, minHeight: 260)
    }

    private func browseForDirectory() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.title = "Select Repository"
        panel.prompt = "Add"
        if panel.runModal() == .OK, let url = panel.url {
            repoPath = url.path
        }
    }

    private func addRepository() {
        let trimmed = repoPath.trimmingCharacters(in: .whitespacesAndNewlines)
        let url = URL(fileURLWithPath: trimmed)
        guard FileManager.default.fileExists(atPath: url.appendingPathComponent(".git").path) else {
            errorMessage = "Not a valid git repository (no .git directory found)"
            return
        }
        let name = url.lastPathComponent
        let branch = baseBranch.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "main" : baseBranch
        store.addRepository(Repository(name: name, path: trimmed, defaultBaseBranch: branch))
        dismiss()
    }
}

// MARK: - Model display helpers

extension ReviewMetadata {
    var scopeDescription: String {
        switch scope {
        case .branch(let head, let base): return "\(head) → \(base)"
        case .githubPR(_, let number, let repo): return "\(repo) #\(number)"
        }
    }
}

extension ReviewStatus {
    var color: Color {
        switch self {
        case .completed: return .green
        case .running: return .blue
        case .failed: return .red
        case .pending: return .secondary
        }
    }
}
