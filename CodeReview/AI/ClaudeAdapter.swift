import Foundation

struct ClaudeAdapter: AIToolAdapter {
    let id = "claude"
    let displayName = "Claude"

    func run(prompt: String, cwd: URL, onChunk: @escaping @Sendable (String) -> Void) async throws -> String {
        guard isAvailable else { throw AIToolError.notInstalled(tool: id) }
        return try await Task.detached(priority: .userInitiated) {
            do {
                return try Process.runStreaming(
                    "/usr/bin/env",
                    arguments: ["claude", "-p", "--output-format", "text"],
                    workingDirectory: cwd,
                    stdin: prompt,
                    onChunk: onChunk
                )
            } catch let err as ShellError {
                throw AIToolError.nonZeroExit(tool: "claude", status: err.status, stderr: err.stderr)
            }
        }.value
    }
}
