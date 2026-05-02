import Foundation

struct Repository: Codable, Identifiable, Hashable, Sendable {
    let id: UUID
    var name: String
    var path: String
    var defaultBaseBranch: String
    var addedAt: Date
    var lastReviewDate: Date?

    init(
        id: UUID = UUID(),
        name: String,
        path: String,
        defaultBaseBranch: String = "main"
    ) {
        self.id = id
        self.name = name
        self.path = path
        self.defaultBaseBranch = defaultBaseBranch
        self.addedAt = Date()
        self.lastReviewDate = nil
    }
}
