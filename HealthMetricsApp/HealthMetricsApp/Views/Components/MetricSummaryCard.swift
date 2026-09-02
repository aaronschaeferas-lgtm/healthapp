import SwiftUI

/// Übersichtskarte oben im Dashboard: Schlaf/Erholung/Belastung als auf-/zuklappbare Zeilen,
/// abgerundete Ecken, dunkelgrauer Hintergrund – Tippen auf eine Zeile zeigt animiert den
/// vollständigen Rohdaten-Breakdown dieser Metrik direkt darunter an.
struct MetricSummaryCard: View {
    let sleepMetrics: SleepMetrics?
    let recoveryMetrics: RecoveryMetrics?
    let strainMetrics: StrainMetrics?

    @State private var sleepExpanded = false
    @State private var recoveryExpanded = false
    @State private var strainExpanded = false

    var body: some View {
        VStack(spacing: 0) {
            DisclosureMetricRow(
                title: "Schlaf",
                valueText: "\(Int((sleepMetrics?.sleepPerformanceScore ?? 0).rounded())) %",
                progress: (sleepMetrics?.sleepPerformanceScore ?? 0) / 100,
                ringValue: "\(Int((sleepMetrics?.sleepPerformanceScore ?? 0).rounded()))",
                ringColor: AppPalette.blue,
                showDivider: true,
                isExpanded: $sleepExpanded
            ) {
                SleepExpandedDetail(metrics: sleepMetrics)
            }

            DisclosureMetricRow(
                title: "Erholung",
                valueText: "\(Int((recoveryMetrics?.recoveryScore ?? 0).rounded())) %",
                progress: (recoveryMetrics?.recoveryScore ?? 0) / 100,
                ringValue: "\(Int((recoveryMetrics?.recoveryScore ?? 0).rounded()))",
                ringColor: AppPalette.teal,
                showDivider: true,
                isExpanded: $recoveryExpanded
            ) {
                RecoveryExpandedDetail(metrics: recoveryMetrics)
            }

            DisclosureMetricRow(
                title: "Belastung",
                valueText: String(format: "%.1f", Double(strainMetrics?.strainScore ?? 0)),
                progress: (strainMetrics?.strainScore ?? 0) / 21,
                ringValue: "\(Int((strainMetrics?.strainScore ?? 0).rounded()))",
                ringColor: AppPalette.coral,
                showDivider: false,
                isExpanded: $strainExpanded
            ) {
                StrainExpandedDetail(metrics: strainMetrics)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 4)
        .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

#Preview {
    MetricSummaryCard(sleepMetrics: nil, recoveryMetrics: nil, strainMetrics: nil)
        .padding()
        .background(Color.black)
}
