import SwiftUI

/// Bottom-Sheet zum Eintragen einer Trainingseinheit (Push/Pull/Beine+Bauch) – Cardio hat keine
/// Übungsliste und bleibt beim direkten Toggle in `TrainingAvatarCard`. Ablauf: pro Übung mehrere
/// Sätze eintragen (Gewicht/Wdh., je Satz per Häkchen abschließen → startet einen Pausen-Timer),
/// dann "Einheit einreichen" führt zu einem Vergleichs-Screen gegenüber der letzten Einheit dieser
/// Kategorie; erst "Einheit abschließen" speichert wirklich (siehe `TrainingAvatarStore.logSession`).
struct WorkoutSheetView: View {
    let category: WorkoutCategory
    let store: TrainingAvatarStore
    let onComplete: (String, [ExerciseEntry]) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var workoutTitle: String
    @State private var exercises: [ExerciseInput]
    @State private var isReviewing = false
    @State private var showingExercisePicker = false
    // Endzeitpunkt statt Sekunden-Countdown: so lässt sich derselbe Zustand 1:1 an die Live-Aktivität
    // (RestTimerActivityController) weitergeben, deren Countdown-Anzeige systemseitig aus einem
    // Datumsintervall gespeist wird, nicht aus einem App-seitig herunterzählenden Wert.
    @State private var restEndDate: Date?
    @State private var restExerciseName = ""
    @State private var restTotal = 0
    @State private var tickTrigger = 0

    private static let restSeconds = 90
    private let restTicker = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    /// Sekunden bis `restEndDate`, neu berechnet bei jedem `tickTrigger`-Wechsel (siehe `.onReceive`
    /// unten) statt selbst herunterzuzählen – Quelle der Wahrheit bleibt immer `restEndDate`.
    private var restRemaining: Int {
        guard let restEndDate else { return 0 }
        return max(0, Int(restEndDate.timeIntervalSinceNow.rounded()))
    }

    init(category: WorkoutCategory, store: TrainingAvatarStore, onComplete: @escaping (String, [ExerciseEntry]) -> Void) {
        self.category = category
        self.store = store
        self.onComplete = onComplete

        let lastSession = store.pastSessions(for: category, limit: 1).first
        _workoutTitle = State(initialValue: lastSession?.customTitle ?? "")
        // Startet mit den Übungen der letzten Einheit dieses Slots (praktisch, damit man nicht jede
        // Woche alles neu zusammenstellen muss), lässt sich aber frei per "+ Übung hinzufügen"
        // erweitern oder per Entfernen-Button verkleinern – nicht mehr an eine feste Kategorie-Liste
        // gebunden wie zuvor.
        let names = lastSession?.exercises.map(\.name) ?? []
        _exercises = State(initialValue: names.map { name in
            let lastSnapshot = store.lastSnapshot(forExercise: name, category: category)
            let setCount = lastSnapshot?.sets ?? 3
            return ExerciseInput(name: name, sets: (0..<setCount).map { _ in SetInput() })
        })
    }

    private var trimmedTitle: String {
        let trimmed = workoutTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? category.label : trimmed
    }

    private var setsDone: Int { exercises.flatMap(\.sets).filter(\.isDone).count }
    private var setsTotal: Int { exercises.flatMap(\.sets).count }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                if isReviewing {
                    Text(trimmedTitle)
                        .font(AppPalette.display(18, weight: .bold))
                        .foregroundStyle(AppPalette.textPrimary)
                } else {
                    TextField(category.label, text: $workoutTitle)
                        .font(AppPalette.display(18, weight: .bold))
                        .foregroundStyle(AppPalette.textPrimary)
                }
                Spacer()
                Button { dismiss() } label: {
                    Image(systemName: "xmark")
                        .font(AppPalette.display(16, weight: .semibold))
                        .foregroundStyle(AppPalette.textMuted)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 20)
            .padding(.bottom, 4)

            Text(isReviewing ? "Vergleich mit deiner letzten vergleichbaren Einheit" : "\(setsDone) von \(setsTotal) Sätzen erledigt · \(category.label)")
                .font(AppPalette.body(12))
                .foregroundStyle(AppPalette.textMuted)
                .padding(.horizontal, 20)
                .padding(.bottom, 14)

