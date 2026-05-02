import Foundation
import Observation

enum ReviewTab: Hashable {
    case summary
    case code
}

@Observable
@MainActor
final class AppState {
    var selectedReviewID: String?
    var selectedTab: ReviewTab = .summary
    var pendingFileFocus: FileRef?

    let reviewStore: ReviewStore
    let settings: SettingsManager
    let reviewRunner: ReviewRunner

    init() {
        let store = ReviewStore()
        reviewStore = store
        settings = SettingsManager()
        reviewRunner = ReviewRunner(store: store)
    }
}
