import SwiftUI

// Vela · Heute (DESIGN.md §6, redesign-map.md §2): Fokus-Skala, AyriAI-Zeile, zwei Metrik-Karten, Jetzt-Slot und
// Tagesziele. Die Bausteine sind reine Darstellung; die Werte kommen aus `DashboardView+Today`.

// MARK: - Hauptwert

/// Hauptwert der Fokus-Skala (Einstellungen → Allgemein). Gespeichert unter dem bisherigen Schlüssel
/// `hm.tagesform.main`; frühere Werte wie „Tagesform“ fallen auf Erholung zurück.
enum TodayMainMetric: String, CaseIterable, Identifiable {
    case recovery, sleep, strain

    var id: String { rawValue }
    static let storageKey = TagesMetric.mainKey

    init(stored: String) {
        self = TodayMainMetric(rawValue: stored) ?? .recovery
    }

    var title: String {
        switch self {
        case .recovery: return "Erholung"
        case .sleep: return "Schlaf"
        case .strain: return "Belastung"
        }
    }

    /// Die beiden anderen Werte für die Karten unter der Skala.
    var others: [TodayMainMetric] {
        TodayMainMetric.allCases.filter { $0 != self }
    }
}

/// Aufbereiteter Wert einer Metrik für Skala und Karte.
struct TodayMetricValue {
    let metric: TodayMainMetric
    /// Wert auf der Skala (Score 0–100 bzw. Belastung 0–21).
    let dialValue: Double?
    /// Großer Text („78“, „8,7“, „7:42“).
    let valueText: String?
    var unit: String?
    /// Zeile unter dem Wert („+6 zu Ø 7 Tage“, „Ziel heute 12–15“, „Score 86 · Bedarf 7:50“).
    let context: String
    /// Zustand (nur Scores).
    var state: VelaScoreState?
    /// Zusatz im Zustands-Chip („bereit für Intensität“).
    var stateDetail: String?
    /// Belastung: Tagesziel als Klammer.
    var target: ClosedRange<Double>?
    let screen: PremiumScreen
    let accessibility: String
    /// Auffällig gut bzw. ungünstig gegenüber dem persönlichen Normalbereich (30 Tage).
    var deviation: VelaDeviation?

    var scale: VelaDialScale { metric == .strain ? .strain : .score }
    var color: Color { metric == .strain ? VelaColor.accentStrain : VelaColor.accentRecovery }
}

// MARK: - Fokus

/// Fokus (Block 1): Skala 216 mit Wert, Label und Delta; darunter der Zustands-Chip. Tippen → Detailseite.
struct TodayFocus: View {
    let value: TodayMetricValue
    var reveal = false
    var pauseLine: String?
    let onOpen: () -> Void

    var body: some View {
        VStack(spacing: VelaSpace.s1) {
            Button(action: onOpen) {
                VelaDial(value: value.dialValue, scale: value.scale, diameter: 216, color: value.color,
                         target: value.target, reveal: reveal, accessibilityText: value.accessibility) {
                    VStack(spacing: 2) {
                        Text(value.metric.title)
                            .font(VelaFont.labelRegular)
                            .foregroundStyle(VelaColor.textSecondary)
                        Text(value.valueText ?? "– –")
                            .font(Font.custom(VelaFontName.ultraLight, size: 80, relativeTo: .largeTitle))
                            .monospacedDigit()
                            .tracking(VelaFont.tracking(forSize: 80))
                            .foregroundStyle(value.valueText == nil ? VelaColor.textTertiary : VelaColor.textPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                            .contentTransition(.numericText())
                        Text(value.context)
                            .font(VelaFont.labelRegular)
                            .monospacedDigit()
                            .foregroundStyle(VelaColor.textTertiary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .padding(.top, 6)
                    .padding(.horizontal, 28)
                }
            }
            .buttonStyle(VelaPlainPressStyle())
            .accessibilityHint("Details öffnen")

            if let state = value.state, value.dialValue != nil {
                HStack(spacing: VelaSpace.s2) {
                    VelaStateChip(state: state, detail: value.stateDetail)
                    if let deviation = value.deviation {
                        VelaDeviationBadge(deviation: deviation)
                    }
                }
            } else if value.metric == .strain, let detail = value.stateDetail {
                Text(detail)
                    .font(VelaFont.label)
                    .foregroundStyle(VelaColor.stateLowText)
                    .padding(.horizontal, VelaSpace.s3)
                    .frame(height: 28)
                    .background(VelaColor.stateLowTint, in: Capsule())
            }
            if let pauseLine {
                Text(pauseLine)
                    .font(VelaFont.bodyM)
                    .foregroundStyle(VelaColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.top, VelaSpace.s2)
                    .padding(.horizontal, VelaLayout.margin)
            }
        }
        .frame(maxWidth: .infinity)
    }
}

/// Drücken ohne eigene Fläche: nur leicht verkleinern (Skala, Zeilen).
struct VelaPlainPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? VelaMotion.pressedScale : 1)
            .animation(VelaMotion.press, value: configuration.isPressed)
    }
}

