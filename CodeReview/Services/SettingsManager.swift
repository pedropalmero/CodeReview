import Foundation
import Observation

@Observable
@MainActor
final class SettingsManager {
    var defaultAITool: String {
        didSet { UserDefaults.standard.set(defaultAITool, forKey: Keys.defaultAITool) }
    }
    var defaultEditor: String {
        didSet { UserDefaults.standard.set(defaultEditor, forKey: Keys.defaultEditor) }
    }
    var customEditorCommand: String {
        didSet { UserDefaults.standard.set(customEditorCommand, forKey: Keys.customEditorCommand) }
    }

    private enum Keys {
        static let defaultAITool = "defaultAITool"
        static let defaultEditor = "defaultEditor"
        static let customEditorCommand = "customEditorCommand"
    }

    init() {
        self.defaultAITool = UserDefaults.standard.string(forKey: Keys.defaultAITool) ?? "claude"
        self.defaultEditor = UserDefaults.standard.string(forKey: Keys.defaultEditor) ?? "zed"
        self.customEditorCommand = UserDefaults.standard.string(forKey: Keys.customEditorCommand) ?? ""
    }
}
