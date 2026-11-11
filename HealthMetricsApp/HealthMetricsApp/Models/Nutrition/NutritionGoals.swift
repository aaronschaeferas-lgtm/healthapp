import Foundation

// Teil 16 · Etappe 3: Ernährungsziele. Das Tagesziel entsteht aus Grundumsatz (Mifflin-St Jeor), Alltag,
// Training und dem Tempo (Defizit/Überschuss), mit Sicherheitsgrenzen. Die smarte Anpassung lernt jeden
// Montag aus Essen und Trendgewicht den echten Verbrauch.

/// Einstellungen der Ziele-Seite (UserDefaults, JSON).
struct NutritionSettings: Codable, Equatable {
    enum Goal: String, Codable, CaseIterable {
        case lose, maintain, gain

        var title: String {
            switch self {
            case .lose: return "Abnehmen"
            case .maintain: return "Halten"
            case .gain: return "Aufbauen"
            }
        }
    }

    var goal: Goal = .maintain
    /// 0 = sanft, 1 = empfohlen, 2 = zügig.
    var pace = 1
    var proteinPerKg = 2.0
    var fatPerKg = 0.9
    var smartAdjust = true
    var trainingDaysHigher = true
    var creditTraining = false
    /// Gelernter Verbrauch (kcal/Tag) aus der smarten Anpassung.
    var learnedExpenditure: Double?
    /// Woche (Montag "yyyy-MM-dd") der letzten Anpassung.
    var lastAdjustmentWeek: String?
    var adjustmentNote: String?
    /// Nachtgold: gewählte Makro-Vorlage (`MacroPreset.rawValue`); nil = eigene Werte.
    var macroPreset: String?

    static let paceLabels = ["sanft", "empfohlen", "zügig"]

    static func paceOptions(_ goal: Goal) -> [Double] {
        goal == .gain ? [0.1, 0.25, 0.4] : [0.25, 0.5, 0.75]
    }

    var paceKg: Double {
        guard goal != .maintain else { return 0 }
        let options = Self.paceOptions(goal)
        return options[min(max(pace, 0), options.count - 1)]
    }

    /// kcal pro Tag: negativ = Defizit, positiv = Überschuss.
    var dailyDelta: Double {
        switch goal {
        case .lose: return -paceKg * 7700 / 7
        case .maintain: return 0
        case .gain: return paceKg * 7700 / 7
        }
    }
}

/// Nachtgold · Makro-Vorlagen: setzen nur die Regler (Eiweiß und Fett je kg), gerundet auf 5 g.
enum MacroPreset: String, CaseIterable, Identifiable {
    case balanced, athletic, highProtein, lowCarb, custom

    var id: String { rawValue }

    var title: String {
        switch self {
        case .balanced: return "Ausgewogen"
        case .athletic: return "Sportlich"
        case .highProtein: return "Eiweißreich"
        case .lowCarb: return "Low Carb"
        case .custom: return "Eigene"
        }
    }

    var detail: String {
        switch self {
        case .balanced: return "20 % Eiweiß · 50 % Kohlenhydrate · 30 % Fett"
        case .athletic: return "2 g Eiweiß je kg, 30 % Fett, der Rest Kohlenhydrate"
        case .highProtein: return "2,4 g Eiweiß je kg, 30 % Fett"
        case .lowCarb: return "100 g Kohlenhydrate, 2 g Eiweiß je kg, der Rest Fett"
        case .custom: return "Eiweiß und Fett je kg selbst festlegen"
        }
    }

    /// Eiweiß und Fett je kg für Kalorienziel und Gewicht (nil bei „Eigene“).
    func perKg(kcal: Double, weightKg: Double) -> (protein: Double, fat: Double)? {
        let weight = max(weightKg, 30)
        let protein: Double
        let fat: Double
        switch self {
        case .balanced:
            protein = kcal * 0.2 / 4
            fat = kcal * 0.3 / 9
        case .athletic:
            protein = 2 * weight
            fat = kcal * 0.3 / 9
        case .highProtein:
            protein = 2.4 * weight
            fat = kcal * 0.3 / 9
        case .lowCarb:
            protein = 2 * weight
            fat = max(0, (kcal - 100 * 4 - protein * 4) / 9)
        case .custom:
            return nil
        }
        func round5(_ value: Double) -> Double { (value / 5).rounded() * 5 }
        return (protein: round5(protein) / weight, fat: round5(fat) / weight)
    }
}

