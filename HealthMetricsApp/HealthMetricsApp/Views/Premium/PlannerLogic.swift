import SwiftUI

/// Ableitungen für den Planer aus Kalender, Wetter und Routinen: Abfahrtszeit, Packliste mit
/// Begründungen, geplantes Training.
struct PlannerDayContext {
    let date: Date
    let events: [PlannerEvent]
    let weather: DayWeather?
    let routines: PlannerRoutines

    /// Kalendertermine plus übernommene Einheiten aus dem Wochenplan (Teil 10) – so zeigen Zeitleiste,
    /// Los-Check (Sporttasche, Flasche) und die Vorschau auf morgen die geplante Einheit automatisch.
    init(date: Date, events: [PlannerEvent], weather: DayWeather?, routines: PlannerRoutines) {
        self.date = date
        self.events = WeekPlanStorage.merged(events, on: date)
        self.weather = weather
        self.routines = routines
    }

    struct PackEntry: Identifiable {
        let item: PackItem
        let reason: (text: String, color: Color)?
        var id: UUID { item.id }
    }

    /// Termine mit Uhrzeit (ganztägige nur für Reise-Erkennung).
    var timedEvents: [PlannerEvent] { events.filter { !$0.isAllDay } }

    var training: PlannerEvent? { timedEvents.first { $0.kind == .training } }
    var firstAway: PlannerEvent? { timedEvents.first { $0.kind == .meeting } }
    var travel: PlannerEvent? { events.first { $0.kind == .travel } }

    /// Standard-Abfahrt – oder früher, wenn der erste Termin außer Haus das erfordert.
    var departure: Date {
        let calendar = Calendar.current
        let standard = calendar.date(byAdding: .minute, value: routines.departureMinutes, to: calendar.startOfDay(for: date)) ?? date
        if let firstAway {
            let needed = firstAway.start.addingTimeInterval(-Double(routines.commuteMinutes) * 60)
            return min(standard, needed)
        }
        return standard
    }

    /// Kurzname eines Trainings ("Pull-Training" → "Pull").
    static func shortTitle(_ title: String) -> String {
        let first = title.components(separatedBy: CharacterSet(charactersIn: " -–·")).first { !$0.isEmpty } ?? title
        return first.count > 14 ? String(first.prefix(14)) : first
    }

    var alwaysEntries: [PackEntry] {
        routines.always.map { PackEntry(item: $0, reason: nil) }
    }

    /// Regel-Gegenstände, deren Bedingung heute zutrifft – mit farbiger Begründung.
    var extraEntries: [PackEntry] {
        routines.rules.compactMap { item -> PackEntry? in
            guard let condition = item.condition else { return nil }
            switch condition {
            case .training:
                guard let training else { return nil }
                let text = item.label == routines.rules.first(where: { $0.condition == .training })?.label
                    ? "\(Self.shortTitle(training.title)) \(PremiumFormat.time(training.start))" : "Training"
                return PackEntry(item: item, reason: (text, VelaColor.actionPrimary))
            case .rain:
                guard let rain = weather?.rainFrom else { return nil }
                return PackEntry(item: item, reason: ("Regen \(Calendar.current.component(.hour, from: rain)) Uhr", VelaColor.accentRecovery))
            case .meeting:
                guard let firstAway else { return nil }
                return PackEntry(item: item, reason: ("Termin \(PremiumFormat.time(firstAway.start))", VelaColor.mood))
            case .travel:
                guard travel != nil else { return nil }
                return PackEntry(item: item, reason: ("Reise", VelaColor.textSecondary))
            }
        }
    }

    var allEntries: [PackEntry] { alwaysEntries + extraEntries }

    /// Farbe eines Termins in der Zeitleiste.
    static func color(for event: PlannerEvent) -> Color {
        switch event.kind {
        case .training: return VelaColor.actionPrimary
        case .meeting: return VelaColor.mood
        case .travel: return VelaColor.textSecondary
        case .other: return VelaColor.textTertiary
        }
    }
}

/// Mehrzeiliges Textfeld, das beim Tippen nicht neu zeichnet, sondern entprellt (400 ms) speichert.
struct DebouncedTextField: View {
    let placeholder: String
    let initial: String
    var minHeight: CGFloat = 72
    var dashed = false
    let onSave: (String) -> Void

    @State private var text: String = ""
    @State private var loaded = false
    @State private var saveTask: Task<Void, Never>?

    var body: some View {
        TextField(placeholder, text: $text, axis: .vertical)
            .font(VelaFont.bodyL)
            .foregroundStyle(VelaColor.textPrimary)
            .tint(VelaColor.focusRing)
            .lineLimit(2...8)
            .padding(VelaSpace.s4)
            .frame(maxWidth: .infinity, minHeight: minHeight, alignment: .topLeading)
            .background(VelaColor.bgSurface, in: RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous)
                    .strokeBorder(VelaColor.borderDefault, style: StrokeStyle(lineWidth: 1, dash: dashed ? [5, 4] : []))
            )
            .onAppear {
                guard !loaded else { return }
                loaded = true
                text = initial
            }
            .onChange(of: text) { _, newValue in
                saveTask?.cancel()
                saveTask = Task { @MainActor in
                    try? await Task.sleep(nanoseconds: 400_000_000)
                    guard !Task.isCancelled else { return }
                    onSave(newValue)
                }
            }
            .onDisappear {
                saveTask?.cancel()
                if loaded { onSave(text) }
            }
    }
}
