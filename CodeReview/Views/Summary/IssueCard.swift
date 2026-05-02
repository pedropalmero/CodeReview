import SwiftUI

struct IssueCard: View {
    let issue: ReviewIssue
    let onSelectFile: (FileRef) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 10) {
                SeverityBadge(severity: issue.severity)
                VStack(alignment: .leading, spacing: 4) {
                    Text(issue.title)
                        .font(.subheadline.bold())
                    if let file = issue.file {
                        FileLinkButton(file: file, line: issue.line, onSelect: onSelectFile)
                    }
                }
                Spacer()
            }
            if !issue.body.isEmpty {
                MarkdownText(text: issue.body)
                    .font(.body)
                    .foregroundStyle(.primary)
            }
        }
        .padding(14)
        .background(Color(nsColor: .controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay {
            RoundedRectangle(cornerRadius: 8)
                .strokeBorder(Color(nsColor: .separatorColor), lineWidth: 1)
        }
    }
}
