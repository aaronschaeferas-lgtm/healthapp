import SwiftUI

/// Die drei primären Metriken oben auf dem Dashboard: Schlaf (Blau), Erholung (Grün), Belastung (Rot).
struct MetricRingsHeaderView: View {
    let sleepScore: Double     // 0-100
    let recoveryScore: Double  // 0-100
    let strainScore: Double    // 0-21

    var body: some View {
        HStack(spacing: 20) {
            MetricRingView(
                title: "Schlaf",
                progress: sleepScore / 100,
                displayValue: "\(Int(sleepScore.rounded()))%",
                color: .blue,
                systemImage: "bed.double.fill"
            )
            MetricRingView(
                title: "Erholung",
                progress: recoveryScore / 100,
                displayValue: "\(Int(recoveryScore.rounded()))%",
                color: .green,
                systemImage: "bolt.heart.fill"
            )
            MetricRingView(
                title: "Belastung",
                progress: strainScore / 21,
                displayValue: String(format: "%.1f", strainScore),
                color: .red,
                systemImage: "flame.fill"
            )
        }
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity)
    }
}

#Preview {
    MetricRingsHeaderView(sleepScore: 78, recoveryScore: 55, strainScore: 14.2)
}
