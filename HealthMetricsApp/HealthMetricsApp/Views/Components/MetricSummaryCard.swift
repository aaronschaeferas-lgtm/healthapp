import SwiftUI

/// Übersichtskarte oben im Dashboard: Schlaf/Erholung/Belastung untereinander statt nebeneinander,
/// als eigene Karte mit abgerundeten Ecken und dunkelgrauem Hintergrund (bewusst fest statt
/// hell/dunkel-adaptiv, analog zum dunklen WHOOP-Kartenlook im Referenz-Screenshot).
struct MetricSummaryCard: View {
    let sleepScore: Double     // 0-100
    let recoveryScore: Double  // 0-100
    let strainScore: Double    // 0-21

    private static let cardBackground = Color(white: 0.11)
    private static let dividerColor = Color.white.opacity(0.08)

    var body: some View {
        VStack(spacing: 0) {
            MetricSummaryRow(
                title: "Schlaf",
                progress: sleepScore / 100,
                ringValue: "\(Int(sleepScore.rounded()))",
                valueText: "\(Int(sleepScore.rounded())) %",
                color: .blue,
                systemImage: "moon.fill"
            )

            Rectangle().fill(Self.dividerColor).frame(height: 1)

            MetricSummaryRow(
                title: "Erholung",
                progress: recoveryScore / 100,
                ringValue: "\(Int(recoveryScore.rounded()))",
                valueText: "\(Int(recoveryScore.rounded())) %",
                color: .green,
                systemImage: "leaf.fill"
            )

            Rectangle().fill(Self.dividerColor).frame(height: 1)

            MetricSummaryRow(
                title: "Belastung",
                progress: strainScore / 21,
                ringValue: "\(Int(strainScore.rounded()))",
                valueText: String(format: "%.1f", strainScore),
                color: .red,
                systemImage: "waveform.path.ecg"
            )
        }
        .padding(.horizontal, 16)
        .background(Self.cardBackground, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

#Preview {
    MetricSummaryCard(sleepScore: 62, recoveryScore: 65, strainScore: 21)
        .padding()
        .background(Color.black)
}
