import SwiftUI

struct ReviewSummarySection<Content: View>: View {
    let title: String
    let systemImage: String
    var copyText: String?
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 6) {
                Image(systemName: systemImage)
                    .foregroundStyle(Color.accentColor)
                Text(title)
                    .font(.title3.bold())
                Spacer()
                if let copyText, !copyText.isEmpty {
                    CopyButton(text: copyText, label: "Copy \(title)")
                }
            }
            content()
        }
    }
}
