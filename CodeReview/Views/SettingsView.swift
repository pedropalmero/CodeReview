import SwiftUI

struct SettingsView: View {
    var body: some View {
        TabView {
            AISettingsTab()
                .tabItem { Label("AI Tools", systemImage: "cpu") }
            EditorSettingsTab()
                .tabItem { Label("Editor", systemImage: "pencil") }
        }
        .frame(width: 480, height: 320)
    }
}

// MARK: - AI Tools tab

struct AISettingsTab: View {
    @Environment(SettingsManager.self) private var settings

    private let tools = ["claude", "codex", "opencode", "amp"]

    var body: some View {
        Form {
            Section("Default AI Tool") {
                ForEach(tools, id: \.self) { tool in
                    HStack {
                        Label {
                            Text(tool.capitalized)
                        } icon: {
                            Image(systemName: Process.isInstalled(tool) ? "checkmark.circle.fill" : "xmark.circle")
                                .foregroundStyle(Process.isInstalled(tool) ? Color.green : Color.secondary)
                        }
                        Spacer()
                        if settings.defaultAITool == tool {
                            Image(systemName: "checkmark")
                                .foregroundStyle(Color.accentColor)
                        }
                    }
                    .contentShape(Rectangle())
                    .onTapGesture { settings.defaultAITool = tool }
                }
            }
        }
        .formStyle(.grouped)
        .padding()
    }
}

// MARK: - Editor tab

struct EditorSettingsTab: View {
    @Environment(SettingsManager.self) private var settings

    private struct EditorOption: Identifiable {
        let id: String
        let label: String
        let command: String
    }

    private let editors: [EditorOption] = [
        .init(id: "zed", label: "Zed", command: "zed"),
        .init(id: "code", label: "VS Code", command: "code"),
        .init(id: "cursor", label: "Cursor", command: "cursor"),
        .init(id: "xed", label: "Xcode", command: "xed"),
        .init(id: "custom", label: "Custom", command: "")
    ]

    var body: some View {
        Form {
            Section("Editor") {
                ForEach(editors) { editor in
                    HStack {
                        Label {
                            Text(editor.label)
                        } icon: {
                            if editor.id == "custom" {
                                Image(systemName: "wrench")
                                    .foregroundStyle(Color.secondary)
                            } else {
                                Image(
                                    systemName: Process.isInstalled(editor.command)
                                        ? "checkmark.circle.fill" : "xmark.circle"
                                )
                                .foregroundStyle(Process.isInstalled(editor.command) ? Color.green : Color.secondary)
                            }
                        }
                        Spacer()
                        if settings.defaultEditor == editor.id {
                            Image(systemName: "checkmark")
                                .foregroundStyle(Color.accentColor)
                        }
                    }
                    .contentShape(Rectangle())
                    .onTapGesture { settings.defaultEditor = editor.id }
                }
            }

            if settings.defaultEditor == "custom" {
                Section("Custom Command") {
                    TextField(
                        "e.g. /usr/local/bin/myeditor {file}:{line}",
                        text: Binding(
                            get: { settings.customEditorCommand },
                            set: { settings.customEditorCommand = $0 }
                        )
                    )
                    Text("Use {file} and {line} as placeholders.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .formStyle(.grouped)
        .padding()
    }
}
