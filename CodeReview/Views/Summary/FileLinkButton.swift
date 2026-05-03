import SwiftUI

struct FileLinkButton: View {
    let file: String
    let line: Int?
    let onSelect: (FileRef) -> Void

    var body: some View {
        Button {
            onSelect(FileRef(path: file, line: line))
        } label: {
            HStack(spacing: 4) {
                Image(systemName: "doc.text")
                    .font(.caption)
                Text(label)
                    .font(.caption.monospaced())
            }
            .foregroundStyle(Color.accentColor)
        }
        .buttonStyle(.plain)
        .help("Open \(label)")
        .contextMenu {
            Button("Copy File and Line") {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(label, forType: .string)
            }
            Button("Copy File Path") {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(file, forType: .string)
            }
        }
    }

    private var label: String {
        if let line { return "\(file):\(line)" }
        return file
    }
}
