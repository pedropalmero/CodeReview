import AppKit
import SwiftUI

struct LiveOutputTextView: NSViewRepresentable {
    let output: String
    @Binding var isAtBottom: Bool

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSScrollView()
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.autohidesScrollers = true
        scrollView.autoresizingMask = [.width, .height]

        let textView = NSTextView()
        textView.isEditable = false
        textView.isSelectable = true
        textView.drawsBackground = true
        textView.backgroundColor = NSColor.textBackgroundColor
        textView.isRichText = false
        textView.textContainerInset = NSSize(width: 12, height: 12)
        textView.textContainer?.lineFragmentPadding = 0
        textView.textContainer?.widthTracksTextView = true
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.autoresizingMask = [.width]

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

        let font = NSFont.monospacedSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)
        textView.font = font
        textView.textColor = NSColor.labelColor

        scrollView.documentView = textView

        // Observe scroll to detect when user leaves the bottom
        scrollView.contentView.postsBoundsChangedNotifications = true
        NotificationCenter.default.addObserver(
            context.coordinator,
            selector: #selector(Coordinator.boundsDidChange(_:)),
            name: NSView.boundsDidChangeNotification,
            object: scrollView.contentView
        )

        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        guard let textView = scrollView.documentView as? NSTextView else { return }

        let newHash = output.hashValue
        guard newHash != context.coordinator.lastOutputHash else { return }
        context.coordinator.lastOutputHash = newHash

        let shouldScroll = isAtBottom
        let attributed = NSAttributedString(
            string: output,
            attributes: textView.typingAttributes
        )
        textView.textStorage?.setAttributedString(attributed)

        if shouldScroll {
            scrollToBottom(textView)
        }
    }

    static func dismantleNSView(_ scrollView: NSScrollView, coordinator: Coordinator) {
        NotificationCenter.default.removeObserver(
            coordinator,
            name: NSView.boundsDidChangeNotification,
            object: nil
        )
    }

    private func scrollToBottom(_ textView: NSTextView) {
        textView.layoutManager?.ensureLayout(for: textView.textContainer!)
        let maxY = textView.frame.maxY
        let clipHeight = textView.enclosingScrollView?.contentView.frame.height ?? 0
        let newOrigin = CGPoint(x: 0, y: max(0, maxY - clipHeight))
        textView.scroll(newOrigin)
    }

    @MainActor
    final class Coordinator: NSObject {
        private let parent: LiveOutputTextView
        var lastOutputHash: Int = 0

        init(_ parent: LiveOutputTextView) {
            self.parent = parent
        }

        @objc func boundsDidChange(_ notification: Notification) {
            guard
                let clipView = notification.object as? NSClipView,
                let textView = clipView.documentView as? NSTextView
            else { return }

            let visibleMaxY = clipView.bounds.maxY
            let contentMaxY = textView.frame.maxY
            let threshold: CGFloat = 20
            let atBottom = contentMaxY - visibleMaxY <= threshold

            if parent.isAtBottom != atBottom {
                parent.isAtBottom = atBottom
            }
        }
    }
}