            if isReviewing {
                reviewContent
                    .transition(.asymmetric(
                        insertion: .move(edge: .trailing).combined(with: .opacity),
                        removal: .move(edge: .leading).combined(with: .opacity)
                    ))
            } else {
                logContent
                    .transition(.asymmetric(
                        insertion: .move(edge: .leading).combined(with: .opacity),
                        removal: .move(edge: .trailing).combined(with: .opacity)
                    ))
            }

            VStack(spacing: 10) {
                if restRemaining > 0 {
                    restTimerBar
                }
                if isReviewing {
                    HStack(spacing: 8) {
                        Button {
                            withAnimation(.playful) { isReviewing = false }
                        } label: {
                            Text("Zurück")
                                .font(AppPalette.body(14))
                                .foregroundStyle(AppPalette.textSecondary)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                                .overlay(RoundedRectangle(cornerRadius: 14).stroke(AppPalette.borderAccent, lineWidth: 1))
                        }
                        .buttonStyle(PlayfulPressStyle())

                        Button {
                            onComplete(trimmedTitle, buildExerciseEntries())
                            dismiss()
                        } label: {
                            Text("Einheit abschließen")
                                .font(AppPalette.display(15, weight: .semibold))
                                .foregroundStyle(AppPalette.surface)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                                .background(AppPalette.fillSuccess, in: RoundedRectangle(cornerRadius: 14))
                        }
                        .buttonStyle(PlayfulPressStyle())
                    }
                } else {
                    Button {
                        withAnimation(.playful) { isReviewing = true }
                        restEndDate = nil
                        RestTimerActivityController.shared.end()
                    } label: {
                        Text("Einheit einreichen")
                            .font(AppPalette.display(15, weight: .semibold))
                            .foregroundStyle(AppPalette.surface)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(AppPalette.fillSuccess, in: RoundedRectangle(cornerRadius: 14))
                    }
                    .buttonStyle(PlayfulPressStyle())
                }
            }
            .padding(20)
        }
        .background(AppPalette.surface)
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(24)
        .onReceive(restTicker) { _ in
            guard let restEndDate else { return }
            if restEndDate.timeIntervalSinceNow <= 0 {
                self.restEndDate = nil
                RestTimerActivityController.shared.end()
            } else {
                tickTrigger += 1
            }
        }
        .onDisappear {
            RestTimerActivityController.shared.end()
        }
    }

    // MARK: - Log-Ansicht

    private var logContent: some View {
        ScrollView {
            VStack(spacing: 10) {
                ForEach($exercises) { $exercise in
                    exerciseCard($exercise)
                }

                Button {
                    showingExercisePicker = true
                } label: {
                    Text("+ Übung hinzufügen")
                        .font(AppPalette.display(13.5, weight: .semibold))
                        .foregroundStyle(AppPalette.accentBlue)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(AppPalette.surfaceAlt, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(AppPalette.ink, style: StrokeStyle(lineWidth: AppPalette.borderWidthItem, dash: [6, 5])))
                }
                .buttonStyle(PlayfulPressStyle())
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 4)
        }
        .sheet(isPresented: $showingExercisePicker) {
            ExercisePickerSheet(alreadyAdded: Set(exercises.map(\.name))) { name in
                addExercise(name)
            }
        }
    }

    private func addExercise(_ name: String) {
        let lastSnapshot = store.lastSnapshot(forExercise: name, category: category)
        let setCount = lastSnapshot?.sets ?? 3
        exercises.append(ExerciseInput(name: name, sets: (0..<setCount).map { _ in SetInput() }))
    }

    @ViewBuilder
    private func exerciseCard(_ exercise: Binding<ExerciseInput>) -> some View {
        let lastSnapshot = store.lastSnapshot(forExercise: exercise.wrappedValue.name, category: category)

        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 8) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(exercise.wrappedValue.name)
                        .font(AppPalette.display(13.5, weight: .semibold))
                        .foregroundStyle(AppPalette.textPrimary)
                    Text(lastSnapshot.map { "Letzte Einheit: \($0.sets) × \($0.reps) · \(weightLabel($0.kg))" } ?? "Noch keine Referenz")
                        .font(AppPalette.body(11.5))
                        .foregroundStyle(AppPalette.textMuted)
                }
                Spacer()
                Button {
                    exercise.wrappedValue.isHistoryExpanded.toggle()
                } label: {
                    Text(exercise.wrappedValue.isHistoryExpanded ? "Verlauf ausblenden" : "Verlauf")
                        .font(AppPalette.body(11))
                        .foregroundStyle(AppPalette.accentBlue)
                }
                .buttonStyle(PlayfulPressStyle())

                Button {
                    exercises.removeAll { $0.id == exercise.wrappedValue.id }
                } label: {
                    Image(systemName: "xmark")
                        .font(AppPalette.body(10, weight: .bold))
                        .foregroundStyle(AppPalette.textMuted)
                        .frame(width: 22, height: 22)
                        .background(AppPalette.fillControl, in: Circle())
                }
                .buttonStyle(PlayfulPressStyle())
            }
            .padding(.bottom, 10)

            if exercise.wrappedValue.isHistoryExpanded {
                ExerciseHistoryView(sessions: store.pastSessions(for: category, limit: 4), exerciseName: exercise.wrappedValue.name)
                    .padding(.bottom, 12)
            }

            HStack(spacing: 8) {
                Text("#").frame(width: 18, alignment: .leading)
                Text("KG").frame(width: 56, alignment: .center)
                Text("WDH.").frame(width: 56, alignment: .center)
                Text("SATZ OK").frame(maxWidth: .infinity, alignment: .trailing)
            }
            .font(AppPalette.body(9.5))
            .tracking(0.4)
            .foregroundStyle(AppPalette.textMuted)
            .padding(.bottom, 6)

            VStack(spacing: 6) {
                ForEach(exercise.sets) { $set in
                    setRow($set, index: (exercise.wrappedValue.sets.firstIndex(where: { $0.id == set.id }) ?? 0) + 1, lastSnapshot: lastSnapshot)
                }
            }

            Button {
                exercise.wrappedValue.sets.append(SetInput())
            } label: {
                Text("+ Satz")
                    .font(AppPalette.body(11.5))
                    .foregroundStyle(AppPalette.textMuted)
                    .padding(.top, 9)
            }
            .buttonStyle(PlayfulPressStyle())
        }
        .padding(12)
        .background(AppPalette.surfaceAlt, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    @ViewBuilder
    private func setRow(_ set: Binding<SetInput>, index: Int, lastSnapshot: ExerciseSnapshot?) -> some View {
        let hint = setHint(set.wrappedValue, lastSnapshot: lastSnapshot)

        HStack(spacing: 8) {
            Text("\(index)")
                .font(AppPalette.body(12))
                .foregroundStyle(AppPalette.textMuted)
                .frame(width: 18, alignment: .leading)

            TextField(lastSnapshot.map { weightPlaceholder($0.kg) } ?? "KG", text: set.kgText)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.center)
                .font(AppPalette.body(14))
                .foregroundStyle(AppPalette.textPrimary)
                .frame(width: 56)
                .padding(.vertical, 7)
                .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(AppPalette.borderAccent, lineWidth: 1))

            TextField(lastSnapshot.map { "\($0.reps)" } ?? "Wdh.", text: set.repsText)
                .keyboardType(.numberPad)
                .multilineTextAlignment(.center)
                .font(AppPalette.body(14))
                .foregroundStyle(AppPalette.textPrimary)
                .frame(width: 56)
                .padding(.vertical, 7)
                .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(AppPalette.borderAccent, lineWidth: 1))

            Text(hint.text)
                .font(AppPalette.body(11))
                .foregroundStyle(hint.color)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, 2)

            Button {
                withAnimation(.playfulQuick) {
                    toggleSetDone(set)
                }
            } label: {
                ZStack {
                    Circle()
                        .strokeBorder(set.wrappedValue.isDone ? AppPalette.fillSuccess : AppPalette.borderAccent, lineWidth: 1.5)
                        .background(Circle().fill(set.wrappedValue.isDone ? AppPalette.fillSuccess : .clear))
                        .frame(width: 30, height: 30)
                    if set.wrappedValue.isDone {
                        Image(systemName: "checkmark")
                            .font(AppPalette.display(12, weight: .bold))
                            .foregroundStyle(AppPalette.surface)
                            .transition(.playfulPop)
                    }
                }
            }
            .buttonStyle(PlayfulPressStyle())
        }
    }

    private func toggleSetDone(_ set: Binding<SetInput>) {
        let willDo = !set.wrappedValue.isDone
        set.wrappedValue.isDone = willDo
        guard willDo else { return }

        guard let exerciseName = exercises.first(where: { $0.sets.contains(where: { $0.id == set.wrappedValue.id }) })?.name else { return }
        let lastSnapshot = store.lastSnapshot(forExercise: exerciseName, category: category)

        if set.wrappedValue.kgText.isEmpty, let lastSnapshot, lastSnapshot.kg > 0 {
            set.wrappedValue.kgText = weightLabel(lastSnapshot.kg, includeUnit: false)
        }
        if set.wrappedValue.repsText.isEmpty, let lastSnapshot {
            set.wrappedValue.repsText = String(lastSnapshot.reps)
        }

        restTotal = Self.restSeconds
        restExerciseName = exerciseName
        let endDate = Date().addingTimeInterval(TimeInterval(Self.restSeconds))
        restEndDate = endDate
        RestTimerActivityController.shared.start(categoryLabel: trimmedTitle, exerciseName: exerciseName, endDate: endDate)
    }

    private func setHint(_ set: SetInput, lastSnapshot: ExerciseSnapshot?) -> (text: String, color: Color) {
        guard let kg = Double(set.kgText.replacingOccurrences(of: ",", with: ".")), let reps = Int(set.repsText),
              kg > 0, reps > 0, let lastSnapshot else { return ("", AppPalette.textMuted) }
        let diff = kg * Double(reps) - lastSnapshot.kg * Double(lastSnapshot.reps)
        if lastSnapshot.kg > 0 {
            if diff > 0 { return ("+\(Int(diff.rounded())) kg·Wdh.", AppPalette.fillSuccess) }
            if diff < 0 { return ("−\(Int((-diff).rounded())) kg·Wdh.", AppPalette.gold) }
            return ("gleich", AppPalette.textMuted)
        } else if reps > lastSnapshot.reps {
            return ("+\(reps - lastSnapshot.reps) Wdh.", AppPalette.fillSuccess)
        }
        return ("", AppPalette.textMuted)
    }

    private var restTimerBar: some View {
        HStack(spacing: 12) {
            Text(String(format: "%d:%02d", restRemaining / 60, restRemaining % 60))
                .font(AppPalette.body(12.5, weight: .semibold))
                .foregroundStyle(AppPalette.fillSuccess)
                .frame(width: 38, height: 38)
                .overlay(Circle().stroke(AppPalette.fillSuccess, lineWidth: 2))

            VStack(alignment: .leading, spacing: 6) {
                Text("Pause bis zum nächsten Satz")
                    .font(AppPalette.body(12))
                    .foregroundStyle(AppPalette.textSecondary)
                ZStack(alignment: .leading) {
                    Capsule().fill(AppPalette.fillControl)
                    Capsule().fill(AppPalette.fillSuccess)
                        .scaleEffect(x: restTotal > 0 ? Double(restRemaining) / Double(restTotal) : 0, y: 1, anchor: .leading)
                }
                .frame(height: 4)
            }

            Button("+30 s") {
                let newEndDate = (restEndDate ?? Date()).addingTimeInterval(30)
                restEndDate = newEndDate
                restTotal += 30
                RestTimerActivityController.shared.update(exerciseName: restExerciseName, endDate: newEndDate)
            }
            .font(AppPalette.body(11.5))
            .foregroundStyle(AppPalette.accentBlue)

            Button("Skip") {
                restEndDate = nil
                RestTimerActivityController.shared.end()
            }
            .font(AppPalette.body(11.5))
            .foregroundStyle(AppPalette.textMuted)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(AppPalette.surfaceAlt, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    // MARK: - Vergleichs-Ansicht

    private func fmt(_ value: Double) -> String {
        value.truncatingRemainder(dividingBy: 1) == 0 ? String(Int(value)) : String(format: "%.1f", value)
    }

    private var reviewContent: some View {
        let result = SessionComparison.compare(
            exercises: buildExerciseEntries(),
            reference: { name in store.lastSnapshot(forExercise: name, category: category) }
        )

        return ScrollView {
            VStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(result.summary)
                        .font(AppPalette.display(20, weight: .semibold))
                        .foregroundStyle(result.color)
                    Text(result.detail)
                        .font(AppPalette.body(12))
                        .foregroundStyle(AppPalette.textMuted)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
                .background(AppPalette.surfaceAlt, in: RoundedRectangle(cornerRadius: 14, style: .continuous))

                ForEach(result.rows) { row in
                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(row.name)
                                .font(AppPalette.body(13, weight: .medium))
                                .foregroundStyle(AppPalette.textPrimary)
                            Text(row.today)
                                .font(AppPalette.body(11.5))
                                .foregroundStyle(AppPalette.textPrimary)
                            if !row.previous.isEmpty {
                                Text(row.previous)
                                    .font(AppPalette.body(11))
                                    .foregroundStyle(AppPalette.textMuted)
                            }
                        }
                        Spacer()
                        if !row.delta.isEmpty {
                            Text(row.delta)
                                .font(AppPalette.body(12.5, weight: .medium))
                                .foregroundStyle(row.deltaColor)
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 11)
                    .background(AppPalette.surfaceAlt, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 4)
        }
    }

    private func buildExerciseEntries() -> [ExerciseEntry] {
        exercises.map { input in
            ExerciseEntry(name: input.name, sets: input.sets.map {
                SetEntry(kg: Double($0.kgText.replacingOccurrences(of: ",", with: ".")), reps: Int($0.repsText), isDone: $0.isDone)
            })
        }
    }

    private func weightLabel(_ kg: Double, includeUnit: Bool = true) -> String {
        guard kg > 0 else { return "Körpergewicht" }
        let text = fmt(kg)
        return includeUnit ? "\(text) kg" : text
    }

    private func weightPlaceholder(_ kg: Double) -> String {
        kg > 0 ? fmt(kg) : "KG"
    }
}

private struct SetInput: Identifiable {
    let id = UUID()
    var kgText: String = ""
    var repsText: String = ""
    var isDone: Bool = false
}

private struct ExerciseInput: Identifiable {
    let id = UUID()
    let name: String
    var sets: [SetInput]
    var isHistoryExpanded: Bool = false
}

/// Kleine Sparkline + Liste der letzten Einheiten für eine einzelne Übung, aufklappbar über "Verlauf".
private struct ExerciseHistoryView: View {
    let sessions: [WorkoutSessionEntry]
    let exerciseName: String

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "dd.MM."
        return formatter
    }()

    private var entries: [(date: Date, snapshot: ExerciseSnapshot)] {
        sessions.compactMap { session in
            guard let exercise = session.exercises.first(where: { $0.name == exerciseName }),
                  let snapshot = ExerciseSnapshot.from(exercise) else { return nil }
            return (session.date, snapshot)
        }
    }

    var body: some View {
        let items = entries
        VStack(alignment: .leading, spacing: 8) {
            if items.isEmpty {
                Text("Noch keine vergangenen Einheiten für diese Übung.")
                    .font(AppPalette.body(11))
                    .foregroundStyle(AppPalette.textMuted)
            } else {
                let byKg = (items.first?.snapshot.kg ?? 0) > 0
                Text(byKg ? "GEWICHT JE EINHEIT" : "WIEDERHOLUNGEN JE EINHEIT")
                    .font(AppPalette.body(10.5))
                    .tracking(0.3)
                    .foregroundStyle(AppPalette.textMuted)

                HStack(alignment: .bottom, spacing: 4) {
                    ForEach(Array(items.reversed().enumerated()), id: \.offset) { index, item in
                        let values = items.reversed().map { byKg ? $0.snapshot.kg : Double($0.snapshot.reps) }
                        let minV = values.min() ?? 0
                        let maxV = values.max() ?? 1
                        let value = byKg ? item.snapshot.kg : Double(item.snapshot.reps)
                        let rel = maxV == minV ? 1 : 0.25 + ((value - minV) / (maxV - minV)) * 0.75
                        RoundedRectangle(cornerRadius: 1)
                            .fill(index == items.count - 1 ? AppPalette.fillSuccess : AppPalette.fillControl)
                            .frame(height: max(2, rel * 32))
                            .frame(maxWidth: .infinity)
                    }
                }
                .frame(height: 34)

                VStack(spacing: 0) {
                    ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                        let previous = index + 1 < items.count ? items[index + 1] : nil
                        let byKgRow = item.snapshot.kg > 0
                        let diff = previous.map { byKgRow ? item.snapshot.kg - $0.snapshot.kg : Double(item.snapshot.reps - $0.snapshot.reps) }
                        HStack(spacing: 10) {
                            Text(Self.dateFormatter.string(from: item.date))
                                .font(AppPalette.body(11.5))
                                .foregroundStyle(AppPalette.textMuted)
                                .frame(width: 52, alignment: .leading)
                            Text("\(item.snapshot.sets) × \(item.snapshot.reps) · \(item.snapshot.kg > 0 ? String(format: "%.0f kg", item.snapshot.kg) : "Körpergewicht")")
                                .font(AppPalette.body(12))
                                .foregroundStyle(AppPalette.textSecondary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            if let diff {
                                Text(diff > 0 ? "+\(Int(diff))" : diff < 0 ? "−\(Int(-diff))" : "±0")
                                    .font(AppPalette.body(12, weight: .medium))
                                    .foregroundStyle(diff > 0 ? AppPalette.fillSuccess : diff < 0 ? AppPalette.gold : AppPalette.textMuted)
                            }
                        }
                        .padding(.vertical, 6)
                        .overlay(alignment: .bottom) {
                            if index < items.count - 1 {
                                DashedDivider()
                            }
                        }
                    }
                }
                .padding(.top, 8)
            }
        }
        .padding(10)
        .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

/// "+ Übung hinzufügen"-Auswahl: alle bekannten Übungen aus `WorkoutCategory.exercisePool`, gruppiert
/// nach ursprünglicher Muskelgruppe, plus die Möglichkeit eine eigene Übung frei einzutippen. Bereits
/// in der aktuellen Einheit vorhandene Übungen werden ausgeblendet.
private struct ExercisePickerSheet: View {
    let alreadyAdded: Set<String>
    let onPick: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var customName = ""

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Übung hinzufügen")
                    .font(AppPalette.display(18, weight: .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                Spacer()
                Button { dismiss() } label: {
                    Image(systemName: "xmark")
                        .font(AppPalette.display(16, weight: .semibold))
                        .foregroundStyle(AppPalette.textMuted)
                }
            }
            .padding(20)

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    HStack(spacing: 8) {
                        TextField("Eigene Übung eintragen", text: $customName)
                            .font(AppPalette.body(14))
                            .foregroundStyle(AppPalette.textPrimary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 10)
                            .background(AppPalette.surfaceAlt, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(AppPalette.border, lineWidth: AppPalette.borderWidthThin))

                        Button {
                            let trimmed = customName.trimmingCharacters(in: .whitespacesAndNewlines)
                            guard !trimmed.isEmpty else { return }
                            onPick(trimmed)
                            dismiss()
                        } label: {
                            Text("Hinzufügen")
                                .font(AppPalette.body(13, weight: .semibold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 10)
                                .background(AppPalette.ink, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(PlayfulPressStyle())
                        .disabled(customName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }

                    ForEach(WorkoutCategory.exercisePool) { group in
                        let available = group.exercises.filter { !alreadyAdded.contains($0) }
                        if !available.isEmpty {
                            VStack(alignment: .leading, spacing: 8) {
                                Text(group.title.uppercased())
                                    .font(AppPalette.body(11, weight: .semibold))
                                    .tracking(0.3)
                                    .foregroundStyle(AppPalette.textMuted)

                                VStack(spacing: 6) {
                                    ForEach(available, id: \.self) { name in
                                        Button {
                                            onPick(name)
                                            dismiss()
                                        } label: {
                                            HStack {
                                                Text(name)
                                                    .font(AppPalette.body(14))
                                                    .foregroundStyle(AppPalette.textPrimary)
                                                Spacer()
                                                Image(systemName: "plus")
                                                    .font(AppPalette.body(12, weight: .semibold))
                                                    .foregroundStyle(AppPalette.accentBlue)
                                            }
                                            .padding(.horizontal, 14)
                                            .padding(.vertical, 12)
                                            .background(AppPalette.surfaceAlt, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                                            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(AppPalette.ink, lineWidth: AppPalette.borderWidthItem))
                                        }
                                        .buttonStyle(PlayfulPressStyle())
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 20)
            }
        }
        .background(AppPalette.bgApp)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(24)
    }
}