/// Eingaben aus Apple Health und dem Training.
struct NutritionInputs {
    var profile: UserProfile
    var recoveryHistory: [RecoveryMetrics]
    var strainHistory: [StrainMetrics]
    var trainings: [WorkoutSessionEntry]
    var targetWeightKg: Double?
}

/// Ergebnis der Berechnung ("So entsteht dein Ziel").
struct NutritionPlan: Equatable {
    var bmr: Double
    var activity: Double
    var avgSteps: Double?
    var training: Double
    /// Grundumsatz + Alltag + Training (ohne Training, wenn gutgeschrieben wird).
    var computedExpenditure: Double
    /// Verwendeter Verbrauch (gelernt oder berechnet).
    var expenditure: Double
    var learned: Bool
    var delta: Double
    var target: Double
    var safetyNote: String?
    var paceWarning: String?
    var weightKg: Double
    var trendWeightKg: Double?
    var eta: Date?
    var etaNote: String?
    /// Größe/Alter fehlen in Apple Health → Standardwerte.
    var missingProfile: Bool
}

/// Trendgewicht: gleitender Mittelwert (EMA, α = 0,1) der täglichen Messungen.
enum WeightTrend {
    struct Point {
        let date: Date
        let trend: Double
        let actual: Double?
    }

    static func series(_ history: [RecoveryMetrics], alpha: Double = 0.1) -> [Point] {
        var points: [Point] = []
        var trend: Double?
        for day in history.sorted(by: { $0.date < $1.date }) {
            let actual = day.bodyWeightKg
            if let actual {
                trend = trend.map { $0 + alpha * (actual - $0) } ?? actual
            }
            if let trend { points.append(Point(date: day.date, trend: trend, actual: actual)) }
        }
        return points
    }

    /// Trendwert am (bzw. zuletzt vor dem) Datum.
    static func value(_ points: [Point], at date: Date) -> Double? {
        points.last { $0.date <= date }?.trend
    }
}

@MainActor
final class NutritionGoals: ObservableObject {
    static let shared = NutritionGoals()

    @Published var settings: NutritionSettings {
        didSet {
            guard settings != oldValue else { return }
            save()
            recompute()
        }
    }
    @Published private(set) var plan: NutritionPlan?

    private var inputs: NutritionInputs?
    /// Trainingskalorien je Kalendertag ("yyyy-MM-dd").
    private var trainingByDay: [String: Double] = [:]
    private var hasStoredSettings: Bool

    private static let settingsKey = "hm.nutrition.goals"
    /// Zuletzt berechnetes Grundziel (Rückfall für `baseTarget`, solange noch nicht neu berechnet wurde).
    private static let targetKey = "nutrition.calorieGoal"

    private init() {
        let stored = UserDefaults.standard.data(forKey: Self.settingsKey)
            .flatMap { try? JSONDecoder().decode(NutritionSettings.self, from: $0) }
        _settings = Published(initialValue: stored ?? NutritionSettings())
        hasStoredSettings = stored != nil
    }

    /// Grundziel (ohne Trainingstag-Ausgleich).
    var baseTarget: Double {
        if let plan { return plan.target }
        let stored = UserDefaults.standard.double(forKey: Self.targetKey)
        return stored > 0 ? stored : 2200
    }

    var weightKg: Double { plan?.weightKg ?? 75 }

    // MARK: Eingaben

    /// Neue Daten (App-Start, Ernährung geöffnet) → Ziel neu berechnen, montags die smarte Anpassung.
    func update(_ inputs: NutritionInputs, now: Date = Date()) {
        self.inputs = inputs
        var byDay: [String: Double] = [:]
        for session in inputs.trainings {
            guard let kcal = session.activeEnergyKcal, kcal > 0 else { continue }
            byDay[CheckInDay.key(session.date), default: 0] += kcal
        }
        trainingByDay = byDay
        if !hasStoredSettings {
            // Erstes Mal: Richtung aus Zielgewicht und aktuellem Gewicht.
            hasStoredSettings = true
            var initial = settings
            let weight = WeightTrend.series(inputs.recoveryHistory).last?.trend
            if let weight, let target = inputs.targetWeightKg {
                initial.goal = target < weight - 1 ? .lose : (target > weight + 1 ? .gain : .maintain)
            }
            settings = initial
            save()
        }
        recompute(now: now)
        runWeeklyAdjustmentIfNeeded(now: now)
    }

