import Foundation

struct AmpAdapter: AIToolAdapter {
    let id = "amp"
    let displayName = "Amp"

    func run(prompt: String, cwd: URL, onChunk: @escaping @Sendable (String) -> Void) async throws -> String {
        guard isAvailable else { throw AIToolError.notInstalled(tool: id) }
        return try await Task.detached(priority: .userInitiated) {
            do {
                return try Process.runStreaming(
                    "/usr/bin/env",
                    arguments: ["amp", "-x"],
                    workingDirectory: cwd,
                    stdin: prompt,
                    onChunk: onChunk
                )
            } catch let err as ShellError {
                throw AIToolError.nonZeroExit(tool: "amp", status: err.status, stderr: err.stderr)
            }
        }.value
    }
}
