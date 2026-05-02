@testable import CodeReview
import Foundation
import Testing

@Suite("Process+Shell stdin support")
struct ProcessShellTests {

    @Test func runWithStdin_pipesBytesToProcess() throws {
        let output = try Process.run(
            "/bin/cat",
            stdin: "hello world"
        )
        #expect(output == "hello world")
    }

    @Test func runWithStdin_propagatesNonZeroExit() throws {
        #expect(throws: ShellError.self) {
            try Process.run(
                "/bin/sh",
                arguments: ["-c", "exit 7"],
                stdin: ""
            )
        }
    }

    @Test func runWithStdin_nonZeroExit_hasCorrectStatus() throws {
        do {
            try Process.run("/bin/sh", arguments: ["-c", "exit 42"], stdin: "")
            Issue.record("Expected a ShellError to be thrown")
        } catch let error as ShellError {
            #expect(error.status == 42)
        }
    }

    @Test func runWithoutStdin_stillWorks() throws {
        let output = try Process.run("/bin/echo", arguments: ["ok"])
        #expect(output.trimmingCharacters(in: .newlines) == "ok")
    }
}
