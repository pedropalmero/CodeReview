import CoreGraphics
import Foundation
import Testing

@testable import CodeReview

@Test func testTargetBuilds() {}

@Suite("CodeDiffViewModel")
@MainActor
struct CodeDiffViewModelTests {

    @Test func loadIfNeededSkipsDuplicateKey() async {
        let model = CodeDiffViewModel()
        let probe = DiffReaderProbe(diff: Fixtures.diff("simple_modify"))
        let metadata = makeMetadata(status: .completed, completedAt: Date(timeIntervalSince1970: 100))
        let key = CodeDiffLoadKey(metadata: metadata)
        let url = URL(fileURLWithPath: "/tmp/diff.patch")

        await model.loadIfNeeded(key: key, diffURL: url, reader: { await probe.read($0) })
        await model.loadIfNeeded(key: key, diffURL: url, reader: { await probe.read($0) })

        #expect(await probe.readCount() == 1)
        #expect(model.entries.count == 1)
        #expect(!model.isLoading)
    }

    @Test func loadIfNeededInvalidatesWhenCompletedAtChanges() async {
        let model = CodeDiffViewModel()
        let probe = DiffReaderProbe(diff: Fixtures.diff("simple_modify"))
        let first = makeMetadata(status: .completed, completedAt: Date(timeIntervalSince1970: 100))
        let second = makeMetadata(status: .completed, completedAt: Date(timeIntervalSince1970: 200))
        let url = URL(fileURLWithPath: "/tmp/diff.patch")

        await model.loadIfNeeded(key: CodeDiffLoadKey(metadata: first), diffURL: url, reader: { await probe.read($0) })
        await model.loadIfNeeded(key: CodeDiffLoadKey(metadata: second), diffURL: url, reader: { await probe.read($0) })

        #expect(await probe.readCount() == 2)
        #expect(model.entries.count == 1)
    }

    @Test func resetForReviewChangeClearsLoadedState() async {
        let model = CodeDiffViewModel()
        let probe = DiffReaderProbe(diff: Fixtures.diff("simple_modify"))
        let metadata = makeMetadata(status: .completed, completedAt: Date(timeIntervalSince1970: 100))

        await model.loadIfNeeded(
            key: CodeDiffLoadKey(metadata: metadata),
            diffURL: URL(fileURLWithPath: "/tmp/diff.patch"),
            reader: { await probe.read($0) }
        )
        model.selectedFileID = model.entries.first?.id

        model.resetForReviewChange()

        #expect(model.entries.isEmpty)
        #expect(model.selectedFileID == nil)
        #expect(!model.isLoading)
    }

    @Test func selectFileStoresSelectedFileID() {
        let model = CodeDiffViewModel()

        model.selectFile("Sources/App/New.swift")

        #expect(model.selectedFileID == "Sources/App/New.swift")
    }

    @Test func selectFileCanSelectSameFileAgain() {
        let model = CodeDiffViewModel()

        model.selectFile("Sources/App/New.swift")
        model.selectFile("Sources/App/New.swift")

        #expect(model.selectedFileID == "Sources/App/New.swift")
    }

    @Test func normalizePathRemovesDiffPrefixesAndBackticks() {
        #expect(CodeDiffView.normalizePath("`a/Sources/App/New.swift`") == "Sources/App/New.swift")
        #expect(CodeDiffView.normalizePath("b/Sources/App/New.swift") == "Sources/App/New.swift")
        #expect(CodeDiffView.normalizePath("./Sources/App/New.swift") == "Sources/App/New.swift")
        #expect(CodeDiffView.normalizePath(" Sources/App/New.swift ") == "Sources/App/New.swift")
    }

    @Test func entriesCanMatchNormalizedSummaryPath() async throws {
        let model = CodeDiffViewModel()
        let probe = DiffReaderProbe(diff: Fixtures.diff("simple_modify"))
        let metadata = makeMetadata(status: .completed, completedAt: Date(timeIntervalSince1970: 100))

        await model.loadIfNeeded(
            key: CodeDiffLoadKey(metadata: metadata),
            diffURL: URL(fileURLWithPath: "/tmp/diff.patch"),
            reader: { await probe.read($0) }
        )

        let wanted = CodeDiffView.normalizePath("`a/\(try #require(model.entries.first?.file.path))`")
        let match = model.entries.first { CodeDiffView.normalizePath($0.file.path) == wanted }

        #expect(match?.id == model.entries.first?.id)
    }

