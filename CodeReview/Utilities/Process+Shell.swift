import Foundation

extension Process {
    static let developerToolSearchPaths: [String] = [
        "/opt/homebrew/bin",
        "/opt/homebrew/sbin",
        "/usr/local/bin",
        "/usr/local/sbin",
        "\(NSHomeDirectory())/.local/bin",
        "\(NSHomeDirectory())/.amp/bin",
        "\(NSHomeDirectory())/.cargo/bin",
        "\(NSHomeDirectory())/.bun/bin",
        "\(NSHomeDirectory())/.asdf/shims",
        "\(NSHomeDirectory())/.mise/shims",
        "/usr/bin",
        "/bin",
        "/usr/sbin",
        "/sbin"
    ]

    static func cliEnvironment(
        base: [String: String] = ProcessInfo.processInfo.environment,
        fallbackPaths: [String] = developerToolSearchPaths
    ) -> [String: String] {
        var environment = base
        let existingPaths =
            base["PATH"]?
            .split(separator: ":", omittingEmptySubsequences: true)
            .map(String.init) ?? []
        environment["PATH"] = uniquePaths(existingPaths + fallbackPaths).joined(separator: ":")
        return environment
    }

    static func isInstalled(
        _ command: String,
        environment: [String: String] = ProcessInfo.processInfo.environment,
        fallbackPaths: [String] = developerToolSearchPaths
    ) -> Bool {
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/bin/which")
        task.arguments = [command]
        task.environment = cliEnvironment(base: environment, fallbackPaths: fallbackPaths)
        task.standardOutput = Pipe()
        task.standardError = Pipe()
        try? task.run()
        task.waitUntilExit()
        return task.terminationStatus == 0
    }

    @discardableResult
    static func run(
        _ command: String,
        arguments: [String] = [],
        workingDirectory: URL? = nil,
        stdin: String? = nil,
        environment: [String: String] = ProcessInfo.processInfo.environment,
        fallbackPaths: [String] = developerToolSearchPaths
    ) throws -> String {
        let task = Process()
        task.executableURL = URL(fileURLWithPath: command)
        task.arguments = arguments
        task.environment = cliEnvironment(base: environment, fallbackPaths: fallbackPaths)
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

    private static func uniquePaths(_ paths: [String]) -> [String] {
        var seen = Set<String>()
        var result: [String] = []
        for path in paths where seen.insert(path).inserted {
            result.append(path)
        }
        return result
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
