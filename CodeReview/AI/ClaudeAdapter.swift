import Foundation

struct ClaudeAdapter: AIToolAdapter {
    let id = "claude"
    let displayName = "Claude"

    func run(prompt: String, cwd: URL) async throws -> String {
        guard isAvailable else { throw AIToolError.notInstalled(tool: id) }
        return try await Task.detached(priority: .userInitiated) {
            do {
                return try Process.run(
                    "/usr/bin/env",
                    arguments: ["claude", "-p", "--output-format", "text"],
                    workingDirectory: cwd,
                    stdin: prompt
                )
            } catch let err as ShellError {
                throw AIToolError.nonZeroExit(tool: "claude", status: err.status, stderr: err.stderr)
            }
        }.value
    }
}
