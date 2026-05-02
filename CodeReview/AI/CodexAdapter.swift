import Foundation

struct CodexAdapter: AIToolAdapter {
    let id = "codex"
    let displayName = "Codex"

    func run(prompt: String, cwd: URL) async throws -> String {
        guard isAvailable else { throw AIToolError.notInstalled(tool: id) }
        return try await Task.detached(priority: .userInitiated) {
            do {
                return try Process.run(
                    "/usr/bin/env",
                    arguments: ["codex", "exec", "--skip-git-repo-check", "--color", "never"],
                    workingDirectory: cwd,
                    stdin: prompt
                )
            } catch let err as ShellError {
                throw AIToolError.nonZeroExit(tool: "codex", status: err.status, stderr: err.stderr)
            }
        }.value
    }
}
