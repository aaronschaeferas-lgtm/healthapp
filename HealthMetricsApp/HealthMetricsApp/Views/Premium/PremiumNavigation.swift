import SwiftUI

/// Die neuen Unterseiten des Premium-Updates. Sie öffnen sich als eigene Ebene über der Startseite
/// (die dahinter auf 96 % schrumpft und abdunkelt – iOS-Sheet-Gefühl), siehe `DashboardView`.
enum PremiumScreen: Identifiable, Equatable {
    case sleep, recovery, strain, stress, review, checkIn
    // Teil 3: Planer-Unterseiten
    case journal, routines
    /// Einzelner Journal-Eintrag ("yyyy-MM-dd").
    case journalEntry(String)
    /// Teil 16: Ziele und Trends der Ernährung (Teil 21: über dem Tab "Ernährung").
    case nutritionGoals, nutritionTrends
    /// Teil 21: AyriAge-Seite (Details der AyriAge-Karte auf "Heute").
    case age
    /// Teil 20: Ziel-Detail (aus "Mein Ziel" auf Heute).
    case goal(UUID)
    /// Vela: Archiv der Wochenrückblicke (Tab Körper) und der Rückblick einer früheren Woche (Wochenbeginn).
    case reviewArchive
    case reviewWeek(Date)
    /// Vela: Vitalwert-Detail (aus der Vitalwerte-Liste im Tab Körper).
    case vital(VitalzeichenCard.TrendMetricKey)
    /// Vela: Gewicht und Schritte (ersetzen GoalDetailView).
    case weight, steps
    /// Nachtgold: Mahlzeit eines Tages (Tag, Mahlzeit-ID) und Nährwerte eines Tages.
    case nutritionMeal(String, Int)
    case nutrients(String)
    /// Nachtgold (Tag): Termin-Seite und Kalender (Planer ab einem Tag).
    case event(PlannerEvent)
    case calendar(Date)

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
        case .age: return "age"
        case .nutritionGoals: return "nutrition-goals"
        case .nutritionTrends: return "nutrition-trends"
        case .goal(let id): return "goal-" + id.uuidString
        case .reviewArchive: return "review-archive"
        case .reviewWeek(let start): return "review-" + WeeklyReview.weekKey(for: start)
        case .vital(let key): return "vital-" + key.rawValue
        case .weight: return "weight"
        case .steps: return "steps"
        case .nutritionMeal(let day, let meal): return "meal-\(day)-\(meal)"
        case .nutrients(let day): return "nutrients-" + day
        case .event(let event): return "event-" + event.id
        case .calendar: return "calendar"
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

    /// Gauge 224 pt (Bogen r ≈ 99). Status + Wert sitzen leicht über der Mitte, die Zusatzzeile unten in
    /// der offenen Lücke des Bogens – so bleibt überall Luft zwischen Schrift und Ring.
    var body: some View {
        VStack(spacing: 16) {
            ZStack {
                ArcGauge(fraction: fraction, color: color, lineWidth: 12, band: band, glowRadius: 0, inset: 13)
                    .frame(width: 224, height: 224)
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
                            .font(VelaFont.displayL)
                            .foregroundStyle(value == nil ? VelaColor.textTertiary : color)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                        if let unit, value != nil {
                            Text(unit)
                                .font(VelaFont.titleM)
                                .foregroundStyle(VelaColor.textTertiary)
                        }
                    }
                }
                .frame(width: 150)
                .offset(y: -8)

                Text(caption)
                    .font(VelaFont.labelRegular)
                    .foregroundStyle(VelaColor.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .frame(width: 220)
                    .offset(y: 92)
            }
            .frame(maxWidth: .infinity)

            Text(sentence)
                .font(VelaFont.bodyM)
                .foregroundStyle(VelaColor.textSecondary)
                .multilineTextAlignment(.center)
                .lineSpacing(3)
                .frame(maxWidth: 300)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
        }
        .padding(.top, 6)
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

    static func recoveryStatus(_ value: Double?) -> String {
        guard let value else { return "Keine Daten" }
        if value >= 67 { return "Gut erholt" }
        if value >= 34 { return "Mittel" }
        return "Niedrig"
    }

    static func recoveryZoneColor(_ value: Double) -> Color {
        VelaColor.score(value)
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
