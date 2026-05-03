import SwiftUI

struct CopyButton: View {
    let text: String
    var label: String = "Copy"
    var compact: Bool = false

    @State private var copied = false

    var body: some View {
        Button {
            performCopy()
        } label: {
            HStack(spacing: 4) {
                Image(systemName: copied ? "checkmark" : "doc.on.doc")
                if !compact {
                    Text(copied ? "Copied" : label)
                }
            }
            .font(.caption)
            .foregroundStyle(copied ? Color.green : Color.accentColor)
        }
        .buttonStyle(.borderless)
        .help(label)
        .disabled(text.isEmpty)
    }

    private func performCopy() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        copied = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            copied = false
        }
    }
}
