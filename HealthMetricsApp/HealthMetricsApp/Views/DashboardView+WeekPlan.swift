import SwiftUI

// Wochenplanung mit AyriAI (Teil 10): Karte, Abend-Intro-Option, Ablauf öffnen/schließen.
extension DashboardView {
    // MARK: - Wochenplanung (Teil 10)

    var weekPlanSubtitle: String {
        let goal = fitnessGoalsStore.targetWeeklyWorkouts
        if let count = nextWeekEventCount, count > 0 {
            return "\(goal) Einheiten um \(count) Termine"
        }
        return "\(goal) Einheiten um deinen Kalender"
    }

    /// Dritter Button im Abend-Intro: sonntags ab 19 Uhr, solange die Woche nicht geplant ist.
    var eveningWeekPlanOption: EveningIntroView.WeekPlanOption? {
        let sundayEvening = Calendar.current.component(.weekday, from: now) == 1 && Calendar.current.component(.hour, from: now) >= 19
        guard sundayEvening || ProcessInfo.processInfo.arguments.contains("-forceWeekPlan"),
              let weekStart = weekPlans.needsPlanning(now: now) else { return nil }
        return EveningIntroView.WeekPlanOption(
            weekNumber: Calendar(identifier: .iso8601).component(.weekOfYear, from: weekStart),
            subtitle: weekPlanSubtitle
        )
    }

    func openWeekPlan() {
        guard weekPlanModel == nil else { return }
        let weekStart = WeekPlanStore.planningWeekStart(now: now) ?? WeekPlan.weekStart(of: now)
        let model = WeekPlanFlowModel(
            input: weekPlanInput(weekStart: weekStart),
            calendar: calendarService,
            planner: plannerStore,
            apiKey: apiKeySettings.geminiApiKey
        )
        withAnimation(.timingCurve(0.22, 1, 0.36, 1, duration: 0.5)) { weekPlanModel = model }
    }

    func closeWeekPlan() {
        withAnimation(.timingCurve(0.22, 1, 0.36, 1, duration: 0.45)) { weekPlanModel = nil }
        homeResetToken += 1
    }

    /// Kontext für AyriAI und den Fallback-Planer.
    func weekPlanInput(weekStart: Date) -> WeekPlanInput {
        let recovery = dataStore.recoveryHistory
        let strain = dataStore.strainHistory
        func mean(_ values: [Double]) -> Double? { values.isEmpty ? nil : Statistics.mean(values) }
        func trend(_ recent: [Double], _ before: [Double], threshold: Double) -> String {
            guard let a = mean(recent), let b = mean(before) else { return "flat" }
            if a - b > threshold { return "up" }
            if b - a > threshold { return "down" }
            return "flat"
        }
        let last7 = Array(recovery.suffix(7))
        let previous7 = Array(recovery.dropLast(7).suffix(7))

        // Bevorzugte Zeiten aus den bisherigen Einheiten (morgens zuerst, wenn meist morgens trainiert).
        let hours = trainingStore.history.suffix(30).map { Calendar.current.component(.hour, from: $0.date) }
        let morningCount = hours.filter { $0 < 11 }.count
        let eveningCount = hours.filter { $0 >= 16 }.count
        let morning: ClosedRange<Int> = 7 * 60...8 * 60
        let evening: ClosedRange<Int> = 18 * 60...20 * 60
        let preferred = morningCount > eveningCount ? [morning, evening] : [evening, morning]

        let stagnating = ExerciseProgress.cached(store: trainingStore)
            .filter { $0.status == .stagnant }
            .map(\.name)
        let target = fitnessGoalsStore.targetWeightKg

        return WeekPlanInput(
            weekStart: weekStart,
            sessionsPerWeek: fitnessGoalsStore.targetWeeklyWorkouts,
            targetWeightKg: target > 0 ? target : nil,
            currentWeightKg: recovery.last(where: { $0.bodyWeightKg != nil })?.bodyWeightKg,
            stepsPerDay: fitnessGoalsStore.targetSteps,
            averageSteps: mean(strain.suffix(7).compactMap(\.steps)),
            templates: trainingStore.templates.map { WeekPlanInput.Template(name: $0.name, type: $0.type, exerciseNames: $0.exerciseNames) },
            history: workoutRows.map { WeekPlanInput.HistoryItem(date: $0.date, type: $0.type, title: $0.title, minutes: $0.durationMinutes, rpe: $0.rpe) },
            recoveryAverage7: mean(last7.map(\.recoveryScore)),
            recoveryTrend: trend(last7.map(\.recoveryScore), previous7.map(\.recoveryScore), threshold: 3),
            hrvTrend: trend(last7.compactMap(\.heartRateVariability), previous7.compactMap(\.heartRateVariability), threshold: 2),
            stagnating: stagnating,
            busy: nil,
            preferredTimes: preferred,
            lastWeekLoad: strain.isEmpty ? nil : strain.suffix(7).reduce(0) { $0 + $1.strainScore },
            sendTitles: sendEventTitles,
            fixed: GoalSchedule.fixedSessions(weekStart: weekStart, now: now),
            recoveryWeek: GoalLifecycle.isRecoveryWeek(weekStart)
        )
    }
}
