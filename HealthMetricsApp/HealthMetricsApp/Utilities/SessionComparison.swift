import SwiftUI

/// Vergleicht die Übungen einer Trainingseinheit (Entwurf im Eintragungs-Sheet oder bereits
/// gespeichert) gegen eine Referenz (typischerweise die vorherige Einheit derselben Kategorie) –
/// gemeinsam genutzt vom Vergleichs-Screen im Sheet und dem Krafttraining-Detail der Tagesübersicht.
enum SessionComparison {
    struct Row: Identifiable {
        let id = UUID()
        let name: String
        let today: String
        let previous: String
        let delta: String
        let deltaColor: Color
    }

    struct Result {
        let rows: [Row]
        let better: Int
        let worse: Int
        let logged: Int

        var summary: String {
            logged == 0 ? "Keine Sätze protokolliert" : "\(better) von \(logged) Übungen verbessert"
        }
        var detail: String {
            logged == 0 ? "Trage Sätze ein, um zu vergleichen" : "\(worse) schwächer"
        }
        var color: Color {
            guard logged > 0 else { return AppPalette.textMuted }
            if better > worse { return AppPalette.fillSuccess }
            if worse > better { return AppPalette.gold }
            return AppPalette.textPrimary
        }
    }

    private static func fmt(_ value: Double) -> String {
        value.truncatingRemainder(dividingBy: 1) == 0 ? String(Int(value)) : String(format: "%.1f", value)
    }

    private static func weightLabel(_ kg: Double) -> String {
        kg > 0 ? "\(fmt(kg)) kg" : "Körpergewicht"
    }

    static func compare(exercises: [ExerciseEntry], reference: (String) -> ExerciseSnapshot?) -> Result {
        var rows: [Row] = []
        var better = 0, worse = 0, logged = 0

        for exercise in exercises {
            guard let today = ExerciseSnapshot.from(exercise) else {
                rows.append(Row(name: exercise.name, today: "Nicht protokolliert", previous: "", delta: "", deltaColor: AppPalette.textMuted))
                continue
            }
            logged += 1
            let reference = reference(exercise.name)
            let byKg = today.kg > 0
            let diff = byKg ? today.kg - (reference?.kg ?? today.kg) : Double(today.reps - (reference?.reps ?? today.reps))
            if diff > 0 { better += 1 } else if diff < 0 { worse += 1 }
            let unit = byKg ? " kg" : " Wdh."

            rows.append(Row(
                name: exercise.name,
                today: "\(today.sets) × \(today.reps) · \(weightLabel(today.kg))",
                previous: reference.map { "zuvor \($0.sets) × \($0.reps) · \(weightLabel($0.kg))" } ?? "keine vorherige Einheit",
                delta: diff > 0 ? "+\(fmt(diff))\(unit)" : diff < 0 ? "−\(fmt(-diff))\(unit)" : "±0",
                deltaColor: diff > 0 ? AppPalette.fillSuccess : diff < 0 ? AppPalette.gold : AppPalette.textMuted
            ))
        }
        return Result(rows: rows, better: better, worse: worse, logged: logged)
    }
}
