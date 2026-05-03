import Foundation

// MARK: - Protocol

protocol AIToolAdapter: Sendable {
    /// Stable identifier matching the CLI executable name on PATH.
    var id: String { get }

    /// User-facing display name.
    var displayName: String { get }

    /// True iff the CLI is on PATH right now.
    var isAvailable: Bool { get }

    /// Run the prompt against the tool in the given working directory, streaming output chunks.
    /// Returns the full stdout. Throws `AIToolError` on failure.
    func run(prompt: String, cwd: URL, onChunk: @escaping @Sendable (String) -> Void) async throws -> String
}

extension AIToolAdapter {
    var isAvailable: Bool { Process.isInstalled(id) }

    func run(prompt: String, cwd: URL) async throws -> String {
        try await run(prompt: prompt, cwd: cwd, onChunk: { _ in })
    }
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

    /// Returns the canonical tool id matching `preferred` (case-insensitive, trimmed),
    /// or the first registered tool id when `preferred` does not match any known tool.
    /// Returns `nil` only if no tools are registered.
    static func canonicalToolID(preferred: String, available: [String] = ToolRegistry.tools.map(\.id))
        -> String? {
        let normalized = preferred.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if available.contains(normalized) {
            return normalized
        }
        return available.first
    }
}
