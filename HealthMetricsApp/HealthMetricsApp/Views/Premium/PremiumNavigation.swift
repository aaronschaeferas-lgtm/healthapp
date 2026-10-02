import SwiftUI

/// Die neuen Unterseiten des Premium-Updates. Sie öffnen sich als eigene Ebene über der Startseite
/// (die dahinter auf 96 % schrumpft und abdunkelt – iOS-Sheet-Gefühl), siehe `DashboardView`.
enum PremiumScreen: Identifiable, Equatable {
    case sleep, recovery, strain, stress, review, checkIn
    // Teil 3: Planer-Unterseiten
    case journal, routines
    /// Einzelner Journal-Eintrag ("yyyy-MM-dd").
    case journalEntry(String)

    var id: String {
        switch self {
        case .sleep: return "sleep"
        case .recovery: return "recovery"
        case .strain: return "strain"
        case .stress: return "stress"
        case .review: return "review"
        case .checkIn: return "checkIn"
        case .journal: return "journal"
        case .routines: return "routines"
        case .journalEntry(let key): return "journal-" + key
        }
    }
}

/// Gemeinsames Gerüst einer Unterseite: Leucht-Hintergrund, scrollender Inhalt mit 16-pt-Rand, Wischen
/// vom linken Rand schließt die Seite.
struct PremiumScreenScaffold<Content: View>: View {
    let glow: ScreenGlowStyle
    let onClose: () -> Void
    @ViewBuilder let content: () -> Content
    @Environment(\.edgeSwipeHandled) private var edgeSwipeHandled

    var body: some View {
        ZStack {
            ScreenGlow(style: glow)
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    content()
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 48)
            }
            .scrollIndicators(.hidden)
        }
        .simultaneousGesture(
            DragGesture(minimumDistance: 20, coordinateSpace: .global)
                .onEnded { value in
                    if value.startLocation.x < 30, value.translation.width > 80, abs(value.translation.height) < 90 {
                        onClose()
                    }
                },
            // Schließt die umgebende Ebene interaktiv (Teil 12), entfällt die einfache Geste hier.
            including: edgeSwipeHandled ? .subviews : .all
        )
    }
}

/// Hero der Detailseiten (Briefing 6.0): 210-pt-Gauge, darin Status-Label, Wert 64/200 und Zusatzzeile,
/// darunter ein Satz Einordnung.
struct DetailHero: View {
    let fraction: Double?
    let color: Color
    var band: ClosedRange<Double>? = nil
    let status: String
    var statusColor: Color? = nil
    var showsPulse = false
    let value: Double?
    var decimals: Int = 0
    var unit: String? = nil
    let caption: String
    let sentence: String
    /// Teil 12: Solange der Bogen von der Startseite herfliegt, ist der Hero unsichtbar und blendet danach ein.
    @Environment(\.heroFlightID) private var heroFlightID

    /// Gauge 224 pt (Bogen r ≈ 99). Status + Wert sitzen leicht über der Mitte, die Zusatzzeile unten in
    /// der offenen Lücke des Bogens – so bleibt überall Luft zwischen Schrift und Ring.
    var body: some View {
        VStack(spacing: 16) {
            ZStack {
                ArcGauge(fraction: fraction, color: color, lineWidth: 10, band: band, glowRadius: 14, inset: 13)
                    .frame(width: 224, height: 224)
                    .cardFrame("hero-target")
                VStack(spacing: 0) {
                    HStack(spacing: 7) {
                        if showsPulse {
                            PulsingDot(color: statusColor ?? color)
                        }
                        PremiumLabel(text: status, color: statusColor ?? color, size: 10)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    HStack(alignment: .firstTextBaseline, spacing: 2) {
                        AnimatedNumber(value: value, decimals: decimals)
                            .font(AppPalette.font(56, .ultraLight))
                            .tracking(-2)
                            .foregroundStyle(AppPalette.textPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                        if let unit, value != nil {
                            Text(unit)
                                .font(AppPalette.font(21, .light))
                                .foregroundStyle(AppPalette.textSecondary)
                        }
                    }
                }
                .frame(width: 150)
                .offset(y: -8)

                Text(caption)
                    .font(AppPalette.font(12.5))
                    .foregroundStyle(AppPalette.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .frame(width: 220)
                    .offset(y: 92)
            }
            .frame(maxWidth: .infinity)

            Text(sentence)
                .font(AppPalette.font(14))
                .foregroundStyle(AppPalette.textSecondary)
                .multilineTextAlignment(.center)
                .lineSpacing(3)
                .frame(maxWidth: 300)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
        }
        .padding(.top, 6)
        .opacity(heroFlightID == nil ? 1 : 0)
    }
}

/// 2 × 2-Raster aus Kennzahl-Kacheln.
struct TileGrid: View {
    let tiles: [MetricTile]

    var body: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
            ForEach(tiles.indices, id: \.self) { index in
                tiles[index]
            }
        }
    }
}

/// Bewertungen, die mehrere Seiten gemeinsam nutzen (Hero-Texte, Zielbereich der Belastung).
enum PremiumInsights {
    /// Zielbereich der Belastung abhängig von der Erholung (Briefing 6.3).
    static func strainTarget(forRecovery recovery: Double?) -> ClosedRange<Double> {
        guard let recovery else { return 8...12 }
        if recovery >= 67 { return 12...15 }
        if recovery >= 34 { return 8...12 }
        return 0...8
    }

    /// Headline der Tagesform-Karte.
    static func dayHeadline(recovery: Double?) -> String {
        guard let recovery else { return "Deine Werte werden geladen." }
        if recovery >= 67 { return "Bereit für eine intensive Einheit." }
        if recovery >= 34 { return "Moderat trainieren – Technik vor Tempo." }
        return "Heute zählt Erholung."
    }

    static func recoveryStatus(_ value: Double?) -> String {
        guard let value else { return "Keine Daten" }
        if value >= 67 { return "Gut erholt" }
        if value >= 34 { return "Mittel" }
        return "Niedrig"
    }

    static func recoveryZoneColor(_ value: Double) -> Color {
        if value >= 67 { return AppPalette.fillSuccess }
        if value >= 34 { return AppPalette.gold }
        return AppPalette.accentRed
    }

    static func strainStatus(_ value: Double?) -> String {
        guard let value else { return "Keine Daten" }
        if value >= 15 { return "Hoch" }
        if value >= 9 { return "Mittel" }
        return "Niedrig"
    }

    static func sleepStatus(_ value: Double?) -> String {
        guard let value else { return "Keine Daten" }
        if value >= 85 { return "Sehr gut" }
        if value >= 70 { return "Schlafleistung" }
        if value >= 50 { return "Ausbaufähig" }
        return "Zu wenig"
    }

    /// Mittelwert der letzten `days` Werte (Wochenansicht "Ø 7 Tage").
    static func average(_ values: [Double], days: Int = 7) -> Double? {
        let recent = Array(values.suffix(days))
        return recent.isEmpty ? nil : Statistics.mean(recent)
    }
}