// MARK: - Metrik-Karte

/// Metrik-Karte (DESIGN.md §5): Label → Wert → Kontext, rechts oben Skala 40. Ohne Daten „– –“ mit Grund.
struct TodayMetricCard: View {
    let value: TodayMetricValue
    let onOpen: () -> Void

    var body: some View {
        VelaCard(accessibilityHint: "Details öffnen", action: onOpen) {
            VStack(alignment: .leading, spacing: VelaSpace.s3) {
                HStack(alignment: .top) {
                    Text(value.metric.title)
                        .font(VelaFont.labelRegular)
                        .foregroundStyle(VelaColor.textSecondary)
                    Spacer(minLength: 0)
                    VelaDial(value: value.dialValue, scale: value.scale, diameter: 40, color: value.color,
                             target: value.target, accessibilityText: value.accessibility)
                }
                VStack(alignment: .leading, spacing: 2) {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(value.valueText ?? "– –")
                            .font(VelaFont.displayS)
                            .monospacedDigit()
                            .tracking(VelaFont.tracking(forSize: 36))
                            .foregroundStyle(value.valueText == nil ? VelaColor.textTertiary : VelaColor.textPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                        if let unit = value.unit, value.valueText != nil {
                            Text(unit).font(VelaFont.bodyL).foregroundStyle(VelaColor.textSecondary)
                        }
                        if let deviation = value.deviation {
                            VelaDeviationBadge(deviation: deviation, showsText: false)
                        }
                    }
                    Text(value.deviation.map { value.context + " · " + $0.shortText } ?? value.context)
                        .font(VelaFont.caption)
                        .monospacedDigit()
                        .foregroundStyle(value.deviation?.color ?? contextColor)
                        .lineLimit(2)
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(value.accessibility + (value.deviation.map { ", " + $0.accessibilityText } ?? ""))
    }

    private var contextColor: Color {
        if let state = value.state, value.metric == .recovery, value.dialValue != nil { return state.textColor }
        return VelaColor.textTertiary
    }
}

// MARK: - AyriAI-Zeile

/// Zustand der AyriAI-Zeile auf Heute.
enum TodayAyriState {
    /// Briefing von heute vorhanden (1–2 Sätze, Tippen → ganzer Text).
    case briefing(String)
    /// Noch keins – „Einschätzung holen“.
    case offer
    /// Kein Schlüssel hinterlegt.
    case setup
    case loading
    case failed
}

/// AyriAI-Zeile (Block 2): Orbit-Zeichen, „AyriAI · Briefing“, ein bis zwei Sätze.
struct TodayAyriRow: View {
    let state: TodayAyriState
    let onOpen: () -> Void
    let onGenerate: () -> Void
    let onSetup: () -> Void

    var body: some View {
        switch state {
        case .failed:
            VStack(alignment: .leading, spacing: VelaSpace.s2) {
                VelaInlineError(message: "Briefing nicht verfügbar. AyriAI ist gerade nicht erreichbar. Deine Werte sind aktuell.")
                Button("Erneut versuchen", action: onGenerate)
                    .buttonStyle(VelaButtonStyle(.tertiary, size: .medium))
            }
        default:
            if let action {
                Button(action: action) { pillContent }
                    .buttonStyle(TodayAyriPillStyle())
            } else {
                pillContent.modifier(TodayAyriPillChrome(pressed: false))
            }
        }
    }

    private var pillContent: some View {
        HStack(alignment: .center, spacing: VelaSpace.s3) {
            VelaIcon(name: .orbit, size: 22)
                .foregroundStyle(VelaColor.accentRecovery)
            VStack(alignment: .leading, spacing: 2) {
                Text(caption)
                    .font(Font.custom(VelaFontName.medium, size: 12, relativeTo: .caption))
                    .foregroundStyle(VelaColor.textTertiary)
                content
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if case .briefing = state {
                VelaIcon(name: .chevronRight, size: 20).foregroundStyle(VelaColor.textTertiary)
            }
        }
    }

    private var caption: String {
        if case .briefing = state { return "AyriAI · Briefing" }
        return "AyriAI"
    }

    @ViewBuilder
    private var content: some View {
        switch state {
        case .briefing(let text):
            Text(Self.lead(of: text))
                .font(VelaFont.bodyM)
                .foregroundStyle(VelaColor.textPrimary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
        case .offer:
            Text("Möchtest du eine Einschätzung für heute?")
                .font(VelaFont.bodyM)
                .foregroundStyle(VelaColor.textPrimary)
            Text("Einschätzung holen")
                .font(VelaFont.label)
                .foregroundStyle(VelaColor.accentRecovery)
        case .setup:
            Text("Für Einschätzungen braucht AyriAI einen Schlüssel – in den Einstellungen unter „Kalender & AyriAI“.")
                .font(VelaFont.bodyM)
                .foregroundStyle(VelaColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        case .loading:
            HStack(spacing: VelaSpace.s2) {
                VelaOrb(state: .breathing, size: .inline, tint: VelaColor.accentRecovery)
                Text("AyriAI denkt nach").font(VelaFont.bodyM).foregroundStyle(VelaColor.textSecondary)
            }
        case .failed:
            EmptyView()
        }
    }

    private var action: (() -> Void)? {
        switch state {
        case .briefing: return onOpen
        case .offer: return onGenerate
        case .setup: return onSetup
        case .loading, .failed: return nil
        }
    }

    /// Die ersten ein bis zwei Sätze (max. ~160 Zeichen).
    static func lead(of text: String) -> String {
        let clean = text.replacingOccurrences(of: "\n", with: " ").trimmingCharacters(in: .whitespaces)
        var result = ""
        var sentences = 0
        for character in clean {
            result.append(character)
            if ".!?".contains(character) {
                sentences += 1
                if sentences == 2 || result.count > 120 { break }
            }
        }
        return result.trimmingCharacters(in: .whitespaces)
    }
}

/// Pillenform der AyriAI-Zeile: bei zwei Zeilen eine Kapsel wie die Knopf-Vorlage des Metall-Rahmens (metal-fx),
/// damit das Metall gleichmäßig um die runden Enden fließt; höherer Inhalt behält den Radius 32. Der Rahmen sitzt
/// in der Form und skaliert beim Drücken mit (keine zweite graue Linie darunter).
struct TodayAyriPillChrome: ViewModifier {
    let pressed: Bool
    /// Halbe Mindesthöhe → bei 64 pt eine echte Kapsel.
    static let radius: CGFloat = 32

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: Self.radius, style: .continuous)
        content
            .padding(.leading, VelaSpace.s5)
            .padding(.trailing, VelaSpace.s4)
            .padding(.vertical, VelaSpace.s3)
            .frame(minHeight: 64)
            .background(pressed ? VelaColor.bgRaised : VelaColor.bgSurface, in: shape)
            // Metall-Rahmen (Chromatic = AyriAI): fließt immer.
            .overlay {
                VelaMetalBorder(preset: .chromatic, cornerRadius: Self.radius, animated: true)
            }
            .contentShape(shape)
            .scaleEffect(pressed ? VelaMotion.pressedScale : 1)
            .animation(.easeOut(duration: VelaMotion.instant), value: pressed)
    }
}

struct TodayAyriPillStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.modifier(TodayAyriPillChrome(pressed: configuration.isPressed))
    }
}

/// Ganzes Briefing (Sheet).
struct TodayBriefingSheet: View {
    let text: String
    let generatedAt: Date?
    let canRegenerate: Bool
    let onRegenerate: () -> Void
    let onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: VelaSpace.s4) {
            VelaSheetHeader(title: "Einschätzung für heute",
                            subtitle: generatedAt.map { "AyriAI · " + PremiumFormat.time($0) + " Uhr" },
                            onClose: onClose)
            ScrollView {
                Text(text)
                    .font(VelaFont.bodyL)
                    .foregroundStyle(VelaColor.textPrimary)
                    .lineSpacing(4)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
            }
            .scrollIndicators(.hidden)
            if canRegenerate {
                Button("Neu erstellen", action: onRegenerate)
                    .buttonStyle(VelaButtonStyle(.secondary, fullWidth: true))
            }
        }
        .padding(.horizontal, VelaLayout.margin)
        .padding(.bottom, VelaSpace.s4)
    }
}

