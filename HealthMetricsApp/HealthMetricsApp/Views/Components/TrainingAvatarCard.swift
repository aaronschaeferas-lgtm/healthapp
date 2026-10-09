import SwiftUI

/// Übersichtskarte für den Home-Screen – nach dem Teil-3-Redesign (Main): große Zahl "2/4" gegen das
/// Wochenziel (`FitnessGoalsStore.targetWeeklyWorkouts`) mit Rang-Pille, sieben Tageskacheln, die Einheiten
/// dieser Woche als gruppierte Liste und "Training starten" (Teil 14, läuft eins: "Training fortsetzen").
/// Seit Teil 21 optionaler Bereich der Startseite; "Alle Workouts" wechselt zum Tab "Training", die
/// Detailseite einer Einheit hängt als `.fullScreenCover` daran.
struct TrainingAvatarCard: View {
    @ObservedObject var store: TrainingAvatarStore
    @ObservedObject var goalsStore: FitnessGoalsStore
    let strainHistory: [StrainMetrics]
    let recoveryHistory: [RecoveryMetrics]
    /// Für die Herzfrequenzzonen in der Workout-Detailansicht (siehe `UserProfile.estimatedMaxHeartRate`).
    var maxHeartRate: Double = UserProfile.default.estimatedMaxHeartRate()
    /// Teil 21: "Alle Workouts" wechselt zum Tab "Training".
    let onOpenTraining: () -> Void

    @ObservedObject private var training = ActiveWorkoutController.shared
    /// Direkt aus der Übersicht angetippte Einheit – öffnet sofort deren Detailseite.
    @State private var detailEntry: WorkoutDisplayEntry?
    /// Teil 12: Zeile/Link wächst zur Seite (Zoom-Übergang).
    @Namespace private var zoom

    /// Teil 19: Pausen kürzen das Wochenziel anteilig (`nil` = ganze Woche pausiert).
    @ObservedObject private var pauses = PauseStore.shared

    private var weekGoal: Int? { PauseCenter.weeklyGoal(base: goalsStore.targetWeeklyWorkouts) }
    private var goal: Int { weekGoal ?? goalsStore.targetWeeklyWorkouts }
    private var doneCount: Int { store.doneCount() }
    private var openCount: Int { max(0, goal - doneCount) }
    /// Laufende Pause, die das Trainingsziel aussetzt – dann ohne Ziel und "noch offen".
    private var goalPause: ActivePause? {
        PauseCenter.pauseAt().flatMap { $0.effects.trainingGoal ? $0 : nil }
    }
    private var goalHidden: Bool { goalPause != nil || weekGoal == nil }

