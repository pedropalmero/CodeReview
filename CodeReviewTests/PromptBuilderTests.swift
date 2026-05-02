import Foundation
import Testing

@testable import CodeReview

@Suite("PromptBuilder")
struct PromptBuilderTests {

    private let branchMeta = ReviewMetadata(
        id: "review-20240101-120000-abc123",
        repositoryName: "MyApp",
        repositoryPath: "/Users/dev/myapp",
        scope: .branch(head: "feature/auth", base: "main"),
        aiTool: "claude",
        status: .pending,
        createdAt: Date(),
        completedAt: nil
    )

    private let prMeta = ReviewMetadata(
        id: "review-20240101-120000-def456",
        repositoryName: "MyApp",
        repositoryPath: "/Users/dev/myapp",
        scope: .githubPR(url: "https://github.com/acme/myapp/pull/42", number: 42, repo: "acme/myapp"),
        aiTool: "claude",
        status: .pending,
        createdAt: Date(),
        completedAt: nil
    )

    @Test func buildIncludesProjectName() {
        let prompt = PromptBuilder.build(metadata: branchMeta, diff: "--- a/foo", projectGuidelines: nil)
        #expect(prompt.contains("MyApp"))
    }

    @Test func buildIncludesScopeBranch() {
        let prompt = PromptBuilder.build(metadata: branchMeta, diff: "", projectGuidelines: nil)
        #expect(prompt.contains("feature/auth"))
        #expect(prompt.contains("main"))
    }

    @Test func buildIncludesScopePR() {
        let prompt = PromptBuilder.build(metadata: prMeta, diff: "", projectGuidelines: nil)
        #expect(prompt.contains("PR #42"))
        #expect(prompt.contains("https://github.com/acme/myapp/pull/42"))
    }

    @Test func buildEmbedsDiffInFencedBlock() {
        let diff = "--- a/foo.swift\n+++ b/foo.swift\n@@ -1 +1 @@\n+hello"
        let prompt = PromptBuilder.build(metadata: branchMeta, diff: diff, projectGuidelines: nil)
        #expect(prompt.contains("```diff\n\(diff)\n```"))
    }

    @Test func buildIncludesAllEightDimensions() {
        let prompt = PromptBuilder.build(metadata: branchMeta, diff: "", projectGuidelines: nil)
        #expect(prompt.contains("Functionality"))
        #expect(prompt.contains("Code Quality"))
        #expect(prompt.contains("Security"))
        #expect(prompt.contains("Performance"))
        #expect(prompt.contains("Tests"))
        #expect(prompt.contains("Error Handling"))
        #expect(prompt.contains("Regressions"))
        #expect(prompt.contains("Guidelines"))
    }

    @Test func buildIncludesProjectGuidelinesWhenProvided() {
        let prompt = PromptBuilder.build(
            metadata: branchMeta, diff: "",
            projectGuidelines: "Always use async/await."
        )
        #expect(prompt.contains("## PROJECT GUIDELINES"))
        #expect(prompt.contains("Always use async/await."))
    }

    @Test func buildOmitsGuidelinesSectionWhenNil() {
        let prompt = PromptBuilder.build(metadata: branchMeta, diff: "", projectGuidelines: nil)
        #expect(!prompt.contains("PROJECT GUIDELINES"))
    }

    @Test func buildIncludesOutputFormatSections() {
        let prompt = PromptBuilder.build(metadata: branchMeta, diff: "", projectGuidelines: nil)
        #expect(prompt.contains("### Summary"))
        #expect(prompt.contains("### Strengths"))
        #expect(prompt.contains("### Issues"))
        #expect(prompt.contains("### Recommendations"))
    }
}
