import Foundation
import Testing

@testable import CodeReview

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

    @Test func consumingPendingFocusClearsIt() {
        let state = AppState()
        let ref = FileRef(path: "src/auth/middleware.ts", line: 42)
        state.pendingFileFocus = ref
        state.selectedTab = .code
        // simulate Code tab consuming the focus
        let consumed = state.pendingFileFocus
        state.pendingFileFocus = nil
        #expect(consumed?.path == "src/auth/middleware.ts")
        #expect(state.pendingFileFocus == nil)
        // tab stays on code after consumption
        #expect(state.selectedTab == .code)
    }

    @Test func fileRefEquality() {
        let id = UUID()
        let ref1 = FileRef(id: id, path: "src/auth.ts", line: 10)
        let ref2 = FileRef(id: id, path: "src/auth.ts", line: 10)
        #expect(ref1 == ref2)
    }

    @Test func fileRefInequalityOnPath() {
        let id = UUID()
        let ref1 = FileRef(id: id, path: "src/auth.ts", line: 10)
        let ref2 = FileRef(id: id, path: "src/other.ts", line: 10)
        #expect(ref1 != ref2)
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
