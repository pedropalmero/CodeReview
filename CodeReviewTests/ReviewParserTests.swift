import Foundation
import Testing

@testable import CodeReview

@Suite("ReviewParser")
struct ReviewParserTests {

    @Test func parsesWellFormedReview() {
        let raw = Fixtures.review("well_formed")
        let parsed = ReviewParser.parse(raw)
        #expect(!parsed.summary.isEmpty)
        #expect(parsed.strengths.count >= 3)
        #expect(parsed.issues.count == 2)
        #expect(parsed.recommendations.count >= 2)
    }

    @Test func parsesIssueWithFileAndLine() {
        let raw = Fixtures.review("well_formed")
        let parsed = ReviewParser.parse(raw)
        let issue = parsed.issues.first
        #expect(issue?.file == "src/auth/middleware.ts")
        #expect(issue?.line == 42)
    }

    @Test func parsesIssueWithFileNoLine() {
        let raw = """
            ### Summary
            A test.

            ### Issues

            #### Issue 1: No line number
            **File**: src/config.ts
            **Severity**: low
            No line specified.

            ### Recommendations
            - Fix it
            """
        let parsed = ReviewParser.parse(raw)
        #expect(parsed.issues.first?.file == "src/config.ts")
        #expect(parsed.issues.first?.line == nil)
    }

    @Test func defaultsSeverityToMediumWhenMissing() {
        let raw = Fixtures.review("missing_severity")
        let parsed = ReviewParser.parse(raw)
        #expect(parsed.issues.first?.severity == .medium)
    }

    @Test func parsesAllIssueSeveritiesCaseInsensitive() {
        let raw = Fixtures.review("all_severities")
        let parsed = ReviewParser.parse(raw)
        let severities = parsed.issues.map(\.severity)
        #expect(severities.contains(.blocking))
        #expect(severities.contains(.high))
        #expect(severities.contains(.medium))
        #expect(severities.contains(.low))
        #expect(severities.contains(.suggestion))
    }

    @Test func returnsEmptySectionsForUnstructuredOutput() {
        let raw = Fixtures.review("unstructured")
        let parsed = ReviewParser.parse(raw)
        #expect(parsed.summary.isEmpty)
        #expect(parsed.strengths.isEmpty)
        #expect(parsed.issues.isEmpty)
        #expect(parsed.recommendations.isEmpty)
    }

    @Test func parsesNoIssuesSectionGracefully() {
        let raw = Fixtures.review("no_issues")
        let parsed = ReviewParser.parse(raw)
        #expect(!parsed.summary.isEmpty)
        #expect(!parsed.strengths.isEmpty)
        #expect(parsed.issues.isEmpty)
        #expect(!parsed.recommendations.isEmpty)
    }

    @Test func issueBodyDoesNotContainFileOrSeverityLines() {
        let raw = Fixtures.review("well_formed")
        let parsed = ReviewParser.parse(raw)
        let issue = parsed.issues.first
        let body = issue?.body ?? ""
        #expect(!body.contains("**File**"))
        #expect(!body.contains("**Severity**"))
    }

    @Test func parseIsStableOnEmptyInput() {
        let parsed = ReviewParser.parse("")
        #expect(parsed.summary.isEmpty)
        #expect(parsed.strengths.isEmpty)
        #expect(parsed.issues.isEmpty)
        #expect(parsed.recommendations.isEmpty)
    }

    @Test func fullSummaryTextIsEmptyForEmptyReview() {
        let parsed = ReviewParser.parse("")
        #expect(parsed.fullSummaryText.isEmpty)
    }

    @Test func fullSummaryTextIncludesAllSections() {
        let raw = Fixtures.review("well_formed")
        let parsed = ReviewParser.parse(raw)
        let text = parsed.fullSummaryText
        #expect(text.contains("## Summary"))
        #expect(text.contains("## Strengths"))
        #expect(text.contains("## Issues"))
        #expect(text.contains("## Recommendations"))
        #expect(text.contains("[High] Timing vulnerability"))
        #expect(text.contains("File: src/auth/middleware.ts, Line: 42"))
        #expect(text.contains("[Medium] Missing input validation"))
        #expect(text.contains("File: src/auth/validate.ts, Line: 15"))
    }

    @Test func fullSummaryTextOmitsFileLineWhenLineIsNil() {
        let raw = """
            ### Summary
            A test.

            ### Issues

            #### Issue 1: No line number
            **File**: src/config.ts
            **Severity**: low
            No line specified.
            """
        let parsed = ReviewParser.parse(raw)
        let text = parsed.fullSummaryText
        #expect(text.contains("File: src/config.ts)"))
        #expect(!text.contains("Line:"))
    }
}
