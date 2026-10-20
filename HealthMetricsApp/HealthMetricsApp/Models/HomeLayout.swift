import SwiftUI

// Teil 15 · Seiten anpassen: Reihenfolge und Sichtbarkeit der Bereiche auf der Startseite, in AyriAge und
// im Planer (je Phase). Ausgeblendet heißt nur "nicht auf dieser Seite" – die Funktion bleibt erreichbar.

/// Ein Bereich der Startseite.
enum HomeSectionID: String, CaseIterable, Codable, Identifiable {
    case tagesform, ziele, vital, training, ayriage, deintag
    /// Teil 20: "Mein Ziel" (nur sichtbar, solange ein Ziel aktiv ist).
    case ziel

    var id: String { rawValue }

    /// Teil 21: AyriAge ist Standard-Bereich, "Training" optional (es gibt den Tab).
    static let defaultOrder: [HomeSectionID] = [.tagesform, .ayriage, .ziele, .vital]
    /// Standard bis Teil 20 – wer ihn unverändert hatte, bekommt den neuen Standard.
    static let legacyDefaultOrder: [HomeSectionID] = [.tagesform, .ziele, .vital, .training]

    var title: String { section.title }
    var color: Color { section.color }

    var section: LayoutSection {
        switch self {
        case .tagesform: return LayoutSection(rawValue, "Tagesform", "Erholung, Schlaf, Belastung · Briefing", "scope", VelaColor.actionPrimary, .arcs)
        case .ziele: return LayoutSection(rawValue, "Ziele", "Schritte, Training, Gewicht", "drop", VelaColor.accentStrain, .bars)
        case .vital: return LayoutSection(rawValue, "Vitalzeichen", "Ruhepuls, HRV, Atmung, SpO₂", "heart", VelaColor.accentRecovery, .pulse)
        case .training: return LayoutSection(rawValue, "Training", "Woche kompakt (alles Weitere im Tab)", "dumbbell", VelaColor.mood, .weekBars)
        case .ayriage: return LayoutSection(rawValue, "AyriAge", "Biologisches Alter · Details", "hourglass", VelaColor.stateMid, .number)
        case .deintag: return LayoutSection(rawValue, "Dein Tag", "Nächster Termin & Top 3", "checklist", VelaColor.accentStrain, .lines)
        case .ziel: return LayoutSection(rawValue, "Mein Ziel", "Countdown, Prognose, heute laut Plan", "flag", VelaColor.accentStrain, .chart)
        }
    }
}

/// Mini-Vorschau rechts auf einer Kachel im Bearbeiten-Modus.
enum LayoutPreview {
    case arcs, bars, pulse, weekBars, number, lines, timeline, ring, checklist, note, chart, moon, sun, dots
}

/// Ein Eintrag im Katalog einer Seite (Kachel im Bearbeiten-Modus).
struct LayoutSection: Identifiable {
    let id: String
    let title: String
    let subtitle: String
    let icon: String
    let color: Color
    let preview: LayoutPreview

    init(_ id: String, _ title: String, _ subtitle: String, _ icon: String, _ color: Color, _ preview: LayoutPreview) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.icon = icon
        self.color = color
        self.preview = preview
    }
}

/// Eine anpassbare Seite.
enum LayoutPage: String, CaseIterable, Identifiable {
    case home, age, planMorning, planDay, planEvening
    /// Vela: Tab „Körper“ (übernimmt beim ersten Öffnen Reihenfolge und Auswahl der alten Startseite).
    case body

    var id: String { rawValue }

    /// Startseite wie im Briefing (`hm.settings.home`), die übrigen daneben.
    var storageKey: String {
        self == .home ? "hm.settings.home" : "hm.settings.layout." + rawValue
    }

    /// Titel im Bearbeiten-Modus.
    var title: String {
        switch self {
        case .home: return "Deine Startseite"
        case .body: return "Dein Körper"
        case .age: return "Dein AyriAge"
        case .planMorning, .planDay, .planEvening: return "Dein Planer"
        }
    }

    /// Zusatz zum Label "Bearbeiten" (Planer-Phase).
    var caption: String? {
        switch self {
        case .planMorning: return "Morgen-Phase"
        case .planDay: return "Tag-Phase"
        case .planEvening: return "Abend-Phase"
        case .home, .age, .body: return nil
        }
    }

    /// Name in den Einstellungen.
    var settingsTitle: String {
        switch self {
        case .home: return "Startseite anpassen"
        case .body: return "Körper anpassen"
        case .age: return "AyriAge anpassen"
        case .planMorning, .planDay, .planEvening: return "Planer anpassen"
        }
    }

