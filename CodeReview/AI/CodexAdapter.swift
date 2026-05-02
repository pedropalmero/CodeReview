import Foundation

struct CodexAdapter: AIToolAdapter {
    let id = "codex"
    let displayName = "Codex"

    func run(prompt: String, cwd: URL, onChunk: @escaping @Sendable (String) -> Void) async throws -> String {
        guard isAvailable else { throw AIToolError.notInstalled(tool: id) }
        return try await Task.detached(priority: .userInitiated) {
            do {
                return try Process.runStreaming(
                    "/usr/bin/env",
                    arguments: ["codex", "exec", "--skip-git-repo-check", "--color", "never"],
                    workingDirectory: cwd,
                    stdin: prompt,
                    onChunk: onChunk
                )
            } catch let err as ShellError {
                throw AIToolError.nonZeroExit(tool: "codex", status: err.status, stderr: err.stderr)
            }
        }.value
    }
}
