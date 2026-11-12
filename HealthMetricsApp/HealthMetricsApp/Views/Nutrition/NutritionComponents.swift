import SwiftUI

// Teil 16 · Bausteine der Ernährungsseiten: Farben, Ringe, Makro-Balken, Tagesleiste, Energie-Rechnung.

enum NutritionPalette {
    // Nachtgold: Ernährung trägt `leaf`; Makros sind drei Stufen desselben Tons, über dem Ziel kupfern.
    static let accent = NGColor.leaf
    static let protein = NGColor.macroProtein
    static let carbs = NGColor.macroCarbs
    static let fat = NGColor.macroFat
    static let over = NGColor.copper
    /// Schätzungen von AyriAI.
    static let estimate = NGColor.copperLight
}

/// Grundumsatz (Mifflin-St Jeor) und Verbrauch.
enum EnergyMath {
    static func bmr(weightKg: Double, profile: UserProfile) -> Double {
        let female = profile.biologicalSex == .female
        let height = profile.heightCm ?? (female ? 167 : 180)
        let age = Double(profile.age ?? 30)
        return 10 * weightKg + 6.25 * height - 5 * age + (female ? -161 : 5)
    }

    /// "Verbraucht": Grundumsatz (am laufenden Tag anteilig bis jetzt) + Aktivenergie (inkl. Training).
    static func burned(dayKey: String, todayKey: String, weightKg: Double, profile: UserProfile, strainHistory: [StrainMetrics], now: Date = Date()) -> Double? {
        guard let date = CheckInDay.date(dayKey) else { return nil }
        let calendar = Calendar.current
        let bmr = bmr(weightKg: weightKg, profile: profile)
        let active = strainHistory.last { calendar.isDate($0.date, inSameDayAs: date) }?.activeEnergyBurned ?? 0
        if dayKey == todayKey {
            // Logischer Tag: nach Mitternacht läuft der Vortag weiter (Anteil dann 1).
            let start = calendar.startOfDay(for: date)
            let fraction = min(1, max(0, now.timeIntervalSince(start) / 86_400))
            return bmr * fraction + active
        }
        return bmr + active
    }
}

/// Karte der Ernährungsseiten (Nachtgold): Material mit Kartenradius; `tint` bleibt nur für bestehende Aufrufe.
struct NutritionCardStyle: ViewModifier {
    var padding: CGFloat = 16
    var tint: Color? = nil

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .ngMaterial()
    }
}

extension View {
    func nutritionCard(padding: CGFloat = 16, tint: Color? = nil) -> some View {
        modifier(NutritionCardStyle(padding: padding, tint: tint))
    }
}

/// Runder Glas-Knopf im Kopf (Zurück, Schließen, Stern).
struct NutritionHeaderButton: View {
    let icon: String
    let label: String
    var tint: Color = NGColor.ink
    let action: () -> Void

    private var ngIcon: NGIconName? {
        switch icon {
        case "chevron.left": return .back
        case "xmark": return .close
        case "star": return .star
        case "star.fill": return .starFill
        case "trash": return .trash
        default: return nil
        }
    }

    var body: some View {
        Button {
            Feedback.ng(.veryLight)
            action()
        } label: {
            Group {
                if let ngIcon {
                    NGIcon(name: ngIcon, size: 18)
                } else {
                    Image(systemName: icon)
                        .font(.body.weight(.semibold))
                }
            }
            .foregroundStyle(tint)
            .frame(width: 44, height: 44)
            .ngGlass(in: Circle(), interactive: true)
            .contentShape(Circle())
        }
        .buttonStyle(.ngGlass)
        .accessibilityLabel(label)
    }
}