    var catalog: [LayoutSection] {
        let coral = VelaColor.accentStrain, green = VelaColor.actionPrimary, blue = VelaColor.accentRecovery, age = VelaColor.mood
        switch self {
        case .home:
            return HomeSectionID.allCases.map(\.section)
        case .body:
            return [
                LayoutSection("tagesform", "Tagesform", "Erholung, Schlaf, Belastung, Stress", "square.grid.2x2", blue, .ring),
                LayoutSection("ayriage", "AyriAge", "Wert & Abstand zum Kalenderalter", "hourglass", age, .number),
                LayoutSection("vital", "Vitalwerte", "Sechs Werte mit Normalbereich", "waveform.path.ecg", blue, .bars),
                LayoutSection("koerperdaten", "Körperdaten", "Gewicht und Schritte", "scalemass", green, .chart),
                LayoutSection("rueckblick", "Rückblick", "Wochenrückblick und frühere Wochen", "calendar", coral, .dots),
            ]
        case .age:
            return [
                LayoutSection("ayriage", "AyriAge", "Dein Wert & Alterungstempo", "hourglass", age, .number),
                LayoutSection("verlauf", "Verlauf", "Entwicklung Woche für Woche", "chart.xyaxis.line", age, .chart),
                LayoutSection("einfluesse", "Einflüsse", "Schlaf, Fitness, Herz", "square.stack.3d.up", age, .bars),
                LayoutSection("hebel", "Was wäre, wenn", "Simulator für deine Hebel", "arrow.up.forward", age, .ring),
            ]
        case .planMorning:
            return [
                LayoutSection("heute", "Heute", "Los-Check, Zeitleiste, Top 3", "sun.max", coral, .timeline),
                LayoutSection("packliste", "Packliste", "Bis du losgehst", "bag", coral, .checklist),
                LayoutSection("koerper", "Körper", "Supplements (falls eingetragen)", "pills", coral, .dots),
                LayoutSection("notiz", "Notiz", "Gedanken für heute", "square.and.pencil", coral, .note),
            ]
        case .planDay:
            // Teil 22: Reihenfolge im Sheet – Als Nächstes, Top 3, Zeitleiste, Aktionen.
            return [
                LayoutSection("jetzt", "Als Nächstes", "Termin, Los-Zeit, Wetter", "scope", green, .ring),
                LayoutSection("top3", "Top 3", "Deine drei Aufgaben", "checklist", green, .checklist),
                LayoutSection("heute", "Heute", "Zeitleiste mit Jetzt-Linie", "calendar", green, .timeline),
                LayoutSection("aktionen", "Aktionen", "Kopf leeren, Woche planen, Routinen, Abschließen", "square.grid.2x2", green, .dots),
                LayoutSection("koerper", "Körper", "Supplements (falls eingetragen)", "pills", green, .dots),
                LayoutSection("notiz", "Notiz", "Heute Morgen & Notiz", "square.and.pencil", green, .note),
                LayoutSection("ausblick", "Ausblick", "Abendroutine & Bettzeit", "moon", green, .moon),
            ]
        case .planEvening:
            return [
                LayoutSection("abendroutine", "Abendroutine", "Schritte bis zur Bettzeit", "moon", blue, .ring),
                LayoutSection("rueckblick", "Rückblick", "Stimmung, drei Fragen, Tag abschließen", "text.bubble", blue, .dots),
                LayoutSection("kopf", "Kopf leeren", "Gedanken loswerden (solange offen)", "brain", blue, .note),
                LayoutSection("morgen", "Morgen", "Vorschau auf morgen", "sunrise", blue, .sun),
            ]
        }
    }

    var defaultOrder: [String] {
        self == .home ? HomeSectionID.defaultOrder.map(\.rawValue) : catalog.map(\.id)
    }

    static func planner(_ phase: PlannerPhase) -> LayoutPage {
        switch phase {
        case .morning: return .planMorning
        case .day: return .planDay
        case .evening, .night: return .planEvening
        }
    }
}

/// Gespeichert je Seite als `{ "order": [...] }`. Was nicht in `order` steht, ist ausgeblendet; mindestens
/// ein Bereich bleibt immer sichtbar.
@MainActor
final class LayoutStore: ObservableObject {
    static let shared = LayoutStore()

    private struct Stored: Codable {
        var order: [String]
    }

    @Published private(set) var orders: [LayoutPage: [String]] = [:]

    private init() {
        for page in LayoutPage.allCases {
            orders[page] = Self.load(page)
        }
        insertPlannerActionsIfNeeded()
    }

    func order(_ page: LayoutPage) -> [String] { orders[page] ?? page.defaultOrder }

    var homeOrder: [HomeSectionID] { order(.home).compactMap(HomeSectionID.init(rawValue:)) }

    /// "4 von 6".
    func countText(_ page: LayoutPage) -> String { "\(order(page).count) von \(page.catalog.count)" }

    /// Teil 20: Beim ersten Ziel "Mein Ziel" direkt nach Tagesform einfügen (einmalig – wer den Bereich
    /// später entfernt, bekommt ihn nicht ungefragt zurück).
    func insertGoalSectionIfNeeded() {
        let flag = "hm.goals.homeSectionInserted"
        guard !UserDefaults.standard.bool(forKey: flag) else { return }
        UserDefaults.standard.set(true, forKey: flag)
        var current = order(.home)
        guard !current.contains(HomeSectionID.ziel.rawValue) else { return }
        let index = current.firstIndex(of: HomeSectionID.tagesform.rawValue).map { $0 + 1 } ?? 0
        current.insert(HomeSectionID.ziel.rawValue, at: index)
        save(.home, current)
    }

