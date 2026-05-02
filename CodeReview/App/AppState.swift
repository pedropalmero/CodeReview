import Foundation
import Observation

@Observable
@MainActor
final class AppState {
    var selectedReviewID: String?

    let reviewStore = ReviewStore()
    let settings = SettingsManager()
}
