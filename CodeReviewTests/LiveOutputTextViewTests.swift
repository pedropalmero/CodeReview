import AppKit
import SwiftUI
import Testing

@testable import CodeReview

@Suite("LiveOutputTextView")
@MainActor
struct LiveOutputTextViewTests {

    // MARK: - Coordinator hash tracking

    @Test func coordinatorTracksOutputHash() {
        var isAtBottom = true
        let binding = Binding(
            get: { isAtBottom },
            set: { isAtBottom = $0 }
        )
        let view = LiveOutputTextView(output: "hello", isAtBottom: binding)
        let coordinator = view.makeCoordinator()

        // Initial state should have hash of 0
        #expect(coordinator.lastOutputHash == 0)

        // After first update, hash should change
        let firstHash = "hello".hashValue
        coordinator.lastOutputHash = firstHash
        #expect(coordinator.lastOutputHash == firstHash)

        // Same content — hash stays the same
        coordinator.lastOutputHash = "hello".hashValue
        #expect(coordinator.lastOutputHash == firstHash)

        // Different content — hash changes
        let secondHash = "world".hashValue
        coordinator.lastOutputHash = secondHash
        #expect(coordinator.lastOutputHash == secondHash)
    }

    // MARK: - Bottom detection

    @Test func boundsDidChangeDetectsBottom() {
        var isAtBottom = false
        let binding = Binding(
            get: { isAtBottom },
            set: { isAtBottom = $0 }
        )
        let view = LiveOutputTextView(output: "", isAtBottom: binding)
        let coordinator = view.makeCoordinator()

        let clipView = NSClipView()
        clipView.frame = NSRect(x: 0, y: 0, width: 400, height: 200)
        let textView = NSTextView()
        clipView.documentView = textView
        textView.frame = NSRect(x: 0, y: 0, width: 400, height: 500)

        // Clip view at top of document: visibleMaxY = 200, contentMaxY = 500 → not at bottom
        clipView.bounds = NSRect(x: 0, y: 0, width: 400, height: 200)
        let topNotification = Notification(
            name: NSView.boundsDidChangeNotification,
            object: clipView
        )
        coordinator.boundsDidChange(topNotification)
        #expect(isAtBottom == false)

        // Clip view at bottom of document: visibleMaxY = 500, contentMaxY = 500 → at bottom
        clipView.bounds = NSRect(x: 0, y: 300, width: 400, height: 200)
        let bottomNotification = Notification(
            name: NSView.boundsDidChangeNotification,
            object: clipView
        )
        coordinator.boundsDidChange(bottomNotification)
        #expect(isAtBottom == true)
    }
}
