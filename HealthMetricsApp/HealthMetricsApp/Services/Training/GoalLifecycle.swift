import Foundation
import UserNotifications

/// Teil 20 · Event-Tag, Ergebnis, Archiv und Mitteilungen.
///
/// - Ergebnis: Ein Lauf am Event-Tag mit mindestens 95 % der Ziel-Distanz bzw. ein schwerer Versuch am
///   Testtag ergibt das Ergebnis; das Ziel wandert ins Archiv (Einstellungen → Ziele → Erreicht), auf Heute
///   erscheint die Ergebnis-Karte, und die nächste Wochenplanung wird zur Erholungswoche.
/// - Ziele, deren Datum ohne Ergebnis zwei Tage vorbei ist, wandern still ins Archiv.
/// - Mitteilungen: Event-Tag-Morgen (öffnet Heute), Anpassungsvorschlag nach zwei Wochen "Hinter Plan"
///   (öffnet Tab Training → Ziel-Detail).
@MainActor
enum GoalLifecycle {
    nonisolated static let recoveryUntilKey = "hm.goals.recoveryUntil"
    /// Schlüssel in `userInfo`: Ziel, das eine Mitteilung öffnet.
    nonisolated static let goalIDKey = "hm.goalID"

    // MARK: Ergebnis

    /// Nach dem Sichern eines Trainings. Liefert `true`, wenn ein Ergebnis entstanden ist.
    @discardableResult
    static func checkResult(workout: ActiveWorkout, history: [WorkoutSessionEntry]) -> Bool {
        guard let end = workout.endedAt else { return false }
        var found = false
        for goal in GoalStore.shared.active {
            switch goal.kind {
            case .run:
                guard workout.type == .laufen, Calendar.current.isDate(workout.startedAt, inSameDayAs: goal.date) else { continue }
                let distance = goal.distanceKm ?? 10
                let km = workout.distanceKm
                guard km >= distance * 0.95 else { continue }
                let seconds = workout.activeTime(at: end)
                let time = GoalMath.riegel(seconds: seconds, fromKm: km, toKm: distance)
                let previous = bestTime(distanceKm: distance, history: history.filter { $0.id != workout.id })
                archive(goal, result: GoalResult(
                    date: workout.startedAt, value: time, achieved: time <= (goal.targetSeconds ?? .infinity),
                    personalBest: previous.map { time < $0 } ?? true, pace: seconds / km, seen: false
                ))
                found = true
            case .strength:
                guard workout.isStrength else { continue }
                let finalWeek = goal.planWeek(for: workout.startedAt) == goal.planWeeks
                    || workout.startedAt >= Calendar.current.startOfDay(for: goal.date)
                guard finalWeek else { continue }
                let name = (goal.exercise ?? "").lowercased()
                let sets = workout.exercises.filter { $0.name.lowercased() == name }.flatMap(\.sets).filter(\.isDone)
                let targetKg = goal.targetKg ?? 0
                let targetReps = goal.targetReps ?? 1
                let achieved = sets.contains { ($0.kg ?? 0) >= targetKg && ($0.reps ?? 0) >= targetReps }
                let heavy = sets.contains { ($0.kg ?? 0) >= targetKg * 0.95 }
                guard !sets.isEmpty, achieved || heavy || workout.goal?.kind == "test" else { continue }
                let qualifying = sets.filter { ($0.reps ?? 0) >= targetReps }.compactMap(\.kg).max()
                let best = qualifying ?? sets.compactMap(\.kg).max() ?? 0
                let oneRM = sets.compactMap { set -> Double? in
                    guard let kg = set.kg, let reps = set.reps, reps > 0 else { return nil }
                    return GoalMath.epley(kg: kg, reps: reps)
                }.max() ?? best
                archive(goal, result: GoalResult(
                    date: workout.startedAt, value: achieved ? max(best, targetKg) : best, achieved: achieved,
                    personalBest: oneRM > (goal.startValue ?? 0), pace: nil, seen: false
                ))
                found = true
            case .custom:
                continue
            }
        }
        return found
    }

