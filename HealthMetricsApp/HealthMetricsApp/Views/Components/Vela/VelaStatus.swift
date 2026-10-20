import SwiftUI

// MARK: - Zustand eines Scores

/// Drei Zustände eines 0–100-Scores (DESIGN.md §2.1). Ein Zustand erscheint immer dreifach: Farbe + Strich-Glyphe
/// (1/2/3 Balken) + Wort.
enum VelaScoreState {
    case low, mid, high

    init(score: Double) {
        if score >= 67 {
            self = .high
        } else if score >= 34 {
            self = .mid
        } else {
            self = .low
        }
    }

    /// "Hoch", "Mittel", "Niedrig" – ohne Score "Offen".
    static func name(_ score: Double?) -> String {
        guard let score else { return "Offen" }
        return VelaScoreState(score: score).word
    }

    var word: String {
        switch self {
        case .low: return "Niedrig"
        case .mid: return "Mittel"
        case .high: return "Hoch"
        }
    }

    var bars: Int {
        switch self {
        case .low: return 1
        case .mid: return 2
        case .high: return 3
        }
    }

    var color: Color {
        switch self {
        case .low: return VelaColor.stateLow
        case .mid: return VelaColor.stateMid
        case .high: return VelaColor.stateHigh
        }
    }

    var textColor: Color {
        switch self {
        case .low: return VelaColor.stateLowText
        case .mid: return VelaColor.stateMid
        case .high: return VelaColor.stateHighText
        }
    }

    var tint: Color {
        switch self {
        case .low: return VelaColor.stateLowTint
        case .mid: return VelaColor.stateMidTint
        case .high: return VelaColor.stateHighTint
        }
    }
}

/// Strich-Glyphe: drei steigende Balken, davon `filled` in der Zustandsfarbe.
struct VelaStateGlyph: View {
    let filled: Int
    var color: Color
    var height: CGFloat = 12

    var body: some View {
        HStack(alignment: .bottom, spacing: 2) {
            ForEach(0..<3, id: \.self) { index in
                RoundedRectangle(cornerRadius: 1, style: .continuous)
                    .fill(index < filled ? color : VelaColor.dataTickEmpty)
                    .frame(width: 3, height: height * CGFloat(index + 1) / 3)
            }
        }
        .frame(height: height, alignment: .bottom)
        .accessibilityHidden(true)
    }
}

/// Zustands-Chip (DESIGN.md §3): 28 hoch, Pille, Tint-Grund + 300er-Text + Strich-Glyphe. Nie tippbar.
struct VelaStateChip: View {
    let state: VelaScoreState
    /// Zusatz hinter dem Wort, z. B. „bereit für Intensität“.
    var detail: String?
    var large = false