    // MARK: Tagesziele

    /// Ziele eines Tages: Grundziel + Trainingstag-Ausgleich (+ gutgeschriebenes Training).
    func targets(on dayKey: String) -> NutritionTargets {
        // Teil 19: Krank → Erhaltung (kein Defizit/Überschuss, kein Trainingstag-Ausgleich) mit Protein-Fokus.
        if let pause = PauseCenter.pause(onDayKey: dayKey), pause.type == .sick, pause.effects.calorieGoal {
            let kcal = plan?.expenditure ?? baseTarget
            return NutritionTargets.make(
                kcal: (kcal / 10).rounded() * 10, weightKg: weightKg,
                proteinPerKg: max(settings.proteinPerKg, 1.8), fatPerKg: settings.fatPerKg
            )
        }
        var kcal = baseTarget + trainingDayAdjustment(dayKey)
        if settings.creditTraining { kcal += trainingByDay[dayKey] ?? 0 }
        if let plan { kcal = max(kcal, safetyFloor(bmr: plan.bmr)) }
        return NutritionTargets.make(
            kcal: (kcal / 10).rounded() * 10, weightKg: weightKg,
            proteinPerKg: settings.proteinPerKg, fatPerKg: settings.fatPerKg
        )
    }

    /// Vela: Aufschlag eines Tages für Training (Trainingstag-Ausgleich + gutgeschriebenes Training), nur zur Anzeige.
    func trainingExtra(on dayKey: String) -> Double {
        if let pause = PauseCenter.pause(onDayKey: dayKey), pause.type == .sick, pause.effects.calorieGoal { return 0 }
        return trainingDayAdjustment(dayKey) + (settings.creditTraining ? (trainingByDay[dayKey] ?? 0) : 0)
    }

    /// Nachtgold (E11): An Trainingstagen des übernommenen Wochenplans kommt die Hälfte des geplanten Verbrauchs
    /// dazu, an Ruhetagen entsprechend weniger – die Wochensumme bleibt gleich.
    func trainingDayAdjustment(_ dayKey: String) -> Double {
        guard settings.trainingDaysHigher, let date = CheckInDay.date(dayKey),
              let plan = WeekPlanStorage.load(containing: date), plan.adoptedAt != nil else { return 0 }
        let calendar = Calendar.current
        var halfByDay: [Date: Double] = [:]
        for session in plan.activeSessions {
            halfByDay[calendar.startOfDay(for: session.date), default: 0] += Self.plannedKcal(session, weightKg: weightKg) / 2
        }
        let count = halfByDay.count
        guard (1...6).contains(count) else { return 0 }
        if let extra = halfByDay[calendar.startOfDay(for: date)] {
            return (extra / 10).rounded() * 10
        }
        let total = halfByDay.values.reduce(0, +)
        return -((total / Double(7 - count)) / 10).rounded() * 10
    }

    /// Geschätzter Verbrauch einer geplanten Einheit: MET nach Art und Intensität × Gewicht × Dauer.
    static func plannedKcal(_ session: WeekPlan.Session, weightKg: Double) -> Double {
        let met: Double
        switch (session.type.group, session.intensity) {
        case (.kraft, .hoch): met = 6
        case (.kraft, .mittel): met = 5
        case (.kraft, .locker): met = 3.5
        case (.mobility, _): met = 2.5
        case (.cardio, .hoch): met = 10
        case (.cardio, .mittel): met = 8
        case (.cardio, .locker): met = 6
        }
        return met * weightKg * Double(session.durationMin) / 60
    }

    /// Makro-Vorlage anwenden (setzt Eiweiß und Fett je kg für das aktuelle Grundziel).
    func applyMacroPreset(_ preset: MacroPreset) {
        var next = settings
        next.macroPreset = preset.rawValue
        if let values = preset.perKg(kcal: baseTarget, weightKg: weightKg) {
            next.proteinPerKg = values.protein
            next.fatPerKg = values.fat
        }
        settings = next
    }

    func isTrainingDay(_ dayKey: String) -> Bool { trainingDayAdjustment(dayKey) > 0 }

    private func safetyFloor(bmr: Double) -> Double {
        let minimum: Double = inputs?.profile.biologicalSex == .female ? 1200 : 1500
        return max(minimum, bmr)
    }

