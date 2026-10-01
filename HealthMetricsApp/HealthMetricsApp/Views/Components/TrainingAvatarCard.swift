import SwiftUI

/// Übersichtskarte für den Home-Screen – nach dem Teil-3-Redesign (Main): große Zahl "2/4" gegen das
/// Wochenziel (`FitnessGoalsStore.targetWeeklyWorkouts`) mit Rang-Pille, sieben Tageskacheln, die Einheiten
/// dieser Woche als gruppierte Liste, ein "Workout hinzufügen"-Button sowie eine Trainingsentwicklung-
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
    /// Direkt aus der Übersicht angetippte Einheit – öffnet sofort deren Detailseite.
    @State private var detailEntry: WorkoutDisplayEntry?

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
            titleRow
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
                            .font(AppPalette.font(16, .bold))
                        TimelineView(.periodic(from: draft.startedAt, by: 1)) { context in
                            Text(Self.elapsedLabel(since: draft.startedAt, now: context.date))
                                .font(AppPalette.font(16, .bold))
                                .monospacedDigit()
                        }
                    } else {
                        Image(systemName: "plus")
                            .font(.system(size: 15, weight: .bold))
                        Text("Workout hinzufügen")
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


            developmentTeaser
        }
        .playfulCard()
        .fullScreenCover(isPresented: $showingWorkouts) {
            WorkoutsView(store: store, goalsStore: goalsStore, strainHistory: strainHistory, recoveryHistory: recoveryHistory, maxHeartRate: maxHeartRate)
        }
        .fullScreenCover(isPresented: $showingEntry) {
            WorkoutEntryView(store: store, goalsStore: goalsStore)
        }
        .fullScreenCover(item: $detailEntry) { entry in
            WorkoutDetailView(
                entry: entry, store: store, strainHistory: strainHistory, maxHeartRate: maxHeartRate,
                restingHeartRate: recoveryHistory.last(where: { $0.restingHeartRate != nil })?.restingHeartRate
            )
        }
        .fullScreenCover(isPresented: $showingDevelopment) {
            TrainingDevelopmentView(store: store, goalsStore: goalsStore, strainHistory: strainHistory, recoveryHistory: recoveryHistory)
        }
    }

    /// "TRAINING · DIESE WOCHE" + Link "Alle Workouts ›".
    private var titleRow: some View {
        HStack {
            PremiumLabel(text: "Training · Diese Woche")
            Spacer()
            Button { showingWorkouts = true } label: {
                HStack(spacing: 4) {
                    Text("Alle Workouts").font(AppPalette.font(13.5, .bold))
                    Image(systemName: "chevron.right").font(.system(size: 11, weight: .bold))
                }
                .foregroundStyle(AppPalette.fillSuccess)
                .frame(minHeight: 32)
            }
            .buttonStyle(PlayfulPressStyle())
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
                    Text("/\(goal)")
                        .font(AppPalette.font(26, .light))
                        .foregroundStyle(AppPalette.textMuted)
                }
                Text(openCount == 0 ? "Wochenziel erreicht" : "\(openCount) Einheit\(openCount == 1 ? "" : "en") noch offen")
                    .font(AppPalette.font(14, .semibold))
                    .foregroundStyle(AppPalette.textPrimary)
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

    /// Sieben Tageskacheln (52 pt hoch): erledigte Tage in der Farbe der Trainingsart mit Icon und Schein,
    /// heute gestrichelt mit pulsierendem Punkt, übrige Tage leer.
    private var weekDots: some View {
        HStack(spacing: 6) {
            ForEach(weekDayStates, id: \.label) { day in
                VStack(spacing: 7) {
                    Text(day.label)
                        .font(AppPalette.font(11, day.isToday ? .heavy : .semibold))
                        .foregroundStyle(day.isToday ? AppPalette.textPrimary : AppPalette.textMuted)
                    dayTile(day)
                        .frame(height: 52)
                }
                .frame(maxWidth: .infinity)
            }
        }
    }

    @ViewBuilder
    private func dayTile(_ day: (label: String, type: WorkoutType?, isToday: Bool, isFuture: Bool)) -> some View {
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        if let type = day.type {
            Image(systemName: type.systemImage)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(type.color)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(type.color.opacity(0.14), in: shape)
                .overlay(shape.strokeBorder(type.color.opacity(0.4), lineWidth: 1))
                .shadow(color: type.color.opacity(0.14), radius: 7)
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
            Text("Füge dein erstes Workout hinzu – manuell, aus einer Vorlage oder automatisch aus Apple Health.")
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
            }
        }
        .background(Color.white.opacity(0.035), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Color.white.opacity(0.06), lineWidth: 1))
    }

    @ViewBuilder
    private var developmentTeaser: some View {
        let last4Weeks = (0...3).reversed().map { store.doneCount(inWeekOf: DateHelpers.mondayFirstCalendar.date(byAdding: .weekOfYear, value: -$0, to: Date()) ?? Date()) }
        let totalSessions = last4Weeks.reduce(0, +)
        let hasData = totalSessions > 0

        Button { showingDevelopment = true } label: {
            HStack(spacing: 14) {
                Image(systemName: "chart.bar")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(AppPalette.fillSuccess)
                    .frame(width: 40, height: 40)
                    .background(AppPalette.fillSuccess.opacity(0.12), in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(AppPalette.fillSuccess.opacity(0.2), lineWidth: 1))
                VStack(alignment: .leading, spacing: 3) {
                    Text("Trainingsentwicklung")
                        .font(AppPalette.font(15, .bold))
                        .foregroundStyle(AppPalette.textPrimary)
                    Text(hasData ? "\(totalSessions) Einheiten · letzte 4 Wochen" : "Erscheint nach deinen ersten Workouts")
                        .font(AppPalette.font(12.5))
                        .foregroundStyle(AppPalette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 6)
                if hasData {
                    MiniWeekBars(counts: last4Weeks)
                        .frame(width: 44, height: 30)
                }
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(AppPalette.textMuted)
            }
            .padding(14)
            .background(Color.white.opacity(0.035), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Color.white.opacity(0.06), lineWidth: 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(PlayfulPressStyle(scale: 0.98))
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

/// Mini-Balkendiagramm (4 Wochen) für die Trainingsentwicklung-Teaserzeile.
private struct MiniWeekBars: View {
    let counts: [Int]

    var body: some View {
        let maxCount = max(1, counts.max() ?? 1)
        HStack(alignment: .bottom, spacing: 4) {
            ForEach(Array(counts.enumerated()), id: \.offset) { index, count in
                RoundedRectangle(cornerRadius: 3, style: .continuous)
                    .fill(index == counts.count - 1 ? AppPalette.fillSuccess : Color.white.opacity(0.16))
                    .frame(width: 8, height: max(4, CGFloat(count) / CGFloat(maxCount) * 30))
            }
        }
        .frame(height: 30, alignment: .bottom)
    }
}

#Preview {
    TrainingAvatarCard(store: TrainingAvatarStore(), goalsStore: FitnessGoalsStore(), strainHistory: [], recoveryHistory: [])
        .padding()
        .background(AppPalette.bgApp)
}