    var body: some View {
        HStack(spacing: VelaSpace.s2) {
            VelaStateGlyph(filled: state.bars, color: state.textColor, height: large ? 16 : 12)
            Text(detail.map { state.word + " · " + $0 } ?? state.word)
                .font(large ? VelaFont.titleS : VelaFont.label)
                .foregroundStyle(state.textColor)
                .lineLimit(1)
        }
        .padding(.horizontal, large ? VelaSpace.s5 : VelaSpace.s3)
        .frame(height: large ? 40 : 28)
        .background(state.tint, in: Capsule())
        .overlay(Capsule().strokeBorder(state.color.opacity(0.25), lineWidth: 1))
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Badge

/// Badge (DESIGN.md §3): benennt einen Zustand, nie tippbar. 24 hoch, Radius 8 („Geplant“, „Bestzeit“, „Schätzung“);
/// Zähler 20 rund in Chalk; Punkt 8 in Tide.
struct VelaBadge: View {
    enum Style {
        case label(String)
        /// Hervorgehoben (z. B. „Bestzeit“) auf Tide-Tint.
        case highlight(String)
        case counter(Int)
        case dot
    }

    let style: Style

    init(_ style: Style) {
        self.style = style
    }

    var body: some View {
        switch style {
        case .label(let text):
            Text(text)
                .font(VelaFont.caption)
                .foregroundStyle(VelaColor.textSecondary)
                .padding(.horizontal, VelaSpace.s2)
                .frame(height: 24)
                .background(VelaColor.bgRaised, in: RoundedRectangle(cornerRadius: VelaRadius.sm, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: VelaRadius.sm, style: .continuous).strokeBorder(VelaColor.borderDefault, lineWidth: 1))
        case .highlight(let text):
            Text(text)
                .font(VelaFont.caption)
                .foregroundStyle(VelaColor.stateHighText)
                .padding(.horizontal, VelaSpace.s2)
                .frame(height: 24)
                .background(VelaColor.stateHighTint, in: RoundedRectangle(cornerRadius: VelaRadius.sm, style: .continuous))
        case .counter(let count):
            Text("\(count)")
                .font(Font.custom(VelaFontName.semiBold, size: 11, relativeTo: .caption2))
                .monospacedDigit()
                .foregroundStyle(VelaColor.textInverse)
                .frame(minWidth: 20, minHeight: 20)
                .background(VelaColor.actionPrimary, in: Capsule())
        case .dot:
            Circle()
                .fill(VelaColor.accentRecovery)
                .frame(width: 8, height: 8)
                .accessibilityHidden(true)
        }
    }
}

// MARK: - Avatar

/// Avatar (DESIGN.md §3): 24 / 32 / 44 / 64, Initialen auf Raised mit Haarlinie. AyriAI hat kein Gesicht, sondern
/// das Orbit-Zeichen auf Tide-Tint.
struct VelaAvatar: View {
    enum Content {
        case initials(String)
        case ayri
    }

    let content: Content
    var size: CGFloat = 44

    var body: some View {
        ZStack {
            switch content {
            case .initials(let text):
                Circle().fill(VelaColor.bgRaised)
                Circle().strokeBorder(VelaColor.borderDefault, lineWidth: 1)
                Text(text)
                    .font(Font.custom(VelaFontName.medium, size: size * 0.32, relativeTo: .footnote))
                    .foregroundStyle(VelaColor.textPrimary)
            case .ayri:
                Circle().fill(VelaColor.stateHighTint)
                Circle().strokeBorder(VelaColor.accentRecovery.opacity(0.3), lineWidth: 1)
                VelaIcon(name: .orbit, size: size * 0.5)
                    .foregroundStyle(VelaColor.accentRecovery)
            }
        }
        .frame(width: size, height: size)
    }

    /// Initialen aus einem Namen („Aaron Schäfer“ → „AS“).
    static func initials(from name: String) -> String {
        let parts = name.split(separator: " ").prefix(2)
        let letters = parts.compactMap { $0.first }.map { String($0).uppercased() }
        return letters.isEmpty ? "–" : letters.joined()
    }
}

// MARK: - Laden

/// Platzhalter-Block eines Skeletons: statisch in Raised, kein Shimmer.
struct VelaSkeletonBlock: View {
    var width: CGFloat?
    var height: CGFloat = 14
    var radius: CGFloat = VelaRadius.xs

    var body: some View {
        RoundedRectangle(cornerRadius: radius, style: .continuous)
            .fill(VelaColor.bgRaised)
            .frame(width: width, height: height)
            .frame(maxWidth: width == nil ? .infinity : nil, alignment: .leading)
            .accessibilityHidden(true)
    }
}

/// Skeleton (DESIGN.md §3): spiegelt die Struktur der echten Karte, statisch. Dauert es länger als 2 s, erscheint
/// der Tick-Spinner (optional mit Text, z. B. „Synchronisiere Nacht …“).
struct VelaSkeleton<Structure: View>: View {
    var message: String?
    let structure: () -> Structure

    @State private var showSpinner = false

    init(message: String? = nil, @ViewBuilder structure: @escaping () -> Structure) {
        self.message = message
        self.structure = structure
    }

    var body: some View {
        structure()
            .overlay {
                if showSpinner {
                    VStack(spacing: VelaSpace.s2) {
                        VelaSpinner(size: 24, color: VelaColor.textSecondary)
                        if let message {
                            Text(message).font(VelaFont.caption).foregroundStyle(VelaColor.textTertiary)
                        }
                    }
                    .transition(.opacity)
                }
            }
            .task {
                try? await Task.sleep(nanoseconds: 2_000_000_000)
                withAnimation(VelaMotion.enter()) { showSpinner = true }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(message ?? "Wird geladen")
    }
}

// MARK: - Leer & Fehler

/// Leerer Zustand (DESIGN.md §3): leere Skala als Platzhalter für das, was entstehen wird, Titel, Erklärung und
/// optional ein Secondary-Knopf. Keine Illustrationen.
struct VelaEmptyState: View {
    let title: String
    let message: String
    var actionTitle: String?
    var action: (() -> Void)?
    var dialDiameter: CGFloat = 96

    var body: some View {
        VStack(spacing: VelaSpace.s3) {
            VelaDial(value: nil, diameter: dialDiameter, accessibilityText: "Noch keine Daten")
                .padding(.bottom, VelaSpace.s2)
            Text(title)
                .font(VelaFont.titleS)
                .foregroundStyle(VelaColor.textPrimary)
                .multilineTextAlignment(.center)
            Text(message)
                .font(VelaFont.bodyM)
                .foregroundStyle(VelaColor.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .buttonStyle(VelaButtonStyle(.secondary, size: .medium))
                    .padding(.top, VelaSpace.s2)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, VelaSpace.s6)
        .padding(.horizontal, VelaSpace.s4)
    }
}

/// Fehlerzustand auf Kartenebene (DESIGN.md §3): „– –“ statt Wert, Grund mit Icon, Tertiary-Aktion. Fehlende Daten
/// bleiben neutral; nur Systemfehler nutzen Critical.
struct VelaCardError: View {
    let title: String
    let reason: String
    var icon: VelaIconName = .offline
    var isSystemError = false
    var actionTitle: String?
    var action: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: VelaSpace.s2) {
            Text(title).font(VelaFont.label).foregroundStyle(VelaColor.textSecondary)
            Text("– –").font(VelaFont.displayS).foregroundStyle(VelaColor.textTertiary)
            HStack(spacing: 6) {
                VelaIcon(name: icon, size: 16)
                Text(reason).font(VelaFont.caption)
            }
            .foregroundStyle(isSystemError ? VelaColor.statusCritical : VelaColor.textSecondary)
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .font(VelaFont.titleS)
                    .foregroundStyle(VelaColor.textPrimary)
                    .frame(minHeight: 44)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// Inline-Hinweis für einen Systemfehler (z. B. „Briefing nicht verfügbar“) auf Critical-Tint.
struct VelaInlineError: View {
    let message: String

    var body: some View {
        HStack(alignment: .top, spacing: VelaSpace.s2) {
            VelaIcon(name: .warning, size: 16)
            Text(message).font(VelaFont.caption).fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(VelaColor.statusCritical)
        .padding(VelaSpace.s3)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(VelaColor.statusCriticalTint, in: RoundedRectangle(cornerRadius: VelaRadius.md, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

/// Vollbild-Fehler (DESIGN.md §3): Icon im Kreis, Titel, Beruhigung („Deine Daten sind sicher …“) und Secondary.
struct VelaErrorState: View {
    let title: String
    var message: String = "Deine Daten sind sicher auf dem Gerät."
    var icon: VelaIconName = .offline
    var actionTitle: String?
    var action: (() -> Void)?

    var body: some View {
        VStack(spacing: VelaSpace.s3) {
            VelaIcon(name: icon, size: 24)
                .foregroundStyle(VelaColor.textSecondary)
                .frame(width: 52, height: 52)
                .background(VelaColor.bgRaised, in: Circle())
                .overlay(Circle().strokeBorder(VelaColor.borderDefault, lineWidth: 1))
            Text(title)
                .font(VelaFont.titleS)
                .foregroundStyle(VelaColor.textPrimary)
                .multilineTextAlignment(.center)
            Text(message)
                .font(VelaFont.bodyM)
                .foregroundStyle(VelaColor.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .buttonStyle(VelaButtonStyle(.secondary, size: .medium))
                    .padding(.top, VelaSpace.s2)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(VelaSpace.s6)
    }
}

// MARK: - Trend

/// Trend-Indikator (DESIGN.md §4): Pfeil = Richtung, Farbe = Bewertung für genau diese Metrik; im Normalbereich
/// neutral („± 0 · normal“). Der Bezug wird immer genannt („zu Ø 7 Tage“).
struct VelaTrend: View {
    enum Rating {
        case good, bad, neutral
    }

    /// Veränderung mit Vorzeichen, z. B. +9 (null = keine Veränderung).
    let delta: Double
    /// Formatierter Betrag ohne Vorzeichen, z. B. „9 ms“.
    let text: String
    /// Bezug, z. B. „zu Ø 7 Tage“.
    var reference: String?
    var rating: Rating = .neutral

    private var color: Color {
        switch rating {
        case .good: return VelaColor.stateHighText
        case .bad: return VelaColor.stateLowText
        case .neutral: return VelaColor.textTertiary
        }
    }

    private var arrow: String {
        if delta > 0 { return "↑" }
        if delta < 0 { return "↓" }
        return "±"
    }

    var body: some View {
        let sign = delta == 0 ? "± " : ""
        HStack(spacing: 4) {
            if delta != 0 {
                Text(arrow).font(VelaFont.label)
            }
            Text(sign + text + (reference.map { " " + $0 } ?? ""))
                .font(VelaFont.label)
                .monospacedDigit()
        }
        .foregroundStyle(color)
        .accessibilityElement(children: .combine)
    }
}

#Preview("Status") {
    ScrollView {
        VStack(alignment: .leading, spacing: VelaSpace.s5) {
            HStack(spacing: VelaSpace.s2) {
                VelaStateChip(state: .high)
                VelaStateChip(state: .mid)
                VelaStateChip(state: .low)
            }
            VelaStateChip(state: .high, detail: "bereit für Intensität", large: true)
            HStack(spacing: VelaSpace.s2) {
                VelaBadge(.label("Geplant"))
                VelaBadge(.label("Schätzung"))
                VelaBadge(.highlight("Bestzeit"))
                VelaBadge(.counter(3))
                VelaBadge(.dot)
            }
            HStack(spacing: VelaSpace.s3) {
                VelaAvatar(content: .initials("AS"), size: 24)
                VelaAvatar(content: .initials("AS"), size: 32)
                VelaAvatar(content: .initials("AS"))
                VelaAvatar(content: .initials("AS"), size: 64)
                VelaAvatar(content: .ayri)
            }
            VelaSkeleton(message: "Synchronisiere Nacht …") {
                VStack(alignment: .leading, spacing: VelaSpace.s3) {
                    VelaSkeletonBlock(width: 80)
                    VelaSkeletonBlock(width: 120, height: 36, radius: VelaRadius.sm)
                    VelaSkeletonBlock(height: 10)
                }
                .padding(VelaSpace.s4)
                .velaSurface()
            }
            VelaEmptyState(title: "Noch kein Schlaf erfasst",
                           message: "Trag deine Uhr heute Nacht. Morgen früh steht hier dein erster Schlaf-Score.",
                           actionTitle: "Uhr prüfen", action: {})
                .velaSurface()
            VelaCardError(title: "Herzfrequenz", reason: "Brustgurt getrennt", actionTitle: "Erneut verbinden", action: {})
                .padding(VelaSpace.s4)
                .velaSurface()
            VelaInlineError(message: "Briefing nicht verfügbar. AyriAI ist gerade nicht erreichbar. Deine Werte sind aktuell.")
            VelaErrorState(title: "Keine Verbindung",
                           message: "Deine Daten sind sicher auf dem Gerät. Vela synchronisiert automatisch, sobald du wieder online bist.",
                           actionTitle: "Erneut versuchen", action: {})
                .velaSurface()
            HStack(spacing: VelaSpace.s4) {
                VelaTrend(delta: 9, text: "9 ms", reference: "zu Ø", rating: .good)
                VelaTrend(delta: -2, text: "2 bpm", rating: .good)
                VelaTrend(delta: 1.6, text: "1,6 /min", rating: .bad)
                VelaTrend(delta: 0, text: "0 · normal")
            }
        }
        .padding(VelaLayout.margin)
    }
    .background(VelaColor.bgBase)
}

// MARK: - Auffälliger Wert

/// Auffällige Abweichung vom persönlichen Normalbereich (Ø ± 1 Standardabweichung der letzten 30 Tage, DESIGN.md §4).
/// Dreifach codiert: Farbe (gut = Tide, ungünstig = Ember) + Pfeil + Wort.
struct VelaDeviation: Equatable {
    enum Direction: Equatable { case above, below }

    let direction: Direction
    let isGood: Bool

    var color: Color { isGood ? VelaColor.stateHighText : VelaColor.stateLowText }
    var tint: Color { isGood ? VelaColor.stateHighTint : VelaColor.stateLowTint }
    var arrow: VelaIconName { direction == .above ? .arrowUp : .arrowDown }
    /// Kurzform für Karten und Zeilen.
    var shortText: String { direction == .above ? "über Normal" : "unter Normal" }
    var accessibilityText: String {
        (isGood ? "Auffällig gut, " : "Auffällig, ") + (direction == .above ? "über" : "unter") + " deinem Normalbereich"
    }

    /// Bewertet `value` gegen die früheren Werte (mind. 5). `higherIsBetter == nil`: jede Abweichung ist ungünstig.
    static func evaluate(_ value: Double?, history: [Double], higherIsBetter: Bool?) -> VelaDeviation? {
        guard let value, history.count >= 5 else { return nil }
        let recent = Array(history.suffix(30))
        let mean = Statistics.mean(recent)
        let spread = Statistics.standardDeviation(recent)
        guard spread > 0 else { return nil }
        if value > mean + spread {
            return VelaDeviation(direction: .above, isGood: higherIsBetter == true)
        }
        if value < mean - spread {
            return VelaDeviation(direction: .below, isGood: higherIsBetter == false)
        }
        return nil
    }
}

/// Kleine Marke neben einem Wert: Pfeil + optional „über/unter Normal“ auf Tint.
struct VelaDeviationBadge: View {
    let deviation: VelaDeviation
    var showsText = true

    var body: some View {
        HStack(spacing: 3) {
            VelaIcon(name: deviation.arrow, size: 14)
            if showsText {
                Text(deviation.shortText).font(Font.custom(VelaFontName.medium, size: 11, relativeTo: .caption2))
            }
        }
        .foregroundStyle(deviation.color)
        .padding(.horizontal, showsText ? 7 : 4)
        .frame(height: 20)
        .background(deviation.tint, in: Capsule())
        .accessibilityElement()
        .accessibilityLabel(deviation.accessibilityText)
    }
}
