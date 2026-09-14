import SwiftUI

/// Aufgeklappter Detailbereich der Belastungs-Zeile: vertikale 0-21-Skala mit Marker auf dem
/// heutigen Strain-Score, die drei Zonen (Niedrig/Mittel/Hoch) sowie ein dynamischer Kurztext.
struct StrainExpandedDetail: View {
    let metrics: StrainMetrics?

    private enum Zone: CaseIterable {
        case low, medium, high

        var title: String {
            switch self {
            case .low: return "NIEDRIG"
            case .medium: return "MITTEL"
            case .high: return "HOCH"
            }
        }

        var range: String {
            switch self {
            case .low: return "0–9"
            case .medium: return "9–15"
            case .high: return "15–21"
            }
        }

        var color: Color {
            switch self {
            case .low: return AppPalette.blue
            case .medium: return AppPalette.teal
            case .high: return AppPalette.coral
            }
        }

        static func current(for score: Double) -> Zone {
            if score >= 15 { return .high }
            if score >= 9 { return .medium }
            return .low
        }
    }

    var body: some View {
        if let metrics {
            let zone = Zone.current(for: metrics.strainScore)
            VStack(alignment: .leading, spacing: 0) {
                Text("BELASTUNGS-SCORE, SKALA 0–21")
                    .font(AppPalette.body(12))
                    .tracking(0.3)
                    .foregroundStyle(AppPalette.textMuted)
                    .padding(.bottom, 12)

                HStack(alignment: .top, spacing: 14) {
                    scaleBar(score: metrics.strainScore)
                        .frame(width: 4)

                    VStack(spacing: 8) {
                        ForEach(Array(Zone.allCases.reversed()), id: \.self) { z in
                            HStack {
                                Text(z.title)
                                    .font(AppPalette.body(12, weight: .medium))
                                    .tracking(0.4)
                                    .foregroundStyle(z.color)
                                Spacer()
                                Text(z.range)
                                    .font(AppPalette.body(11))
                                    .foregroundStyle(AppPalette.textMuted)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .overlay(
                                RoundedRectangle(cornerRadius: 8)
                                    .stroke(z == zone ? AppPalette.borderAccent : .clear, lineWidth: 1)
                            )
                        }
                    }
                }
                .frame(height: 90)
                .padding(.bottom, 16)

                Text(message(for: zone))
                    .font(AppPalette.body(13))
                    .foregroundStyle(AppPalette.textSecondary)
                    .lineSpacing(3)
            }
        } else {
            Text("Noch keine Belastungsdaten für heute.")
                .font(AppPalette.body(13))
                .foregroundStyle(AppPalette.textMuted)
        }
    }

    /// Höhe der Skala – bewusst als Konstante statt per `GeometryReader` gemessen: der Aufrufer setzt
    /// ohnehin schon `.frame(height: 90)` auf die umgebende HStack, ein GeometryReader innerhalb von
    /// ScrollView-Content (wie hier) kann dessen Höhenberechnung durcheinanderbringen (siehe RankBadgeView).
    private static let scaleBarHeight: CGFloat = 90

    @ViewBuilder
    private func scaleBar(score: Double) -> some View {
        let fraction = Statistics.clamp(score / 21, 0, 1)
        ZStack(alignment: .bottom) {
            Capsule().fill(AppPalette.fillControl)
            Capsule().fill(AppPalette.borderAccent)
                .scaleEffect(x: 1, y: fraction, anchor: .bottom)
            Circle()
                .fill(AppPalette.textPrimary)
                .frame(width: 10, height: 10)
                .overlay(Circle().stroke(AppPalette.surface, lineWidth: 2))
                .offset(y: -(Self.scaleBarHeight * fraction) + 5)
        }
    }

    private func message(for zone: Zone) -> String {
        switch zone {
        case .high:
            return "Dein heutiger Wert liegt im hohen Bereich. Du warst intensiv aktiv, plane bewusst Erholung für morgen ein."
        case .medium:
            return "Dein heutiger Wert liegt im mittleren Bereich – eine solide, moderate Belastung."
        case .low:
            return "Dein heutiger Wert liegt im niedrigen Bereich. Heute wäre Raum für mehr Aktivität."
        }
    }
}
