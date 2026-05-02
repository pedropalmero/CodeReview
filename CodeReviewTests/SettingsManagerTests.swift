import Foundation
import Testing

@testable import CodeReview

@Suite("SettingsManager")
@MainActor
struct SettingsManagerTests {

    private func makeIsolatedDefaults() -> (UserDefaults, () -> Void) {
        let name = "code-review-tests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        let cleanup = { defaults.removePersistentDomain(forName: name) }
        return (defaults, cleanup)
    }

    @Test func usesDefaultClaudeAndZedWhenNoStoredValues() {
        let (defaults, cleanup) = makeIsolatedDefaults()
        defer { cleanup() }
        let manager = SettingsManager(defaults: defaults)
        #expect(manager.defaultAITool == "claude")
        #expect(manager.defaultEditor == "zed")
        #expect(manager.customEditorCommand == "")
    }

    @Test func reusesStoredValuesOnInit() {
        let (defaults, cleanup) = makeIsolatedDefaults()
        defer { cleanup() }
        defaults.set("gpt4", forKey: "defaultAITool")
        defaults.set("vim", forKey: "defaultEditor")
        let manager = SettingsManager(defaults: defaults)
        #expect(manager.defaultAITool == "gpt4")
        #expect(manager.defaultEditor == "vim")
    }

    @Test func writingDefaultAIToolPersistsToDefaults() {
        let (defaults, cleanup) = makeIsolatedDefaults()
        defer { cleanup() }
        let manager = SettingsManager(defaults: defaults)
        manager.defaultAITool = "gemini"
        #expect(defaults.string(forKey: "defaultAITool") == "gemini")
    }

    @Test func writingDefaultEditorPersistsToDefaults() {
        let (defaults, cleanup) = makeIsolatedDefaults()
        defer { cleanup() }
        let manager = SettingsManager(defaults: defaults)
        manager.defaultEditor = "cursor"
        #expect(defaults.string(forKey: "defaultEditor") == "cursor")
    }

    @Test func writingCustomEditorCommandPersistsToDefaults() {
        let (defaults, cleanup) = makeIsolatedDefaults()
        defer { cleanup() }
        let manager = SettingsManager(defaults: defaults)
        manager.customEditorCommand = "/usr/local/bin/myeditor"
        #expect(defaults.string(forKey: "customEditorCommand") == "/usr/local/bin/myeditor")
    }

    @Test func multipleInstancesOnSameSuiteSeeEachOthersWrites() {
        let (defaults, cleanup) = makeIsolatedDefaults()
        defer { cleanup() }
        let manager1 = SettingsManager(defaults: defaults)
        manager1.defaultAITool = "anthropic"
        let manager2 = SettingsManager(defaults: defaults)
        #expect(manager2.defaultAITool == "anthropic")
    }
}
