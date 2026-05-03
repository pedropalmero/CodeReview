import Foundation
import Testing

@testable import CodeReview

@Suite("Summary copy text helpers")
struct SummaryCopyTextTests {

    @Test func reviewIssueCopyTextIncludesSeverityTitleFileLineAndBody() {
        let issue = ReviewIssue(
            title: "Force unwrap may crash",
            severity: .high,
            body: "The value can be nil at runtime.",
            file: "Sources/App.swift",
            line: 12
        )
        #expect(
            issue.copyText == """
                [High] Force unwrap may crash
                File: Sources/App.swift:12

                The value can be nil at runtime.
                """
        )
    }

    @Test func reviewIssueCopyTextOmitsFileWhenMissing() {
        let issue = ReviewIssue(
            title: "Doc style",
            severity: .suggestion,
            body: "Use full sentences."
        )
        #expect(
            issue.copyText == """
                [Suggestion] Doc style

                Use full sentences.
                """
        )
    }

    @Test func reviewIssueCopyTextOmitsLineWhenMissing() {
        let issue = ReviewIssue(
            title: "Missing import",
            severity: .medium,
            body: "",
            file: "Sources/App.swift",
            line: nil
        )
        #expect(
            issue.copyText == """
                [Medium] Missing import
                File: Sources/App.swift
                """
        )
    }

    @Test func reviewIssueFileLineCopyTextHandlesAllVariants() {
        let none = ReviewIssue(title: "x", severity: .low, body: "")
        let pathOnly = ReviewIssue(title: "x", severity: .low, body: "", file: "a/b.swift")
        let pathLine = ReviewIssue(title: "x", severity: .low, body: "", file: "a/b.swift", line: 5)
        #expect(none.fileLineCopyText == nil)
        #expect(pathOnly.fileLineCopyText == "a/b.swift")
        #expect(pathLine.fileLineCopyText == "a/b.swift:5")
    }

    @Test func parsedReviewSectionCopyTextsFormatBullets() {
        let parsed = ParsedReview(
            summary: "Looks good overall.",
            strengths: ["Clean code", "Good tests"],
            issues: [],
            recommendations: ["Add docs", "Run profiler"]
        )
        #expect(parsed.summarySectionCopyText == "Looks good overall.")
        #expect(parsed.strengthsCopyText == "• Clean code\n• Good tests")
        #expect(parsed.recommendationsCopyText == "• Add docs\n• Run profiler")
    }

    @Test func parsedReviewIssuesCopyTextSeparatesEntriesWithDivider() {
        let parsed = ParsedReview(
            summary: "",
            strengths: [],
            issues: [
                ReviewIssue(
                    title: "First", severity: .blocking, body: "boom", file: "a.swift", line: 1
                ),
                ReviewIssue(title: "Second", severity: .low, body: "")
            ],
            recommendations: []
        )
        #expect(
            parsed.issuesCopyText == """
                [Blocking] First
                File: a.swift:1

                boom

                ---

                [Low] Second
                """
        )
    }

    @Test func parsedReviewEmptySectionsProduceEmptyStrings() {
        let parsed = ParsedReview(summary: "", strengths: [], issues: [], recommendations: [])
        #expect(parsed.summarySectionCopyText.isEmpty)
        #expect(parsed.strengthsCopyText.isEmpty)
        #expect(parsed.recommendationsCopyText.isEmpty)
        #expect(parsed.issuesCopyText.isEmpty)
    }

    @Test func reviewIssueCopyTextWithOnlyTitleHasNoExtraLines() {
        let issue = ReviewIssue(title: "TODO follow-up", severity: .low, body: "")
        #expect(issue.copyText == "[Low] TODO follow-up")
    }

    @Test func reviewIssueCopyTextPreservesMultilineBody() {
        let issue = ReviewIssue(
            title: "Race condition",
            severity: .blocking,
            body: "Step 1: enter critical section.\nStep 2: mutate shared state.",
            file: "Sources/Sync.swift",
            line: 42
        )
        #expect(
            issue.copyText == """
                [Blocking] Race condition
                File: Sources/Sync.swift:42

                Step 1: enter critical section.
                Step 2: mutate shared state.
                """
        )
    }

    @Test func reviewIssueCopyTextWithFileButNoBody() {
        let issue = ReviewIssue(
            title: "Stale TODO",
            severity: .suggestion,
            body: "",
            file: "README.md",
            line: 5
        )
        #expect(
            issue.copyText == """
                [Suggestion] Stale TODO
                File: README.md:5
                """
        )
    }

    @Test func parsedReviewIssuesCopyTextSingleIssueHasNoSeparator() {
        let parsed = ParsedReview(
            summary: "",
            strengths: [],
            issues: [
                ReviewIssue(title: "Lone", severity: .medium, body: "Just one")
            ],
            recommendations: []
        )
        #expect(
            parsed.issuesCopyText == """
                [Medium] Lone

                Just one
                """
        )
        #expect(!parsed.issuesCopyText.contains("---"))
    }

    @Test func parsedReviewSingleItemListsHaveOneBullet() {
        let parsed = ParsedReview(
            summary: "",
            strengths: ["Tight scope"],
            issues: [],
            recommendations: ["Ship it"]
        )
        #expect(parsed.strengthsCopyText == "• Tight scope")
        #expect(parsed.recommendationsCopyText == "• Ship it")
    }

    @Test func parsedReviewListsPreserveInlineMarkdownVerbatim() {
        let parsed = ParsedReview(
            summary: "",
            strengths: ["Uses **typed** errors"],
            issues: [],
            recommendations: ["Add `swiftlint` rule"]
        )
        #expect(parsed.strengthsCopyText == "• Uses **typed** errors")
        #expect(parsed.recommendationsCopyText == "• Add `swiftlint` rule")
    }

    @Test func parsedReviewIssuesCopyTextOrderMatchesIssuesArray() {
        let parsed = ParsedReview(
            summary: "",
            strengths: [],
            issues: [
                ReviewIssue(title: "Low first", severity: .low, body: ""),
                ReviewIssue(title: "Blocking second", severity: .blocking, body: "")
            ],
            recommendations: []
        )
        let lines = parsed.issuesCopyText.components(separatedBy: "\n")
        #expect(lines.first == "[Low] Low first")
        #expect(lines.last == "[Blocking] Blocking second")
    }
}
