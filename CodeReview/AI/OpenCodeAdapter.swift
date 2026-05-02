import Foundation

struct OpenCodeAdapter: AIToolAdapter {
    let id = "opencode"
    let displayName = "OpenCode"

    func run(prompt: String, cwd: URL) async throws -> String {
        guard isAvailable else { throw AIToolError.notInstalled(tool: id) }
        return try await Task.detached(priority: .userInitiated) {
            do {
                // opencode run reads the message from positional args, not stdin
                return try Process.run(
                    "/usr/bin/env",
                    arguments: ["opencode", "run", "--format", "default", prompt],
                    workingDirectory: cwd
                )
            } catch let err as ShellError {
                throw AIToolError.nonZeroExit(tool: "opencode", status: err.status, stderr: err.stderr)
            }
        }.value
    }
}