// MARK: - Jetzt-Slot

/// Eine Karte des Jetzt-Slots (redesign-map.md §2: genau eine nach Priorität, kleinere Zahl zuerst).
struct NowSlotItem: Identifiable {
    enum Accessory {
        /// Runder Play-Knopf (52) – startet etwas.
        case play(label: String, action: () -> Void)
        /// Ein bis zwei Knöpfe unter dem Text (erster = Secondary, zweiter = Tertiary).
        case buttons([NowSlotButton])
        /// Nur Chevron – die ganze Karte öffnet etwas.
        case chevron
        case none
    }

    let id: String
    let priority: Int
    let caption: String
    let title: String
    var detail: String?
    /// Rechts oben, z. B. Abfahrtszeit beim Los-Check.
    var trailing: String?
    var accessory: Accessory = .chevron
    /// Tippen auf die Karte.
    var onTap: (() -> Void)?
    /// Text für die Plan-Begriffe-Erklärung (ⓘ), z. B. „Intervalle 6 × 800 m mit 4 Steigerungen“.
    var termsText: String?
}

struct NowSlotButton: Identifiable {
    let title: String
    let action: () -> Void

    var id: String { title }
}

/// Die Karte im Jetzt-Slot.
struct NowSlotCard: View {
    let item: NowSlotItem

