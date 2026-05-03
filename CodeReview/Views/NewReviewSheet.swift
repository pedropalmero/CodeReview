import SwiftUI

struct NewReviewSheet: View {
    let repo: Repository
    let onCancel: () -> Void
    let onCreated: (String) -> Void
    @Environment(ReviewStore.self) private var store
    @Environment(ReviewRunner.self) private var runner
    @Environment(SettingsManager.self) private var settings

    @State private var branches: [GitBranch] = []
    @State private var headBranch = ""
    @State private var baseBranch = ""
    @State private var selectedTools: Set<String> = []
    @State private var isLoadingBranches = true
    @State private var isCreating = false
    @State private var loadError: String?
    @State private var createError: String?

    private var tools: [String] { ToolRegistry.tools.map(\.id) }

    private var existingReviewCountsByTool: [String: Int] {
        guard !headBranch.isEmpty, !baseBranch.isEmpty else { return [:] }
        let scope = ReviewScope.branch(head: headBranch, base: baseBranch)
        return Dictionary(grouping: store.reviews(for: repo, matching: scope), by: \.aiTool)
            .mapValues(\.count)
    }

    private var existingReviewsSummary: String {
        if selectedTools.isEmpty {
            let total = existingReviewCountsByTool.values.reduce(0, +)
            guard total > 0 else { return "" }
            return "\(total) existing review\(total == 1 ? "" : "s") for these branches."
        }
        let conflicts = tools.filter { selectedTools.contains($0) && (existingReviewCountsByTool[$0] ?? 0) > 0 }
        guard !conflicts.isEmpty else { return "" }
        let parts = conflicts.map { "\($0.capitalized) (\(existingReviewCountsByTool[$0, default: 0]))" }
        return "You already have reviews for these branches: \(parts.joined(separator: ", "))."
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Divider()
            if isLoadingBranches {
                loadingState
            } else if let error = loadError {
                errorState(message: error)
            } else {
                form
            }
        }
        .frame(minWidth: 480, minHeight: 340)
        .task { await loadBranches() }
    }

    // MARK: - Sub-views

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("New Review")
                    .font(.title2.bold())
                Text(repo.name)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(20)
    }

    private var loadingState: some View {
        VStack(spacing: 12) {
            ProgressView()
            Text("Loading branches…")
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding()
    }

    private func errorState(message: String) -> some View {
        VStack(spacing: 12) {
            Image(systemName: "exclamationmark.triangle")
                .font(.largeTitle)
                .foregroundStyle(.red)
            Text(message)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
            Button("Retry") { Task { await loadBranches() } }
                .buttonStyle(.borderedProminent)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding()
    }

    private var form: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    // Branch scope
                    VStack(alignment: .leading, spacing: 10) {
                        Label("Scope", systemImage: "arrow.triangle.branch")
                            .font(.headline)

                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Head (changes)").font(.caption).foregroundStyle(.secondary)
                                BranchPicker(selection: $headBranch, branches: branches)
                            }
                            Image(systemName: "arrow.right")
                                .foregroundStyle(.tertiary)
                                .padding(.top, 16)
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Base (target)").font(.caption).foregroundStyle(.secondary)
                                BranchPicker(selection: $baseBranch, branches: branches)
                            }
                        }

                        if !headBranch.isEmpty && !baseBranch.isEmpty && headBranch == baseBranch {
                            Label(
                                "Head and base branch are the same — the diff will be empty.",
                                systemImage: "exclamationmark.triangle"
                            )
                            .font(.caption)
                            .foregroundStyle(.orange)
                        }

                        if !existingReviewsSummary.isEmpty {
                            Label(existingReviewsSummary, systemImage: "info.circle")
                                .font(.caption)
                                .foregroundStyle(.orange)
                        }
                    }

                    Divider()

                    // AI tool
                    VStack(alignment: .leading, spacing: 10) {
                        Label("AI Tool", systemImage: "cpu")
                            .font(.headline)
                        HStack(spacing: 8) {
                            ForEach(tools, id: \.self) { tool in
                                ToolToggle(tool: tool, isSelected: selectedTools.contains(tool)) {
                                    if selectedTools.contains(tool) {
                                        selectedTools.remove(tool)
                                    } else {
                                        selectedTools.insert(tool)
                                    }
                                }
                            }
                        }
                    }

                    if let err = createError {
                        Label(err, systemImage: "xmark.circle")
                            .foregroundStyle(.red)
                            .font(.caption)
                    }
                }
                .padding(20)
            }

            Divider()
            footerButtons
        }
    }

    private var footerButtons: some View {
        HStack {
            Spacer()
            Button("Cancel") { onCancel() }
                .keyboardShortcut(.escape)
            Button {
                Task { await createReview() }
            } label: {
                if isCreating {
                    HStack(spacing: 6) {
                        ProgressView().scaleEffect(0.7)
                        Text(selectedTools.count > 1 ? "Creating \(selectedTools.count)…" : "Creating…")
                    }
                } else {
                    Text(selectedTools.count > 1 ? "Create \(selectedTools.count) Reviews" : "Create Review")
                }
            }
            .keyboardShortcut(.return)
            .buttonStyle(.borderedProminent)
            .disabled(isCreating || headBranch.isEmpty || baseBranch.isEmpty || selectedTools.isEmpty)
        }
        .padding(16)
    }

    // MARK: - Actions

    private func loadBranches() async {
        isLoadingBranches = true
        loadError = nil
        do {
            let service = GitService(runner: .process(repoPath: repo.path))
            async let branchList = service.localBranches()
            async let defaultBase = service.defaultRemoteBranch()
            let (loaded, detected) = try await (branchList, defaultBase)
            branches = loaded.sorted { ($0.isCurrent ? 0 : 1) < ($1.isCurrent ? 0 : 1) }
            headBranch = loaded.first(where: { $0.isCurrent })?.name ?? loaded.first?.name ?? ""
            baseBranch = loaded.contains(where: { $0.name == detected }) ? detected : (repo.defaultBaseBranch)
            if let canonical = ToolRegistry.canonicalToolID(preferred: settings.defaultAITool, available: tools) {
                selectedTools = [canonical]
            } else {
                selectedTools = []
            }
        } catch {
            loadError = "Could not read repository: \(error.localizedDescription)"
        }
        isLoadingBranches = false
    }

    private func createReview() async {
        isCreating = true
        createError = nil
        do {
            let service = GitService(runner: .process(repoPath: repo.path))
            let diffText = try await service.diff(head: headBranch, base: baseBranch)
            let now = Date()
            let orderedTools = tools.filter { selectedTools.contains($0) }
            let metas: [ReviewMetadata] = orderedTools.map { tool in
                ReviewMetadata(
                    id: ReviewMetadata.makeID(),
                    repositoryName: repo.name,
                    repositoryPath: repo.path,
                    scope: .branch(head: headBranch, base: baseBranch),
                    aiTool: tool,
                    status: .pending,
                    createdAt: now,
                    completedAt: nil
                )
            }
            try store.createPendingReviews(for: repo, metadatas: metas, diff: diffText)
            for meta in metas {
                Task { await runner.run(meta: meta, repo: repo) }
            }
            isCreating = false
            if let firstID = metas.first?.id {
                onCreated(firstID)
            }
        } catch {
            createError = error.localizedDescription
            isCreating = false
        }
    }
}

