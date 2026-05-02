import SwiftUI

struct IssueIndicatorOverlay: View {
    let indicators: [GutterIndicator]
    let rowHeight: CGFloat
    let lineNumberWidth: CGFloat
    let onOpenInSummary: (IssueRef) -> Void

    private var gutterWidth: CGFloat { lineNumberWidth + 12 }

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(indicators) { indicator in
                IndicatorDotButton(
                    indicator: indicator,
                    gutterWidth: gutterWidth,
                    rowHeight: rowHeight,
                    onOpenInSummary: onOpenInSummary
                )
                .offset(y: CGFloat(indicator.rowIndex) * rowHeight)
            }
        }
        .frame(width: gutterWidth, alignment: .topLeading)
    }
}

private struct IndicatorDotButton: View {
    let indicator: GutterIndicator
    let gutterWidth: CGFloat
    let rowHeight: CGFloat
    let onOpenInSummary: (IssueRef) -> Void

    @State private var showPopover = false

    var body: some View {
        Button {
            showPopover.toggle()
        } label: {
            Color.clear
                .frame(width: gutterWidth, height: rowHeight)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(tooltipText)
        .popover(isPresented: $showPopover, arrowEdge: .trailing) {
            IssuePopoverContent(items: indicator.items) { ref in
                showPopover = false
                onOpenInSummary(ref)
            }
        }
    }

    private var tooltipText: String {
        guard indicator.items.count == 1 else {
            return "\(indicator.items.count) issues on this line"
        }
        return indicator.items[0].issue.title
    }
}

private struct IssuePopoverContent: View {
    let items: [IndicatorItem]
    let onOpenInSummary: (IssueRef) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(items.indices, id: \.self) { idx in
                if idx > 0 { Divider() }
                IssuePopoverRow(item: items[idx], onOpenInSummary: onOpenInSummary)
            }
        }
        .frame(width: 360)
    }
}

private struct IssuePopoverRow: View {
    let item: IndicatorItem
    let onOpenInSummary: (IssueRef) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 8) {
                SeverityBadge(severity: item.issue.severity)
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.issue.title)
                        .font(.headline)
                    if let file = item.issue.file {
                        let label = item.issue.line.map { "\(file):\($0)" } ?? file
                        Text(label)
                            .font(.caption.monospaced())
                            .foregroundStyle(.secondary)
                    }
                }
            }
            if !item.issue.body.isEmpty {
                Divider()
                ScrollView {
                    MarkdownText(text: item.issue.body)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(maxHeight: 240)
            }
            HStack {
                Spacer()
                Button("Open in Summary") {
                    onOpenInSummary(item.ref)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
            }
        }
        .padding(14)
    }
}

extension IssueSeverity {
    var indicatorColor: Color {
        switch self {
        case .blocking: return .red
        case .high: return .orange
        case .medium: return Color(red: 0.7, green: 0.55, blue: 0.0)
        case .low: return .blue
        case .suggestion: return .gray
        }
    }

}
