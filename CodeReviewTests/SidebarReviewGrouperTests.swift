import Foundation
import Testing

@testable import CodeReview

@Suite("SidebarReviewGrouper")
struct SidebarReviewGrouperTests {

    private func makeMeta(scope: ReviewScope, tool: String = "claude", id: String? = nil) -> ReviewMetadata {
        ReviewMetadata(
            id: id ?? ReviewMetadata.makeID(),
            repositoryName: "MyApp",
            repositoryPath: "/dev/myapp",
            scope: scope,
            aiTool: tool,
            status: .pending,
            createdAt: Date(),
            completedAt: nil
        )
    }

    private func branch(_ head: String, _ base: String = "main") -> ReviewScope {
        .branch(head: head, base: base)
    }

    @Test func groupingPlacesEachScopeInItsOwnGroup() {
        let metaA = makeMeta(scope: branch("feature-a"))
        let metaB = makeMeta(scope: branch("feature-b"))

        let groups = SidebarReviewGrouper.group([metaA, metaB])

        #expect(groups.count == 2)
        #expect(groups[0].scope == branch("feature-a"))
        #expect(groups[1].scope == branch("feature-b"))
    }

    @Test func groupingPreservesInputOrderAcrossGroups() {
        let metaA1 = makeMeta(scope: branch("feature-a"))
        let metaB1 = makeMeta(scope: branch("feature-b"))
        let metaA2 = makeMeta(scope: branch("feature-a"))

        let groups = SidebarReviewGrouper.group([metaA1, metaB1, metaA2])

        #expect(groups.count == 2)
        #expect(groups[0].scope == branch("feature-a"))
        #expect(groups[0].reviews.count == 2)
        #expect(groups[1].scope == branch("feature-b"))
        #expect(groups[1].reviews.count == 1)
    }

    @Test func groupingPreservesWithinGroupOrder() {
        let first = makeMeta(scope: branch("feature-a"), id: "id-first")
        let second = makeMeta(scope: branch("feature-a"), id: "id-second")

        let groups = SidebarReviewGrouper.group([first, second])

        #expect(groups.count == 1)
        #expect(groups[0].reviews[0].id == "id-first")
        #expect(groups[0].reviews[1].id == "id-second")
    }

    @Test func groupingHandlesGithubPRScope() {
        let pr1 = makeMeta(scope: .githubPR(url: "https://github.com/o/r/pull/1", number: 1, repo: "o/r"))
        let pr2 = makeMeta(scope: .githubPR(url: "https://github.com/o/r/pull/2", number: 2, repo: "o/r"))
        let pr1b = makeMeta(scope: .githubPR(url: "https://github.com/o/r/pull/1", number: 1, repo: "o/r"))

        let groups = SidebarReviewGrouper.group([pr1, pr2, pr1b])

        #expect(groups.count == 2)
        #expect(groups[0].reviews.count == 2)
        #expect(groups[1].reviews.count == 1)
    }

    @Test func groupingHandlesEmptyInput() {
        let groups = SidebarReviewGrouper.group([])
        #expect(groups.isEmpty)
    }

    @Test func groupingHandlesSingleReview() {
        let meta = makeMeta(scope: branch("feature-a"))
        let groups = SidebarReviewGrouper.group([meta])
        #expect(groups.count == 1)
        #expect(groups[0].reviews.count == 1)
    }
}
