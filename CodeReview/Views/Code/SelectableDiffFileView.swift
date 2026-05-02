import AppKit
import SwiftUI

struct DiffFileRenderData: Equatable, Sendable {
    let rowCount: Int
    let lineNumberWidth: CGFloat
    let rowHeight: CGFloat
    let left: DiffSideRenderData
    let right: DiffSideRenderData

    static func make(
        from aligned: AlignedDiff,
        lineNumberWidth: CGFloat,
        rowHeight: CGFloat = DiffRowMetrics.rowHeight
    ) -> DiffFileRenderData {
        DiffFileRenderData(
            rowCount: aligned.rows.count,
            lineNumberWidth: lineNumberWidth,
            rowHeight: rowHeight,
            left: DiffSideRenderData.make(rows: aligned.rows, isLeft: true),
            right: DiffSideRenderData.make(rows: aligned.rows, isLeft: false)
        )
    }
}

struct DiffSideRenderData: Equatable, Sendable {
    let text: String
    let lineNumbers: [String]
    let backgroundSegments: [DiffBackgroundSegment]
    let fingerprint: Int

    static func make(rows: [AlignedRow], isLeft: Bool) -> DiffSideRenderData {
        var lines: [String] = []
        var lineNumbers: [String] = []
        var segments: [DiffBackgroundSegment] = []
        var activeStyle: DiffBackgroundStyle?
        var activeStart = 0
        var hasher = Hasher()

        hasher.combine(isLeft)
        hasher.combine(rows.count)

        for (index, row) in rows.enumerated() {
            let side = isLeft ? row.left : row.right
            switch side {
            case .content(let raw, let number):
                lines.append(raw)
                lineNumbers.append(number > 0 ? String(number) : "")
                hasher.combine(raw)
                hasher.combine(number)
            case .padding:
                lines.append(" ")
                lineNumbers.append("")
                hasher.combine("")
                hasher.combine(0)
            }

            let style = DiffBackgroundStyle.make(row: row, isLeft: isLeft)
            if style != activeStyle {
                if let activeStyle {
                    segments.append(
                        DiffBackgroundSegment(startRow: activeStart, rowCount: index - activeStart, style: activeStyle))
                }
                activeStyle = style
                activeStart = index
            }
        }

        if let activeStyle {
            segments.append(
                DiffBackgroundSegment(startRow: activeStart, rowCount: rows.count - activeStart, style: activeStyle))
        }

        let text = lines.isEmpty ? "" : lines.joined(separator: "\n") + "\n"
        hasher.combine(text.count)

        return DiffSideRenderData(
            text: text,
            lineNumbers: lineNumbers,
            backgroundSegments: segments,
            fingerprint: hasher.finalize()
        )
    }
}

struct DiffBackgroundSegment: Equatable, Sendable {
    let startRow: Int
    let rowCount: Int
    let style: DiffBackgroundStyle
}

enum DiffBackgroundStyle: Equatable, Sendable {
    case padding
    case deletion
    case addition

    static func make(row: AlignedRow, isLeft: Bool) -> DiffBackgroundStyle? {
        let side = isLeft ? row.left : row.right
        switch side {
        case .padding:
            return .padding
        case .content:
            guard !row.isContext else { return nil }
            return isLeft ? .deletion : .addition
        }
    }

    var color: Color {
        switch self {
        case .padding:
            return Color.gray.opacity(0.08)
        case .deletion:
            return Color.red.opacity(0.18)
        case .addition:
            return Color.green.opacity(0.18)
        }
    }
}

struct SelectableDiffFileView: View {
    let renderData: DiffFileRenderData
    var leftIndicators: [GutterIndicator] = []
    var rightIndicators: [GutterIndicator] = []
    var issueAnchors: [IssueNavigationItem] = []
    var onOpenInSummary: ((IssueRef) -> Void)?

