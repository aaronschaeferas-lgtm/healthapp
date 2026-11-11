import Foundation
import SwiftUI

/// Nachtgold · Wasser (E11): je Tag eine Liste getrunkener Gläser à 250 ml, Tagesziel in ml. Jedes Glas wird zusätzlich
/// als `dietaryWater` in Apple Health geschrieben (falls erlaubt) und beim Leeren dort wieder entfernt.
/// UserDefaults `hm.water.days` (Tag → Gläser) und `hm.water.goal` (ml).
@MainActor
final class WaterStore: ObservableObject {
    static let shared = WaterStore()

    /// Ein getrunkenes Glas.
    struct Glass: Codable, Identifiable, Equatable {
        var id = UUID()
        var ml: Int
        var date: Date
        /// Kennung des Eintrags in Apple Health (zum Entfernen).
        var healthID: UUID?
    }

    static let glassMl = 250
    private static let daysKey = "hm.water.days"
    private static let goalKey = "hm.water.goal"

    @Published private(set) var days: [String: [Glass]] = [:]
    @Published var goalMl: Int {
        didSet { UserDefaults.standard.set(goalMl, forKey: Self.goalKey) }
    }

    private init() {
        let stored = UserDefaults.standard.integer(forKey: Self.goalKey)
        goalMl = stored > 0 ? stored : 2500
        if let data = UserDefaults.standard.data(forKey: Self.daysKey),
           let decoded = try? JSONDecoder().decode([String: [Glass]].self, from: data) {
            days = decoded
        }
    }

    func ml(on day: String) -> Int {
        (days[day] ?? []).reduce(0) { $0 + $1.ml }
    }

    func glasses(on day: String) -> Int {
        days[day]?.count ?? 0
    }

    /// Gläser für das Ziel (aufgerundet).
    var goalGlasses: Int { max(1, Int((Double(goalMl) / Double(Self.glassMl)).rounded(.up))) }

    /// Ein Glas trinken (am gewählten Tag; vergangene Tage mittags).
    func addGlass(on day: String) {
        let date = Self.date(for: day)
        let glass = Glass(ml: Self.glassMl, date: date)
        days[day, default: []].append(glass)
        persist()
        Task { [glassID = glass.id] in
            guard let healthID = try? await HealthKitManager.shared.saveWater(ml: Double(Self.glassMl), date: date) else { return }
            await MainActor.run { self.attach(healthID, to: glassID, day: day) }
        }
    }

    /// Das letzte Glas des Tages wieder leeren.
    func removeGlass(on day: String) {
        guard var list = days[day], let last = list.popLast() else { return }
        days[day] = list.isEmpty ? nil : list
        persist()
        if let healthID = last.healthID {
            Task { await HealthKitManager.shared.deleteSample(healthID) }
        }
    }

    private func attach(_ healthID: UUID, to glassID: UUID, day: String) {
        guard var list = days[day], let index = list.firstIndex(where: { $0.id == glassID }) else { return }
        list[index].healthID = healthID
        days[day] = list
        persist()
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(days) {
            UserDefaults.standard.set(data, forKey: Self.daysKey)
        }
    }

    private static func date(for day: String) -> Date {
        let today = NutritionStore.dayKey(for: Date())
        guard day != today, let date = CheckInDay.date(day) else { return Date() }
        return Calendar.current.date(byAdding: .hour, value: 12, to: Calendar.current.startOfDay(for: date)) ?? date
    }
}
