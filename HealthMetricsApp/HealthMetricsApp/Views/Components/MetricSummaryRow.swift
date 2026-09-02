import SwiftUI

/// Eine Zeile der `MetricSummaryCard`: Ring links (Zahl steht nur hier), Titel daneben, Icon rechtsbündig.
struct MetricSummaryRow: View {
    let title: String
    let progress: Double
    let ringValue: String
    let color: Color
    let systemImage: String

    var body: some View {
        HStack(spacing: 14) {
            MetricProgressRing(progress: progress, displayValue: ringValue, color: color)

            Text(title)
                .font(.title3.bold())
                .foregroundStyle(.white)

            Spacer()

            Image(systemName: systemImage)
                .font(.title3)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 12)
    }
}
