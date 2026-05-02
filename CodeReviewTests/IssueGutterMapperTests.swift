import Foundation
import Testing

@testable import CodeReview

@Suite("IssueGutterMapper") @MainActor
struct IssueGutterMapperTests {

    // MARK: - Helpers

    private func makeAlignedFile(path: String, rows: [AlignedRow], oldPath: String? = nil) -> AlignedFile {
        let file = DiffFile(path: path, oldPath: oldPath, status: .modified)
        let aligned = AlignedDiff(
            rows: rows,
            leftText: "",
            rightText: "",
            leftKinds: Array(repeating: nil, count: rows.count),
            rightKinds: Array(repeating: nil, count: rows.count)
        )
        let width = DiffRowMetrics.lineNumberWidth(for: rows)
        let renderData = DiffFileRenderData.make(from: aligned, lineNumberWidth: width)
        return AlignedFile(file: file, aligned: aligned, lineNumberWidth: width, renderData: renderData)
    }

    private func contextRow(oldLine: Int, newLine: Int) -> AlignedRow {
        AlignedRow(
            left: .content("ctx", lineNumber: oldLine),
            right: .content("ctx", lineNumber: newLine),
            isContext: true
        )
    }

    private func additionRow(newLine: Int) -> AlignedRow {
        AlignedRow(left: .padding, right: .content("add", lineNumber: newLine), isContext: false)
    }

    private func deletionRow(oldLine: Int) -> AlignedRow {
        AlignedRow(left: .content("del", lineNumber: oldLine), right: .padding, isContext: false)
    }

    private func modificationRow(oldLine: Int, newLine: Int) -> AlignedRow {
        AlignedRow(
            left: .content("old", lineNumber: oldLine),
            right: .content("new", lineNumber: newLine),
            isContext: false
        )
    }

    private func issue(
        file: String = "a.swift", line: Int = 1, title: String = "Issue", severity: IssueSeverity = .medium
    ) -> ReviewIssue {
        ReviewIssue(title: title, severity: severity, body: "body", file: file, line: line)
    }

    // MARK: - Tests

    @Test func mapsIssueToRightSideForNewFileLine() {
        let rows: [AlignedRow] = [
            contextRow(oldLine: 1, newLine: 1),
            contextRow(oldLine: 2, newLine: 2),
            contextRow(oldLine: 3, newLine: 3),
            additionRow(newLine: 4),
            additionRow(newLine: 5)
        ]
        let file = makeAlignedFile(path: "a.swift", rows: rows)
        let result = IssueGutterMapper.map(files: [file], issues: [issue(file: "a.swift", line: 5)])

        let indicators = result["a.swift"]
        #expect(indicators?.count == 1)
        #expect(indicators?.first?.rowIndex == 4)
        #expect(indicators?.first?.side == .right)
    }

    @Test func mapsIssueToLeftSideForDeletionOnlyLine() {
        let rows: [AlignedRow] = [
            contextRow(oldLine: 1, newLine: 1),
            deletionRow(oldLine: 2),
            contextRow(oldLine: 3, newLine: 2)
        ]
        let file = makeAlignedFile(path: "a.swift", rows: rows)
        let result = IssueGutterMapper.map(files: [file], issues: [issue(file: "a.swift", line: 2)])

        let indicators = result["a.swift"]
        #expect(indicators?.count == 1)
        #expect(indicators?.first?.rowIndex == 1)
        #expect(indicators?.first?.side == .left)
    }

    @Test func prefersRightSideOnContextRow() {
        let rows: [AlignedRow] = [contextRow(oldLine: 5, newLine: 5)]
        let file = makeAlignedFile(path: "a.swift", rows: rows)
        let result = IssueGutterMapper.map(files: [file], issues: [issue(file: "a.swift", line: 5)])

        #expect(result["a.swift"]?.first?.side == .right)
    }

    @Test func noIndicatorWhenLineOutsideHunk() {
        let rows: [AlignedRow] = [
            contextRow(oldLine: 1, newLine: 1),
            additionRow(newLine: 2)
        ]
        let file = makeAlignedFile(path: "a.swift", rows: rows)
        let result = IssueGutterMapper.map(files: [file], issues: [issue(file: "a.swift", line: 99)])

        #expect(result["a.swift"] == nil || result["a.swift"]?.isEmpty == true)
    }

    @Test func groupsMultipleIssuesOnSameRow() {
        let rows: [AlignedRow] = [additionRow(newLine: 3)]
        let file = makeAlignedFile(path: "a.swift", rows: rows)
        let issues: [ReviewIssue] = [
            ReviewIssue(title: "A", severity: .high, body: "", file: "a.swift", line: 3),
            ReviewIssue(title: "B", severity: .medium, body: "", file: "a.swift", line: 3),
            ReviewIssue(title: "C", severity: .low, body: "", file: "a.swift", line: 3)
        ]
        let result = IssueGutterMapper.map(files: [file], issues: issues)

        let indicators = result["a.swift"]
        #expect(indicators?.count == 1)
        #expect(indicators?.first?.items.count == 3)
    }

