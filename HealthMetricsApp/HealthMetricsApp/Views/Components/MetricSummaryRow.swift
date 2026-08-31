import SwiftUI

/// Eine Zeile der `MetricSummaryCard`: Ring links, Titel + großer Wert daneben, Icon rechtsbündig.
struct MetricSummaryRow: View {
    let title: String
    let progress: Double
    let ringValue: String
    let valueText: String
    let color: Color
    let systemImage: String

    var body: some View {
        HStack(spacing: 14) {
            MetricProgressRing(progress: progress, displayValue: ringValue, color: color)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Text(valueText)
                    .font(.title2.bold())
                    .foregroundStyle(.white)
            }

            Spacer()

            Image(systemName: systemImage)
                .font(.title3)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 12)
    }
}
