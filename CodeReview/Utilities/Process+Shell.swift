import Foundation

private final class LockedBuffer: @unchecked Sendable {
    private let lock = NSLock()
    private(set) var value = ""

    func append(_ string: String) {
        lock.withLock { value += string }
    }
}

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

    /// Runs a command, streaming combined stdout+stderr via `onChunk` as data arrives.
    /// Returns stdout on success; throws `ShellError` on non-zero exit.
    @discardableResult
    static func runStreaming(
        _ command: String,
        arguments: [String] = [],
        workingDirectory: URL? = nil,
        stdin: String? = nil,
        environment: [String: String] = ProcessInfo.processInfo.environment,
        fallbackPaths: [String] = developerToolSearchPaths,
        onChunk: @escaping @Sendable (String) -> Void
    ) throws -> String {
        let task = Process()
        task.executableURL = URL(fileURLWithPath: command)
        task.arguments = arguments
        task.environment = cliEnvironment(base: environment, fallbackPaths: fallbackPaths)
        if let url = workingDirectory { task.currentDirectoryURL = url }
        let outPipe = Pipe()
        let errPipe = Pipe()
        task.standardOutput = outPipe
        task.standardError = errPipe

        let stdoutBuf = LockedBuffer()
        let stderrBuf = LockedBuffer()
        outPipe.fileHandleForReading.readabilityHandler = { handle in
            let data = handle.availableData
            guard !data.isEmpty, let chunk = String(data: data, encoding: .utf8) else { return }
            stdoutBuf.append(chunk)
            onChunk(chunk)
        }
        errPipe.fileHandleForReading.readabilityHandler = { handle in
            let data = handle.availableData
            guard !data.isEmpty, let chunk = String(data: data, encoding: .utf8) else { return }
            stderrBuf.append(chunk)
            onChunk(chunk)
        }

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
        drainPipe(outPipe, into: stdoutBuf, onChunk: onChunk)
        drainPipe(errPipe, into: stderrBuf, onChunk: onChunk)

        if task.terminationStatus != 0 {
            throw ShellError(command: command, status: task.terminationStatus, stderr: stderrBuf.value)
        }
        return stdoutBuf.value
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
        try runStreaming(
            command,
            arguments: arguments,
            workingDirectory: workingDirectory,
            stdin: stdin,
            environment: environment,
            fallbackPaths: fallbackPaths,
            onChunk: { _ in }
        )
    }

    private static func drainPipe(
        _ pipe: Pipe, into buffer: LockedBuffer, onChunk: @escaping @Sendable (String) -> Void
    ) {
        pipe.fileHandleForReading.readabilityHandler = nil
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        guard !data.isEmpty, let chunk = String(data: data, encoding: .utf8) else { return }
        buffer.append(chunk)
        onChunk(chunk)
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
