import SwiftUI

/// "Trainingsentwicklung": Wochenrückblick über die letzten 4 Kalenderwochen, berechnet ausschließlich
/// aus echten, selbst eingetragenen `WorkoutSessionEntry`-Daten (kein Demo-/Fake-Content). Neue Nutzer
/// sehen entsprechend zunächst leere/"noch nicht genug Daten"-Zustände, die sich mit der Zeit füllen.
struct TrainingProgressCard: View {
    let store: TrainingAvatarStore
    @State private var isExpanded = false

    private static let strengthCategories: [WorkoutCategory] = [.push, .pull, .legsAbs]

    private struct WeekBucket {
        let label: String
        let count: Int
    }

    private struct ExerciseProgress {
        let name: String
        let rangeText: String
        let delta: String
        let deltaColor: Color
        let barWidth: Double // 0...1
        let barColor: Color
        let pct: Double
    }

    private struct CategoryProgress {
        let category: WorkoutCategory
        let sessionCount: Int
        let rows: [ExerciseProgress]
    }

    private var weeklyCounts: [WeekBucket] {
        let calendar = Calendar.current
        let today = Date()
        return (0...3).reversed().compactMap { offset -> WeekBucket? in
            guard let weekDate = calendar.date(byAdding: .weekOfYear, value: -offset, to: today) else { return nil }
            let weekNumber = calendar.component(.weekOfYear, from: weekDate)
            let count = store.history.filter {
                calendar.isDate($0.date, equalTo: weekDate, toGranularity: .weekOfYear)
                    && calendar.isDate($0.date, equalTo: weekDate, toGranularity: .yearForWeekOfYear)
            }.count
            return WeekBucket(label: "KW \(weekNumber)", count: count)
        }
    }

    private var sessionsLast4Weeks: Int {
        weeklyCounts.reduce(0) { $0 + $1.count }
    }

    private func categoryColor(_ category: WorkoutCategory) -> Color {
        switch category {
        case .push: return AppPalette.accentBlue
        case .pull: return AppPalette.purple
        case .legsAbs: return AppPalette.fillSuccess
        case .cardio: return AppPalette.accentCoral
        }
    }

    private func exerciseProgress(category: WorkoutCategory, exerciseName: String) -> ExerciseProgress? {
        let snapshots: [(date: Date, snapshot: ExerciseSnapshot)] = store.pastSessions(for: category, limit: 100)
            .sorted { $0.date < $1.date }
            .compactMap { session in
                guard let exercise = session.exercises.first(where: { $0.name == exerciseName }),
                      let snapshot = ExerciseSnapshot.from(exercise) else { return nil }
                return (session.date, snapshot)
            }
        guard let first = snapshots.first, let last = snapshots.last, snapshots.count >= 2 else { return nil }

        let byKg = last.snapshot.kg > 0
        let startValue = byKg ? first.snapshot.kg : Double(first.snapshot.reps)
        let nowValue = byKg ? last.snapshot.kg : Double(last.snapshot.reps)
        let diff = nowValue - startValue
        let pct = startValue != 0 ? (diff / startValue) * 100 : 0
        let unit = byKg ? " kg" : " Wdh."
        let decimals = byKg && (startValue.truncatingRemainder(dividingBy: 1) != 0 || nowValue.truncatingRemainder(dividingBy: 1) != 0) ? 1 : 0

        func fmt(_ value: Double) -> String {
            String(format: "%.\(decimals)f", value)
        }

        let deltaColor: Color = diff > 0 ? AppPalette.fillSuccess : diff < 0 ? AppPalette.gold : AppPalette.textMuted
        let deltaText = (diff > 0 ? "+" : diff < 0 ? "−" : "±") + fmt(abs(diff)) + unit

        return ExerciseProgress(
            name: exerciseName,
            rangeText: fmt(startValue) + unit + " → " + fmt(nowValue) + unit,
            delta: deltaText,
            deltaColor: deltaColor,
            barWidth: min(1, max(0.04, abs(pct) / 20)),
            barColor: categoryColor(category),
            pct: pct
        )
    }

    private var categoryProgressList: [CategoryProgress] {
        Self.strengthCategories.compactMap { category in
            guard let exercises = category.exercises else { return nil }
            let rows = exercises.compactMap { exerciseProgress(category: category, exerciseName: $0) }
            let sessionCount = store.pastSessions(for: category, limit: 100).count
            guard sessionCount > 0 else { return nil }
            return CategoryProgress(category: category, sessionCount: sessionCount, rows: rows)
        }
    }

    private var trackedExercises: [ExerciseProgress] {
        categoryProgressList.flatMap(\.rows)
    }

    private var weightTrackedExercises: [ExerciseProgress] {
        trackedExercises.filter { $0.delta.contains("kg") }
    }

    private var summaryNote: String? {
        guard let best = trackedExercises.max(by: { $0.pct < $1.pct }) else { return nil }
        let worst = trackedExercises.min(by: { $0.pct < $1.pct })
        var text = "Stärkste Steigerung: \(best.name) mit \(best.pct > 0 ? "+" : "")\(Int(best.pct.rounded())) %."
        if let worst, worst.name != best.name {
            text += " Am wenigsten Bewegung bei \(worst.name) (\(worst.pct > 0 ? "+" : "")\(Int(worst.pct.rounded())) %)."
        }
        return text
    }

