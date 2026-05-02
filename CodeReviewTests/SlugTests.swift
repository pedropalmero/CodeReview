import Foundation
import Testing

@testable import CodeReview

@Suite("Slug helpers")
struct SlugTests {

    @Test func repositorySlugLowercasesAndJoinsWithHyphens() {
        let repo = Repository(name: "My Cool Project", path: "/tmp/repo")
        #expect(repo.slug == "my-cool-project")
    }

    @Test func repositorySlugStripsConsecutivePunctuation() {
        let repo = Repository(name: "foo--bar", path: "/tmp/repo")
        #expect(repo.slug == "foo-bar")
    }

    @Test func repositorySlugHandlesUnicodeNonAlphanumerics() {
        let repo = Repository(name: "café résumé", path: "/tmp/repo")
        #expect(!repo.slug.isEmpty)
        #expect(repo.slug == repo.slug.lowercased())
    }

    @Test func repositorySlugHandlesEmptyName() {
        let repo = Repository(name: "", path: "/tmp/repo")
        #expect(repo.slug.isEmpty)
    }

    @Test func repositorySlugStripsLeadingAndTrailingPunctuation() {
        let repo = Repository(name: "---my-repo---", path: "/tmp/repo")
        #expect(!repo.slug.hasPrefix("-"))
        #expect(!repo.slug.hasSuffix("-"))
    }

    @Test func reviewMetadataRepoSlugMirrorsRepositorySlug() {
        let repo = Repository(name: "My Repo", path: "/tmp/repo")
        let meta = ReviewMetadata(
            id: "review-20240101-000000-aabbcc",
            repositoryName: repo.name,
            repositoryPath: repo.path,
            scope: .branch(head: "feature", base: "main"),
            aiTool: "claude",
            status: .pending,
            createdAt: Date(),
            completedAt: nil
        )
        #expect(meta.repoSlug == repo.slug)
    }
}
