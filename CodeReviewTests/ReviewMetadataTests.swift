import Foundation
import Testing

@testable import CodeReview

@Suite("ReviewMetadata.makeID")
struct ReviewMetadataTests {

    @Test func makeIDStartsWithReviewPrefix() {
        let id = ReviewMetadata.makeID()
        #expect(id.hasPrefix("review-"))
    }

    @Test func makeIDContainsTimestampSegment() throws {
        let id = ReviewMetadata.makeID()
        let parts = id.components(separatedBy: "-")
        try #require(parts.count >= 3)
        let datePart = parts[1]
        let timePart = parts[2]
        #expect(datePart.count == 8)
        #expect(timePart.count == 6)
        #expect(datePart.allSatisfy { $0.isNumber })
        #expect(timePart.allSatisfy { $0.isNumber })
    }

    @Test func makeIDHasSixCharLowercaseSuffix() {
        let id = ReviewMetadata.makeID()
        let suffix = id.components(separatedBy: "-").last ?? ""
        #expect(suffix.count == 6)
        #expect(suffix == suffix.lowercased())
    }

    @Test func makeIDIsUniqueAcrossManyCalls() {
        let ids = (0..<100).map { _ in ReviewMetadata.makeID() }
        let unique = Set(ids)
        #expect(unique.count == 100)
    }
}