    /// Alle Einheiten auf die laufende Montag–Sonntag-Woche filtern.
    private var weekRows: [WorkoutDisplayEntry] {
        let calendar = DateHelpers.mondayFirstCalendar
        let allRows = WorkoutDisplayEntry.rows(store: store)
        return allRows.filter { calendar.isDate($0.date, equalTo: Date(), toGranularity: .weekOfYear) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            titleRow
            header
            TrainingWeekStrip(store: store)

            if weekRows.isEmpty {
                emptyState
            } else {
                recentWorkoutsSection
            }

            // Läuft gerade ein Training (auch nach App-Neustart), führt der Button direkt zurück in die Live-Ansicht.
            Button {
                training.open()
            } label: {
                HStack(spacing: 8) {
                    if let running = training.workout {
                        Circle().fill(AppPalette.accentRed).frame(width: 9, height: 9)
                        TimelineView(.periodic(from: running.startedAt, by: 1)) { context in
                            Text("Training fortsetzen · \(TrainingMath.clock(running.activeTime(at: context.date)))")
                                .font(AppPalette.font(16, .bold))
                                .monospacedDigit()
                        }
                    } else {
                        Image(systemName: "play.fill")
                            .font(.system(size: 14, weight: .bold))
                        Text("Training starten")
                            .font(AppPalette.font(16, .bold))
                    }
                }
                .foregroundStyle(AppPalette.bgApp)
                .frame(maxWidth: .infinity)
                .frame(height: 54)
                .background(AppPalette.fillSuccess, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .shadow(color: AppPalette.fillSuccess.opacity(0.35), radius: 16, y: 8)
            }
            .buttonStyle(PlayfulPressStyle())
        }
        .playfulCard()
        .fullScreenCover(item: $detailEntry) { entry in
            WorkoutDetailView(
                entry: entry, store: store, strainHistory: strainHistory, maxHeartRate: maxHeartRate,
                restingHeartRate: recoveryHistory.last(where: { $0.restingHeartRate != nil })?.restingHeartRate
            )
            .cardDestination("workout-\(entry.id)", in: zoom)
        }
    }

    /// "TRAINING · DIESE WOCHE" + Link "Alle Workouts ›".
    private var titleRow: some View {
        HStack {
            PremiumLabel(text: "Training · Diese Woche")
            Spacer()
            Button(action: onOpenTraining) {
                HStack(spacing: 4) {
                    Text("Alle Workouts").font(AppPalette.font(13.5, .bold))
                    Image(systemName: "chevron.right").font(.system(size: 11, weight: .bold))
                }
                .foregroundStyle(AppPalette.fillSuccess)
                .frame(minHeight: 32)
            }
            .buttonStyle(PlayfulPressStyle())
            InfoButton(info: .trainingWeek, size: 28)
                .padding(.vertical, -6)
        }
    }

    /// Große Zahl "2/4" (dünn), darunter "2 Einheiten noch offen", rechts die Rang-Pille.
    private var header: some View {
        HStack(alignment: .bottom, spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline, spacing: 0) {
                    AnimatedNumber(value: Double(doneCount))
                        .font(AppPalette.font(56, .ultraLight))
                        .tracking(-2.8)
                        .foregroundStyle(AppPalette.textPrimary)
                    if !goalHidden {
                        Text("/\(goal)")
                            .font(AppPalette.font(26, .light))
                            .foregroundStyle(AppPalette.textMuted)
                    }
                }
                Text(goalLine)
                    .font(AppPalette.font(14, .semibold))
                    .foregroundStyle(goalHidden ? (goalPause?.type.color ?? AppPalette.textSecondary) : AppPalette.textPrimary)
            }
            Spacer()
            HStack(spacing: 6) {
                Image(systemName: "drop").font(.system(size: 12, weight: .bold))
                Text(TrainingRank.name(doneCount: doneCount)).font(AppPalette.font(12, .bold))
            }
            .foregroundStyle(AppPalette.fillSuccess)
            .padding(.horizontal, 12)
            .frame(height: 30)
            .background(AppPalette.fillSuccess.opacity(0.1), in: Capsule())
            .overlay(Capsule().strokeBorder(AppPalette.fillSuccess.opacity(0.22), lineWidth: 1))
        }
    }

    private var goalLine: String {
        if let pause = goalPause {
            return "\(pause.title) · Wochenziel pausiert"
        }
        if weekGoal == nil { return "Wochenziel diese Woche pausiert" }
        let adjusted = goal != goalsStore.targetWeeklyWorkouts ? " · angepasst" : ""
        return (openCount == 0 ? "Wochenziel erreicht" : "\(openCount) Einheit\(openCount == 1 ? "" : "en") noch offen") + adjusted
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.white.opacity(0.06))
                Image(systemName: "dumbbell.fill")
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(AppPalette.textSecondary)
            }
            .frame(width: 52, height: 52)

            Text("Noch nichts erfasst")
                .font(AppPalette.font(16, .semibold))
                .foregroundStyle(AppPalette.textPrimary)
            Text("Starte dein erstes Training – Kraft aus einer Vorlage oder Cardio mit Live-Puls.")
                .font(AppPalette.font(13.5))
                .foregroundStyle(AppPalette.textSecondary)
                .multilineTextAlignment(.center)
                .lineSpacing(2)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 22)
        .padding(.horizontal, 18)
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])).foregroundStyle(Color.white.opacity(0.14)))
    }

    /// Die Einheiten dieser Woche als gruppierte Liste (Antippen öffnet direkt die Detailseite).
    private var recentWorkoutsSection: some View {
        let rows = Array(weekRows.prefix(3))
        return VStack(spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                if index > 0 {
                    Rectangle().fill(Color.white.opacity(0.06)).frame(height: 1).padding(.leading, 66)
                }
                WorkoutMiniRow(entry: row) { detailEntry = row }
                    .cardSource("workout-\(row.id)", in: zoom)
            }
        }
        .background(Color.white.opacity(0.035), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Color.white.opacity(0.06), lineWidth: 1))
    }
}