    /// Teil 22: "Aktionen" einmalig hinter "Heute" in eine gespeicherte Reihenfolge der Tag-Phase einfügen.
    private func insertPlannerActionsIfNeeded() {
        let flag = "hm.layout.planDayActionsInserted"
        guard !UserDefaults.standard.bool(forKey: flag) else { return }
        UserDefaults.standard.set(true, forKey: flag)
        var current = order(.planDay)
        guard !current.contains("aktionen") else { return }
        let index = current.firstIndex(of: "heute").map { $0 + 1 } ?? current.count
        current.insert("aktionen", at: index)
        save(.planDay, current)
    }

    func save(_ page: LayoutPage, _ newOrder: [String]) {
        let cleaned = Self.cleaned(newOrder, page: page)
        guard cleaned != order(page) else { return }
        orders[page] = cleaned
        if let data = try? JSONEncoder().encode(Stored(order: cleaned)) {
            UserDefaults.standard.set(data, forKey: page.storageKey)
        }
    }

    /// Nur bekannte Bereiche, keine doppelten, nie leer.
    static func cleaned(_ order: [String], page: LayoutPage) -> [String] {
        let known = Set(page.catalog.map(\.id))
        var seen = Set<String>()
        let unique = order.filter { known.contains($0) && seen.insert($0).inserted }
        return unique.isEmpty ? page.defaultOrder : unique
    }

    private static func load(_ page: LayoutPage) -> [String] {
        guard let data = UserDefaults.standard.data(forKey: page.storageKey),
              let stored = try? JSONDecoder().decode(Stored.self, from: data) else {
            return page == .body ? migratedBodyOrder() : page.defaultOrder
        }
        // Teil 21: Unveränderte alte Standard-Reihenfolge → neuer Standard (AyriAge statt Training);
        // eigene Reihenfolgen bleiben, wie sie sind.
        if page == .home, stored.order == HomeSectionID.legacyDefaultOrder.map(\.rawValue) {
            return page.defaultOrder
        }
        return cleaned(stored.order, page: page)
    }
}

extension LayoutStore {
    /// Vela: Einmalige Übernahme der alten Startseite in den Tab „Körper“ – Reihenfolge und Auswahl der
    /// Bereiche, die es dort noch gibt (Tagesform, AyriAge, Vitalwerte, Ziele → Körperdaten); „Rückblick“ kommt
    /// hinten dazu. Ohne eigene Startseiten-Reihenfolge gilt der Körper-Standard. Die alten Daten bleiben liegen.
    fileprivate static func migratedBodyOrder() -> [String] {
        guard let data = UserDefaults.standard.data(forKey: LayoutPage.home.storageKey),
              let stored = try? JSONDecoder().decode(StoredOrder.self, from: data) else {
            return LayoutPage.body.defaultOrder
        }
        let mapping = ["tagesform": "tagesform", "ayriage": "ayriage", "vital": "vital", "ziele": "koerperdaten"]
        var order = stored.order.compactMap { mapping[$0] }
        order.append("rueckblick")
        return cleaned(order, page: .body)
    }

    /// Lesbare Form der gespeicherten Reihenfolge (gleiches Format wie `Stored`).
    fileprivate struct StoredOrder: Codable {
        var order: [String]
    }
}

extension Array where Element == FocusSection {
    /// Bereiche nach der gespeicherten Reihenfolge: Bereiche ohne Schlüssel (Kontext-Karten wie "Woche
    /// planen") bleiben vorne, Bereiche mit Schlüssel folgen `order`, fehlende sind ausgeblendet. Bleibt
    /// dadurch nichts übrig (z.B. nur heute nicht verfügbare Bereiche sichtbar), alles wie bisher.
    func arranged(by order: [String]) -> [FocusSection] {
        let fixed = filter { $0.key == nil }
        var byKey: [String: FocusSection] = [:]
        for section in self {
            if let key = section.key, byKey[key] == nil { byKey[key] = section }
        }
        let ordered = order.compactMap { byKey[$0] }
        return ordered.isEmpty ? self : fixed + ordered
    }
}

// MARK: - Bearbeiten-Modus anfordern

private struct LayoutEditRequestKey: EnvironmentKey {
    static let defaultValue: ((LayoutPage) -> Void)? = nil
}

extension EnvironmentValues {
    /// Öffnet den Bearbeiten-Modus einer Seite; `nil`, solange gerade nicht bearbeitet werden kann
    /// (Unterseite offen, Tour, Start-Animation …).
    var layoutEditRequest: ((LayoutPage) -> Void)? {
        get { self[LayoutEditRequestKey.self] }
        set { self[LayoutEditRequestKey.self] = newValue }
    }
}

/// Langes Drücken auf eine Karte öffnet den Bearbeiten-Modus der Seite.
struct LayoutEditPress: ViewModifier {
    let page: LayoutPage
    var active = true
    @Environment(\.layoutEditRequest) private var request

    func body(content: Content) -> some View {
        content.modifier(HomeEditPress(enabled: active && request != nil, onTrigger: { request?(page) }))
    }
}
