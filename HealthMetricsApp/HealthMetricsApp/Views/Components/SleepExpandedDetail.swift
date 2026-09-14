import SwiftUI

/// Aufgeklappter Detailbereich der Schlaf-Zeile: große Schlafdauer, Kurzbewertung, Hypnogramm,
/// Bett-/Aufwachzeit sowie die vier Schlafphasen als Balken – alles aus echten `SleepMetrics`.
struct SleepExpandedDetail: View {
    let metrics: SleepMetrics?

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter
    }()

    var body: some View {
        if let metrics {
            VStack(alignment: .leading, spacing: 0) {
                Text(formattedDuration(metrics.timeAsleep))
                    .font(AppPalette.display(28, weight: .medium))
                    .foregroundStyle(AppPalette.blue)

                Text("STUNDEN SCHLAF")
                    .font(AppPalette.body(11))
                    .tracking(0.4)
                    .foregroundStyle(AppPalette.textMuted)
                    .padding(.top, 2)
                    .padding(.bottom, 12)

                Text(qualityMessage(metrics))
                    .font(AppPalette.body(13))
                    .foregroundStyle(AppPalette.textSecondary)
                    .lineSpacing(3)
                    .padding(.bottom, 16)

                SleepHypnogramView(metrics: metrics)
                    .frame(height: 70)
                    .padding(.bottom, 6)

                HStack {
                    Text(metrics.bedTime.map { Self.timeFormatter.string(from: $0) } ?? "–")
                    Spacer()
                    Text(metrics.wakeTime.map { Self.timeFormatter.string(from: $0) } ?? "–")
                }
                .font(AppPalette.body(11))
                .foregroundStyle(AppPalette.textMuted)
                .padding(.bottom, 18)

                VStack(spacing: 10) {
                    stageBar(label: "Wach", duration: metrics.awakeDuration, totalDuration: metrics.timeInBed, color: AppPalette.textMuted)
                    stageBar(label: "Leicht", duration: metrics.coreDuration, totalDuration: metrics.timeInBed, color: AppPalette.blue)
                    stageBar(label: "Tief", duration: metrics.deepDuration, totalDuration: metrics.timeInBed, color: AppPalette.teal)
                    stageBar(label: "REM", duration: metrics.remDuration, totalDuration: metrics.timeInBed, color: AppPalette.purple)
                }
            }
        } else {
            Text("Noch keine Schlafdaten für heute.")
                .font(AppPalette.body(13))
                .foregroundStyle(AppPalette.textMuted)
        }
    }

    private func fraction(_ value: TimeInterval, of total: TimeInterval) -> Double {
        total > 0 ? Statistics.clamp(value / total, 0, 1) : 0
    }

    private func formattedDuration(_ interval: TimeInterval) -> String {
        let totalMinutes = Int(interval / 60)
        return "\(totalMinutes / 60):\(String(format: "%02d", totalMinutes % 60))"
    }

    private func qualityMessage(_ metrics: SleepMetrics) -> String {
        let deepPercent = Int((metrics.deepPercentage * 100).rounded())
        let qualifier = metrics.deepPercentage >= 0.15 ? "Ein guter Wert." : "Etwas unter dem Zielbereich."
        return "\(deepPercent) % deiner Zeit im Bett war Tiefschlaf. \(qualifier)"
    }

    @ViewBuilder
    private func stageBar(label: String, duration: TimeInterval, totalDuration: TimeInterval, color: Color) -> some View {
        let stageFraction = fraction(duration, of: totalDuration)
        VStack(spacing: 4) {
            HStack {
                HStack(spacing: 4) {
                    Text(label)
                        .foregroundStyle(AppPalette.textSecondary)
                    Text("\(Int((stageFraction * 100).rounded())) %")
                        .foregroundStyle(color)
                }
                .font(AppPalette.body(13))
                Spacer()
                Text(formattedDuration(duration))
                    .font(AppPalette.body(13, weight: .medium))
                    .foregroundStyle(AppPalette.textPrimary)
            }
            // Kein GeometryReader: eine volle Capsule wird per scaleEffect von links gestaucht statt die
            // Breite über eine Laufzeitmessung zu bestimmen – GeometryReader innerhalb von ScrollView-
            // Content (wie hier) kann dessen Höhenberechnung durcheinanderbringen (siehe RankBadgeView).
            ZStack(alignment: .leading) {
                Capsule().fill(AppPalette.fillControl)
                Capsule().fill(color)
                    .scaleEffect(x: stageFraction, y: 1, anchor: .leading)
            }
            .frame(height: 6)
        }
    }
}