/// Eine kompakte Zeile für eine in dieser Woche erfasste Einheit in der Übersichtskarte.
private struct WorkoutMiniRow: View {
    let entry: WorkoutDisplayEntry
    let action: () -> Void

    private static let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.dateFormat = "EE"
        return formatter
    }()

    private var subtitle: String {
        var parts = [Self.dayFormatter.string(from: entry.date), entry.type.label]
        if let distance = entry.distanceKm { parts.append(String(format: "%.1f km", distance)) }
        else if let rpe = entry.rpe { parts.append("RPE \(rpe)") }
        return parts.joined(separator: " · ")
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: entry.type.systemImage)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(entry.type.color)
                    .frame(width: 40, height: 40)
                    .background(entry.type.color.opacity(0.12), in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(entry.type.color.opacity(0.2), lineWidth: 1))

                VStack(alignment: .leading, spacing: 2) {
                    Text(entry.title)
                        .font(AppPalette.font(15, .bold))
                        .foregroundStyle(AppPalette.textPrimary)
                        .lineLimit(1)
                    Text(subtitle)
                        .font(AppPalette.font(12.5))
                        .foregroundStyle(AppPalette.textSecondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 4)
                Text("\(entry.durationMinutes) min")
                    .font(AppPalette.font(14.5, .semibold))
                    .foregroundStyle(AppPalette.textPrimary)
                    .monospacedDigit()
            }
            .padding(.horizontal, 14)
            .frame(minHeight: 64)
            .contentShape(Rectangle())
        }
        .buttonStyle(PlayfulPressStyle(scale: 0.98))
    }
}

#Preview {
    TrainingAvatarCard(store: TrainingAvatarStore(), goalsStore: FitnessGoalsStore(), strainHistory: [], recoveryHistory: [], onOpenTraining: {})
        .padding()
        .background(AppPalette.bgApp)
}

/// Sieben Tageskacheln Mo–So (Startseite "Training" und Tab "Training", Teil 21): erledigte Tage in der Farbe
/// der Trainingsart mit Icon und Schein, geplante gestrichelt (Wochenplan, Teil 10), heute mit pulsierendem
/// Punkt, übrige Tage leer.
struct TrainingWeekStrip: View {
    @ObservedObject var store: TrainingAvatarStore
    var tileHeight: CGFloat = 52
    /// Teil 20: Ziel-Einheiten noch verbergen (sie ploppen nach dem Übernehmen auf).
    var hidesGoalMarks = false
    /// Wochenplan (Teil 10) für die geplanten Tage.
    @ObservedObject private var weekPlans = WeekPlanStore.shared

    private static let weekdaySymbols = ["Mo", "Di", "Mi", "Do", "Fr", "Sa", "So"]

