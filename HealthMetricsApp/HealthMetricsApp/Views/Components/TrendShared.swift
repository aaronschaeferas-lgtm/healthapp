import SwiftUI

// MARK: - Gemeinsamer Zeitraum (je eigener @State in TrendCard/VitalzeichenCard, da getrennte Karten)

enum TrendRange: String, CaseIterable, Identifiable {
    case week, month
    var id: String { rawValue }
    var label: String { self == .week ? "7 T" : "4 W" }
    var longLabel: String { self == .week ? "Letzte 7 Tage" : "Letzte 4 Wochen" }
}

// MARK: - Gemeinsame Serien-/Chart-Hilfsfunktionen (Gewichtsverlauf in GoalDetailView, Vitalwerte in
// VitalzeichenCard/VitalDetailView)

struct TrendComputed {
    let points: [(date: Date, value: Double)]
    let current: Double
    let delta: Double
    let avg: Double
    let min: Double
    let max: Double
}

private func trendSeries(recoveryHistory: [RecoveryMetrics], keyPath: KeyPath<RecoveryMetrics, Double?>, range: TrendRange) -> [(date: Date, value: Double)] {
    switch range {
    case .week:
        return recoveryHistory.suffix(7).compactMap { entry in
            guard let value = entry[keyPath: keyPath] else { return nil }
            return (entry.date, value)
        }
    case .month:
        let month = Array(recoveryHistory.suffix(28))
        var result: [(Date, Double)] = []
        var start = 0
        while start < month.count {
            let end = min(start + 7, month.count)
            let chunk = month[start..<end]
            let values = chunk.compactMap { $0[keyPath: keyPath] }
            if !values.isEmpty, let bucketDate = chunk.map(\.date).max() {
                result.append((bucketDate, Statistics.mean(values)))
            }
            start += 7
        }
        return result
    }
}

func trendComputed(recoveryHistory: [RecoveryMetrics], keyPath: KeyPath<RecoveryMetrics, Double?>, range: TrendRange) -> TrendComputed? {
    let points = trendSeries(recoveryHistory: recoveryHistory, keyPath: keyPath, range: range)
    guard points.count >= 2 else { return nil }
    let values = points.map(\.value)
    return TrendComputed(
        points: points,
        current: values.last!,
        delta: values.last! - values.first!,
        avg: Statistics.mean(values),
        min: values.min()!,
        max: values.max()!
    )
}

func trendFormat(_ value: Double, decimals: Int) -> String {
    String(format: "%.\(decimals)f", value)
}

private let trendWeekdayFormatter: DateFormatter = {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "de_DE")
    formatter.dateFormat = "EE"
    return formatter
}()

func trendAxisLabel(for date: Date, range: TrendRange) -> String {
    switch range {
    case .week:
        return trendWeekdayFormatter.string(from: date)
    case .month:
        let week = Calendar.current.component(.weekOfYear, from: date)
        return "KW \(week)"
    }
}
