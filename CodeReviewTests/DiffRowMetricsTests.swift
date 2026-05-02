import Foundation
import Testing

@testable import CodeReview

@Suite("DiffRowMetrics")
struct DiffRowMetricsTests {

    @Test func widthScalesWithDigitCount() {
        let smallRows: [AlignedRow] = [
            AlignedRow(left: .content("a", lineNumber: 1), right: .content("a", lineNumber: 1), isContext: true)
        ]
        let mediumRows: [AlignedRow] = [
            AlignedRow(left: .content("a", lineNumber: 999), right: .content("a", lineNumber: 999), isContext: true)
        ]
        let largeRows: [AlignedRow] = [
            AlignedRow(
                left: .content("a", lineNumber: 12_345), right: .content("a", lineNumber: 12_345), isContext: true)
        ]

        let small = DiffRowMetrics.lineNumberWidth(for: smallRows)
        let medium = DiffRowMetrics.lineNumberWidth(for: mediumRows)
        let large = DiffRowMetrics.lineNumberWidth(for: largeRows)

        #expect(small < medium)
        #expect(medium < large)
    }

    @Test func widthHasMinimumForEmptyOrPaddingRows() {
        let paddingRows: [AlignedRow] = [
            AlignedRow(left: .padding, right: .padding, isContext: false)
        ]
        let width = DiffRowMetrics.lineNumberWidth(for: paddingRows)
        // Two-digit minimum (so widths don't jitter for tiny diffs).
        #expect(width >= 2 * 8)
    }

    @Test func widthUsesMaxAcrossSides() {
        let rows: [AlignedRow] = [
            AlignedRow(left: .content("a", lineNumber: 5), right: .content("a", lineNumber: 5_000), isContext: true)
        ]
        let width = DiffRowMetrics.lineNumberWidth(for: rows)
        // Should reflect the 4-digit right-side line number, not the 1-digit left.
        #expect(width >= 4 * 8)
    }
}