    // MARK: Berechnung

    private func recompute(now: Date = Date()) {
        guard let inputs else { return }
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        let trend = WeightTrend.series(inputs.recoveryHistory)
        let latest = inputs.recoveryHistory.last { $0.bodyWeightKg != nil }?.bodyWeightKg
        let weight = trend.last?.trend ?? latest ?? 75
        let profile = inputs.profile
        let bmr = EnergyMath.bmr(weightKg: weight, profile: profile)

        // Ø der letzten 14 abgeschlossenen Tage.
        let start = calendar.date(byAdding: .day, value: -14, to: today) ?? today
        let window = inputs.strainHistory.filter { $0.date >= start && $0.date < today }
        var activitySum = 0.0
        var activityDays = 0
        for day in window {
            guard let active = day.activeEnergyBurned else { continue }
            let training = trainingByDay[CheckInDay.key(day.date)] ?? 0
            activitySum += max(0, active - training)
            activityDays += 1
        }
        let activity = activityDays > 0 ? activitySum / Double(activityDays) : 350
        let steps = window.compactMap(\.steps)
        let avgSteps = steps.isEmpty ? nil : steps.reduce(0, +) / Double(steps.count)
        var trainingSum = 0.0
        for offset in 1...14 {
            if let day = calendar.date(byAdding: .day, value: -offset, to: today) {
                trainingSum += trainingByDay[CheckInDay.key(day)] ?? 0
            }
        }
        let training = trainingSum / 14

        let computed = bmr + activity + (settings.creditTraining ? 0 : training)
        let learned = settings.smartAdjust ? settings.learnedExpenditure : nil
        let expenditure = learned ?? computed
        let delta = settings.dailyDelta
        let raw = expenditure + delta
        var target = raw
        var safetyNote: String?
        if settings.goal == .lose {
            let floor = safetyFloor(bmr: bmr)
            if raw < floor {
                target = floor
                safetyNote = "Sicherheitsgrenze: nie unter \(PremiumFormat.num(floor)) kcal (Grundumsatz bzw. Mindestmenge)."
            }
        }
        target = (target / 10).rounded() * 10

        var paceWarning: String?
        if settings.paceKg > weight * 0.01 {
            paceWarning = "Mehr als 1 % deines Körpergewichts pro Woche – ein sanfteres Tempo ist nachhaltiger."
        }

        var eta: Date?
        var etaNote: String?
        if settings.goal != .maintain, let goalWeight = inputs.targetWeightKg, settings.paceKg > 0 {
            let remaining = settings.goal == .lose ? weight - goalWeight : goalWeight - weight
            if remaining > 0.1 {
                eta = calendar.date(byAdding: .day, value: Int((remaining / settings.paceKg * 7).rounded()), to: today)
            } else {
                etaNote = "Zielgewicht erreicht – „Halten“ passt jetzt besser."
            }
        }

        plan = NutritionPlan(
            bmr: bmr, activity: activity, avgSteps: avgSteps, training: training,
            computedExpenditure: computed, expenditure: expenditure, learned: learned != nil,
            delta: delta, target: target, safetyNote: safetyNote, paceWarning: paceWarning,
            weightKg: weight, trendWeightKg: trend.last?.trend, eta: eta, etaNote: etaNote,
            missingProfile: profile.heightCm == nil || profile.age == nil
        )
        UserDefaults.standard.set(target, forKey: Self.targetKey)
    }

    // MARK: Smarte Anpassung

    struct ExpenditureEstimate {
        var value: Double?
        var trackedDays: Int
        var weighIns: Int
        /// Trendgewicht-Änderung in kg über die 14 Tage.
        var trendChange: Double?
    }

