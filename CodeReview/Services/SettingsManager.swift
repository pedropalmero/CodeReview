import Foundation
import Observation

@Observable
@MainActor
final class SettingsManager {
    let defaults: UserDefaults

    var defaultAITool: String {
        didSet { defaults.set(defaultAITool, forKey: Keys.defaultAITool) }
    }
    var defaultEditor: String {
        didSet { defaults.set(defaultEditor, forKey: Keys.defaultEditor) }
    }
    var customEditorCommand: String {
        didSet { defaults.set(customEditorCommand, forKey: Keys.customEditorCommand) }
    }

    private enum Keys {
        static let defaultAITool = "defaultAITool"
        static let defaultEditor = "defaultEditor"
        static let customEditorCommand = "customEditorCommand"
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.defaultAITool = defaults.string(forKey: Keys.defaultAITool) ?? "claude"
        self.defaultEditor = defaults.string(forKey: Keys.defaultEditor) ?? "zed"
        self.customEditorCommand = defaults.string(forKey: Keys.customEditorCommand) ?? ""
    }
}
