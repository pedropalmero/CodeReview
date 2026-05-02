import Foundation
import Testing

@testable import CodeReview

@Suite("DiffParser")
struct DiffParserTests {

    @Test func parsesSimpleModification() throws {
        let files = DiffParser.parse(Fixtures.diff("simple_modify"))
        #expect(files.count == 1)
        let file = try #require(files.first)
        #expect(file.path == "Sources/App/main.swift")
        #expect(file.status == .modified)
        #expect(file.hunks.count == 1)
        #expect(file.additions == 3)
        #expect(file.deletions == 2)
    }

    @Test func parsesNewFileWithSingleHunk() throws {
        let files = DiffParser.parse(Fixtures.diff("new_file"))
        #expect(files.count == 1)
        let file = try #require(files.first)
        #expect(file.path == "Sources/App/Logger.swift")
        #expect(file.status == .added)
        #expect(file.hunks.count == 1)
        #expect(file.deletions == 0)
    }

    @Test func parsesDeletedFile() throws {
        let files = DiffParser.parse(Fixtures.diff("delete_file"))
        #expect(files.count == 1)
        let file = try #require(files.first)
        #expect(file.path == "Sources/App/Deprecated.swift")
        #expect(file.status == .deleted)
        #expect(file.additions == 0)
    }

    @Test func parsesRenameWithoutContentChange() throws {
        let files = DiffParser.parse(Fixtures.diff("rename_only"))
        #expect(files.count == 1)
        let file = try #require(files.first)
        #expect(file.status == .renamed)
        #expect(file.path == "Sources/App/Utilities.swift")
        #expect(file.oldPath == "Sources/App/Utils.swift")
        #expect(file.hunks.isEmpty)
    }

    @Test func parsesRenameWithContentChange() throws {
        let files = DiffParser.parse(Fixtures.diff("rename_with_edits"))
        #expect(files.count == 1)
        let file = try #require(files.first)
        #expect(file.status == .renamed)
        #expect(file.path == "Sources/App/Utilities.swift")
        #expect(file.oldPath == "Sources/App/Utils.swift")
        #expect(file.hunks.count == 1)
    }

    @Test func parsesMultipleHunksInOneFile() throws {
        let files = DiffParser.parse(Fixtures.diff("multi_hunk"))
        #expect(files.count == 1)
        let file = try #require(files.first)
        #expect(file.hunks.count == 2)
    }

    @Test func parsesMultipleFilesInOneDiff() {
        let files = DiffParser.parse(Fixtures.diff("multi_file"))
        #expect(files.count == 3)
        let statuses = files.map(\.status)
        #expect(statuses.contains(.modified))
        #expect(statuses.contains(.added))
        #expect(statuses.contains(.deleted))
    }

    @Test func parsesPathWithSpaces() throws {
        let files = DiffParser.parse(Fixtures.diff("path_with_spaces"))
        #expect(files.count == 1)
        let file = try #require(files.first)
        #expect(file.path == "Sources/My Module/My File.swift")
    }

    @Test func parsesNoNewlineAtEndOfFileMarker() throws {
        let files = DiffParser.parse(Fixtures.diff("no_newline_eof"))
        #expect(files.count == 1)
        let file = try #require(files.first)
        let hunk = try #require(file.hunks.first)
        let noNewlineLines = hunk.lines.filter { $0.type == .noNewline }
        #expect(!noNewlineLines.isEmpty)
    }

    @Test func returnsEmptyArrayForEmptyInput() {
        let files = DiffParser.parse(Fixtures.diff("empty"))
        #expect(files.isEmpty)
    }

    @Test func returnsEmptyArrayForGarbageInput() {
        let files = DiffParser.parse(Fixtures.diff("garbage"))
        #expect(files.isEmpty)
    }

    @Test func tracksAdditionAndDeletionCounts() throws {
        let files = DiffParser.parse(Fixtures.diff("simple_modify"))
        let file = try #require(files.first)
        #expect(file.additions > 0)
        #expect(file.deletions > 0)
        let hunk = try #require(file.hunks.first)
        let addCount = hunk.lines.filter { $0.type == .addition }.count
        let delCount = hunk.lines.filter { $0.type == .deletion }.count
        #expect(addCount == file.additions)
        #expect(delCount == file.deletions)
    }

    @Test func fileIDsAreStableAcrossReparses() {
        let patch = Fixtures.diff("multi_file")
        let ids1 = DiffParser.parse(patch).map(\.id)
        let ids2 = DiffParser.parse(patch).map(\.id)
        #expect(ids1 == ids2)
    }

    @Test func tracksOldAndNewLineNumbersInContextLines() throws {
        let files = DiffParser.parse(Fixtures.diff("simple_modify"))
        let hunk = try #require(files.first?.hunks.first)
        let contextLines = hunk.lines.filter { $0.type == .context }
        #expect(!contextLines.isEmpty)
        #expect(contextLines.allSatisfy { $0.oldNumber != nil && $0.newNumber != nil })
    }

    @Test func parsesHunkHeaderWithDefaultCounts() throws {
        let files = DiffParser.parse(Fixtures.diff("default_hunk_counts"))
        #expect(files.count == 1)
        let hunk = try #require(files.first?.hunks.first)
        #expect(hunk.oldCount == 1)
        #expect(hunk.newCount == 1)
    }
}