    /// Eigenes Ziel: Stand eintragen. Erreicht oder Datum vorbei → Ergebnis.
    static func recordCustom(_ goal: TrainingGoal, value: Double, now: Date = Date()) {
        var updated = goal
        if updated.startValue == nil { updated.startValue = value }
        updated.history.append(GoalPrediction(date: now, value: value))
        let target = goal.customValue ?? value
        if value >= target || now >= Calendar.current.startOfDay(for: goal.date) {
            let best = max(value, goal.history.map(\.value).max() ?? 0)
            archive(updated, result: GoalResult(date: now, value: value, achieved: value >= target,
                                                personalBest: value >= best, pace: nil, seen: false))
        } else {
            updated.behindSince = updated.status(at: now) == .behind ? (updated.behindSince ?? now) : nil
            GoalStore.shared.save(updated)
        }
    }

    /// Ins Archiv; danach eine Erholungswoche (die nächste Wochenplanung plant locker).
    static func archive(_ goal: TrainingGoal, result: GoalResult?) {
        var updated = goal
        updated.result = result
        updated.archived = true
        if let result, goal.kind != .custom {
            updated.history.append(GoalPrediction(date: result.date, value: result.value))
        }
        GoalStore.shared.save(updated)
        if result != nil {
            UserDefaults.standard.set(Date().addingTimeInterval(8 * 86_400).timeIntervalSince1970, forKey: recoveryUntilKey)
        }
        cancelNotifications(for: goal)
        GoalSchedule.syncCurrentWeek()
    }

    /// Ziele, deren Datum ohne Ergebnis zwei Tage vorbei ist, wandern still ins Archiv.
    static func expireOverdue(now: Date = Date()) {
        let calendar = Calendar.current
        for goal in GoalStore.shared.active {
            guard let limit = calendar.date(byAdding: .day, value: 2, to: calendar.startOfDay(for: goal.date)), now >= limit else { continue }
            archive(goal, result: nil)
        }
    }

    /// Schnellste bisherige Zeit auf der Distanz (Bestleistungen 5/10 km, sonst Läufe ≥ 95 % der Distanz).
    static func bestTime(distanceKm: Double, history: [WorkoutSessionEntry]) -> Double? {
        var best: Double?
        for session in history where session.type == .laufen {
            var candidate: Double?
            if distanceKm == 5 || distanceKm == 10, let effort = session.bestEfforts?[String(Int(distanceKm))] {
                candidate = effort
            } else if let km = session.distanceKm, km >= distanceKm * 0.95 {
                let seconds = session.activeSeconds ?? Double(session.durationMinutes) * 60
                candidate = GoalMath.riegel(seconds: seconds, fromKm: km, toKm: distanceKm)
            }
            if let candidate, best.map({ candidate < $0 }) ?? true { best = candidate }
        }
        return best
    }

    /// Erholungswoche nach einem Ergebnis: gilt für Wochen, die vor dem Stichtag beginnen.
    static func isRecoveryWeek(_ weekStart: Date) -> Bool {
        let until = UserDefaults.standard.double(forKey: recoveryUntilKey)
        guard until > 0 else { return false }
        return weekStart < Date(timeIntervalSince1970: until)
    }

    // MARK: Event-Tag

    /// Aktives Ziel, dessen Tag heute ist.
    static func eventToday(now: Date = Date()) -> TrainingGoal? {
        GoalStore.shared.active.first { Calendar.current.isDate($0.date, inSameDayAs: now) }
    }

    struct PaceSegment: Identifiable {
        let label: String
        /// nil = "alles".
        let pace: Double?
        let phase: Int
        var id: String { label }
    }