    /// Für jeden Wochentag (Mo–So) den Typ der ersten an diesem Tag auf das Ziel angerechneten Einheit
    /// (für die farbige Checkmark), ob der Tag "heute" ist, und ob er in der Zukunft liegt.
    private var weekDayStates: [DayState] {
        let calendar = DateHelpers.mondayFirstCalendar
        let today = calendar.startOfDay(for: Date())
        guard let weekStart = calendar.dateInterval(of: .weekOfYear, for: today)?.start else { return [] }
        let sessions = store.sessions(inWeekOf: today).filter(\.countsTowardGoal)
        // Wochenplan (Teil 10): geplante Tage als gestrichelte Kapsel in Typ-Farbe, erledigt → gefüllt.
        let plan = weekPlans.plan(containing: today).flatMap { $0.adoptedAt == nil ? nil : $0 }

        return (0..<7).compactMap { offset -> DayState? in
            guard let day = calendar.date(byAdding: .day, value: offset, to: weekStart) else { return nil }
            let type = sessions.first { calendar.isDate($0.date, inSameDayAs: day) }?.type
            // Teil 20: Ziel-Einheiten zuerst (Pfirsich), sonst die erste geplante Einheit.
            let daySessions = (plan?.sessions(on: day) ?? []).filter { !hidesGoalMarks || $0.goal == nil }
            let first = daySessions.first { $0.goal != nil } ?? daySessions.first
            return DayState(label: Self.weekdaySymbols[offset], type: type, planned: first?.type,
                            plannedGoalKind: first?.goal?.kind,
                            isToday: calendar.isDate(day, inSameDayAs: today), isFuture: day > today)
        }
    }

    private struct DayState {
        let label: String
        let type: WorkoutType?
        let planned: WorkoutType?
        /// Art der Ziel-Einheit (Teil 20), falls die geplante Einheit aus dem Ziel-Plan kommt.
        let plannedGoalKind: String?
        let isToday: Bool
        let isFuture: Bool
    }

    var body: some View {
        HStack(spacing: 6) {
            ForEach(weekDayStates, id: \.label) { day in
                VStack(spacing: 7) {
                    Text(day.label)
                        .font(AppPalette.font(11, day.isToday ? .heavy : .semibold))
                        .foregroundStyle(day.isToday ? AppPalette.textPrimary : AppPalette.textMuted)
                    dayTile(day)
                        .frame(height: tileHeight)
                }
                .frame(maxWidth: .infinity)
            }
        }
    }

    @ViewBuilder
    private func dayTile(_ day: DayState) -> some View {
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        if let type = day.type {
            Image(systemName: type.systemImage)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(type.color)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(type.color.opacity(0.14), in: shape)
                .overlay(shape.strokeBorder(type.color.opacity(0.4), lineWidth: 1))
                .shadow(color: type.color.opacity(0.14), radius: 7)
        } else if let planned = day.planned, day.isFuture || day.isToday {
            // Geplant, noch offen: gestrichelte Kapsel in Typ-Farbe; Ziel-Einheiten in Pfirsich mit Punkt.
            let goalKind = day.plannedGoalKind
            let color = goalKind == nil ? planned.color : AppPalette.accentCoral
            Image(systemName: goalKind.map { GoalPlanSession.icon(kind: $0) } ?? planned.systemImage)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(color.opacity(0.75))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(color.opacity(0.05), in: shape)
                .overlay(shape.strokeBorder(color.opacity(0.7), style: StrokeStyle(lineWidth: 1.5, dash: [4, 3])))
                .overlay(alignment: .bottom) {
                    if goalKind != nil {
                        Circle().fill(AppPalette.accentCoral).frame(width: 5, height: 5).padding(.bottom, 5)
                    }
                }
                .transition(.scale(scale: 0.5).combined(with: .opacity))
        } else if day.isToday {
            PulsingDot(color: AppPalette.fillSuccess, size: 6)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .overlay(shape.strokeBorder(AppPalette.fillSuccess.opacity(0.6), style: StrokeStyle(lineWidth: 1.5, dash: [4, 3])))
        } else {
            shape
                .fill(Color.white.opacity(0.035))
                .overlay(shape.strokeBorder(Color.white.opacity(0.05), lineWidth: 1))
        }
    }
}
