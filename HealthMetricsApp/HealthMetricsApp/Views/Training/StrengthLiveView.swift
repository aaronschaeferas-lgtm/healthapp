import SwiftUI

/// Kraft-Live (`5_kraft_live.png`): "Jetzt"-Karte mit Steppern und "Satz fertig", Puls-Karte mit
/// Satzfeldern, Kacheln, die Übungsliste (erledigt eingeklappt, aktuelle mit Satz-Tabelle, kommende mit
/// Griff) und die angedockte Pausen-Leiste. Getrackt wird wie bisher: Übungen, Sätze mit kg/Wdh./Haken,
/// + Satz, + Übung, Entfernen, Reihenfolge, Pausentimer.
struct StrengthLiveView: View {
    @ObservedObject var controller: ActiveWorkoutController
    @ObservedObject var store: TrainingAvatarStore

    @State private var expanded: Set<UUID> = []
    @State private var showingPicker = false
    @State private var showingHeartRate = false
    @State private var recordGlow = false
    /// Richtung des Kartenwechsels nach "Satz fertig".
    @State private var cardKey = UUID()
    @State private var editing: EditTarget?
    @State private var editText = ""
    @State private var restEndedPulse = false
    @State private var confirmEnd = false

    private struct EditTarget: Identifiable {
        let exercise: Int
        let set: Int
        let isWeight: Bool
        var id: String { "\(exercise)-\(set)-\(isWeight)" }
    }

    var body: some View {
        if let workout = controller.workout {
            content(workout)
        } else {
            Color.clear
        }
    }

