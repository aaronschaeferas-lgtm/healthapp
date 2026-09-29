import SwiftUI

/// Übersichtskarte für den Home-Screen – 1:1 nach Referenzvorlage ("Workout-Bereich Redesign"):
/// Fortschritts-Ring gegen das Wochenziel (`FitnessGoalsStore.targetWeeklyWorkouts`), Wochentags-Punkte,
/// die zuletzt erfassten Workouts, ein "Workout hinzufügen"-Button sowie eine Trainingsentwicklung-
/// Teaserzeile. Ersetzt das frühere feste 4-Slot-System (Push/Pull/Beine+Bauch/Cardio) durch die freie
/// Workout-Erfassung (`WorkoutEntryView`). Drei Vollbild-Unterseiten (`WorkoutsView`, `WorkoutEntryView`,
/// `TrainingDevelopmentView`) hängen als `.fullScreenCover` daran, analog zu `GoalDetailView`.
struct TrainingAvatarCard: View {
    @ObservedObject var store: TrainingAvatarStore
    @ObservedObject var goalsStore: FitnessGoalsStore
    let strainHistory: [StrainMetrics]
    let recoveryHistory: [RecoveryMetrics]
    /// Für die Herzfrequenzzonen in der Workout-Detailansicht (siehe `UserProfile.estimatedMaxHeartRate`).
    var maxHeartRate: Double = UserProfile.default.estimatedMaxHeartRate()

    @State private var showingWorkouts = false
    @State private var showingEntry = false
    @State private var showingDevelopment = false

    private var goal: Int { goalsStore.targetWeeklyWorkouts }
    private var doneCount: Int { store.doneCount() }
    private var openCount: Int { max(0, goal - doneCount) }

    /// Erst ALLE Einheiten (manuell + automatisch aus Apple Health erkannt) zusammenführen und DANACH auf
    /// die laufende Montag–Sonntag-Woche filtern – nicht andersherum (`strainHistory.suffix(7)` wäre die
    /// letzten 7 KALENDERtage, kein Wochenfenster, und hätte z.B. an einem Montag noch den Samstag davor
    /// mitgezählt, obwohl der schon zur Vorwoche gehört).
    private var weekRows: [WorkoutDisplayEntry] {
        let calendar = DateHelpers.mondayFirstCalendar
        let allRows = WorkoutDisplayEntry.combined(history: store.history, activities: strainHistory.flatMap(\.workouts))
        return allRows.filter { calendar.isDate($0.date, equalTo: Date(), toGranularity: .weekOfYear) }
    }

    private static let weekdaySymbols = ["Mo", "Di", "Mi", "Do", "Fr", "Sa", "So"]

    private static func elapsedLabel(since start: Date, now: Date) -> String {
        let total = max(0, Int(now.timeIntervalSince(start)))
        let h = total / 3600, m = (total % 3600) / 60, s = total % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%02d:%02d", m, s)
    }