// MARK: - Branch picker

private struct BranchPicker: View {
    @Binding var selection: String
    let branches: [GitBranch]

    var body: some View {
        Menu {
            ForEach(branches) { branch in
                Button {
                    selection = branch.name
                } label: {
                    HStack {
                        Text(branch.name)
                        if branch.isCurrent {
                            Text("(current)").foregroundStyle(.secondary)
                        }
                    }
                }
            }
        } label: {
            HStack {
                Image(systemName: "arrow.triangle.branch")
                    .foregroundStyle(.secondary)
                Text(selection.isEmpty ? "Select branch" : selection)
                    .lineLimit(1)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Color(nsColor: .controlBackgroundColor))
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color(nsColor: .separatorColor), lineWidth: 1))
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
    }
}

// MARK: - Tool toggle button

private struct ToolToggle: View {
    let tool: String
    let isSelected: Bool
    let action: () -> Void

    @State private var isInstalled: Bool?

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: isSelected ? "checkmark.square.fill" : "square")
                    .foregroundStyle(isSelected ? Color.accentColor : Color.secondary)
                    .font(.subheadline)
                Text(tool.capitalized)
                    .font(.subheadline)
                if isInstalled == false {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(Color.orange)
                        .font(.caption)
                        .help("\(tool.capitalized) CLI not found in PATH")
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(isSelected ? Color.accentColor.opacity(0.15) : Color(nsColor: .controlBackgroundColor))
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .stroke(
                        isSelected ? Color.accentColor : Color(nsColor: .separatorColor),
                        lineWidth: isSelected ? 1.5 : 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .task(id: tool) {
            let installed = await Task.detached(priority: .utility) {
                Process.isInstalled(tool)
            }.value
            isInstalled = installed
        }
    }
}