    var body: some View {
        VelaCard(action: item.onTap) {
            VStack(alignment: .leading, spacing: VelaSpace.s3) {
                HStack(alignment: .center, spacing: VelaSpace.s3) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.caption)
                            .font(Font.custom(VelaFontName.medium, size: 12, relativeTo: .caption))
                            .foregroundStyle(VelaColor.textTertiary)
                            .lineLimit(1)
                        Text(item.title)
                            .font(VelaFont.titleS)
                            .foregroundStyle(VelaColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                        if let detail = item.detail {
                            Text(detail)
                                .font(VelaFont.labelRegular)
                                .monospacedDigit()
                                .foregroundStyle(VelaColor.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    Spacer(minLength: 0)
                    if let terms = item.termsText {
                        PlanTermInfoButton(text: terms)
                    }
                    if let trailing = item.trailing {
                        Text(trailing)
                            .font(Font.custom(VelaFontName.light, size: 28, relativeTo: .title2))
                            .monospacedDigit()
                            .foregroundStyle(VelaColor.textPrimary)
                    }
                    accessoryTrailing
                }
                if case .buttons(let buttons) = item.accessory, !buttons.isEmpty {
                    HStack(spacing: VelaSpace.s2) {
                        ForEach(Array(buttons.enumerated()), id: \.element.id) { index, button in
                            Button(button.title, action: button.action)
                                .buttonStyle(VelaButtonStyle(index == 0 ? .secondary : .tertiary, size: .medium))
                        }
                        Spacer(minLength: 0)
                    }
                }
            }
        }
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder
    private var accessoryTrailing: some View {
        switch item.accessory {
        case .play(let label, let action):
            Button(action: action) {
                VelaIcon(name: .play, size: 22)
                    .foregroundStyle(VelaColor.textInverse)
                    .frame(width: 52, height: 52)
                    .background(VelaColor.actionPrimary, in: Circle())
                    .contentShape(Circle())
            }
            .buttonStyle(VelaPlainPressStyle())
            .accessibilityLabel(label)
        case .chevron:
            if item.onTap != nil {
                VelaIcon(name: .chevronRight, size: 20).foregroundStyle(VelaColor.textTertiary)
            }
        case .buttons, .none:
            EmptyView()
        }
    }
}

/// Weitere Karten des Jetzt-Slots (mittleres Sheet).
struct NowSlotListSheet: View {
    let items: [NowSlotItem]
    let onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: VelaSpace.s4) {
            VelaSheetHeader(title: "Außerdem heute", onClose: onClose)
            ScrollView {
                VStack(spacing: VelaLayout.gutter) {
                    ForEach(items) { item in
                        NowSlotCard(item: item)
                    }
                }
                .padding(.bottom, VelaSpace.s4)
            }
            .scrollIndicators(.hidden)
        }
        .padding(.horizontal, VelaLayout.margin)
    }
}

// MARK: - Tagesziele

/// Tagesziele (Block 5): Strich-Meter für Schritte, Kalorien und Training der Woche.
struct TodayGoalsCard: View {
    struct Row: Identifiable {
        let id: String
        let title: String
        let value: Double
        let goal: Double
        let valueText: String
        let goalText: String
        var ticks = 30
        var note: String?
        var paused = false
        let onTap: () -> Void
    }

