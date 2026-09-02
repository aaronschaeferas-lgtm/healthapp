import SwiftUI

/// Aufgeklappter Detailbereich der Erholungs-Zeile: HRV, Ruheherzfrequenz, Atemfrequenz und
/// Schlafleistung, jeweils mit Trend-Pfeil gegen die persönliche Baseline (aus `RecoveryMetrics`).
struct RecoveryExpandedDetail: View {
    let metrics: RecoveryMetrics?

    private enum Trend { case good, bad }

    var body: some View {
        if let metrics {
            VStack(spacing: 0) {
                trendRow(
                    icon: "waveform.path.ecg",
                    label: "HERZFREQUENZVARIABILITÄT",
                    value: metrics.hrv.map { "\(Int($0.rounded()))" } ?? "–",
                    trend: trend(current: metrics.hrv, baseline: metrics.hrvBaselineMean, higherIsBetter: true),
                    showDivider: true
                )
                trendRow(
                    icon: "heart.fill",
                    label: "RUHEHERZFREQUENZ",
                    value: metrics.restingHeartRate.map { "\(Int($0.rounded()))" } ?? "–",
                    trend: trend(current: metrics.restingHeartRate, baseline: metrics.rhrBaselineMean, higherIsBetter: false),
                    showDivider: true
                )
                trendRow(
                    icon: "lungs.fill",
                    label: "ATEMFREQUENZ",
                    value: metrics.respiratoryRate.map { String(format: "%.1f", Double($0)) } ?? "–",
                    trend: neutralTrend(current: metrics.respiratoryRate, baseline: metrics.respiratoryRateBaseline),
                    showDivider: true
                )
                trendRow(
                    icon: "moon.fill",
                    label: "SCHLAFLEISTUNG",
                    value: metrics.sleepPerformanceScore.map { "\(Int($0.rounded()))%" } ?? "–",
                    trend: metrics.sleepPerformanceScore.map { $0 >= 70 ? .good : .bad },
                    showDivider: false
                )
            }
        } else {
            Text("Noch keine Erholungsdaten für heute.")
                .font(.system(size: 13))
                .foregroundStyle(AppPalette.textMuted)
        }
    }

    private func trend(current: Double?, baseline: Double?, higherIsBetter: Bool) -> Trend? {
        guard let current, let baseline, baseline > 0 else { return nil }
        let isHigher = current >= baseline
        return (isHigher == higherIsBetter) ? .good : .bad
    }

    /// Für Werte, bei denen weder "höher" noch "niedriger" per se besser ist (z.B. Atemfrequenz) –
    /// eine Abweichung von mehr als 2 Einheiten von der Baseline gilt als auffällig.
    private func neutralTrend(current: Double?, baseline: Double?) -> Trend? {
        guard let current, let baseline else { return nil }
        return abs(current - baseline) <= 2 ? .good : .bad
    }

    @ViewBuilder
    private func trendRow(icon: String, label: String, value: String, trend: Trend?, showDivider: Bool) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 15))
                    .foregroundStyle(AppPalette.textMuted)
                    .frame(width: 18)
                Text(label)
                    .font(.system(size: 13))
                    .tracking(0.3)
                    .foregroundStyle(AppPalette.textSecondary)
                Spacer()
                Text(value)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(AppPalette.textPrimary)
                if let trend {
                    Image(systemName: trend == .good ? "arrowtriangle.up.fill" : "arrowtriangle.down.fill")
                        .font(.system(size: 11))
                        .foregroundStyle(trend == .good ? AppPalette.success : AppPalette.warning)
                }
            }
            .padding(.vertical, 10)

            if showDivider {
                Rectangle().fill(AppPalette.border).frame(height: 0.5)
            }
        }
    }
}