    @Test func normalizesPathsWithLeadingPrefixes() {
        let rows: [AlignedRow] = [contextRow(oldLine: 1, newLine: 1)]
        let file = makeAlignedFile(path: "src/foo.swift", rows: rows)

        let variations = ["a/src/foo.swift", "b/src/foo.swift", "./src/foo.swift", "`src/foo.swift`"]
        for raw in variations {
            let result = IssueGutterMapper.map(files: [file], issues: [issue(file: raw, line: 1)])
            #expect(result["src/foo.swift"]?.isEmpty == false, "expected match for '\(raw)'")
        }
    }

    @Test func matchesRenamedFileViaOldPath() {
        let rows: [AlignedRow] = [contextRow(oldLine: 1, newLine: 1)]
        let file = makeAlignedFile(path: "new.swift", rows: rows, oldPath: "old.swift")
        let result = IssueGutterMapper.map(files: [file], issues: [issue(file: "old.swift", line: 1)])

        #expect(result["new.swift"]?.isEmpty == false)
    }

    @Test func skipsIssuesWithoutFile() {
        let rows: [AlignedRow] = [contextRow(oldLine: 1, newLine: 1)]
        let file = makeAlignedFile(path: "a.swift", rows: rows)
        let noFile = ReviewIssue(title: "X", severity: .medium, body: "", file: nil, line: 1)
        let result = IssueGutterMapper.map(files: [file], issues: [noFile])

        #expect(result.isEmpty || result["a.swift"]?.isEmpty != false)
    }

    @Test func skipsIssuesWithoutLine() {
        let rows: [AlignedRow] = [contextRow(oldLine: 1, newLine: 1)]
        let file = makeAlignedFile(path: "a.swift", rows: rows)
        let noLine = ReviewIssue(title: "X", severity: .medium, body: "", file: "a.swift", line: nil)
        let result = IssueGutterMapper.map(files: [file], issues: [noLine])

        #expect(result.isEmpty || result["a.swift"]?.isEmpty != false)
    }

    @Test func navigationItemsUseDiffOrderAndSkipUnmappedIssues() {
        let firstFile = makeAlignedFile(
            path: "b.swift",
            rows: [
                contextRow(oldLine: 1, newLine: 1),
                additionRow(newLine: 2)
            ]
        )
        let secondFile = makeAlignedFile(path: "a.swift", rows: [contextRow(oldLine: 1, newLine: 1)])
        let issues = [
            issue(file: "a.swift", line: 1, title: "Second", severity: .blocking),
            ReviewIssue(title: "No file", severity: .high, body: "", file: nil, line: 1),
            issue(file: "b.swift", line: 2, title: "First", severity: .low),
            issue(file: "b.swift", line: 99, title: "Outside", severity: .medium)
        ]

        let items = IssueNavigator.items(files: [firstFile, secondFile], issues: issues)

        #expect(items.map { $0.issue.title } == ["First", "Second"])
        #expect(items.map(\.fileID) == ["b.swift", "a.swift"])
        #expect(items.map(\.rowIndex) == [1, 0])
    }

    @Test func navigationItemsPreserveParsedOrderForSameDiffRow() {
        let file = makeAlignedFile(path: "a.swift", rows: [additionRow(newLine: 3)])
        let issues = [
            issue(file: "a.swift", line: 3, title: "A"),
            issue(file: "a.swift", line: 3, title: "B"),
            issue(file: "a.swift", line: 3, title: "C")
        ]

        let items = IssueNavigator.items(files: [file], issues: issues)

        #expect(items.map { $0.issue.title } == ["A", "B", "C"])
        #expect(items.allSatisfy { $0.locationLabel == "a.swift:3" })
    }

    @Test func issueNavigatorWrapsNextAndPrevious() {
        let file = makeAlignedFile(
            path: "a.swift",
            rows: [
                additionRow(newLine: 1),
                additionRow(newLine: 2)
            ]
        )
        let items = IssueNavigator.items(
            files: [file],
            issues: [
                issue(file: "a.swift", line: 1, title: "First"),
                issue(file: "a.swift", line: 2, title: "Second")
            ]
        )

        #expect(IssueNavigator.nextItem(in: items, after: nil)?.issue.title == "First")
        #expect(IssueNavigator.nextItem(in: items, after: items[0].ref)?.issue.title == "Second")
        #expect(IssueNavigator.nextItem(in: items, after: items[1].ref)?.issue.title == "First")
        #expect(IssueNavigator.previousItem(in: items, before: nil)?.issue.title == "Second")
        #expect(IssueNavigator.previousItem(in: items, before: items[0].ref)?.issue.title == "Second")
    }

