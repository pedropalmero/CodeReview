import Foundation

extension Process {
    /// Returns true if `command` is findable on PATH.
    static func isInstalled(_ command: String) -> Bool {
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/bin/which")
        task.arguments = [command]
        task.standardOutput = Pipe()
        task.standardError = Pipe()
        try? task.run()
        task.waitUntilExit()
        return task.terminationStatus == 0
    }

    /// Runs `command` with `args` in `workingDirectory`, returns stdout as String.
    @discardableResult
    static func run(
        _ command: String,
        arguments: [String] = [],
        workingDirectory: URL? = nil,
        stdin: String? = nil
    ) throws -> String {
        let task = Process()
        task.executableURL = URL(fileURLWithPath: command)
        task.arguments = arguments
        if let url = workingDirectory {
            task.currentDirectoryURL = url
        }
        let outPipe = Pipe()
        let errPipe = Pipe()
        task.standardOutput = outPipe
        task.standardError = errPipe

        let inPipe: Pipe?
        if stdin != nil {
            let pipe = Pipe()
            task.standardInput = pipe
            inPipe = pipe
        } else {
            inPipe = nil
        }

        try task.run()

        if let pipe = inPipe, let data = stdin?.data(using: .utf8) {
            pipe.fileHandleForWriting.write(data)
            try? pipe.fileHandleForWriting.close()
        }

        task.waitUntilExit()

        let output = String(data: outPipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
        if task.terminationStatus != 0 {
            let error = String(data: errPipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
            throw ShellError(command: command, status: task.terminationStatus, stderr: error)
        }
        return output
    }
}

struct ShellError: LocalizedError {
    let command: String
    let status: Int32
    let stderr: String

    var errorDescription: String? {
        "'\(command)' exited \(status): \(stderr.trimmingCharacters(in: .whitespacesAndNewlines))"
    }
}
