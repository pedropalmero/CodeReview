import Foundation

struct AmpAdapter: AIToolAdapter {
    let id = "amp"
    let displayName = "Amp"

    func run(prompt: String, cwd: URL) async throws -> String {
        guard isAvailable else { throw AIToolError.notInstalled(tool: id) }
        return try await Task.detached(priority: .userInitiated) {
            do {
                return try Process.run(
                    "/usr/bin/env",
                    arguments: ["amp", "-x"],
                    workingDirectory: cwd,
                    stdin: prompt
                )
            } catch let err as ShellError {
                throw AIToolError.nonZeroExit(tool: "amp", status: err.status, stderr: err.stderr)
            }
        }.value
    }
}