    private func makeMetadata(status: ReviewStatus, completedAt: Date?) -> ReviewMetadata {
        ReviewMetadata(
            id: "review-20240101-120000-abc123",
            repositoryName: "MyApp",
            repositoryPath: "/Users/dev/myapp",
            scope: .branch(head: "feature", base: "main"),
            aiTool: "codex",
            status: status,
            createdAt: Date(timeIntervalSince1970: 1),
            completedAt: completedAt
        )
    }
}

@Suite("DiffFileRenderData")
struct DiffFileRenderDataTests {

    @Test func makePrecomputesTextLineNumbersAndBackgroundSegments() {
        let rows = [
            AlignedRow(left: .content("same", lineNumber: 1), right: .content("same", lineNumber: 1), isContext: true),
            AlignedRow(left: .content("old", lineNumber: 2), right: .padding, isContext: false),
            AlignedRow(left: .padding, right: .content("new", lineNumber: 2), isContext: false),
            AlignedRow(left: .content("end", lineNumber: 3), right: .content("end", lineNumber: 3), isContext: true)
        ]
        let aligned = AlignedDiff(rows: rows, leftText: "", rightText: "", leftKinds: [], rightKinds: [])

        let renderData = DiffFileRenderData.make(from: aligned, lineNumberWidth: 24)

        #expect(renderData.rowCount == 4)
        #expect(renderData.left.text == "same\nold\n \nend\n")
        #expect(renderData.right.text == "same\n \nnew\nend\n")
        #expect(renderData.left.lineNumbers == ["1", "2", "", "3"])
        #expect(renderData.right.lineNumbers == ["1", "", "2", "3"])
        #expect(
            renderData.left.backgroundSegments == [
                DiffBackgroundSegment(startRow: 1, rowCount: 1, style: .deletion),
                DiffBackgroundSegment(startRow: 2, rowCount: 1, style: .padding)
            ]
        )
        #expect(
            renderData.right.backgroundSegments == [
                DiffBackgroundSegment(startRow: 1, rowCount: 1, style: .padding),
                DiffBackgroundSegment(startRow: 2, rowCount: 1, style: .addition)
            ]
        )
    }
}

@Suite("DiffLineNumberGutterDrawRange")
struct DiffLineNumberGutterDrawRangeTests {

    @Test func returnsVisibleRowsInsideBounds() throws {
        let range = try #require(
            DiffLineNumberGutterDrawRange.rowRange(
                dirtyRect: CGRect(x: 0, y: 9, width: 40, height: 37),
                rowHeight: 18,
                rowCount: 10
            ))

        #expect(range == 0..<3)
    }

    @Test func clampsPartiallyVisibleRowsToAvailableRows() throws {
        let range = try #require(
            DiffLineNumberGutterDrawRange.rowRange(
                dirtyRect: CGRect(x: 0, y: -20, width: 40, height: 50),
                rowHeight: 18,
                rowCount: 10
            ))

        #expect(range == 0..<2)
    }

    @Test func returnsNilWhenDirtyRectIsAboveRows() {
        let range = DiffLineNumberGutterDrawRange.rowRange(
            dirtyRect: CGRect(x: 0, y: -100, width: 40, height: 20),
            rowHeight: 18,
            rowCount: 10
        )

        #expect(range == nil)
    }

    @Test func returnsNilWhenDirtyRectIsBelowRows() {
        let range = DiffLineNumberGutterDrawRange.rowRange(
            dirtyRect: CGRect(x: 0, y: 400, width: 40, height: 20),
            rowHeight: 18,
            rowCount: 10
        )

        #expect(range == nil)
    }
}

actor DiffReaderProbe {
    private let diff: String
    private var count = 0

    init(diff: String) {
        self.diff = diff
    }

    func read(_: URL) -> String? {
        count += 1
        return diff
    }

    func readCount() -> Int {
        count
    }
}