    let rows: [Row]

    var body: some View {
        VStack(alignment: .leading, spacing: VelaSpace.s2) {
            VelaSectionTitle(title: "Tagesziele")
            VStack(spacing: 0) {
                ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                    Button(action: row.onTap) {
                        VStack(alignment: .leading, spacing: VelaSpace.s2) {
                            if row.paused {
                                HStack {
                                    Text(row.title).font(VelaFont.labelRegular).foregroundStyle(VelaColor.textSecondary)
                                    Spacer()
                                    Text(row.valueText + " · Ziel pausiert")
                                        .font(VelaFont.label)
                                        .monospacedDigit()
                                        .foregroundStyle(VelaColor.textTertiary)
                                }
                            } else {
                                VelaMeterRow(title: row.title, value: row.value, goal: row.goal, valueText: row.valueText,
                                             goalText: row.goalText, ticks: row.ticks, note: row.note)
                            }
                        }
                        .padding(.horizontal, VelaSpace.s4)
                        .padding(.vertical, 14)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(VelaPlainPressStyle())
                    if index < rows.count - 1 {
                        VelaListDivider()
                    }
                }
            }
            .background(VelaColor.bgSurface, in: RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous).strokeBorder(VelaColor.borderSubtle, lineWidth: 1))
        }
    }
}

// MARK: - Laden

/// Skeleton von Heute (Struktur statt Ring an der Dynamic Island), nach 2 s mit Tick-Spinner.
struct TodaySkeleton: View {
    var body: some View {
        VelaSkeleton(message: "Lade deine Werte …") {
            VStack(spacing: VelaLayout.gutter) {
                VelaDial(value: nil, diameter: 216, accessibilityText: "Wird geladen")
                    .frame(maxWidth: .infinity)
                VelaSkeletonBlock(height: 64, radius: TodayAyriPillChrome.radius)
                HStack(spacing: VelaLayout.gutter) {
                    VelaSkeletonBlock(height: 128, radius: VelaRadius.xl)
                    VelaSkeletonBlock(height: 128, radius: VelaRadius.xl)
                }
                VelaSkeletonBlock(height: 88, radius: VelaRadius.xl)
            }
        }
    }
}

// MARK: - Auswahl der Tagesform-Werte (aus der früheren Tagesform-Karte übernommen)

/// Werte, die die Tagesform zeigen kann.
enum TagesMetric: String, CaseIterable, Identifiable {
    case recovery, dayForm, sleep, strain, hrv, restingHR, stress, respiratory, spo2, sleepDuration

    var id: String { rawValue }

    static let mainKey = "hm.tagesform.main"
    static let listKey = "hm.tagesform.list"
    /// Als großer Hauptwert wählbar.
    static let mainOptions: [TagesMetric] = [.recovery, .dayForm, .sleep, .strain]
    static let defaultList: [TagesMetric] = [.sleep, .strain, .hrv]

    var title: String {
        switch self {
        case .recovery: return "Erholung"
        case .dayForm: return "Tagesform"
        case .sleep: return "Schlaf"
        case .strain: return "Belastung"
        case .hrv: return "HRV"
        case .restingHR: return "Ruhepuls"
        case .stress: return "Stress"
        case .respiratory: return "Atemfrequenz"
        case .spo2: return "SpO₂"
        case .sleepDuration: return "Schlafdauer"
        }
    }

    var icon: String {
        switch self {
        case .recovery: return "bolt.heart"
        case .dayForm: return "scope"
        case .sleep, .sleepDuration: return "moon"
        case .strain: return "flame"
        case .hrv: return "waveform.path.ecg"
        case .restingHR: return "heart"
        case .stress: return "waveform.path"
        case .respiratory: return "wind"
        case .spo2: return "drop"
        }
    }

    /// Liste aus dem gespeicherten Text ("sleep,strain,hrv"), ohne Hauptwert und Doppelte.
    static func list(from raw: String, main: TagesMetric) -> [TagesMetric] {
        var result: [TagesMetric] = []
        for part in raw.split(separator: ",") {
            if let metric = TagesMetric(rawValue: String(part)), metric != main, !result.contains(metric) {
                result.append(metric)
            }
        }
        for fallback in defaultList + allCases where result.count < 3 {
            if fallback != main, !result.contains(fallback) { result.append(fallback) }
        }
        return Array(result.prefix(3))
    }
}