    private func content(_ workout: ActiveWorkout) -> some View {
        ZStack(alignment: .bottom) {
            ScreenGlow(colors: (AppPalette.fillSuccess.opacity(0.14), AppPalette.lilac.opacity(0.06)))
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    header(workout)
                    if controller.heartRateLost || controller.restoredNotice { notices }
                    nowCard(workout)
                    TimelineView(.periodic(from: workout.startedAt, by: 2)) { context in
                        heartCard(workout, now: context.date)
                    }
                    tiles(workout)
                    exercisesSection(workout)
                    Text("Jede Übung bleibt voll bearbeitbar: kg, Wdh., Haken, + Satz, Übung entfernen, Reihenfolge per Griff. Intensität, Notiz und Wochenziel kommen am Ende.")
                        .font(AppPalette.font(13.5))
                        .foregroundStyle(AppPalette.textMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, workout.restEnd != nil || restEndedPulse ? 120 : 40)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)

            if let restEnd = workout.restEnd {
                restBar(workout, end: restEnd)
                    .padding(.horizontal, 12)
                    .padding(.bottom, 8)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            } else if restEndedPulse {
                restEndedBar
                    .padding(.horizontal, 12)
                    .padding(.bottom, 8)
                    .transition(.opacity)
            }
        }
        .animation(.premium(0.35), value: workout.restEnd)
        .onChange(of: workout.restEnd) { old, new in
            // Ende der Pause: Leiste pulsiert einmal.
            guard old != nil, new == nil else { return }
            withAnimation(.premium(0.3)) { restEndedPulse = true }
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(1400))
                withAnimation(.premium(0.4)) { restEndedPulse = false }
            }
        }
        .sheet(isPresented: $showingPicker) {
            ExercisePickerSheet(store: store, alreadyAdded: Set(workout.exercises.map(\.name))) { name in
                controller.addExercise(name, store: store)
            }
        }
        .sheet(isPresented: $showingHeartRate) { HeartRateConnectSheet(monitor: controller.heartRate) }
        .alert(editing?.isWeight == true ? "Gewicht (kg)" : "Wiederholungen", isPresented: Binding(get: { editing != nil }, set: { if !$0 { editing = nil } })) {
            TextField(editing?.isWeight == true ? "kg" : "Wdh.", text: $editText)
                .keyboardType(editing?.isWeight == true ? .decimalPad : .numberPad)
            Button("Übernehmen") {
                if let editing { setValue(editText, target: editing) }
                editing = nil
            }
            Button("Abbrechen", role: .cancel) { editing = nil }
        }
        .confirmationDialog("Training beenden?", isPresented: $confirmEnd, titleVisibility: .visible) {
            Button("Beenden") { controller.finish() }
            Button("Weiter trainieren", role: .cancel) {}
        }
    }

    // MARK: Kopf

    private func header(_ workout: ActiveWorkout) -> some View {
        HStack {
            IconCircleButton(systemImage: "chevron.down", accessibilityLabel: "Minimieren") { controller.minimize() }
            Spacer()
            TimelineView(.periodic(from: workout.startedAt, by: 1)) { context in
                HStack(spacing: 8) {
                    PulsingDot(color: AppPalette.accentRed, size: 9)
                    Text(TrainingMath.clock(workout.activeTime(at: context.date)))
                        .font(AppPalette.font(20, .bold))
                        .monospacedDigit()
                        .foregroundStyle(AppPalette.textPrimary)
                }
            }
            Spacer()
            Button("Beenden") {
                if workout.doneSetCount == 0 { confirmEnd = true } else { controller.finish() }
            }
            .font(AppPalette.font(17, .bold))
            .foregroundStyle(AppPalette.fillSuccess)
            .frame(minWidth: 44, minHeight: 44)
        }
    }

    private var notices: some View {
        HStack(spacing: 8) {
            if controller.heartRateLost {
                TrainingStatusPill(text: "Puls getrennt – verbinde neu …", color: AppPalette.gold, dot: AppPalette.gold) { showingHeartRate = true }
            }
            if controller.restoredNotice {
                TrainingStatusPill(text: "Training wiederhergestellt", icon: "arrow.counterclockwise", color: AppPalette.fillSuccess) {
                    controller.restoredNotice = false
                }
                .task {
                    try? await Task.sleep(for: .seconds(5))
                    withAnimation { controller.restoredNotice = false }
                }
            }
        }
    }

    // MARK: Jetzt-Karte

    @ViewBuilder
    private func nowCard(_ workout: ActiveWorkout) -> some View {
        let exerciseIndex = workout.currentExercise
        if workout.exercises.indices.contains(exerciseIndex), let setIndex = workout.currentSetIndex {
            let exercise = workout.exercises[exerciseIndex]
            let set = exercise.sets[setIndex]
            let reference = store.referenceSnapshot(forExercise: exercise.name)
            let last = store.lastSnapshot(forExercise: exercise.name)
            let kg = set.kg ?? reference?.kg ?? 0
            let reps = set.reps ?? reference?.reps ?? 10
            let bodyweight = (reference?.kg ?? 0) == 0 && (set.kg ?? 0) == 0
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    PremiumLabel(text: "Jetzt · Übung \(exerciseIndex + 1) von \(workout.exercises.count)", color: AppPalette.fillSuccess, size: 11)
                    Spacer()
                    Text("Satz \(setIndex + 1) von \(exercise.sets.count)")
                        .font(AppPalette.number(16, .bold))
                        .foregroundStyle(AppPalette.textSecondary)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text(exercise.name)
                        .font(AppPalette.headline(22, .bold))
                        .pulseHeadline(22)
                        .foregroundStyle(AppPalette.textPrimary)
                        .lineLimit(2)
                        .minimumScaleFactor(0.7)
                    Text(last.map { "Letztes Mal: \($0.sets) × \($0.reps) · \($0.kg > 0 ? "\(TrainingMath.kgText($0.kg)) kg" : "Körpergewicht")" } ?? "Noch keine Referenz")
                        .font(AppPalette.font(14.5))
                        .foregroundStyle(AppPalette.textSecondary)
                }
                HStack(spacing: 6) {
                    ForEach(exercise.sets.indices, id: \.self) { index in
                        Capsule()
                            .fill(exercise.sets[index].isDone ? AppPalette.fillSuccess : (index == setIndex ? AppPalette.fillSuccess.opacity(0.4) : Color.white.opacity(0.1)))
                            .frame(height: 6)
                    }
                }
                HStack(spacing: 10) {
                    stepperBox(label: bodyweight ? "Zusatz kg" : "kg", value: TrainingMath.kgText(kg),
                               caption: bodyweight ? "Körpergewicht" : (last.map { "zuletzt \(TrainingMath.kgText($0.kg))" } ?? " "),
                               glow: recordGlow,
                               change: { delta in setNumber(exercise: exerciseIndex, set: setIndex, weight: true, value: max(0, kg + Double(delta) * 2.5)) },
                               edit: { editText = set.kgText.isEmpty ? TrainingMath.kgText(kg) : set.kgText; editing = EditTarget(exercise: exerciseIndex, set: setIndex, isWeight: true) })
                    stepperBox(label: "Wdh.", value: "\(reps)",
                               caption: last.map { "zuletzt \($0.reps)" } ?? " ",
                               glow: false,
                               change: { delta in setNumber(exercise: exerciseIndex, set: setIndex, weight: false, value: Double(max(0, reps + delta))) },
                               edit: { editText = set.repsText.isEmpty ? "\(reps)" : set.repsText; editing = EditTarget(exercise: exerciseIndex, set: setIndex, isWeight: false) })
                }
                Button {
                    finishSet(exercise: exerciseIndex, set: setIndex)
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "checkmark").font(.system(size: 17, weight: .heavy))
                        Text("Satz fertig")
                            .font(AppPalette.headline(16, .bold))
                            .pulseHeadline(16)
                    }
                    .foregroundStyle(AppPalette.onAccent)
                    .frame(maxWidth: .infinity)
                    .frame(height: 58)
                    .background(AppPalette.fillSuccess, in: Capsule())
                }
                .buttonStyle(PlayfulPressStyle(scale: 0.97))
            }
            .padding(20)
            // Pulse: aktueller Satz auf Surface 2 mit Teal-Rand.
            .background(AppPalette.surfaceAlt, in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(AppPalette.fillSuccess.opacity(0.5), lineWidth: 1))
            .id(cardKey)
            .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity), removal: .move(edge: .leading).combined(with: .opacity)))
        } else {
            VStack(alignment: .leading, spacing: 12) {
                PremiumLabel(text: "Jetzt", color: AppPalette.fillSuccess, size: 11)
                Text(workout.exercises.isEmpty ? "Füge deine erste Übung hinzu." : "Alle Sätze erledigt.")
                    .font(AppPalette.font(22, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                HStack(spacing: 10) {
                    Button { showingPicker = true } label: {
                        Label("Übung", systemImage: "plus")
                            .font(AppPalette.headline(14, .bold))
                            .pulseHeadline(14)
                            .foregroundStyle(AppPalette.onAccent)
                            .frame(maxWidth: .infinity)
                            .frame(height: 52)
                            .background(AppPalette.fillSuccess, in: Capsule())
                    }
                    .buttonStyle(PlayfulPressStyle())
                    if !workout.exercises.isEmpty {
                        Button { controller.finish() } label: {
                            Text("Beenden")
                                .font(AppPalette.headline(14, .bold))
                                .pulseHeadline(14)
                                .foregroundStyle(AppPalette.textPrimary)
                                .frame(maxWidth: .infinity)
                                .frame(height: 52)
                                .overlay(Capsule().strokeBorder(Color.white.opacity(0.32), lineWidth: 1))
                                .contentShape(Capsule())
                        }
                        .buttonStyle(PlayfulPressStyle())
                    }
                }
            }
            .padding(20)
            .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(AppPalette.line, lineWidth: 1))
        }
    }

    private func stepperBox(label: String, value: String, caption: String, glow: Bool, change: @escaping (Int) -> Void, edit: @escaping () -> Void) -> some View {
        VStack(spacing: 10) {
            PremiumLabel(text: label, color: AppPalette.textSecondary, size: 11)
            HStack(spacing: 8) {
                RepeatStepButton(icon: "minus") { change(-1) }
                Button(action: edit) {
                    Text(value)
                        .font(AppPalette.font(34, .medium))
                        .monospacedDigit()
                        // Pulse: Rekord = positiv = Teal.
                        .foregroundStyle(glow ? AppPalette.fillSuccess : AppPalette.textPrimary)
                        .rollingNumber(value)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.plain)
                RepeatStepButton(icon: "plus") { change(1) }
            }
            Text(caption)
                .font(AppPalette.font(13))
                .foregroundStyle(AppPalette.textMuted)
                .lineLimit(1)
        }
        .padding(12)
        .frame(maxWidth: .infinity)
        .background(Color.white.opacity(0.035), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(Color.white.opacity(0.08), lineWidth: 1))
    }

    private func setNumber(exercise: Int, set: Int, weight: Bool, value: Double) {
        controller.update { current in
            guard current.exercises.indices.contains(exercise), current.exercises[exercise].sets.indices.contains(set) else { return }
            if weight {
                current.exercises[exercise].sets[set].kgText = TrainingMath.kgText(value)
            } else {
                current.exercises[exercise].sets[set].repsText = String(Int(value))
            }
        }
    }

    private func setValue(_ text: String, target: EditTarget) {
        let cleaned = text.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces)
        if target.isWeight {
            guard let kg = Double(cleaned) else { return }
            setNumber(exercise: target.exercise, set: target.set, weight: true, value: max(0, kg))
        } else {
            guard let reps = Int(cleaned) else { return }
            setNumber(exercise: target.exercise, set: target.set, weight: false, value: Double(max(0, reps)))
        }
    }

    private func finishSet(exercise: Int, set: Int) {
        let isRecord = controller.completeSet(exercise: exercise, set: set, store: store)
        withAnimation(.timingCurve(0.16, 1, 0.3, 1, duration: 0.35)) { cardKey = UUID() }
        guard isRecord else { return }
        withAnimation(.easeOut(duration: 0.25)) { recordGlow = true }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(1400))
            withAnimation(.easeOut(duration: 0.6)) { recordGlow = false }
        }
    }

    // MARK: Puls

    private func heartCard(_ workout: ActiveWorkout, now: Date) -> some View {
        let bpm = controller.heartRate.currentBPM(now: now)
        let zone = bpm.flatMap { TrainingMath.zoneIndex(bpm: Double($0), maxHeartRate: controller.maxHeartRate) }
        let spans = workout.exercises.flatMap(\.sets).compactMap { set -> (start: Date, end: Date)? in
            guard set.isDone, let start = set.startedAt, let end = set.completedAt else { return nil }
            return (start, end)
        }
        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                HeartBeatIcon(bpm: bpm, size: 20)
                Text(bpm.map(String.init) ?? "–")
                    .font(AppPalette.font(38, .light))
                    .monospacedDigit()
                    .foregroundStyle(AppPalette.textPrimary)
                    .rollingNumber(bpm)
                Text(zone.map { "bpm · Zone \($0 + 1)" } ?? "bpm")
                    .font(AppPalette.font(14.5))
                    .foregroundStyle(AppPalette.textSecondary)
                Spacer(minLength: 4)
                if let peak = workout.lastSetPeak {
                    HStack(spacing: 4) {
                        Text("Spitze letzter Satz")
                            .font(AppPalette.font(14))
                            .foregroundStyle(AppPalette.textSecondary)
                        Text("\(peak)")
                            .font(AppPalette.font(15, .bold))
                            .foregroundStyle(AppPalette.textPrimary)
                    }
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                }
            }
            HeartRateLine(points: workout.heartRate, spans: spans, now: now)
                .frame(height: 64)
            Text(heartHint(workout))
                .font(AppPalette.font(13.5))
                .foregroundStyle(AppPalette.textMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(18)
        .background(Color.white.opacity(0.035), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(Color.white.opacity(0.07), lineWidth: 1))
        .onTapGesture { if bpm == nil { showingHeartRate = true } }
    }

    /// "Grüne Felder = deine Sätze · Puls fällt in Pausen im Schnitt um 24 bpm".
    private func heartHint(_ workout: ActiveWorkout) -> String {
        if workout.heartRate.isEmpty { return "Kein Puls verbunden – tippen zum Verbinden." }
        let drops = workout.exercises.flatMap(\.sets).compactMap { set -> Int? in
            guard let peak = set.peak, let end = set.completedAt else { return nil }
            let low = workout.heartRate.filter { $0.t > end && $0.t <= end.addingTimeInterval(90) }.map(\.bpm).min()
            return low.map { peak - $0 }
        }
        guard !drops.isEmpty else { return "Grüne Felder = deine Sätze" }
        return "Grüne Felder = deine Sätze · Puls fällt in Pausen im Schnitt um \(drops.reduce(0, +) / drops.count) bpm"
    }

    // MARK: Kacheln

    private static let groupedNumber: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.numberStyle = .decimal
        formatter.maximumFractionDigits = 0
        return formatter
    }()

    private func tiles(_ workout: ActiveWorkout) -> some View {
        let kcal = TrainingMath.calories(workout.heartRate, weightKg: controller.weightKg ?? 75, age: Double(controller.profile.age ?? 30), sex: controller.profile.biologicalSex)
        return HStack(spacing: 10) {
            TrainingStatTile(label: "Volumen", value: "\(Self.groupedNumber.string(from: NSNumber(value: workout.volume)) ?? "0") kg", valueSize: 21)
            TrainingStatTile(label: "Sätze", value: "\(workout.doneSetCount) / \(workout.totalSetCount)", valueSize: 21)
            TrainingStatTile(label: "kcal", value: "\(Int(kcal.rounded()))", color: AppPalette.accentCoral, valueSize: 21)
        }
    }

    // MARK: Übungen

    private func exercisesSection(_ workout: ActiveWorkout) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                PremiumLabel(text: "Übungen", color: AppPalette.textMuted, size: 12)
                Spacer()
                Button("+ Übung") { showingPicker = true }
                    .font(AppPalette.font(16, .bold))
                    .foregroundStyle(AppPalette.fillSuccess)
            }
            ForEach(Array(workout.exercises.enumerated()), id: \.element.id) { index, exercise in
                exerciseRow(workout, index: index, exercise: exercise)
            }
        }
    }

    @ViewBuilder
    private func exerciseRow(_ workout: ActiveWorkout, index: Int, exercise: WorkoutExerciseInput) -> some View {
        let isDone = !exercise.sets.isEmpty && exercise.sets.allSatisfy(\.isDone)
        let isCurrent = index == workout.currentExercise && !isDone
        if isCurrent || expanded.contains(exercise.id) {
            setTable(workout, index: index, exercise: exercise, isCurrent: isCurrent)
        } else if isDone {
            Button { withAnimation(.premium(0.3)) { _ = expanded.insert(exercise.id) } } label: {
                HStack(spacing: 14) {
                    Image(systemName: "checkmark")
                        .font(.system(size: 13, weight: .heavy))
                        .foregroundStyle(AppPalette.bgApp)
                        .frame(width: 34, height: 34)
                        .background(AppPalette.fillSuccess, in: Circle())
                    VStack(alignment: .leading, spacing: 3) {
                        Text(exercise.name).font(AppPalette.font(17, .bold)).foregroundStyle(AppPalette.textPrimary)
                        Text(doneSummary(exercise)).font(AppPalette.font(13.5)).foregroundStyle(AppPalette.textSecondary).lineLimit(1)
                    }
                    Spacer()
                    Image(systemName: "chevron.down").font(.system(size: 13, weight: .bold)).foregroundStyle(AppPalette.textMuted)
                }
                .padding(16)
                .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(AppPalette.line, lineWidth: 1))
            }
            .buttonStyle(PlayfulPressStyle(scale: 0.98))
        } else {
            Button { controller.makeCurrent(index) } label: {
                HStack(spacing: 14) {
                    Image(systemName: "line.3.horizontal")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(AppPalette.textMuted)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(exercise.name).font(AppPalette.font(17, .bold)).foregroundStyle(AppPalette.textPrimary)
                        Text(plannedSummary(exercise)).font(AppPalette.font(13.5)).foregroundStyle(AppPalette.textSecondary).lineLimit(1)
                    }
                    Spacer()
                    Image(systemName: "chevron.down").font(.system(size: 13, weight: .bold)).foregroundStyle(AppPalette.textMuted)
                }
                .padding(16)
                .background(Color.white.opacity(0.035), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(Color.white.opacity(0.07), lineWidth: 1))
            }
            .buttonStyle(PlayfulPressStyle(scale: 0.98))
            .contextMenu { reorderMenu(exercise, index: index, count: workout.exercises.count) }
        }
    }

    @ViewBuilder
    private func reorderMenu(_ exercise: WorkoutExerciseInput, index: Int, count: Int) -> some View {
        Button { controller.makeCurrent(index) } label: { Label("Jetzt machen", systemImage: "play") }
        if index > 0 {
            Button { controller.moveExercise(id: exercise.id, by: -1) } label: { Label("Nach oben", systemImage: "arrow.up") }
        }
        if index < count - 1 {
            Button { controller.moveExercise(id: exercise.id, by: 1) } label: { Label("Nach unten", systemImage: "arrow.down") }
        }
        Button(role: .destructive) { controller.removeExercise(id: exercise.id) } label: { Label("Entfernen", systemImage: "trash") }
    }

    private func doneSummary(_ exercise: WorkoutExerciseInput) -> String {
        let done = exercise.sets.filter(\.isDone)
        let top = done.compactMap(\.kg).max() ?? 0
        var parts = ["\(done.count) Sätze", top > 0 ? "\(TrainingMath.kgText(top)) kg" : "Körpergewicht", "\(done.compactMap(\.reps).reduce(0, +)) Wdh."]
        if let best = done.max(by: { ($0.kg ?? 0) < ($1.kg ?? 0) }), ActiveWorkoutController.isRecord(name: exercise.name, set: best, store: store) {
            parts.append("Bestwert")
        }
        return parts.joined(separator: " · ")
    }

    private func plannedSummary(_ exercise: WorkoutExerciseInput) -> String {
        guard let reference = store.referenceSnapshot(forExercise: exercise.name) else { return "geplant \(exercise.sets.count) Sätze" }
        return "geplant \(exercise.sets.count) × \(reference.reps) · \(reference.kg > 0 ? "\(TrainingMath.kgText(reference.kg)) kg" : "Körpergewicht")"
    }

    /// Satz-Tabelle (kg, Wdh., OK, + Satz, × Entfernen) – aktuelle Übung bzw. aufgeklappte erledigte.
    private func setTable(_ workout: ActiveWorkout, index: Int, exercise: WorkoutExerciseInput, isCurrent: Bool) -> some View {
        let reference = store.referenceSnapshot(forExercise: exercise.name)
        let last = store.lastSnapshot(forExercise: exercise.name)
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(exercise.name).font(AppPalette.font(18, .bold)).foregroundStyle(AppPalette.textPrimary)
                    Text(last.map { "Letztes Mal: \($0.sets) × \($0.reps) · \($0.kg > 0 ? "\(TrainingMath.kgText($0.kg)) kg" : "Körpergewicht")" } ?? "Noch keine Referenz")
                        .font(AppPalette.font(13.5))
                        .foregroundStyle(AppPalette.textSecondary)
                }
                Spacer()
                if !isCurrent {
                    Button { withAnimation(.premium(0.3)) { _ = expanded.remove(exercise.id) } } label: {
                        Image(systemName: "chevron.up")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(AppPalette.textMuted)
                            .frame(width: 32, height: 32)
                    }
                }
                Button { controller.removeExercise(id: exercise.id) } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(AppPalette.textMuted)
                        .frame(width: 32, height: 32)
                        .background(Color.white.opacity(0.08), in: Circle())
                }
                .buttonStyle(PlayfulPressStyle())
                .accessibilityLabel("\(exercise.name) entfernen")
            }
            HStack(spacing: 8) {
                Text("#").frame(width: 22, alignment: .leading)
                Text("KG").frame(maxWidth: .infinity)
                Text("WDH.").frame(maxWidth: .infinity)
                Text("OK").frame(width: 44)
            }
            .font(AppPalette.font(11, .bold))
            .tracking(1)
            .foregroundStyle(AppPalette.textMuted)
            ForEach(Array(exercise.sets.enumerated()), id: \.element.id) { setIndex, set in
                HStack(spacing: 8) {
                    Text("\(setIndex + 1)")
                        .font(AppPalette.font(15, .bold))
                        .foregroundStyle(isCurrent && setIndex == workout.currentSetIndex ? AppPalette.fillSuccess : AppPalette.textMuted)
                        .frame(width: 22, alignment: .leading)
                    setField(exercise: index, set: setIndex, weight: true, placeholder: reference.map { TrainingMath.kgText($0.kg) } ?? "kg", done: set.isDone)
                    setField(exercise: index, set: setIndex, weight: false, placeholder: reference.map { "\($0.reps)" } ?? "Wdh.", done: set.isDone)
                    Button {
                        if set.isDone {
                            controller.undoSet(exercise: index, set: setIndex)
                        } else {
                            finishSet(exercise: index, set: setIndex)
                        }
                    } label: {
                        ZStack {
                            Circle()
                                .strokeBorder(set.isDone ? AppPalette.fillSuccess : Color.white.opacity(0.18), lineWidth: 1.5)
                                .background(Circle().fill(set.isDone ? AppPalette.fillSuccess : .clear))
                            if set.isDone {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 14, weight: .heavy))
                                    .foregroundStyle(AppPalette.bgApp)
                                    .transition(.scale.combined(with: .opacity))
                            }
                        }
                        .frame(width: 40, height: 40)
                    }
                    .buttonStyle(PlayfulPressStyle())
                    .frame(width: 44)
                }
            }
            Button {
                controller.update { current in
                    guard current.exercises.indices.contains(index) else { return }
                    current.exercises[index].sets.append(WorkoutSetInput())
                }
            } label: {
                Text("+ Satz")
                    .font(AppPalette.font(15, .bold))
                    .foregroundStyle(AppPalette.textSecondary)
                    .frame(minHeight: 40)
            }
            .buttonStyle(PlayfulPressStyle())
        }
        .padding(18)
        .background(Color.white.opacity(0.035), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(isCurrent ? AppPalette.fillSuccess.opacity(0.35) : Color.white.opacity(0.07), lineWidth: 1))
    }

    private func setField(exercise: Int, set: Int, weight: Bool, placeholder: String, done: Bool) -> some View {
        let binding = Binding<String>(
            get: {
                guard let workout = controller.workout, workout.exercises.indices.contains(exercise),
                      workout.exercises[exercise].sets.indices.contains(set) else { return "" }
                let entry = workout.exercises[exercise].sets[set]
                return weight ? entry.kgText : entry.repsText
            },
            set: { value in
                controller.update { current in
                    guard current.exercises.indices.contains(exercise), current.exercises[exercise].sets.indices.contains(set) else { return }
                    if weight { current.exercises[exercise].sets[set].kgText = value } else { current.exercises[exercise].sets[set].repsText = value }
                }
            }
        )
        return TextField(placeholder, text: binding)
            .keyboardType(weight ? .decimalPad : .numberPad)
            .multilineTextAlignment(.center)
            .font(AppPalette.font(17, .bold))
            .foregroundStyle(AppPalette.textPrimary)
            .frame(maxWidth: .infinity)
            .frame(height: 46)
            .background(done ? AppPalette.fillSuccess.opacity(0.1) : Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous).strokeBorder(done ? AppPalette.fillSuccess.opacity(0.25) : Color.white.opacity(0.08), lineWidth: 1))
    }

    // MARK: Pausen-Leiste

    private func restBar(_ workout: ActiveWorkout, end: Date) -> some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let remaining = max(0, end.timeIntervalSince(context.date))
            let total = Double(max(workout.restTotal, 1))
            let bpm = controller.heartRate.currentBPM(now: context.date)
            HStack(spacing: 14) {
                ZStack {
                    Circle().stroke(Color.white.opacity(0.1), lineWidth: 4)
                    Circle()
                        .trim(from: 0, to: CGFloat(remaining / total))
                        .stroke(AppPalette.fillSuccess, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .animation(.linear(duration: 1), value: remaining)
                    Text(TrainingMath.clock(remaining))
                        .font(AppPalette.font(15, .bold))
                        .monospacedDigit()
                        .foregroundStyle(AppPalette.fillSuccess)
                }
                .frame(width: 58, height: 58)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Pause")
                        .font(AppPalette.headline(14, .bold))
                        .pulseHeadline(14)
                        .foregroundStyle(AppPalette.textPrimary)
                    restHeartText(peak: workout.lastSetPeak, bpm: bpm)
                        .lineLimit(1)
                }
                Spacer(minLength: 4)
                Button("+30 s") { controller.addRest(30) }
                    .font(AppPalette.number(16, .bold))
                    .foregroundStyle(AppPalette.fillSuccess)
                    .padding(.horizontal, 14)
                    .frame(height: 44)
                    .overlay(Capsule().strokeBorder(AppPalette.fillSuccess.opacity(0.5), lineWidth: 1))
                Button("Skip") { controller.skipRest() }
                    .font(AppPalette.headline(12, .bold))
                    .pulseHeadline(12)
                    .foregroundStyle(AppPalette.textSecondary)
                    .padding(.horizontal, 14)
                    .frame(height: 44)
                    .background(Color.white.opacity(0.07), in: Capsule())
            }
            .padding(12)
            .background(AppPalette.surfaceAlt, in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(Color.white.opacity(0.08), lineWidth: 1))
        }
    }

    @ViewBuilder
    private func restHeartText(peak: Int?, bpm: Int?) -> some View {
        if let bpm {
            let recovered = TrainingMath.isRecovered(current: bpm, peak: peak, maxHeartRate: controller.maxHeartRate)
            HStack(spacing: 4) {
                Text(peak.map { "Puls \($0) →" } ?? "Puls")
                    .foregroundStyle(AppPalette.textSecondary)
                Text("\(bpm)")
                    .foregroundStyle(AppPalette.fillSuccess)
                    .fontWeight(.bold)
                Text(recovered ? "· erholt" : "· erholt sich …")
                    .foregroundStyle(AppPalette.textSecondary)
            }
            .font(AppPalette.font(13.5))
        } else {
            Text("bis zum nächsten Satz")
                .font(AppPalette.font(13.5))
                .foregroundStyle(AppPalette.textSecondary)
        }
    }

    private var restEndedBar: some View {
        HStack(spacing: 10) {
            Image(systemName: "bell.fill").foregroundStyle(AppPalette.fillSuccess)
            Text("Pause vorbei – nächster Satz")
                .font(AppPalette.font(16, .bold))
                .foregroundStyle(AppPalette.textPrimary)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 64)
        .background(AppPalette.fillSuccess.opacity(0.16), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(AppPalette.fillSuccess.opacity(0.5), lineWidth: 1))
        .scaleEffect(restEndedPulse ? 1 : 0.96)
        .phaseAnimator([1.0, 1.04, 1.0], trigger: restEndedPulse) { content, scale in
            content.scaleEffect(scale)
        }
    }
}

/// ± mit Wiederholung beim langen Drücken.
private struct RepeatStepButton: View {
    let icon: String
    let action: () -> Void
    @State private var repeatTask: Task<Void, Never>?
    @State private var pressed = false

    var body: some View {
        Image(systemName: icon)
            .font(.system(size: 17, weight: .bold))
            .foregroundStyle(AppPalette.textPrimary)
            .frame(width: 46, height: 46)
            .background(Color.white.opacity(pressed ? 0.14 : 0.07), in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous).strokeBorder(Color.white.opacity(0.08), lineWidth: 1))
            .scaleEffect(pressed ? 0.94 : 1)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in
                        guard !pressed else { return }
                        pressed = true
                        action()
                        Feedback.play(.tick)
                        repeatTask = Task { @MainActor in
                            try? await Task.sleep(for: .milliseconds(450))
                            while !Task.isCancelled && pressed {
                                action()
                                try? await Task.sleep(for: .milliseconds(110))
                            }
                        }
                    }
                    .onEnded { _ in
                        pressed = false
                        repeatTask?.cancel()
                    }
            )
            .accessibilityLabel(icon == "plus" ? "Mehr" : "Weniger")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { action() }
    }
}
