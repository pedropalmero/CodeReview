import Foundation
import Testing

@testable import CodeReview

@Suite("DiffAlignment")
struct DiffAlignmentTests {

    @Test func simpleModifyRowCountsBalance() throws {
        let files = DiffParser.parse(Fixtures.diff("simple_modify"))
        let file = try #require(files.first)
        let aligned = DiffAlignment.align(file: file)
        #expect(aligned.leftKinds.count == aligned.rightKinds.count)
        #expect(aligned.rows.count == aligned.leftKinds.count)
    }

    @Test func simpleModifyLineKinds() throws {
        let files = DiffParser.parse(Fixtures.diff("simple_modify"))
        let file = try #require(files.first)
        let aligned = DiffAlignment.align(file: file)

        let leftDeletions = aligned.leftKinds.filter { $0 == .deletion }.count
        let rightAdditions = aligned.rightKinds.filter { $0 == .addition }.count
        // simple_modify has 2 deletions and 3 additions
        #expect(leftDeletions == 2)
        #expect(rightAdditions == 3)
        // The extra addition gets a nil (padding) on the left
        let leftPadding = aligned.leftKinds.filter { $0 == nil }.count
        #expect(leftPadding == 1)
    }

    @Test func additionsHaveNilLeftSide() throws {
        let files = DiffParser.parse(Fixtures.diff("new_file"))
        let file = try #require(files.first)
        let aligned = DiffAlignment.align(file: file)
        // new_file has only additions — every right row is .addition, every left row is nil
        for kind in aligned.leftKinds {
            #expect(kind == nil)
        }
        for kind in aligned.rightKinds {
            #expect(kind == .addition)
        }
    }

    @Test func deletionsHaveNilRightSide() throws {
        let files = DiffParser.parse(Fixtures.diff("delete_file"))
        let file = try #require(files.first)
        let aligned = DiffAlignment.align(file: file)
        // delete_file has only deletions — every left row is .deletion, every right row is nil
        for kind in aligned.leftKinds {
            #expect(kind == .deletion)
        }
        for kind in aligned.rightKinds {
            #expect(kind == nil)
        }
    }

    @Test func contextRowsPresentOnBothSides() throws {
        let files = DiffParser.parse(Fixtures.diff("simple_modify"))
        let file = try #require(files.first)
        let aligned = DiffAlignment.align(file: file)
        let contextRows = aligned.rows.filter { $0.isContext }
        for row in contextRows {
            if case .content = row.left {} else { Issue.record("context row has padding left") }
            if case .content = row.right {} else { Issue.record("context row has padding right") }
        }
    }

    @Test func multiHunkRowCountsBalance() throws {
        let files = DiffParser.parse(Fixtures.diff("multi_hunk"))
        let file = try #require(files.first)
        let aligned = DiffAlignment.align(file: file)
        #expect(aligned.leftKinds.count == aligned.rightKinds.count)
        #expect(aligned.leftKinds.count == aligned.rows.count)
    }

    @Test func pathWithSpacesBalances() throws {
        let files = DiffParser.parse(Fixtures.diff("path_with_spaces"))
        let file = try #require(files.first)
        let aligned = DiffAlignment.align(file: file)
        #expect(aligned.leftKinds.count == aligned.rightKinds.count)
    }

    @Test func noNewlineEofBalances() throws {
        let files = DiffParser.parse(Fixtures.diff("no_newline_eof"))
        let file = try #require(files.first)
        let aligned = DiffAlignment.align(file: file)
        #expect(aligned.leftKinds.count == aligned.rightKinds.count)
    }

    @Test func renameOnlyProducesEmptyAlignment() throws {
        let files = DiffParser.parse(Fixtures.diff("rename_only"))
        let file = try #require(files.first)
        let aligned = DiffAlignment.align(file: file)
        // rename without edits has no hunks → empty alignment
        #expect(aligned.rows.isEmpty)
        #expect(aligned.leftText.isEmpty)
        #expect(aligned.rightText.isEmpty)
    }

    @Test func textLineCountsMatchRowCounts() throws {
        let files = DiffParser.parse(Fixtures.diff("multi_hunk"))
        let file = try #require(files.first)
        let aligned = DiffAlignment.align(file: file)
        let leftLineCount = aligned.leftText.isEmpty ? 0 : aligned.leftText.components(separatedBy: "\n").count
        let rightLineCount = aligned.rightText.isEmpty ? 0 : aligned.rightText.components(separatedBy: "\n").count
        #expect(leftLineCount == aligned.rows.count)
        #expect(rightLineCount == aligned.rows.count)
    }
}