    /// Echter Verbrauch aus den 14 Tagen vor `end` (exklusiv): Ø Kalorien − ΔTrendgewicht × 7700 / 14.
    func estimate(endingBefore end: Date) -> ExpenditureEstimate {
        guard let inputs else { return ExpenditureEstimate(value: nil, trackedDays: 0, weighIns: 0, trendChange: nil) }
        let calendar = Calendar.current
        let endDay = calendar.startOfDay(for: end)
        let start = calendar.date(byAdding: .day, value: -14, to: endDay) ?? endDay
        let store = NutritionStore.shared
        var kcal: [Double] = []
        for offset in 1...14 {
            // Teil 19: Urlaubs-/Krank-Tage zählen nicht für den lernenden Verbrauch.
            guard let day = calendar.date(byAdding: .day, value: -offset, to: endDay),
                  !PauseCenter.excludedFromAdaptive(day: day) else { continue }
            let total = store.totals(on: CheckInDay.key(day)).kcal
            if total > 300 { kcal.append(total) }
        }
        let weighIns = inputs.recoveryHistory.filter { $0.date >= start && $0.date < endDay && $0.bodyWeightKg != nil }.count
        let trend = WeightTrend.series(inputs.recoveryHistory)
        let last = calendar.date(byAdding: .day, value: -1, to: endDay) ?? endDay
        let change: Double? = {
            guard let a = WeightTrend.value(trend, at: start), let b = WeightTrend.value(trend, at: last) else { return nil }
            return b - a
        }()
        var value: Double?
        if kcal.count >= 10, weighIns >= 6, let change {
            value = kcal.reduce(0, +) / Double(kcal.count) - change * 7700 / 14
        }
        return ExpenditureEstimate(value: value, trackedDays: kcal.count, weighIns: weighIns, trendChange: change)
    }

    /// Einmal pro Woche (ab Montag): gelernten Verbrauch glätten (0,7 alt + 0,3 neu), höchstens ± 150 kcal.
    private func runWeeklyAdjustmentIfNeeded(now: Date) {
        guard settings.smartAdjust, let plan else { return }
        let weekStart = WeekPlan.weekStart(of: now)
        let key = CheckInDay.key(weekStart)
        guard settings.lastAdjustmentWeek != key else { return }
        var updated = settings
        updated.lastAdjustmentWeek = key
        let estimate = estimate(endingBefore: weekStart)
        guard let fresh = estimate.value, let change = estimate.trendChange else {
            updated.adjustmentNote = "Für die smarte Anpassung fehlen noch Daten: \(estimate.trackedDays) von 10 Tagen erfasst, "
                + "\(estimate.weighIns) von 6 Gewichtsmessungen in den letzten 14 Tagen. Bis dahin gilt der berechnete Verbrauch."
            settings = updated
            return
        }
        let old = settings.learnedExpenditure ?? plan.computedExpenditure
        let smoothed = 0.7 * old + 0.3 * fresh
        let learned = min(old + 150, max(old - 150, smoothed))
        updated.learnedExpenditure = (learned / 10).rounded() * 10
        let weekly = change / 2
        let newTarget = ((learned + settings.dailyDelta) / 10).rounded() * 10
        updated.adjustmentNote = Self.note(weekly: weekly, settings: settings, target: max(newTarget, safetyFloor(bmr: plan.bmr)))
        settings = updated
    }

    private static func note(weekly: Double, settings: NutritionSettings, target: Double) -> String {
        let amount = String(format: "%.1f", abs(weekly)).replacingOccurrences(of: ".", with: ",")
        let direction = weekly < 0 ? "ab" : "zu"
        var sentence: String
        if abs(weekly) < 0.1 {
            sentence = "Dein Gewicht ist stabil"
        } else {
            sentence = "Du nimmst \(amount) kg pro Woche \(direction)"
        }
        switch settings.goal {
        case .lose:
            if weekly >= -0.05 {
                sentence += " – statt der geplanten \(NutritionFormat.amount(settings.paceKg)) kg Abnahme."
            } else if -weekly < settings.paceKg - 0.1 {
                sentence += " – etwas langsamer als geplant."
            } else if -weekly > settings.paceKg + 0.1 {
                sentence += " – schneller als geplant."
            } else {
                sentence += " – genau wie geplant."
            }
        case .gain:
            if weekly < settings.paceKg - 0.1 {
                sentence += " – langsamer als geplant."
            } else if weekly > settings.paceKg + 0.1 {
                sentence += " – schneller als geplant."
            } else {
                sentence += " – wie geplant."
            }
        case .maintain:
            sentence += "."
        }
        return sentence + " Ab dieser Woche liegt dein Ziel bei **\(PremiumFormat.num(target)) kcal**."
    }

    // MARK: Speichern

    private func save() {
        guard let data = try? JSONEncoder().encode(settings) else { return }
        UserDefaults.standard.set(data, forKey: Self.settingsKey)
    }
}
