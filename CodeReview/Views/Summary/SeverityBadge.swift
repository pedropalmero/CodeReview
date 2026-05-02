import SwiftUI

struct SeverityBadge: View {
    let severity: IssueSeverity

    var body: some View {
        Text(severity.label)
            .font(.caption.bold())
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(severityColor.opacity(0.15))
            .foregroundStyle(severityColor)
            .clipShape(Capsule())
    }

    private var severityColor: Color {
        switch severity {
        case .blocking: return .red
        case .high: return .orange
        case .medium: return .yellow
        case .low: return .blue
        case .suggestion: return .gray
        }
    }
}
