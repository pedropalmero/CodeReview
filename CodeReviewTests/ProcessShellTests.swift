import Foundation
import Testing

@testable import CodeReview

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

    @Test func cliEnvironment_preservesExistingPathAndAppendsFallbacks() {
        let environment = Process.cliEnvironment(
            base: ["PATH": "/existing/bin:/usr/bin"],
            fallbackPaths: ["/fallback/bin", "/usr/bin"]
        )

        #expect(environment["PATH"] == "/existing/bin:/usr/bin:/fallback/bin")
    }

    @Test func cliEnvironment_usesFallbacksWhenPathIsMissing() {
        let environment = Process.cliEnvironment(
            base: ["HOME": "/Users/example"],
            fallbackPaths: ["/fallback/bin", "/usr/bin"]
        )

        #expect(environment["PATH"] == "/fallback/bin:/usr/bin")
        #expect(environment["HOME"] == "/Users/example")
    }

    @Test func isInstalled_findsExecutableInFallbackPath() throws {
        let tmp = TempDirectory()
        let executable = try makeExecutable(named: "fake-installed-tool", in: tmp.url)

        #expect(
            Process.isInstalled(
                executable.lastPathComponent,
                environment: ["PATH": "/usr/bin:/bin"],
                fallbackPaths: [tmp.url.path]
            )
        )
    }

    @Test func runWithEnv_findsExecutableInFallbackPath() throws {
        let tmp = TempDirectory()
        let executable = try makeExecutable(named: "fake-runnable-tool", in: tmp.url, output: "from fallback")

        let output = try Process.run(
            "/usr/bin/env",
            arguments: [executable.lastPathComponent],
            environment: ["PATH": "/usr/bin:/bin"],
            fallbackPaths: [tmp.url.path]
        )

        #expect(output == "from fallback")
    }

    private func makeExecutable(named name: String, in directory: URL, output: String = "") throws -> URL {
        let executable = directory.appendingPathComponent(name)
        let script = "#!/bin/sh\nprintf '\(output)'\n"
        try script.write(to: executable, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: executable.path)
        return executable
    }
}