    private var hasData: Bool {
        !(sessionsLast4Weeks == 0 && trackedExercises.isEmpty)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                guard hasData else { return }
                withAnimation(.timingCurve(0.22, 1, 0.36, 1, duration: 0.4)) {
                    isExpanded.toggle()
                }
            } label: {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text("Letzte 4 Wochen")
                            .font(.system(size: 13))
                            .foregroundStyle(AppPalette.textMuted)
                            .padding(.bottom, 2)
                        Text("Trainingsentwicklung")
                            .font(.system(size: 20, weight: .bold))
                            .foregroundStyle(AppPalette.textPrimary)
                    }
                    Spacer()
                    if hasData {
                        Image(systemName: "chevron.down")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(AppPalette.textMuted)
                            .rotationEffect(.degrees(isExpanded ? 180 : 0))
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(.bottom, !hasData || isExpanded ? 18 : 0)

            if !hasData {
                Text("Noch keine Trainingsdaten für diesen Zeitraum.")
                    .font(.system(size: 13))
                    .foregroundStyle(AppPalette.textMuted)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else if isExpanded {
                HStack {
                    statTile(value: String(sessionsLast4Weeks), label: "EINHEITEN")
                    statTile(
                        value: trackedExercises.isEmpty ? "–" : "\(trackedExercises.filter { $0.pct > 0 }.count) / \(trackedExercises.count)",
                        label: "ÜBUNGEN BESSER"
                    )
                    statTile(
                        value: weightTrackedExercises.isEmpty ? "–" : (weightTrackedExercises.reduce(0) { $0 + $1.pct } / Double(weightTrackedExercises.count) > 0 ? "+" : "") + String(format: "%.0f %%", weightTrackedExercises.reduce(0) { $0 + $1.pct } / Double(weightTrackedExercises.count)),
                        label: "Ø STEIGERUNG GEWICHT",
                        valueColor: AppPalette.fillSuccess
                    )
                }
                .padding(.bottom, 18)
                .overlay(alignment: .bottom) {
                    Rectangle().fill(AppPalette.border).frame(height: 0.5)
                }

                Text("EINHEITEN JE WOCHE")
                    .font(.system(size: 11))
                    .tracking(0.3)
                    .foregroundStyle(AppPalette.textMuted)
                    .padding(.top, 18)
                    .padding(.bottom, 10)

                let maxCount = max(1, weeklyCounts.map(\.count).max() ?? 1)
                HStack(alignment: .bottom, spacing: 10) {
                    ForEach(weeklyCounts.indices, id: \.self) { index in
                        let bucket = weeklyCounts[index]
                        VStack(spacing: 6) {
                            Text("\(bucket.count)")
                                .font(.system(size: 11))
                                .foregroundStyle(AppPalette.textSecondary)
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .fill(AppPalette.fillControl)
                                .frame(height: max(2, CGFloat(bucket.count) / CGFloat(maxCount) * 48))
                            Text(bucket.label)
                                .font(.system(size: 10))
                                .foregroundStyle(AppPalette.textMuted)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .frame(height: 64, alignment: .bottom)

                VStack(alignment: .leading, spacing: 18) {
                    ForEach(categoryProgressList, id: \.category.rawValue) { group in
                        VStack(alignment: .leading, spacing: 10) {
                            HStack(alignment: .firstTextBaseline) {
                                Text(group.category.label.uppercased())
                                    .font(.system(size: 12, weight: .semibold))
                                    .tracking(0.4)
                                    .foregroundStyle(categoryColor(group.category))
                                Spacer()
                                Text("\(group.sessionCount) Einheiten")
                                    .font(.system(size: 11))
                                    .foregroundStyle(AppPalette.textMuted)
                            }

                            if group.rows.isEmpty {
                                Text("Noch nicht genug Daten je Übung.")
                                    .font(.system(size: 12))
                                    .foregroundStyle(AppPalette.textMuted)
                            } else {
                                VStack(spacing: 11) {
                                    ForEach(group.rows, id: \.name) { row in
                                        VStack(spacing: 5) {
                                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                                Text(row.name)
                                                    .font(.system(size: 12.5))
                                                    .foregroundStyle(AppPalette.textPrimary)
                                                    .lineLimit(1)
                                                    .frame(maxWidth: .infinity, alignment: .leading)
                                                Text(row.rangeText)
                                                    .font(.system(size: 11.5))
                                                    .foregroundStyle(AppPalette.textMuted)
                                                Text(row.delta)
                                                    .font(.system(size: 12, weight: .medium))
                                                    .foregroundStyle(row.deltaColor)
                                                    .frame(width: 56, alignment: .trailing)
                                            }
                                            GeometryFreeBar(fraction: row.barWidth, color: row.barColor)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(.top, 24)

                if let summaryNote {
                    Text(summaryNote)
                        .font(.system(size: 13))
                        .foregroundStyle(AppPalette.textSecondary)
                        .lineSpacing(3)
                        .padding(.top, 22)
                        .padding(.top, 16)
                        .overlay(alignment: .top) {
                            Rectangle().fill(AppPalette.border).frame(height: 0.5)
                        }
                }
            }
        }
        .padding(24)
        .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
    }

    @ViewBuilder
    private func statTile(value: String, label: String, valueColor: Color = AppPalette.textPrimary) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(value)
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(valueColor)
            Text(label)
                .font(.system(size: 10.5))
                .tracking(0.3)
                .foregroundStyle(AppPalette.textMuted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Fortschrittsbalken ohne GeometryReader (siehe Erfahrungswerte an anderer Stelle in der App):
/// eine volle Capsule wird per scaleEffect von links gestaucht statt die Breite laufzeitgemessen zu setzen.
private struct GeometryFreeBar: View {
    let fraction: Double
    let color: Color

    var body: some View {
        ZStack(alignment: .leading) {
            Capsule().fill(AppPalette.fillControl)
            Capsule().fill(color)
                .scaleEffect(x: Statistics.clamp(fraction, 0, 1), y: 1, anchor: .leading)
        }
        .frame(height: 5)
    }
}

#Preview {
    TrainingProgressCard(store: TrainingAvatarStore())
        .padding()
        .background(AppPalette.bgApp)
}
