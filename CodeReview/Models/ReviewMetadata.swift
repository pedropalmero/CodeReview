import Foundation

struct ReviewMetadata: Codable, Identifiable, Hashable, Sendable {
    let id: String
    let repositoryName: String
    let repositoryPath: String
    let scope: ReviewScope
    let aiTool: String
    var status: ReviewStatus
    let createdAt: Date
    var completedAt: Date?
    var errorMessage: String?
    var exitCode: Int32?

    static func makeID() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        let timestamp = formatter.string(from: Date())
        let suffix = String(UUID().uuidString.prefix(6)).lowercased()
        return "review-\(timestamp)-\(suffix)"
    }
}

enum ReviewScope: Codable, Hashable, Sendable {
    case branch(head: String, base: String)
    case githubPR(url: String, number: Int, repo: String)
}

enum ReviewStatus: String, Codable, Hashable, Sendable, CaseIterable {
    case pending
    case running
    case completed
    case failed
}