    var body: some View {
        HStack(spacing: 0) {
            diffSide(
                renderData.left,
                indicators: leftIndicators,
                anchors: issueAnchors.filter { $0.side == .left }
            )
            Divider()
            diffSide(
                renderData.right,
                indicators: rightIndicators,
                anchors: issueAnchors.filter { $0.side == .right }
            )
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    @ViewBuilder
    private func diffSide(
        _ side: DiffSideRenderData,
        indicators: [GutterIndicator],
        anchors: [IssueNavigationItem]
    ) -> some View {
        let indicatorRows = Dictionary(
            indicators.map { indicator -> (Int, IssueSeverity) in
                let worst =
                    indicator.items
                    .min { $0.issue.severity.priority < $1.issue.severity.priority }?.issue.severity ?? .medium
                return (indicator.rowIndex, worst)
            },
            uniquingKeysWith: { first, _ in first }
        )
        ZStack(alignment: .topLeading) {
            DiffBackgroundCanvas(
                segments: side.backgroundSegments,
                rowCount: renderData.rowCount,
                rowHeight: renderData.rowHeight
            )
            HStack(spacing: 0) {
                DiffLineNumberGutterView(
                    lineNumbers: side.lineNumbers,
                    fingerprint: side.fingerprint,
                    lineNumberWidth: renderData.lineNumberWidth,
                    rowHeight: renderData.rowHeight,
                    indicatorRows: indicatorRows
                )
                SelectableCodeText(
                    text: side.text,
                    rowCount: renderData.rowCount,
                    rowHeight: renderData.rowHeight,
                    dataHash: side.fingerprint
                )
                .padding(.leading, 4)
            }
            ForEach(anchors) { anchor in
                VStack(spacing: 0) {
                    Color.clear
                        .frame(height: CGFloat(anchor.rowIndex) * renderData.rowHeight)
                    Color.clear
                        .frame(width: 1, height: 1)
                        .id(anchor.ref.scrollAnchor)
                }
            }
            if !indicators.isEmpty, let openInSummary = onOpenInSummary {
                IssueIndicatorOverlay(
                    indicators: indicators,
                    rowHeight: renderData.rowHeight,
                    lineNumberWidth: renderData.lineNumberWidth,
                    onOpenInSummary: openInSummary
                )
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }
}

private struct DiffBackgroundCanvas: View {
    let segments: [DiffBackgroundSegment]
    let rowCount: Int
    let rowHeight: CGFloat

    var body: some View {
        Canvas { context, size in
            for segment in segments {
                let rect = CGRect(
                    x: 0,
                    y: CGFloat(segment.startRow) * rowHeight,
                    width: size.width,
                    height: CGFloat(segment.rowCount) * rowHeight
                )
                context.fill(Path(rect), with: .color(segment.style.color))
            }
        }
        .frame(height: rowHeight * CGFloat(rowCount))
        .frame(maxWidth: .infinity)
    }
}

private struct DiffLineNumberGutterView: NSViewRepresentable {
    let lineNumbers: [String]
    let fingerprint: Int
    let lineNumberWidth: CGFloat
    let rowHeight: CGFloat
    var indicatorRows: [Int: IssueSeverity] = [:]

    private var totalWidth: CGFloat { lineNumberWidth + 12 }

    func makeNSView(context: Context) -> DiffLineNumberGutterNSView {
        let view = DiffLineNumberGutterNSView()
        view.update(
            lineNumbers: lineNumbers,
            fingerprint: fingerprint,
            lineNumberWidth: lineNumberWidth,
            rowHeight: rowHeight,
            indicatorRows: indicatorRows
        )
        return view
    }

    func updateNSView(_ view: DiffLineNumberGutterNSView, context: Context) {
        view.update(
            lineNumbers: lineNumbers,
            fingerprint: fingerprint,
            lineNumberWidth: lineNumberWidth,
            rowHeight: rowHeight,
            indicatorRows: indicatorRows
        )
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: DiffLineNumberGutterNSView, context: Context) -> CGSize? {
        CGSize(width: totalWidth, height: rowHeight * CGFloat(lineNumbers.count))
    }
}

private final class DiffLineNumberGutterNSView: NSView {
    private var lineNumbers: [String] = []
    private var fingerprint = 0
    private var lineNumberWidth: CGFloat = 0
    private var rowHeight: CGFloat = DiffRowMetrics.rowHeight
    private var indicatorRows: [Int: IssueSeverity] = [:]
    private let font = NSFont.monospacedSystemFont(ofSize: NSFont.smallSystemFontSize, weight: .regular)

    override var isFlipped: Bool { true }

    func update(
        lineNumbers: [String],
        fingerprint: Int,
        lineNumberWidth: CGFloat,
        rowHeight: CGFloat,
        indicatorRows: [Int: IssueSeverity]
    ) {
        guard
            self.fingerprint != fingerprint || self.lineNumberWidth != lineNumberWidth || self.rowHeight != rowHeight
                || self.lineNumbers.count != lineNumbers.count || self.indicatorRows != indicatorRows
        else { return }

        self.lineNumbers = lineNumbers
        self.fingerprint = fingerprint
        self.lineNumberWidth = lineNumberWidth
        self.rowHeight = rowHeight
        self.indicatorRows = indicatorRows
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        guard rowHeight > 0, !lineNumbers.isEmpty else { return }

        guard
            let range = DiffLineNumberGutterDrawRange.rowRange(
                dirtyRect: dirtyRect,
                rowHeight: rowHeight,
                rowCount: lineNumbers.count
            )
        else { return }

        for index in range {
            if let severity = indicatorRows[index] {
                let rowRect = CGRect(
                    x: 0,
                    y: CGFloat(index) * rowHeight,
                    width: bounds.width,
                    height: rowHeight
                )
                severity.indicatorNSColor.setFill()
                rowRect.fill()
            }
        }

        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .right
        let defaultAttributes: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: NSColor.secondaryLabelColor,
            .paragraphStyle: paragraph
        ]
        let highlightedAttributes: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: NSColor.white,
            .paragraphStyle: paragraph
        ]

        for index in range {
            let number = lineNumbers[index]
            guard !number.isEmpty else { continue }
            let attributes = indicatorRows[index] != nil ? highlightedAttributes : defaultAttributes
            NSString(string: number).draw(
                in: CGRect(
                    x: 0,
                    y: CGFloat(index) * rowHeight + 1,
                    width: lineNumberWidth + 6,
                    height: rowHeight
                ),
                withAttributes: attributes
            )
        }
    }
}

enum DiffLineNumberGutterDrawRange {
    static func rowRange(dirtyRect: CGRect, rowHeight: CGFloat, rowCount: Int) -> Range<Int>? {
        guard
            rowHeight.isFinite,
            rowHeight > 0,
            rowCount > 0,
            dirtyRect.minY.isFinite,
            dirtyRect.maxY.isFinite,
            !dirtyRect.isEmpty,
            !dirtyRect.isNull
        else { return nil }

        let lower = Int(floor(dirtyRect.minY / rowHeight))
        let upper = Int(ceil(dirtyRect.maxY / rowHeight))
        let start = min(max(0, lower), rowCount)
        let end = min(max(0, upper), rowCount)

        guard start < end else { return nil }
        return start..<end
    }
}

extension IssueSeverity {
    var indicatorNSColor: NSColor {
        switch self {
        case .blocking: return .systemRed
        case .high: return .systemOrange
        case .medium: return NSColor(red: 0.7, green: 0.55, blue: 0.0, alpha: 1.0)
        case .low: return .systemBlue
        case .suggestion: return .systemGray
        }
    }
}
