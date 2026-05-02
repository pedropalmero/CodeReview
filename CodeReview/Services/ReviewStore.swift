import Foundation
import Observation

@Observable
@MainActor
final class ReviewStore {
    var repositories: [Repository] = []
    var reviewsByRepo: [UUID: [ReviewMetadata]] = [:]

    let dataRoot: URL

    init(
        dataRoot: URL = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".code-review-data")
    ) {
        self.dataRoot = dataRoot
        bootstrap()
        loadRepositories()
    }

    // MARK: - Setup

    private func bootstrap() {
        let dirs = [
            dataRoot,
            dataRoot.appendingPathComponent("reviews")
        ]
        dirs.forEach { try? FileManager.default.createDirectory(at: $0, withIntermediateDirectories: true) }
    }

    private var repositoriesURL: URL {
        dataRoot.appendingPathComponent("repositories.json")
    }

    // MARK: - Repositories

    func loadRepositories() {
        guard
            let data = try? Data(contentsOf: repositoriesURL),
            let repos = try? JSONDecoder.isoDecoder.decode([Repository].self, from: data)
        else {
            repositories = []
            return
        }
        repositories = repos
        repos.forEach { loadReviewsMetadata(for: $0) }
    }

    func addRepository(_ repo: Repository) {
        guard !repositories.contains(where: { $0.path == repo.path }) else { return }
        repositories.append(repo)
        saveRepositories()
        loadReviewsMetadata(for: repo)
    }

    func removeRepository(_ repo: Repository) {
        repositories.removeAll { $0.id == repo.id }
        reviewsByRepo.removeValue(forKey: repo.id)
        saveRepositories()
    }

    private func saveRepositories() {
        guard let data = try? JSONEncoder.isoEncoder.encode(repositories) else { return }
        try? data.write(to: repositoriesURL, options: .atomic)
    }

    // MARK: - Reviews

    func reviewDirectory(for repoSlug: String, reviewID: String) -> URL {
        dataRoot
            .appendingPathComponent("reviews")
            .appendingPathComponent(repoSlug)
            .appendingPathComponent(reviewID)
    }

    func loadReviewsMetadata(for repo: Repository) {
        let repoDir =
            dataRoot
            .appendingPathComponent("reviews")
            .appendingPathComponent(repo.slug)

        guard
            let entries = try? FileManager.default.contentsOfDirectory(
                at: repoDir,
                includingPropertiesForKeys: [.isDirectoryKey],
                options: .skipsHiddenFiles
            )
        else {
            reviewsByRepo[repo.id] = []
            return
        }

        let metas: [ReviewMetadata] =
            entries
            .filter { (try? $0.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true }
            .compactMap { dir in
                let metaURL = dir.appendingPathComponent("review.json")
                guard
                    let data = try? Data(contentsOf: metaURL),
                    let meta = try? JSONDecoder.isoDecoder.decode(ReviewMetadata.self, from: data)
                else { return nil }
                return meta
            }
            .sorted { $0.createdAt > $1.createdAt }

        reviewsByRepo[repo.id] = metas
    }

    // MARK: - Review creation

    /// Creates a pending review on disk and registers it in memory.
    func createPendingReview(for repo: Repository, metadata: ReviewMetadata, diff: String) throws {
        let dir = reviewDirectory(for: repo.slug, reviewID: metadata.id)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)

        try JSONEncoder.isoEncoder.encode(metadata)
            .write(to: dir.appendingPathComponent("review.json"), options: .atomic)
        try Data(diff.utf8)
            .write(to: dir.appendingPathComponent("diff.patch"), options: .atomic)

        var reviews = reviewsByRepo[repo.id] ?? []
        reviews.insert(metadata, at: 0)
        reviewsByRepo[repo.id] = reviews

        if let idx = repositories.firstIndex(where: { $0.id == repo.id }) {
            repositories[idx].lastReviewDate = metadata.createdAt
            saveRepositories()
        }
    }

    /// Creates multiple pending reviews sharing a single diff snapshot.
    func createPendingReviews(for repo: Repository, metadatas: [ReviewMetadata], diff: String) throws {
        guard !metadatas.isEmpty else { return }
        let diffData = Data(diff.utf8)

        var written: [ReviewMetadata] = []
        var caughtError: Error?
        for meta in metadatas {
            let dir = reviewDirectory(for: repo.slug, reviewID: meta.id)
            do {
                try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
                try JSONEncoder.isoEncoder.encode(meta)
                    .write(to: dir.appendingPathComponent("review.json"), options: .atomic)
                try diffData.write(to: dir.appendingPathComponent("diff.patch"), options: .atomic)
                written.append(meta)
            } catch {
                caughtError = error
                break
            }
        }

        if !written.isEmpty {
            var reviews = reviewsByRepo[repo.id] ?? []
            for meta in written.reversed() { reviews.insert(meta, at: 0) }
            reviewsByRepo[repo.id] = reviews

            if let idx = repositories.firstIndex(where: { $0.id == repo.id }) {
                repositories[idx].lastReviewDate = written.map(\.createdAt).max()
                saveRepositories()
            }
        }

        if let err = caughtError { throw err }
    }

    func deleteReview(_ metadata: ReviewMetadata, for repo: Repository) throws {
        let dir = reviewDirectory(for: repo.slug, reviewID: metadata.id)
        if FileManager.default.fileExists(atPath: dir.path) {
            try FileManager.default.removeItem(at: dir)
        }
        if var reviews = reviewsByRepo[repo.id] {
            reviews.removeAll { $0.id == metadata.id }
            reviewsByRepo[repo.id] = reviews
        }
    }

    /// Updates metadata on disk and in memory (e.g. status change after AI run).
    func updateReviewMetadata(_ metadata: ReviewMetadata, for repo: Repository) throws {
        let dir = reviewDirectory(for: repo.slug, reviewID: metadata.id)
        try JSONEncoder.isoEncoder.encode(metadata)
            .write(to: dir.appendingPathComponent("review.json"), options: .atomic)

        if var reviews = reviewsByRepo[repo.id],
            let idx = reviews.firstIndex(where: { $0.id == metadata.id }) {
            reviews[idx] = metadata
            reviewsByRepo[repo.id] = reviews
        }
    }

    func saveReviewArtifacts(
        metadata: ReviewMetadata,
        prompt: String,
        rawOutput: String,
        parsed: ParsedReview?,
        diff: String
    ) throws {
        let dir = reviewDirectory(for: metadata.repoSlug, reviewID: metadata.id)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)

        try JSONEncoder.isoEncoder.encode(metadata)
            .write(to: dir.appendingPathComponent("review.json"), options: .atomic)
        try Data(prompt.utf8)
            .write(to: dir.appendingPathComponent("prompt.md"), options: .atomic)
        try Data(rawOutput.utf8)
            .write(to: dir.appendingPathComponent("raw_output.md"), options: .atomic)
        try Data(diff.utf8)
            .write(to: dir.appendingPathComponent("diff.patch"), options: .atomic)
        if let parsed {
            try JSONEncoder.isoEncoder.encode(parsed)
                .write(to: dir.appendingPathComponent("parsed.json"), options: .atomic)
        }
    }

    func loadParsedReview(for metadata: ReviewMetadata) -> ParsedReview? {
        let dir = reviewDirectory(for: metadata.repoSlug, reviewID: metadata.id)
        guard
            let data = try? Data(contentsOf: dir.appendingPathComponent("parsed.json")),
            let parsed = try? JSONDecoder.isoDecoder.decode(ParsedReview.self, from: data)
        else { return nil }
        return parsed
    }

    func reviews(for repo: Repository, matching scope: ReviewScope) -> [ReviewMetadata] {
        (reviewsByRepo[repo.id] ?? []).filter { $0.scope == scope }
    }

    func loadDiff(for metadata: ReviewMetadata) -> String? {
        let dir = reviewDirectory(for: metadata.repoSlug, reviewID: metadata.id)
        return try? String(contentsOf: dir.appendingPathComponent("diff.patch"), encoding: .utf8)
    }

    func loadRawOutput(for metadata: ReviewMetadata) -> String? {
        let dir = reviewDirectory(for: metadata.repoSlug, reviewID: metadata.id)
        return try? String(contentsOf: dir.appendingPathComponent("raw_output.md"), encoding: .utf8)
    }
}

// MARK: - Helpers

extension Repository {
    var slug: String {
        name.lowercased()
            .components(separatedBy: .alphanumerics.inverted)
            .filter { !$0.isEmpty }
            .joined(separator: "-")
    }
}

extension ReviewMetadata {
    var repoSlug: String {
        repositoryName.lowercased()
            .components(separatedBy: .alphanumerics.inverted)
            .filter { !$0.isEmpty }
            .joined(separator: "-")
    }
}

// MARK: - JSON codec helpers

extension JSONEncoder {
    static let isoEncoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return encoder
    }()
}

extension JSONDecoder {
    static let isoDecoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()
}
