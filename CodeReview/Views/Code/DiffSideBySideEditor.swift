import CodeEditorView
import LanguageSupport
import SwiftUI

struct DiffSideBySideEditor: View {
    let aligned: AlignedDiff
    let language: LanguageConfiguration

    static let lineHeight: CGFloat = 20
    static let verticalChrome: CGFloat = 8

    static func contentHeight(for aligned: AlignedDiff) -> CGFloat {
        let rows = max(aligned.rows.count, 2)
        return CGFloat(rows) * lineHeight + verticalChrome
    }

    @State private var position = CodeEditor.Position()
    @State private var leftMessages: Set<TextLocated<Message>> = []
    @State private var rightMessages: Set<TextLocated<Message>> = []

    private var leftBinding: Binding<String> {
        Binding(get: { aligned.leftText }, set: { _ in })
    }

    private var rightBinding: Binding<String> {
        Binding(get: { aligned.rightText }, set: { _ in })
    }

    var body: some View {
        HStack(spacing: 0) {
            CodeEditor(
                text: leftBinding,
                position: $position,
                messages: $leftMessages,
                language: language
            )
            Divider()
            CodeEditor(
                text: rightBinding,
                position: $position,
                messages: $rightMessages,
                language: language
            )
        }
        .environment(
            \.codeEditorLayoutConfiguration,
            CodeEditor.LayoutConfiguration(showMinimap: false, wrapText: false)
        )
        .onAppear { buildMessages() }
    }

    private func buildMessages() {
        var left: Set<TextLocated<Message>> = []
        var right: Set<TextLocated<Message>> = []

        for (row, kind) in aligned.leftKinds.enumerated() where kind == .deletion {
            left.insert(
                TextLocated(
                    location: TextLocation(zeroBasedLine: row, column: 0),
                    entity: Message(category: .error, length: 0, summary: "", description: nil, telescope: 0)
                ))
        }

        for (row, kind) in aligned.rightKinds.enumerated() where kind == .addition {
            right.insert(
                TextLocated(
                    location: TextLocation(zeroBasedLine: row, column: 0),
                    entity: Message(category: .warning, length: 0, summary: "", description: nil, telescope: 0)
                ))
        }

        leftMessages = left
        rightMessages = right
    }
}