    @Test func issueNavigatorHandlesEmptyItems() {
        #expect(IssueNavigator.nextItem(in: [], after: nil) == nil)
        #expect(IssueNavigator.previousItem(in: [], before: nil) == nil)
    }

    @Test func issueNavigatorUsesFirstAndLastForUnknownRefs() {
        let file = makeAlignedFile(
            path: "a.swift",
            rows: [
                additionRow(newLine: 1),
                additionRow(newLine: 2)
            ]
        )
        let items = IssueNavigator.items(
            files: [file],
            issues: [
                issue(file: "a.swift", line: 1, title: "First"),
                issue(file: "a.swift", line: 2, title: "Second")
            ]
        )
        let unknown = IssueRef(file: "a.swift", line: 3, title: "Unknown", index: 99)

        #expect(IssueNavigator.nextItem(in: items, after: unknown)?.issue.title == "First")
        #expect(IssueNavigator.previousItem(in: items, before: unknown)?.issue.title == "Second")
    }

    @Test func navigationItemsIncludeDeletionSideIssues() {
        let file = makeAlignedFile(
            path: "a.swift",
            rows: [
                contextRow(oldLine: 1, newLine: 1),
                deletionRow(oldLine: 2)
            ]
        )

        let items = IssueNavigator.items(files: [file], issues: [issue(file: "a.swift", line: 2)])

        #expect(items.count == 1)
        #expect(items.first?.side == .left)
        #expect(items.first?.rowIndex == 1)
        #expect(items.first?.locationLabel == "a.swift:2")
    }

    @Test func navigationItemsMatchRenamedFileViaOldPath() {
        let file = makeAlignedFile(
            path: "new.swift",
            rows: [contextRow(oldLine: 4, newLine: 4)],
            oldPath: "old.swift"
        )

        let items = IssueNavigator.items(files: [file], issues: [issue(file: "old.swift", line: 4)])

        #expect(items.count == 1)
        #expect(items.first?.fileID == "new.swift")
        #expect(items.first?.filePath == "old.swift")
        #expect(items.first?.locationLabel == "old.swift:4")
    }

    @Test func issueRefScrollAnchorIsDeterministic() {
        let ref1 = IssueRef(file: "a.swift", line: 5, title: "Bug", index: 2)
        let ref2 = IssueRef(file: "a.swift", line: 5, title: "Bug", index: 2)
        #expect(ref1.scrollAnchor == ref2.scrollAnchor)
    }

    @Test func issueRefDistinguishesByIndexWhenFieldsCollide() {
        let ref1 = IssueRef(file: "a.swift", line: 5, title: "Bug", index: 0)
        let ref2 = IssueRef(file: "a.swift", line: 5, title: "Bug", index: 1)
        #expect(ref1.scrollAnchor != ref2.scrollAnchor)
        #expect(ref1 != ref2)
    }

    @Test func issueRefIsStableAcrossUUIDRegeneration() {
        let issue1 = ReviewIssue(id: UUID(), title: "T", severity: .high, body: "", file: "f.swift", line: 10)
        let issue2 = ReviewIssue(id: UUID(), title: "T", severity: .high, body: "", file: "f.swift", line: 10)
        let ref1 = IssueRef(file: issue1.file, line: issue1.line, title: issue1.title, index: 0)
        let ref2 = IssueRef(file: issue2.file, line: issue2.line, title: issue2.title, index: 0)
        #expect(ref1 == ref2)
        #expect(ref1.scrollAnchor == ref2.scrollAnchor)
    }
}

@Suite("IssueGutterMapper.normalizePath")
struct NormalizePathTests {

    @Test func stripsBackticks() {
        #expect(IssueGutterMapper.normalizePath("`src/foo.swift`") == "src/foo.swift")
    }

    @Test func stripsLeadingDotSlash() {
        #expect(IssueGutterMapper.normalizePath("./src/foo.swift") == "src/foo.swift")
    }

    @Test func stripsGitAPrefix() {
        #expect(IssueGutterMapper.normalizePath("a/src/foo.swift") == "src/foo.swift")
    }

    @Test func stripsGitBPrefix() {
        #expect(IssueGutterMapper.normalizePath("b/src/foo.swift") == "src/foo.swift")
    }

    @Test func trimsWhitespace() {
        #expect(IssueGutterMapper.normalizePath("  foo.swift  ") == "foo.swift")
    }

    @Test func leavesNormalPathUnchanged() {
        #expect(IssueGutterMapper.normalizePath("src/auth/login.swift") == "src/auth/login.swift")
    }
}
