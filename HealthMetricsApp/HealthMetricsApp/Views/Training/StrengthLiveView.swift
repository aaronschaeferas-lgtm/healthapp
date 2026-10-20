import SwiftUI

/// Vela · Kraft-Live (OLED-Schwarz): Kopf mit Vorlage, Zeit und Sätzen, Übungs-Segmente, aktuelle Übung groß mit
/// Satz-Tabelle (aktueller Satz umrandet mit Steppern für kg und Wdh., erledigte mit Haken, kommende zum Antippen),
/// Puls mit Spitze des letzten Satzes, die übrigen Übungen und unten angedockt „Satz fertig · Pause …“ bzw. die
/// Pausen-Leiste. Getrackt wird wie bisher: Übungen, Sätze mit kg/Wdh./Haken, + Satz, + Übung, Entfernen,
/// Reihenfolge, Pausentimer.
struct StrengthLiveView: View {
    @ObservedObject var controller: ActiveWorkoutController
    @ObservedObject var store: TrainingAvatarStore

    @State private var expanded: Set<UUID> = []
    @State private var showingPicker = false
    @State private var showingHeartRate = false
    @State private var recordGlow = false
    /// Wechsel des aktuellen Satzes nach "Satz fertig".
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
        ZStack {
            VelaColor.bgLive.ignoresSafeArea()
            VStack(spacing: 0) {
                header(workout)
                    .padding(.horizontal, VelaLayout.margin)
                    .padding(.top, VelaSpace.s2)
                ScrollView {
                    VStack(alignment: .leading, spacing: VelaSpace.s5) {
                        if controller.heartRateLost || controller.restoredNotice { notices }
                        exerciseSegments(workout)
                        currentBlock(workout)
                        TimelineView(.periodic(from: workout.startedAt, by: 2)) { context in
                            heartRow(workout, now: context.date)
                        }
                        otherExercises(workout)
                        Text("Jede Übung bleibt voll bearbeitbar: kg, Wdh., Haken, + Satz, Übung entfernen, Reihenfolge per langem Drücken. Intensität, Notiz und Wochenziel kommen am Ende.")
                            .font(VelaFont.caption)
                            .foregroundStyle(VelaColor.textTertiary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.horizontal, VelaLayout.margin)
                    .padding(.top, VelaSpace.s4)
                    .padding(.bottom, VelaSpace.s6)
                }
                .scrollIndicators(.hidden)
                .scrollDismissesKeyboard(.interactively)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            dock(workout)
                .padding(.horizontal, VelaLayout.margin)
                .padding(.top, VelaSpace.s3)
                .padding(.bottom, VelaSpace.s2)
                .background(VelaColor.bgLive.ignoresSafeArea())
        }
        .animation(VelaMotion.standard, value: workout.restEnd)
        .onChange(of: workout.restEnd) { old, new in
            // Ende der Pause: Leiste pulsiert einmal.
            guard old != nil, new == nil else { return }
            withAnimation(VelaMotion.standard) { restEndedPulse = true }
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(1400))
                withAnimation(VelaMotion.standard) { restEndedPulse = false }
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
        HStack(spacing: VelaSpace.s3) {
            VelaIconButton(icon: .chevronLeft, label: "Minimieren") { controller.minimize() }
                .rotationEffect(.degrees(-90))
            VStack(alignment: .leading, spacing: 2) {
                Text(workout.title)
                    .font(VelaFont.titleS)
                    .foregroundStyle(VelaColor.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                TimelineView(.periodic(from: workout.startedAt, by: 1)) { context in
                    Text("\(TrainingMath.clock(workout.activeTime(at: context.date))) · \(workout.doneSetCount) von \(workout.totalSetCount) Sätzen")
                        .font(VelaFont.labelRegular)
                        .monospacedDigit()
                        .foregroundStyle(VelaColor.textSecondary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: VelaSpace.s1)
            VelaPulseDot(bpm: controller.heartRate.currentBPM(now: Date()))
        }
    }

    private var notices: some View {
        HStack(spacing: VelaSpace.s2) {
            if controller.heartRateLost {
                TrainingStatusPill(text: "Puls getrennt – verbinde neu …", color: VelaColor.stateLowText, dot: VelaColor.stateLowText) { showingHeartRate = true }
            }
            if controller.restoredNotice {
                TrainingStatusPill(text: "Training wiederhergestellt", icon: "arrow.counterclockwise", color: VelaColor.stateHighText) {
                    controller.restoredNotice = false
                }
                .task {
                    try? await Task.sleep(for: .seconds(5))
                    withAnimation { controller.restoredNotice = false }
                }
            }
        }
    }

    /// Ein Segment je Übung: erledigt Chalk, aktuelle anteilig Ember, Rest leer.
    private func exerciseSegments(_ workout: ActiveWorkout) -> some View {
        HStack(spacing: VelaSpace.s1) {
            ForEach(Array(workout.exercises.enumerated()), id: \.element.id) { index, exercise in
                let done = exercise.sets.filter(\.isDone).count
                let total = max(exercise.sets.count, 1)
                let finished = !exercise.sets.isEmpty && done == exercise.sets.count
                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        Capsule().fill(finished ? VelaColor.textPrimary : VelaColor.bgPressed)
                        if !finished && index == workout.currentExercise {
                            Capsule()
                                .fill(VelaColor.accentStrain)
                                .frame(width: proxy.size.width * CGFloat(max(done, 0)) / CGFloat(total) + (done == 0 ? 6 : 0))
                        }
                    }
                }
                .frame(height: 4)
            }
        }
        .accessibilityHidden(true)
    }

    // MARK: Aktuelle Übung

    @ViewBuilder
    private func currentBlock(_ workout: ActiveWorkout) -> some View {
        let exerciseIndex = workout.currentExercise
        if workout.exercises.indices.contains(exerciseIndex), let setIndex = workout.currentSetIndex {
            let exercise = workout.exercises[exerciseIndex]
            VStack(alignment: .leading, spacing: VelaSpace.s4) {
                VStack(alignment: .leading, spacing: VelaSpace.s1) {
                    Text("Übung \(exerciseIndex + 1) von \(workout.exercises.count) · Satz \(setIndex + 1) von \(exercise.sets.count)")
                        .font(VelaFont.labelRegular)
                        .foregroundStyle(VelaColor.textSecondary)
                    HStack(alignment: .firstTextBaseline) {
                        Text(exercise.name)
                            .font(VelaFont.titleL)
                            .tracking(VelaFont.tracking(forSize: 30))
                            .foregroundStyle(VelaColor.textPrimary)
                            .lineLimit(2)
                            .minimumScaleFactor(0.7)
                        Spacer(minLength: VelaSpace.s2)
                        Menu {
                            exerciseMenu(exercise, index: exerciseIndex, count: workout.exercises.count)
                        } label: {
                            VelaIcon(name: .more, size: 20)
                                .foregroundStyle(VelaColor.textSecondary)
                                .frame(width: 44, height: 44)
                                .contentShape(Rectangle())
                        }
                        .accessibilityLabel("Optionen für \(exercise.name)")
                    }
                    Text(lastText(exercise.name))
                        .font(VelaFont.bodyM)
                        .foregroundStyle(VelaColor.textSecondary)
                }
                setTable(workout, index: exerciseIndex, exercise: exercise, currentSet: setIndex)
            }
        } else {
            VStack(alignment: .leading, spacing: VelaSpace.s2) {
                Text(workout.exercises.isEmpty ? "Los geht’s" : "Geschafft")
                    .font(VelaFont.labelRegular)
                    .foregroundStyle(VelaColor.textSecondary)
                Text(workout.exercises.isEmpty ? "Füge deine erste Übung hinzu." : "Alle Sätze erledigt.")
                    .font(VelaFont.titleL)
                    .foregroundStyle(VelaColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func lastText(_ name: String) -> String {
        guard let last = store.lastSnapshot(forExercise: name) else { return "Noch keine Referenz" }
        return "Letztes Mal \(last.sets) × \(last.reps) · " + (last.kg > 0 ? "\(TrainingMath.kgText(last.kg)) kg" : "Körpergewicht")
    }

    /// Satz-Tabelle: Kopf (Satz · kg · Wdh.), erledigte Sätze mit Haken (antippen = rückgängig), der aktuelle Satz
    /// umrandet mit Steppern, kommende Sätze mit Vorschlag (antippen = Wert eingeben), darunter „+ Satz“.
    private func setTable(_ workout: ActiveWorkout, index: Int, exercise: WorkoutExerciseInput, currentSet: Int?) -> some View {
        let reference = store.referenceSnapshot(forExercise: exercise.name)
        return VStack(spacing: 0) {
            HStack(spacing: VelaSpace.s3) {
                Text("Satz").frame(width: 36, alignment: .leading)
                Text("kg").frame(maxWidth: .infinity, alignment: .leading)
                Text("Wdh.").frame(maxWidth: .infinity, alignment: .leading)
                Color.clear.frame(width: 44, height: 1)
            }
            .font(VelaFont.labelRegular)
            .foregroundStyle(VelaColor.textTertiary)
            .padding(.horizontal, VelaSpace.s4)
            .padding(.bottom, VelaSpace.s2)
            .accessibilityHidden(true)
            ForEach(Array(exercise.sets.enumerated()), id: \.element.id) { setIndex, set in
                if setIndex == currentSet {
                    currentSetRow(exercise: index, set: setIndex, entry: set, reference: reference)
                        .id(cardKey)
                        .transition(.opacity)
                } else {
                    plainSetRow(exercise: index, set: setIndex, entry: set, reference: reference)
                }
            }
            Button {
                controller.update { current in
                    guard current.exercises.indices.contains(index) else { return }
                    current.exercises[index].sets.append(WorkoutSetInput())
                }
            } label: {
                HStack(spacing: VelaSpace.s2) {
                    VelaIcon(name: .add, size: 16)
                    Text("Satz")
                }
                .font(VelaFont.bodyM)
                .foregroundStyle(VelaColor.textSecondary)
                .frame(maxWidth: .infinity, minHeight: VelaLayout.hitTarget, alignment: .leading)
                .padding(.horizontal, VelaSpace.s4)
                .contentShape(Rectangle())
            }
            .buttonStyle(VelaPlainPressStyle())
            .accessibilityLabel("Satz hinzufügen zu \(exercise.name)")
        }
    }

    private func plainSetRow(exercise: Int, set: Int, entry: WorkoutSetInput, reference: ExerciseSnapshot?) -> some View {
        let kgText = entry.kgText.isEmpty ? (reference.map { TrainingMath.kgText($0.kg) } ?? "–") : entry.kgText
        let repsText = entry.repsText.isEmpty ? (reference.map { "\($0.reps)" } ?? "–") : entry.repsText
        let valueColor = entry.isDone ? VelaColor.textSecondary : VelaColor.textTertiary
        return HStack(spacing: VelaSpace.s3) {
            Text("\(set + 1)")
                .font(VelaFont.bodyL)
                .foregroundStyle(VelaColor.textSecondary)
                .frame(width: 36, alignment: .leading)
            Button {
                editText = entry.kgText
                editing = EditTarget(exercise: exercise, set: set, isWeight: true)
            } label: {
                Text(kgText)
                    .font(VelaFont.bodyL)
                    .monospacedDigit()
                    .foregroundStyle(valueColor)
                    .frame(maxWidth: .infinity, minHeight: VelaLayout.hitTarget, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Satz \(set + 1), \(kgText) Kilogramm")
            Button {
                editText = entry.repsText
                editing = EditTarget(exercise: exercise, set: set, isWeight: false)
            } label: {
                Text(repsText)
                    .font(VelaFont.bodyL)
                    .monospacedDigit()
                    .foregroundStyle(valueColor)
                    .frame(maxWidth: .infinity, minHeight: VelaLayout.hitTarget, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(repsText) Wiederholungen")
            Button {
                if entry.isDone {
                    controller.undoSet(exercise: exercise, set: set)
                } else {
                    finishSet(exercise: exercise, set: set)
                }
            } label: {
                ZStack {
                    if entry.isDone {
                        VelaIcon(name: .check, size: 18)
                            .foregroundStyle(VelaColor.textSecondary)
                            .transition(.scale.combined(with: .opacity))
                    } else {
                        Circle()
                            .strokeBorder(VelaColor.borderStrong, lineWidth: 1)
                            .frame(width: 24, height: 24)
                    }
                }
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(entry.isDone ? "Satz \(set + 1) erledigt – rückgängig" : "Satz \(set + 1) abhaken")
        }
        .padding(.horizontal, VelaSpace.s4)
        .frame(minHeight: 52)
    }

    private func currentSetRow(exercise: Int, set: Int, entry: WorkoutSetInput, reference: ExerciseSnapshot?) -> some View {
        let kg = entry.kg ?? reference?.kg ?? 0
        let reps = entry.reps ?? reference?.reps ?? 10
        let bodyweight = (reference?.kg ?? 0) == 0 && (entry.kg ?? 0) == 0
        return HStack(spacing: VelaSpace.s3) {
            Text("\(set + 1)")
                .font(VelaFont.titleS)
                .foregroundStyle(VelaColor.textPrimary)
                .frame(width: 24, alignment: .leading)
            stepperBox(value: TrainingMath.kgText(kg), label: bodyweight ? "Zusatz kg" : "kg", glow: recordGlow,
                       change: { delta in setNumber(exercise: exercise, set: set, weight: true, value: max(0, kg + Double(delta) * 2.5)) },
                       edit: {
                           editText = entry.kgText.isEmpty ? TrainingMath.kgText(kg) : entry.kgText
                           editing = EditTarget(exercise: exercise, set: set, isWeight: true)
                       })
            stepperBox(value: "\(reps)", label: "Wdh.", glow: false,
                       change: { delta in setNumber(exercise: exercise, set: set, weight: false, value: Double(max(0, reps + delta))) },
                       edit: {
                           editText = entry.repsText.isEmpty ? "\(reps)" : entry.repsText
                           editing = EditTarget(exercise: exercise, set: set, isWeight: false)
                       })
        }
        .padding(VelaSpace.s3)
        .background(VelaColor.bgSurface, in: RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous).strokeBorder(VelaColor.textPrimary, lineWidth: 1.5))
        .padding(.vertical, VelaSpace.s1)
    }

    /// − Wert + (Wert antippen = eingeben); Rekord leuchtet kurz in Tide.
    private func stepperBox(value: String, label: String, glow: Bool, change: @escaping (Int) -> Void, edit: @escaping () -> Void) -> some View {
        HStack(spacing: 0) {
            RepeatStepButton(icon: .minus) { change(-1) }
            Button(action: edit) {
                Text(value)
                    .font(VelaFont.displayS)
                    .monospacedDigit()
                    .foregroundStyle(glow ? VelaColor.stateHighText : VelaColor.textPrimary)
                    .rollingNumber(value)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .frame(maxWidth: .infinity, minHeight: 56)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(label) \(value), antippen zum Eingeben")
            RepeatStepButton(icon: .add) { change(1) }
        }
        .background(VelaColor.bgRaised, in: RoundedRectangle(cornerRadius: VelaRadius.md, style: .continuous))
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
        withAnimation(VelaMotion.standard) { cardKey = UUID() }
        guard isRecord else { return }
        withAnimation(.easeOut(duration: VelaMotion.base)) { recordGlow = true }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(1400))
            withAnimation(.easeOut(duration: VelaMotion.slow)) { recordGlow = false }
        }
    }

    // MARK: Puls

    private static let groupedNumber: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.numberStyle = .decimal
        formatter.maximumFractionDigits = 0
        return formatter
    }()

    /// Puls-Zeile: Herz, Wert, Spitze des letzten Satzes; darunter Verlauf mit den Sätzen als Felder, Volumen und kcal.
    private func heartRow(_ workout: ActiveWorkout, now: Date) -> some View {
        let bpm = controller.heartRate.currentBPM(now: now)
        let zone = bpm.flatMap { TrainingMath.zoneIndex(bpm: Double($0), maxHeartRate: controller.maxHeartRate) }
        let spans = workout.exercises.flatMap(\.sets).compactMap { set -> (start: Date, end: Date)? in
            guard set.isDone, let start = set.startedAt, let end = set.completedAt else { return nil }
            return (start: start, end: end)
        }
        let kcal = TrainingMath.calories(workout.heartRate, weightKg: controller.weightKg ?? 75, age: Double(controller.profile.age ?? 30), sex: controller.profile.biologicalSex)
        let volume = Self.groupedNumber.string(from: NSNumber(value: workout.volume)) ?? "0"
        return VStack(alignment: .leading, spacing: VelaSpace.s3) {
            HStack(alignment: .firstTextBaseline, spacing: VelaSpace.s3) {
                HeartBeatIcon(bpm: bpm, size: 20)
                HStack(alignment: .firstTextBaseline, spacing: VelaSpace.s1) {
                    Text(bpm.map(String.init) ?? "– –")
                        .font(VelaFont.displayS)
                        .monospacedDigit()
                        .foregroundStyle(VelaColor.textPrimary)
                        .rollingNumber(bpm)
                    Text(zone.map { "bpm · Zone \($0 + 1)" } ?? "bpm")
                        .font(VelaFont.bodyM)
                        .foregroundStyle(VelaColor.textSecondary)
                }
                Spacer(minLength: VelaSpace.s1)
                if let peak = workout.lastSetPeak {
                    Text("Spitze letzter Satz \(peak)")
                        .font(VelaFont.labelRegular)
                        .monospacedDigit()
                        .foregroundStyle(VelaColor.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
            }
            if !workout.heartRate.isEmpty {
                HeartRateLine(points: workout.heartRate, spans: spans, now: now)
                    .frame(height: 48)
            }
            Text(heartHint(workout) + " · Volumen \(volume) kg · \(Int(kcal.rounded())) kcal")
                .font(VelaFont.caption)
                .monospacedDigit()
                .foregroundStyle(VelaColor.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(VelaSpace.s4)
        .velaSurface()
        .contentShape(Rectangle())
        .onTapGesture { if bpm == nil { showingHeartRate = true } }
    }

    /// "Felder = deine Sätze · Puls fällt in Pausen im Schnitt um 24 bpm".
    private func heartHint(_ workout: ActiveWorkout) -> String {
        if workout.heartRate.isEmpty { return "Kein Puls verbunden – tippen zum Verbinden" }
        let drops = workout.exercises.flatMap(\.sets).compactMap { set -> Int? in
            guard let peak = set.peak, let end = set.completedAt else { return nil }
            let low = workout.heartRate.filter { $0.t > end && $0.t <= end.addingTimeInterval(90) }.map(\.bpm).min()
            return low.map { peak - $0 }
        }
        guard !drops.isEmpty else { return "Felder = deine Sätze" }
        return "Puls fällt in Pausen im Schnitt um \(drops.reduce(0, +) / drops.count) bpm"
    }

    // MARK: Übrige Übungen

    @ViewBuilder
    private func otherExercises(_ workout: ActiveWorkout) -> some View {
        let others: [Int] = workout.exercises.indices.filter { index in
            index != workout.currentExercise || workout.currentSetIndex == nil
        }
        VStack(alignment: .leading, spacing: VelaSpace.s2) {
            VelaSectionTitle(title: "Übungen", trailing: "+ Übung", trailingAction: { showingPicker = true })
            if !others.isEmpty {
                VStack(spacing: 0) {
                    ForEach(Array(others.enumerated()), id: \.element) { position, index in
                        if position > 0 { VelaListDivider() }
                        exerciseRow(workout, index: index, exercise: workout.exercises[index])
                    }
                }
                .velaSurface()
            }
        }
    }

    @ViewBuilder
    private func exerciseRow(_ workout: ActiveWorkout, index: Int, exercise: WorkoutExerciseInput) -> some View {
        let isDone = !exercise.sets.isEmpty && exercise.sets.allSatisfy(\.isDone)
        if isDone && expanded.contains(exercise.id) {
            VStack(alignment: .leading, spacing: VelaSpace.s2) {
                Button { withAnimation(VelaMotion.standard) { _ = expanded.remove(exercise.id) } } label: {
                    exerciseLine(name: exercise.name, detail: doneSummary(exercise), done: true, chevron: .arrowUp)
                }
                .buttonStyle(VelaRowButtonStyle())
                setTable(workout, index: index, exercise: exercise, currentSet: nil)
                    .padding(.bottom, VelaSpace.s2)
            }
        } else if isDone {
            Button { withAnimation(VelaMotion.standard) { _ = expanded.insert(exercise.id) } } label: {
                exerciseLine(name: exercise.name, detail: doneSummary(exercise), done: true, chevron: .arrowDown)
            }
            .buttonStyle(VelaRowButtonStyle())
            .contextMenu { exerciseMenu(exercise, index: index, count: workout.exercises.count) }
        } else {
            Button { controller.makeCurrent(index) } label: {
                exerciseLine(name: exercise.name, detail: plannedSummary(exercise), done: false, chevron: .chevronRight)
            }
            .buttonStyle(VelaRowButtonStyle())
            .contextMenu { exerciseMenu(exercise, index: index, count: workout.exercises.count) }
            .accessibilityHint("Als Nächstes machen")
        }
    }

    private func exerciseLine(name: String, detail: String, done: Bool, chevron: VelaIconName) -> some View {
        HStack(spacing: VelaSpace.s3) {
            Group {
                if done {
                    VelaIcon(name: .check, size: 16).foregroundStyle(VelaColor.textInverse)
                        .frame(width: 28, height: 28)
                        .background(VelaColor.actionPrimary, in: Circle())
                } else {
                    Circle().strokeBorder(VelaColor.borderStrong, lineWidth: 1).frame(width: 28, height: 28)
                }
            }
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(name)
                    .font(VelaFont.bodyL)
                    .foregroundStyle(VelaColor.textPrimary)
                    .lineLimit(1)
                Text(detail)
                    .font(VelaFont.caption)
                    .foregroundStyle(VelaColor.textSecondary)
                    .lineLimit(1)
            }
            Spacer(minLength: VelaSpace.s2)
            VelaIcon(name: chevron, size: 14)
                .foregroundStyle(VelaColor.textTertiary)
        }
        .padding(.horizontal, VelaSpace.s4)
        .frame(minHeight: 60)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func exerciseMenu(_ exercise: WorkoutExerciseInput, index: Int, count: Int) -> some View {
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

    // MARK: Unten angedockt

    @ViewBuilder
    private func dock(_ workout: ActiveWorkout) -> some View {
        if let restEnd = workout.restEnd {
            restBar(workout, end: restEnd)
                .transition(.move(edge: .bottom).combined(with: .opacity))
        } else {
            VStack(spacing: VelaSpace.s3) {
                if restEndedPulse {
                    restEndedBar.transition(.opacity)
                }
                let exerciseIndex = workout.currentExercise
                if workout.exercises.indices.contains(exerciseIndex), let setIndex = workout.currentSetIndex {
                    let name = workout.exercises[exerciseIndex].name
                    Button {
                        finishSet(exercise: exerciseIndex, set: setIndex)
                    } label: {
                        HStack(spacing: VelaSpace.s2) {
                            VelaIcon(name: .check, size: 16)
                            Text("Satz fertig · Pause \(TrainingMath.clock(Double(controller.restSeconds(for: name))))")
                                .monospacedDigit()
                        }
                    }
                    .buttonStyle(VelaButtonStyle(.primary, fullWidth: true))
                    HStack(spacing: VelaSpace.s3) {
                        Button {
                            controller.update { current in
                                guard current.exercises.indices.contains(exerciseIndex) else { return }
                                current.exercises[exerciseIndex].sets.append(WorkoutSetInput())
                            }
                        } label: {
                            Text("+ Satz")
                        }
                        .buttonStyle(VelaButtonStyle(.secondary, size: .medium, fullWidth: true))
                        Button("+ Übung") { showingPicker = true }
                            .buttonStyle(VelaButtonStyle(.secondary, size: .medium, fullWidth: true))
                        endButton(workout)
                    }
                } else {
                    Button("Übung hinzufügen") { showingPicker = true }
                        .buttonStyle(VelaButtonStyle(workout.exercises.isEmpty ? .primary : .secondary, fullWidth: true))
                    if !workout.exercises.isEmpty {
                        Button("Training beenden") { controller.finish() }
                            .buttonStyle(VelaButtonStyle(.primary, fullWidth: true))
                    } else {
                        Button("Abbrechen") { confirmEnd = true }
                            .buttonStyle(VelaButtonStyle(.tertiary, size: .medium, fullWidth: true))
                    }
                }
            }
        }
    }

    private func endButton(_ workout: ActiveWorkout) -> some View {
        VelaIconButton(icon: .stop, label: "Training beenden") {
            if workout.doneSetCount == 0 { confirmEnd = true } else { controller.finish() }
        }
    }

    private func restBar(_ workout: ActiveWorkout, end: Date) -> some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let remaining = max(0, end.timeIntervalSince(context.date))
            let total = Double(max(workout.restTotal, 1))
            let bpm = controller.heartRate.currentBPM(now: context.date)
            VStack(alignment: .leading, spacing: VelaSpace.s3) {
                HStack(alignment: .firstTextBaseline, spacing: VelaSpace.s3) {
                    Text("Pause")
                        .font(VelaFont.bodyL)
                        .foregroundStyle(VelaColor.textSecondary)
                    Text(TrainingMath.clock(remaining))
                        .font(VelaFont.displayM)
                        .monospacedDigit()
                        .foregroundStyle(VelaColor.textPrimary)
                        .contentTransition(.numericText())
                    Spacer(minLength: VelaSpace.s1)
                    restHeartText(peak: workout.lastSetPeak, bpm: bpm)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        Capsule().fill(VelaColor.bgPressed)
                        Capsule()
                            .fill(VelaColor.accentRecovery)
                            .frame(width: proxy.size.width * CGFloat(remaining / total))
                            .animation(.linear(duration: 1), value: remaining)
                    }
                }
                .frame(height: 4)
                HStack(spacing: VelaSpace.s3) {
                    Button("+30 s") { controller.addRest(30) }
                        .buttonStyle(VelaButtonStyle(.secondary, size: .medium, fullWidth: true))
                    Button("Überspringen") { controller.skipRest() }
                        .buttonStyle(VelaButtonStyle(.secondary, size: .medium, fullWidth: true))
                    endButton(workout)
                }
            }
            .padding(VelaSpace.s4)
            .velaSurface()
        }
    }

    @ViewBuilder
    private func restHeartText(peak: Int?, bpm: Int?) -> some View {
        if let bpm {
            let recovered = TrainingMath.isRecovered(current: bpm, peak: peak, maxHeartRate: controller.maxHeartRate)
            Text((peak.map { "Puls \($0) → " } ?? "Puls ") + "\(bpm)" + (recovered ? " · ✓ erholt" : " · erholt sich …"))
                .font(VelaFont.labelRegular)
                .monospacedDigit()
                .foregroundStyle(recovered ? VelaColor.stateHighText : VelaColor.textSecondary)
        } else {
            Text("bis zum nächsten Satz")
                .font(VelaFont.labelRegular)
                .foregroundStyle(VelaColor.textSecondary)
        }
    }

    private var restEndedBar: some View {
        HStack(spacing: VelaSpace.s2) {
            VelaIcon(name: .timer, size: 18).foregroundStyle(VelaColor.stateHighText)
            Text("Pause vorbei – nächster Satz")
                .font(VelaFont.titleS)
                .foregroundStyle(VelaColor.textPrimary)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 52)
        .background(VelaColor.stateHighTint, in: RoundedRectangle(cornerRadius: VelaRadius.lg, style: .continuous))
        .phaseAnimator([1.0, 1.03, 1.0], trigger: restEndedPulse) { content, scale in
            content.scaleEffect(scale)
        }
    }
}

/// ± mit Wiederholung beim langen Drücken.
private struct RepeatStepButton: View {
    let icon: VelaIconName
    let action: () -> Void
    @State private var repeatTask: Task<Void, Never>?
    @State private var pressed = false

    var body: some View {
        VelaIcon(name: icon, size: 18)
            .foregroundStyle(VelaColor.textPrimary)
            .frame(width: 44, height: 56)
            .opacity(pressed ? 0.6 : 1)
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
            .accessibilityLabel(icon == .add ? "Mehr" : "Weniger")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { action() }
    }
}
