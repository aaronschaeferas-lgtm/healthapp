import SwiftUI

// Teil 15 · Startseite anpassen: Reihenfolge und Sichtbarkeit der Bereiche auf der Startseite.

/// Ein Bereich der Startseite. Ausgeblendet heißt nur "nicht auf der Startseite" – die Funktion bleibt über
/// Workouts, Detailseiten bzw. die Tabs erreichbar.
enum HomeSectionID: String, CaseIterable, Codable, Identifiable {
    case tagesform, ziele, vital, training, ayriage, deintag

    var id: String { rawValue }

    static let defaultOrder: [HomeSectionID] = [.tagesform, .ziele, .vital, .training]

    var title: String {
        switch self {
        case .tagesform: return "Tagesform"
        case .ziele: return "Ziele"
        case .vital: return "Vitalzeichen"
        case .training: return "Training"
        case .ayriage: return "AyriAge"
        case .deintag: return "Dein Tag"
        }
    }

    /// Inhalt in einer Zeile (Kachel im Bearbeiten-Modus).
    var subtitle: String {
        switch self {
        case .tagesform: return "Erholung, Schlaf, Belastung · Briefing"
        case .ziele: return "Schritte, Training, Gewicht"
        case .vital: return "Ruhepuls, HRV, Atmung, SpO₂"
        case .training: return "Woche, letzte Einheit, starten"
        case .ayriage: return "Biologisches Alter kompakt"
        case .deintag: return "Nächster Termin & Top 3"
        }
    }

    var color: Color {
        switch self {
        case .tagesform: return AppPalette.fillSuccess
        case .ziele: return AppPalette.accentCoral
        case .vital: return AppPalette.accentBlue
        case .training: return AppPalette.age
        case .ayriage: return AppPalette.gold
        case .deintag: return AppPalette.lilac
        }
    }

    var icon: String {
        switch self {
        case .tagesform: return "scope"
        case .ziele: return "drop"
        case .vital: return "heart"
        case .training: return "dumbbell"
        case .ayriage: return "hourglass"
        case .deintag: return "checklist"
        }
    }
}

/// Gespeichert als `hm.settings.home = { "order": [...] }`. Was nicht in `order` steht, ist ausgeblendet;
/// mindestens ein Bereich bleibt immer sichtbar.
@MainActor
final class HomeLayoutStore: ObservableObject {
    static let shared = HomeLayoutStore()
    static let storageKey = "hm.settings.home"

    private struct Stored: Codable {
        var order: [String]
    }

    @Published private(set) var order: [HomeSectionID]

    private init() {
        order = Self.load()
    }

    var hidden: [HomeSectionID] { HomeSectionID.allCases.filter { !order.contains($0) } }

    /// "4 von 6".
    var countText: String { "\(order.count) von \(HomeSectionID.allCases.count)" }

    func save(_ newOrder: [HomeSectionID]) {
        let cleaned = Self.cleaned(newOrder)
        guard cleaned != order else { return }
        order = cleaned
        if let data = try? JSONEncoder().encode(Stored(order: cleaned.map(\.rawValue))) {
            UserDefaults.standard.set(data, forKey: Self.storageKey)
        }
    }

    /// Doppelte entfernen, nie leer.
    static func cleaned(_ order: [HomeSectionID]) -> [HomeSectionID] {
        var seen = Set<HomeSectionID>()
        let unique = order.filter { seen.insert($0).inserted }
        return unique.isEmpty ? HomeSectionID.defaultOrder : unique
    }

    private static func load() -> [HomeSectionID] {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let stored = try? JSONDecoder().decode(Stored.self, from: data) else {
            return HomeSectionID.defaultOrder
        }
        return cleaned(stored.order.compactMap(HomeSectionID.init(rawValue:)))
    }
}
