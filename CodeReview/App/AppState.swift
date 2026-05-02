import Foundation
import Observation

@Observable
@MainActor
final class AppState {
    var selectedReviewID: String?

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
