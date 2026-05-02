import Foundation

// MARK: - Protocol

protocol AIToolAdapter: Sendable {
    /// Stable identifier matching the CLI executable name on PATH.
    var id: String { get }

    /// User-facing display name.
    var displayName: String { get }

    /// True iff the CLI is on PATH right now.
    var isAvailable: Bool { get }

    /// Run the prompt against the tool in the given working directory.
    /// Returns the full stdout. Throws `AIToolError` on failure.
    func run(prompt: String, cwd: URL) async throws -> String
}

extension AIToolAdapter {
    var isAvailable: Bool { Process.isInstalled(id) }
}

// MARK: - Errors

enum AIToolError: LocalizedError, Equatable {
    case notInstalled(tool: String)
    case nonZeroExit(tool: String, status: Int32, stderr: String)

    var errorDescription: String? {
        switch self {
        case .notInstalled(let tool):
            return "\(tool) is not installed or not on PATH."
        case .nonZeroExit(let tool, let status, let stderr):
            let detail = stderr.trimmingCharacters(in: .whitespacesAndNewlines)
            return "\(tool) exited \(status)\(detail.isEmpty ? "" : ": \(detail)")"
        }
    }
}

// MARK: - Registry

enum ToolRegistry {
    static let tools: [any AIToolAdapter] = [
        ClaudeAdapter(),
        CodexAdapter(),
        OpenCodeAdapter(),
        AmpAdapter()
    ]

    static func adapter(for id: String) -> (any AIToolAdapter)? {
        tools.first { $0.id == id }
    }
}