    /// Für jeden Wochentag (Mo–So) den Typ der ersten an diesem Tag auf das Ziel angerechneten Einheit
    /// (für die farbige Checkmark), ob der Tag "heute" ist, und ob er in der Zukunft liegt.
    private var weekDayStates: [(label: String, type: WorkoutType?, isToday: Bool, isFuture: Bool)] {
        let calendar = DateHelpers.mondayFirstCalendar
        let today = calendar.startOfDay(for: Date())
        guard let weekStart = calendar.dateInterval(of: .weekOfYear, for: today)?.start else { return [] }
        let sessions = store.sessions(inWeekOf: today).filter(\.countsTowardGoal)

        return (0..<7).compactMap { offset -> (String, WorkoutType?, Bool, Bool)? in
            guard let day = calendar.date(byAdding: .day, value: offset, to: weekStart) else { return nil }
            let type = sessions.first { calendar.isDate($0.date, inSameDayAs: day) }?.type
            return (Self.weekdaySymbols[offset], type, calendar.isDate(day, inSameDayAs: today), day > today)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            header
            weekDots

            if weekRows.isEmpty {
                emptyState
            } else {
                recentWorkoutsSection
            }

            // Läuft gerade ein Live-Training (auch nach App-Neustart), führt der Button zurück hinein.
            Button {
                showingEntry = true
            } label: {
                HStack(spacing: 8) {
                    if let draft = store.liveDraft {
                        Circle().fill(AppPalette.accentRed).frame(width: 9, height: 9)
                        Text("Training fortsetzen")
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                        TimelineView(.periodic(from: draft.startedAt, by: 1)) { context in
                            Text(Self.elapsedLabel(since: draft.startedAt, now: context.date))
                                .font(.system(size: 16, weight: .bold, design: .rounded))
                                .monospacedDigit()
                        }
                    } else {
                        Image(systemName: "plus")
                            .font(.system(size: 15, weight: .bold))
                        Text("Workout hinzufügen")
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                    }
                }
                .foregroundStyle(AppPalette.bgApp)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 15)
                .background(AppPalette.fillSuccess, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
            .buttonStyle(PlayfulPressStyle())

            DashedDivider()

            developmentTeaser
        }
        .playfulCard()
        .fullScreenCover(isPresented: $showingWorkouts) {
            WorkoutsView(store: store, goalsStore: goalsStore, strainHistory: strainHistory, recoveryHistory: recoveryHistory, maxHeartRate: maxHeartRate)
        }
        .fullScreenCover(isPresented: $showingEntry) {
            WorkoutEntryView(store: store, goalsStore: goalsStore)
        }
        .fullScreenCover(isPresented: $showingDevelopment) {
            TrainingDevelopmentView(store: store, goalsStore: goalsStore, strainHistory: strainHistory, recoveryHistory: recoveryHistory)
        }
    }

    private var header: some View {
        HStack(spacing: 16) {
            WeekRing(progress: goal > 0 ? Double(doneCount) / Double(goal) : 0, doneCount: doneCount, total: goal)
            VStack(alignment: .leading, spacing: 3) {
                Text("DIESE WOCHE")
                    .font(AppPalette.body(10.5, weight: .bold))
                    .tracking(1.3)
                    .foregroundStyle(AppPalette.textMuted)
                Text(openCount == 0 ? "Alle Einheiten fertig!" : "\(openCount) Einheit\(openCount == 1 ? "" : "en") noch offen")
                    .font(AppPalette.display(19, weight: .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                Text("Ziel: \(goal) pro Woche")
                    .font(AppPalette.body(13))
                    .foregroundStyle(AppPalette.textSecondary)
            }
            Spacer()
            Text(TrainingRank.name(doneCount: doneCount))
                .font(AppPalette.body(12.5, weight: .bold))
                .foregroundStyle(AppPalette.fillSuccess)
        }
    }

    private var weekDots: some View {
        HStack(spacing: 6) {
            ForEach(weekDayStates, id: \.label) { day in
                VStack(spacing: 6) {
                    Text(day.label)
                        .font(.system(size: 11.5, weight: day.isToday ? .bold : .regular, design: .rounded))
                        .foregroundStyle(day.isToday ? AppPalette.textPrimary : AppPalette.textMuted)

                    if let type = day.type {
                        ZStack {
                            Circle().fill(type.color)
                            Image(systemName: "checkmark")
                                .font(.system(size: 11, weight: .black))
                                .foregroundStyle(AppPalette.bgApp)
                        }
                        .frame(width: 30, height: 30)
                    } else if day.isToday {
                        Circle()
                            .strokeBorder(AppPalette.fillSuccess, lineWidth: 2)
                            .frame(width: 26, height: 26)
                    } else {
                        Circle()
                            .fill(Color.white.opacity(0.06))
                            .frame(width: 30, height: 30)
                    }
                }
                .frame(maxWidth: .infinity)
            }
        }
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
                .font(.system(size: 16, weight: .semibold, design: .rounded))
                .foregroundStyle(AppPalette.textPrimary)
            Text("Füge dein erstes Workout hinzu – manuell, aus einer Vorlage oder automatisch aus Apple Health.")
                .font(.system(size: 13.5, design: .rounded))
                .foregroundStyle(AppPalette.textSecondary)
                .multilineTextAlignment(.center)
                .lineSpacing(2)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 22)
        .padding(.horizontal, 18)
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])).foregroundStyle(Color.white.opacity(0.14)))
    }

    private var recentWorkoutsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("Diese Woche erfasst")
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundStyle(AppPalette.textPrimary)
                Spacer()
                Button("Alle Workouts") { showingWorkouts = true }
                    .font(.system(size: 13.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(AppPalette.fillSuccess)
                    .buttonStyle(PlayfulPressStyle())
            }

            VStack(spacing: 9) {
                ForEach(weekRows.prefix(2)) { row in
                    WorkoutMiniRow(entry: row) { showingWorkouts = true }
                }
            }
        }
    }

    @ViewBuilder
    private var developmentTeaser: some View {
        let last4Weeks = (0...3).reversed().map { store.doneCount(inWeekOf: DateHelpers.mondayFirstCalendar.date(byAdding: .weekOfYear, value: -$0, to: Date()) ?? Date()) }
        let totalSessions = last4Weeks.reduce(0, +)
        let hasData = totalSessions > 0

        Button { showingDevelopment = true } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Letzte 4 Wochen")
                        .font(.system(size: 13, design: .rounded))
                        .foregroundStyle(AppPalette.textSecondary)
                    Text("Trainingsentwicklung")
                        .font(.system(size: 19, weight: .bold, design: .rounded))
                        .foregroundStyle(AppPalette.textPrimary)
                    Text(hasData ? "\(totalSessions) Einheiten" : "Erscheint nach deinen ersten Workouts")
                        .font(.system(size: 12.5, weight: hasData ? .semibold : .regular, design: .rounded))
                        .foregroundStyle(hasData ? AppPalette.fillSuccess : AppPalette.textSecondary)
                }
                Spacer()
                if hasData {
                    MiniWeekBars(counts: last4Weeks)
                        .frame(width: 60, height: 34)
                }
                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(AppPalette.textMuted)
            }
            .padding(14)
            .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: AppPalette.radiusInner, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusInner, style: .continuous).stroke(Color.white.opacity(0.08), lineWidth: 1))
        }
        .buttonStyle(PlayfulPressStyle())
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
            HStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous).fill(entry.type.color.opacity(0.14))
                    Image(systemName: entry.type.systemImage)
                        .font(.system(size: 17, weight: .medium))
                        .foregroundStyle(entry.type.color)
                }
                .frame(width: 44, height: 44)

                VStack(alignment: .leading, spacing: 2) {
                    Text(entry.title)
                        .font(.system(size: 15.5, weight: .semibold, design: .rounded))
                        .foregroundStyle(AppPalette.textPrimary)
                        .lineLimit(1)
                    Text(subtitle)
                        .font(.system(size: 12.5, design: .rounded))
                        .foregroundStyle(AppPalette.textSecondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 4)
                Text("\(entry.durationMinutes) min")
                    .font(.system(size: 14.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(AppPalette.textPrimary)
            }
            .padding(.vertical, 11)
            .padding(.horizontal, 12)
            .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Color.white.opacity(0.06), lineWidth: 1))
        }
        .buttonStyle(PlayfulPressStyle(scale: 0.98))
    }
}

