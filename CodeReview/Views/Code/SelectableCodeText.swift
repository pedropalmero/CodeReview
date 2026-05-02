import AppKit
import SwiftUI

struct SelectableCodeText: NSViewRepresentable {
    let text: String
    let rowCount: Int
    let rowHeight: CGFloat
    let dataHash: Int

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> NSTextView {
        let textView = NSTextView()
        textView.isEditable = false
        textView.isSelectable = true
        textView.drawsBackground = false
        textView.isRichText = false
        textView.textContainerInset = .zero
        textView.textContainer?.lineFragmentPadding = 0
        textView.textContainer?.widthTracksTextView = true
        textView.isVerticallyResizable = false
        textView.isHorizontallyResizable = false
        textView.autoresizingMask = [.width]
        // Disable features that add overhead even on non-editable views
        textView.allowsUndo = false
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.isAutomaticDataDetectionEnabled = false
        textView.isAutomaticLinkDetectionEnabled = false
        textView.smartInsertDeleteEnabled = false
        textView.isAutomaticSpellingCorrectionEnabled = false
        textView.usesFindBar = false
        textView.usesFontPanel = false
        textView.usesRuler = false
        return textView
    }

    func updateNSView(_ textView: NSTextView, context: Context) {
        guard dataHash != context.coordinator.lastDataHash else { return }
        context.coordinator.lastDataHash = dataHash
        textView.textStorage?.setAttributedString(makeAttributedString())
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: NSTextView, context: Context) -> CGSize? {
        CGSize(width: proposal.width ?? 0, height: rowHeight * CGFloat(rowCount))
    }

    private func makeAttributedString() -> NSAttributedString {
        let font = NSFont.monospacedSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)
        let style = NSMutableParagraphStyle()
        style.minimumLineHeight = rowHeight
        style.maximumLineHeight = rowHeight
        style.lineBreakMode = .byTruncatingTail
        let attrs: [NSAttributedString.Key: Any] = [.font: font, .paragraphStyle: style]

        return NSAttributedString(string: text, attributes: attrs)
    }

    final class Coordinator {
        var lastDataHash: Int = 0
    }
}
