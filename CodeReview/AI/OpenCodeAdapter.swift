import Foundation

struct OpenCodeAdapter: AIToolAdapter {
    let id = "opencode"
    let displayName = "OpenCode"

    func run(prompt: String, cwd: URL, onChunk: @escaping @Sendable (String) -> Void) async throws -> String {
        guard isAvailable else { throw AIToolError.notInstalled(tool: id) }
        return try await Task.detached(priority: .userInitiated) {
            do {
                // opencode run reads the message from positional args, not stdin
                return try Process.runStreaming(
                    "/usr/bin/env",
                    arguments: ["opencode", "run", "--format", "default", prompt],
                    workingDirectory: cwd,
                    onChunk: onChunk
                )
            } catch let err as ShellError {
                throw AIToolError.nonZeroExit(tool: "opencode", status: err.status, stderr: err.stderr)
            }
        }.value
    }
}
