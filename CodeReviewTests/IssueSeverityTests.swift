import Testing

@testable import CodeReview

@Suite("IssueSeverity")
struct IssueSeverityTests {

    @Test func priorityOrderingIsBlockingFirstSuggestionLast() {
        #expect(IssueSeverity.blocking.priority < IssueSeverity.high.priority)
        #expect(IssueSeverity.high.priority < IssueSeverity.medium.priority)
        #expect(IssueSeverity.medium.priority < IssueSeverity.low.priority)
        #expect(IssueSeverity.low.priority < IssueSeverity.suggestion.priority)
    }

    @Test func labelCapitalizesRawValue() {
        for severity in IssueSeverity.allCases {
            #expect(severity.label == severity.rawValue.capitalized)
        }
    }

    @Test func sortingByPriorityProducesExpectedOrder() {
        let shuffled: [IssueSeverity] = [.suggestion, .blocking, .low, .high, .medium]
        let sorted = shuffled.sorted { $0.priority < $1.priority }
        #expect(sorted == [.blocking, .high, .medium, .low, .suggestion])
    }

    @Test func allCasesContainsAllFiveSeverities() {
        #expect(IssueSeverity.allCases.count == 5)
        #expect(IssueSeverity.allCases.contains(.blocking))
        #expect(IssueSeverity.allCases.contains(.high))
        #expect(IssueSeverity.allCases.contains(.medium))
        #expect(IssueSeverity.allCases.contains(.low))
        #expect(IssueSeverity.allCases.contains(.suggestion))
    }
}