    /// Pace-Plan: verhalten starten, Mitte konstant, zum Schluss steigern. Ziel ist die Zielzeit – ist die
    /// Prognose schneller, die Prognose. Liefert Abschnitte zur Anzeige und die Pace je km für die Ansagen.
    static func pacePlan(for goal: TrainingGoal) -> (aim: Double, segments: [PaceSegment], perKm: [Int]) {
        let distance = goal.distanceKm ?? 10
        let target = goal.targetSeconds ?? distance * 330
        let aim = goal.prediction.map { min(target, $0) } ?? target
        let count = max(1, Int(distance.rounded(.up)))
        let factors: [Double] = [1.018, 1.006, 1.0, 0.992, 0.98]
        func phase(_ km: Int) -> Int {
            if km == count { return 4 }
            let share = Double(km) / distance
            if share <= 0.2 { return 0 }
            if share <= 0.5 { return 1 }
            if share <= 0.8 { return 2 }
            return 3
        }
        let base = aim / distance
        var weighted = 0.0
        for km in 1...count {
            let weight = km == count ? distance - Double(count - 1) : 1
            weighted += weight * factors[phase(km)]
        }
        let scale = distance / max(weighted, 0.001)
        let perKm = (1...count).map { Int((base * factors[phase($0)] * scale).rounded()) }

        var segments: [PaceSegment] = []
        var start = 1
        for km in 1...count where km == count || phase(km + 1) != phase(km) {
            let label = start == km ? "\(km)" : "\(start)–\(km)"
            let current = phase(km)
            segments.append(PaceSegment(label: label, pace: current == 4 ? nil : base * factors[current] * scale, phase: current))
            start = km + 1
        }
        return (aim, segments, perKm)
    }

    // MARK: Mitteilungen

    private static func eventID(_ goal: TrainingGoal) -> String { "hm.goal.event." + goal.id.uuidString }
    private static func adjustID(_ goal: TrainingGoal) -> String { "hm.goal.adjust." + goal.id.uuidString }

    /// Event-Tag-Morgen (7:00) – öffnet Heute.
    static func scheduleEventMorning(_ goal: TrainingGoal) {
        let center = UNUserNotificationCenter.current()
        let id = eventID(goal)
        center.removePendingNotificationRequests(withIdentifiers: [id])
        guard let fire = Calendar.current.date(bySettingHour: 7, minute: 0, second: 0, of: goal.date), fire > Date() else { return }
        let content = UNMutableNotificationContent()
        content.title = goal.kind == .run ? "Heute ist dein \(goal.eventName)" : "Heute ist Testtag"
        content.body = goal.kind == .run
            ? "Pace-Plan, Prognose und Wetter stehen auf Heute bereit – viel Erfolg!"
            : "Aufwärmschema und Versuch stehen bereit – viel Erfolg!"
        content.sound = .default
        content.userInfo = [NotificationRouter.tabKey: RootTab.today.rawValue]
        let components = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: fire)
        let request = UNNotificationRequest(identifier: id, content: content,
                                            trigger: UNCalendarNotificationTrigger(dateMatching: components, repeats: false))
        Task {
            let granted = (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
            guard granted else { return }
            try? await center.add(request)
        }
    }

    /// Zwei Wochen "Hinter Plan" → Vorschlag; öffnet Tab Training → Ziel-Detail.
    static func notifyAdjustment(_ goal: TrainingGoal) {
        let center = UNUserNotificationCenter.current()
        let content = UNMutableNotificationContent()
        content.title = "Dein Ziel braucht eine Anpassung"
        content.body = "Seit zwei Wochen hinter Plan – AyriAI hat Vorschläge für „\(goal.title)“."
        content.sound = .default
        content.userInfo = [NotificationRouter.tabKey: RootTab.training.rawValue, goalIDKey: goal.id.uuidString]
        let request = UNNotificationRequest(identifier: adjustID(goal), content: content,
                                            trigger: UNTimeIntervalNotificationTrigger(timeInterval: 3, repeats: false))
        Task {
            let settings = await center.notificationSettings()
            guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else { return }
            try? await center.add(request)
        }
    }

    static func cancelNotifications(for goal: TrainingGoal) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [eventID(goal), adjustID(goal)])
    }
}
