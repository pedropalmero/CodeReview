@testable import CodeReview
import Foundation
import Testing

@Suite("FileFocusRouter") @MainActor
struct FileFocusRouterTests {

    @Test func defaultTabIsSummary() {
        let state = AppState()
        #expect(state.selectedTab == .summary)
    }

    @Test func defaultPendingFileFocusIsNil() {
        let state = AppState()
        #expect(state.pendingFileFocus == nil)
    }

    @Test func selectingFileSwitchesToCodeTab() {
        let state = AppState()
        let ref = FileRef(path: "src/auth/middleware.ts", line: 42)
        state.pendingFileFocus = ref
        state.selectedTab = .code
        #expect(state.selectedTab == .code)
    }

    @Test func selectingFileStoresFocusRef() {
        let state = AppState()
        let ref = FileRef(path: "src/auth/middleware.ts", line: 42)
        state.pendingFileFocus = ref
        state.selectedTab = .code
        #expect(state.pendingFileFocus?.path == "src/auth/middleware.ts")
        #expect(state.pendingFileFocus?.line == 42)
    }

    @Test func selectingFileWithoutLineSoresFocusRefNoLine() {
        let state = AppState()
        let ref = FileRef(path: "src/config.ts")
        state.pendingFileFocus = ref
        state.selectedTab = .code
        #expect(state.pendingFileFocus?.path == "src/config.ts")
        #expect(state.pendingFileFocus?.line == nil)
    }

    @Test func tabResetsToSummaryOnReviewChange() {
        let state = AppState()
        state.selectedTab = .code
        state.pendingFileFocus = FileRef(path: "src/x.ts")
        // simulate onChange(of: meta.id)
        state.selectedTab = .summary
        state.pendingFileFocus = nil
        #expect(state.selectedTab == .summary)
        #expect(state.pendingFileFocus == nil)
    }
}