/// Mini-Balkendiagramm (4 Wochen) für die Trainingsentwicklung-Teaserzeile.
private struct MiniWeekBars: View {
    let counts: [Int]

    var body: some View {
        let maxCount = max(1, counts.max() ?? 1)
        HStack(alignment: .bottom, spacing: 4) {
            ForEach(Array(counts.enumerated()), id: \.offset) { index, count in
                RoundedRectangle(cornerRadius: 3, style: .continuous)
                    .fill(index == counts.count - 1 ? AppPalette.fillSuccess : Color.white.opacity(0.14))
                    .frame(height: max(4, CGFloat(count) / CGFloat(maxCount) * 34))
                    .frame(maxWidth: .infinity)
            }
        }
        .frame(height: 34, alignment: .bottom)
    }
}

/// Fortschritts-Ring für die Kopfzeile, gleiche `.trim()`-Animationstechnik wie andere Ringe in der App.
private struct WeekRing: View {
    let progress: Double
    let doneCount: Int
    let total: Int

    @State private var animatedProgress: Double = 0

    var body: some View {
        ZStack {
            Circle().stroke(Color.white.opacity(0.1), lineWidth: 6)
            Circle()
                .trim(from: 0, to: animatedProgress)
                .stroke(AppPalette.fillSuccess, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text("\(doneCount)/\(total)")
                .font(AppPalette.display(15, weight: .bold))
                .foregroundStyle(AppPalette.textPrimary)
                .minimumScaleFactor(0.7)
        }
        .frame(width: 60, height: 60)
        .onAppear {
            withAnimation(.easeOut(duration: 0.9)) {
                animatedProgress = Statistics.clamp(progress, 0, 1)
            }
        }
        .onChange(of: progress) { _, newValue in
            withAnimation(.easeOut(duration: 0.7)) {
                animatedProgress = Statistics.clamp(newValue, 0, 1)
            }
        }
    }
}

#Preview {
    TrainingAvatarCard(store: TrainingAvatarStore(), goalsStore: FitnessGoalsStore(), strainHistory: [], recoveryHistory: [])
        .padding()
        .background(AppPalette.bgApp)
}
