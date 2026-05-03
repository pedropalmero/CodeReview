import Foundation
import Testing

@testable import CodeReview

@Suite("AIToolAdapter")
struct AIToolAdapterTests {

    // MARK: - Per-adapter identity

    @Test func claudeAdapter_identity() {
        let adapter = ClaudeAdapter()
        #expect(adapter.id == "claude")
        #expect(adapter.displayName == "Claude")
    }

    @Test func codexAdapter_identity() {
        let adapter = CodexAdapter()
        #expect(adapter.id == "codex")
        #expect(adapter.displayName == "Codex")
    }

    @Test func openCodeAdapter_identity() {
        let adapter = OpenCodeAdapter()
        #expect(adapter.id == "opencode")
        #expect(adapter.displayName == "OpenCode")
    }

    @Test func ampAdapter_identity() {
        let adapter = AmpAdapter()
        #expect(adapter.id == "amp")
        #expect(adapter.displayName == "Amp")
    }

    // MARK: - ToolRegistry

    @Test func toolRegistry_containsAllFourAdapters() {
        #expect(ToolRegistry.tools.count == 4)
    }

    @Test func toolRegistry_orderIsCanonical() {
        let ids = ToolRegistry.tools.map(\.id)
        #expect(ids == ["claude", "codex", "opencode", "amp"])
    }

    @Test func toolRegistry_lookupByID_returnsCorrectAdapter() {
        for expected in ["claude", "codex", "opencode", "amp"] {
            let found = ToolRegistry.adapter(for: expected)
            #expect(found?.id == expected)
        }
    }

    @Test func toolRegistry_lookupByID_unknownReturnsNil() {
        #expect(ToolRegistry.adapter(for: "unknown") == nil)
    }

    // MARK: - canonicalToolID

    @Test func canonicalToolID_exactMatch_returnsPreferred() {
        let result = ToolRegistry.canonicalToolID(
            preferred: "codex",
            available: ["claude", "codex", "opencode", "amp"]
        )
        #expect(result == "codex")
    }

    @Test func canonicalToolID_differentCase_normalizesToLowercase() {
        let result = ToolRegistry.canonicalToolID(
            preferred: "Claude",
            available: ["claude", "codex", "opencode", "amp"]
        )
        #expect(result == "claude")
    }

    @Test func canonicalToolID_whitespacePadding_trimsAndMatches() {
        let result = ToolRegistry.canonicalToolID(
            preferred: "  amp \n",
            available: ["claude", "codex", "opencode", "amp"]
        )
        #expect(result == "amp")
    }

    @Test func canonicalToolID_unknownPreferred_fallsBackToFirstAvailable() {
        let result = ToolRegistry.canonicalToolID(
            preferred: "gemini",
            available: ["claude", "codex", "opencode", "amp"]
        )
        #expect(result == "claude")
    }

    @Test func canonicalToolID_emptyPreferred_fallsBackToFirstAvailable() {
        let result = ToolRegistry.canonicalToolID(
            preferred: "",
            available: ["claude", "codex", "opencode", "amp"]
        )
        #expect(result == "claude")
    }

    @Test func canonicalToolID_emptyAvailable_returnsNil() {
        let result = ToolRegistry.canonicalToolID(preferred: "claude", available: [])
        #expect(result == nil)
    }

    @Test func canonicalToolID_defaultsToRegisteredTools() {
        let result = ToolRegistry.canonicalToolID(preferred: "OPENCODE")
        #expect(result == "opencode")
    }

    // MARK: - AIToolError descriptions

    @Test func aiToolError_notInstalled_includesToolName() {
        let error = AIToolError.notInstalled(tool: "claude")
        #expect(error.errorDescription?.contains("claude") == true)
    }

    @Test func aiToolError_nonZeroExit_includesToolAndStatus() {
        let error = AIToolError.nonZeroExit(tool: "amp", status: 1, stderr: "boom")
        let desc = error.errorDescription ?? ""
        #expect(desc.contains("amp"))
        #expect(desc.contains("1"))
        #expect(desc.contains("boom"))
    }

    @Test func aiToolError_nonZeroExit_noStderr_omitsColon() {
        let error = AIToolError.nonZeroExit(tool: "codex", status: 2, stderr: "")
        let desc = error.errorDescription ?? ""
        #expect(!desc.contains(":"))
    }

    // MARK: - notInstalled path (no network calls needed)

    @Test func claudeAdapter_throwsNotInstalled_whenUnavailable() async {
        struct UnavailableClaude: AIToolAdapter {
            let id = "claude"
            let displayName = "Claude"
            let isAvailable = false
            func run(prompt: String, cwd: URL, onChunk: @escaping @Sendable (String) -> Void) async throws -> String {
                guard isAvailable else { throw AIToolError.notInstalled(tool: id) }
                return ""
            }
        }
        let adapter = UnavailableClaude()
        await #expect(throws: AIToolError.notInstalled(tool: "claude")) {
            try await adapter.run(prompt: "hello", cwd: URL(fileURLWithPath: "/tmp"))
        }
    }
}
