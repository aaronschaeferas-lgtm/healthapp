import SwiftUI

/// Nachtgold · Kraft-Live (OLED-Schwarz, mit Sperre und Halten zum Beenden wie Cardio): Kopf mit Vorlage, Zeit und Sätzen, Übungs-Segmente, aktuelle Übung groß mit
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
            Color.black.ignoresSafeArea()
            VStack(spacing: 0) {
                header(workout)
                    .padding(.horizontal, NGLayout.margin)
                    .padding(.top, 8)
                exerciseSegments(workout)
                    .padding(.horizontal, NGLayout.margin)
                    .padding(.top, NGSpace.s)
                ScrollView {
                    VStack(alignment: .leading, spacing: NGSpace.m) {
                        if controller.heartRateLost || controller.restoredNotice { notices }
                        currentBlock(workout)
                        TimelineView(.periodic(from: workout.startedAt, by: 2)) { context in
                            heartRow(workout, now: context.date)
                        }
                        otherExercises(workout)
                    }
                    .padding(.horizontal, NGLayout.margin)
                    .padding(.top, NGSpace.m)
                    .padding(.bottom, NGSpace.xl)
                }
                .scrollIndicators(.hidden)
                .scrollDismissesKeyboard(.interactively)
            }
            if controller.locked { LockedOverlay { controller.locked = false } }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            dock(workout)
                .padding(.horizontal, NGLayout.margin)
                .padding(.top, NGSpace.s)
                .padding(.bottom, NGSpace.xs)
                .background(
                    LinearGradient(colors: [Color.black.opacity(0), Color.black], startPoint: .top, endPoint: .center)
                        .ignoresSafeArea()
                )
                .opacity(controller.locked ? 0 : 1)
                .allowsHitTesting(!controller.locked)
        }
        .animation(NGMotion.luxe(0.32), value: workout.restEnd)
        .animation(NGMotion.luxe(0.32), value: controller.locked)
        .onChange(of: workout.restEnd) { old, new in
            // Ende der Pause: Leiste pulsiert einmal.
            guard old != nil, new == nil else { return }
            withAnimation(NGMotion.luxe(0.32)) { restEndedPulse = true }
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(1400))
                withAnimation(NGMotion.luxe(0.32)) { restEndedPulse = false }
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

    /// Minimieren, Titel, „♥ 23:41 · 5 von 15 Sätzen“ (Herz im Takt), Sperre.
    private func header(_ workout: ActiveWorkout) -> some View {
        NGLiveHead(title: workout.title, onMinimize: { controller.minimize() }, onLock: { controller.locked = true }) {
            TimelineView(.periodic(from: workout.startedAt, by: 1)) { context in
                NGLiveStatus(text: "\(TrainingMath.clock(workout.activeTime(at: context.date))) · \(workout.doneSetCount) von \(workout.totalSetCount) Sätzen",
                             beatBPM: controller.heartRate.currentBPM(now: context.date))
            }
        }
    }

    private var notices: some View {
        HStack(spacing: NGSpace.xs) {
            if controller.heartRateLost {
                NGSensorPill(kind: .heartRate, status: .lost) { showingHeartRate = true }
            }
            if controller.restoredNotice {
                Button { controller.restoredNotice = false } label: {
                    HStack(spacing: 6) {
                        NGIcon(name: .repeat, size: 14)
                        Text("Training wiederhergestellt")
                            .ngFont(.callout)
                    }
                    .foregroundStyle(NGColor.jadeLight)
                    .padding(.horizontal, 14)
                    .frame(height: 34)
                    .background(Capsule(style: .continuous).fill(NGColor.jade.opacity(0.18)))
                }
                .buttonStyle(.ngGlass)
                .task {
                    try? await Task.sleep(for: .seconds(5))
                    withAnimation { controller.restoredNotice = false }
                }
            }
        }
    }

    /// Ein Segment je Übung: erledigt hell, aktuelle anteilig Kupfer, Rest leer.
    private func exerciseSegments(_ workout: ActiveWorkout) -> some View {
        HStack(spacing: 6) {
            ForEach(Array(workout.exercises.enumerated()), id: \.element.id) { index, exercise in
                let done = exercise.sets.filter(\.isDone).count
                let total = max(exercise.sets.count, 1)
                let finished = !exercise.sets.isEmpty && done == exercise.sets.count
                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        Capsule().fill(finished ? NGColor.ink : NGColor.fillStrong)
                        if !finished && index == workout.currentExercise {
                            Capsule()
                                .fill(NGColor.copper)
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
            VStack(alignment: .leading, spacing: NGSpace.m) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("Übung \(exerciseIndex + 1) von \(workout.exercises.count) · Satz \(setIndex + 1) von \(exercise.sets.count)")
                            .ngFont(.meta)
                            .foregroundStyle(NGColor.inkSoft)
                        Spacer(minLength: NGSpace.xs)
                        Menu {
                            exerciseMenu(exercise, index: exerciseIndex, count: workout.exercises.count)
                        } label: {
                            NGIcon(name: .dots, size: 18)
                                .foregroundStyle(NGColor.inkSoft)
                                .frame(width: 44, height: 32)
                                .contentShape(Rectangle())
                        }
                        .accessibilityLabel("Optionen für \(exercise.name)")
                    }
                    Text(exercise.name)
                        .ngFont(.title)
                        .foregroundStyle(NGColor.ink)
                        .lineLimit(2)
                        .minimumScaleFactor(0.7)
                    Text(lastText(exercise.name))
                        .ngFont(.meta)
                        .foregroundStyle(NGColor.inkMuted)
                }
                setTable(workout, index: exerciseIndex, exercise: exercise, currentSet: setIndex)
            }
            .padding(NGSpace.l)
            .ngLiveCard()
        } else {
            VStack(alignment: .leading, spacing: 6) {
                Text(workout.exercises.isEmpty ? "Los geht’s" : "Geschafft")
                    .ngFont(.meta)
                    .foregroundStyle(NGColor.inkSoft)
                Text(workout.exercises.isEmpty ? "Füge deine erste Übung hinzu." : "Alle Sätze erledigt.")
                    .ngFont(.title)
                    .foregroundStyle(NGColor.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(NGSpace.l)
            .ngLiveCard()
        }
    }

    private func lastText(_ name: String) -> String {
        guard let last = store.lastSnapshot(forExercise: name) else { return "Noch keine Referenz" }
        return "Letztes Mal \(last.sets) × \(last.reps) · " + (last.kg > 0 ? "\(TrainingMath.kgText(last.kg)) kg" : "Eigengewicht")
    }

    /// Satz-Tabelle: Kopf (Satz · kg · Wdh.), erledigte Sätze mit Haken (antippen = rückgängig), der aktuelle Satz mit
    /// Steppern (Halten wiederholt), kommende grau (antippen = Wert eingeben), darunter „+ Satz“.
    private func setTable(_ workout: ActiveWorkout, index: Int, exercise: WorkoutExerciseInput, currentSet: Int?) -> some View {
        let reference = store.referenceSnapshot(forExercise: exercise.name)
        return VStack(spacing: 0) {
            HStack(spacing: NGSpace.s) {
                Text("Satz").frame(width: 36, alignment: .leading)
                Text("kg").frame(maxWidth: .infinity)
                Text("Wdh.").frame(maxWidth: .infinity)
            }
            .ngFont(.meta)
            .foregroundStyle(NGColor.inkMuted)
            .padding(.horizontal, 14)
            .padding(.bottom, 6)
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
            HStack {
                NGTextButton("Satz", icon: .plus) {
                    controller.update { current in
                        guard current.exercises.indices.contains(index) else { return }
                        current.exercises[index].sets.append(WorkoutSetInput())
                    }
                }
                .accessibilityLabel("Satz hinzufügen zu \(exercise.name)")
                Spacer()
            }
            .padding(.horizontal, 14)
        }
    }

    private func plainSetRow(exercise: Int, set: Int, entry: WorkoutSetInput, reference: ExerciseSnapshot?) -> some View {
        let kgText = entry.kgText.isEmpty ? (reference.map { TrainingMath.kgText($0.kg) } ?? "–") : entry.kgText
        let repsText = entry.repsText.isEmpty ? (reference.map { "\($0.reps)" } ?? "–") : entry.repsText
        let valueColor = entry.isDone ? NGColor.ink : NGColor.inkMuted
        return HStack(spacing: NGSpace.s) {
            Button {
                if entry.isDone {
                    controller.undoSet(exercise: exercise, set: set)
                } else {
                    finishSet(exercise: exercise, set: set)
                }
            } label: {
                ZStack {
                    if entry.isDone {
                        NGIcon(name: .check, size: 16, strokeWidth: 2.4)
                            .foregroundStyle(NGColor.jadeLight)
                            .transition(.scale.combined(with: .opacity))
                    } else {
                        Text("\(set + 1)")
                            .font(NGFont.fixed(17, weight: 400))
                            .foregroundStyle(NGColor.inkMuted)
                    }
                }
                .frame(width: 36, height: 44, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(entry.isDone ? "Satz \(set + 1) erledigt – rückgängig" : "Satz \(set + 1) abhaken")
            Button {
                editText = entry.kgText
                editing = EditTarget(exercise: exercise, set: set, isWeight: true)
            } label: {
                Text(kgText)
                    .font(NGFont.fixed(18, weight: 400))
                    .foregroundStyle(valueColor)
                    .frame(maxWidth: .infinity, minHeight: NGLayout.hitTarget)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Satz \(set + 1), \(kgText) Kilogramm")
            Button {
                editText = entry.repsText
                editing = EditTarget(exercise: exercise, set: set, isWeight: false)
            } label: {
                Text(repsText)
                    .font(NGFont.fixed(18, weight: 400))
                    .foregroundStyle(valueColor)
                    .frame(maxWidth: .infinity, minHeight: NGLayout.hitTarget)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(repsText) Wiederholungen")
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 48)
    }

    private func currentSetRow(exercise: Int, set: Int, entry: WorkoutSetInput, reference: ExerciseSnapshot?) -> some View {
        let kg = entry.kg ?? reference?.kg ?? 0
        let reps = entry.reps ?? reference?.reps ?? 10
        let bodyweight = (reference?.kg ?? 0) == 0 && (entry.kg ?? 0) == 0
        return HStack(spacing: NGSpace.xs) {
            Text("\(set + 1)")
                .font(NGFont.fixed(17, weight: 600))
                .foregroundStyle(NGColor.ink)
                .frame(width: 22, alignment: .leading)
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
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(NGColor.fillSoft))
        .padding(.vertical, 2)
    }

    /// − Wert + (Wert antippen = eingeben); ein neuer Bestwert leuchtet kurz in Gold.
    private func stepperBox(value: String, label: String, glow: Bool, change: @escaping (Int) -> Void, edit: @escaping () -> Void) -> some View {
        HStack(spacing: 4) {
            RepeatStepButton(icon: .minus) { change(-1) }
            Button(action: edit) {
                Text(value)
                    .font(NGFont.fixed(20, weight: 600))
                    .foregroundStyle(glow ? NGColor.goldLight : NGColor.ink)
                    .shadow(color: glow ? NGColor.gold.opacity(0.7) : .clear, radius: 8)
                    .contentTransition(.numericText())
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(label) \(value), antippen zum Eingeben")
            RepeatStepButton(icon: .plus) { change(1) }
        }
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
        withAnimation(NGMotion.luxe(0.32)) { cardKey = UUID() }
        guard isRecord else { return }
        Feedback.play(.success)
        withAnimation(.easeOut(duration: 0.3)) { recordGlow = true }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(1400))
            withAnimation(.easeOut(duration: 0.6)) { recordGlow = false }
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
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: NGSpace.s) {
                HeartBeatIcon(bpm: bpm, size: 20)
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(bpm.map(String.init) ?? "– –")
                        .font(NGFont.fixed(40, weight: 300))
                        .foregroundStyle(NGColor.ink)
                        .contentTransition(.numericText())
                    Text("bpm")
                        .font(NGFont.fixed(20, weight: 300))
                        .foregroundStyle(NGColor.inkSoft)
                    if let zone {
                        Text("Zone \(zone + 1) · \(TrainingStyle.zoneNames[zone])")
                            .ngFont(.callout)
                            .foregroundStyle(NGColor.ink)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                }
                Spacer(minLength: 4)
            }
            if let peak = workout.lastSetPeak {
                Text("Spitze letzter Satz \(peak)")
                    .ngFont(.meta)
                    .foregroundStyle(NGColor.inkSoft)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            if !workout.heartRate.isEmpty {
                HeartRateLine(points: workout.heartRate, spans: spans, now: now)
                    .frame(height: 48)
            }
            Text(heartHint(workout) + " · Volumen \(volume) kg · \(Int(kcal.rounded())) kcal")
                .ngFont(.meta)
                .foregroundStyle(NGColor.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(NGSpace.l)
        .ngLiveCard()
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

    /// Übungsliste: Nummer im Kreis (erledigt Haken, aktuelle Kupfer), Zusammenfassung bzw. „geplant 3 × 8 · 40 kg“,
    /// Bestwert als goldenes Etikett, ⋯-Menü; darunter „+ Übung“.
    private func otherExercises(_ workout: ActiveWorkout) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Übungen")
                .ngFont(.sectionTitle)
                .foregroundStyle(NGColor.ink)
                .accessibilityAddTraits(.isHeader)
                .padding(.bottom, 4)
            ForEach(Array(workout.exercises.enumerated()), id: \.element.id) { index, exercise in
                exerciseRow(workout, index: index, exercise: exercise)
                    .overlay(alignment: .top) { Rectangle().fill(NGColor.hairline).frame(height: 0.5) }
            }
            NGTextButton("Übung", icon: .plus) { showingPicker = true }
        }
        .padding(NGSpace.l)
        .ngLiveCard()
    }

    @ViewBuilder
    private func exerciseRow(_ workout: ActiveWorkout, index: Int, exercise: WorkoutExerciseInput) -> some View {
        let isDone = !exercise.sets.isEmpty && exercise.sets.allSatisfy(\.isDone)
        let isCurrent = index == workout.currentExercise && workout.currentSetIndex != nil
        let started = exercise.sets.contains(where: \.isDone)
        if isDone && expanded.contains(exercise.id) {
            VStack(alignment: .leading, spacing: 6) {
                Button { withAnimation(NGMotion.luxe(0.32)) { _ = expanded.remove(exercise.id) } } label: {
                    exerciseLine(exercise, number: index + 1, state: .done, detail: doneSummary(exercise))
                }
                .buttonStyle(.ngRow)
                setTable(workout, index: index, exercise: exercise, currentSet: nil)
                    .padding(.bottom, 6)
            }
        } else if isDone {
            HStack(spacing: 0) {
                Button { withAnimation(NGMotion.luxe(0.32)) { _ = expanded.insert(exercise.id) } } label: {
                    exerciseLine(exercise, number: index + 1, state: .done, detail: doneSummary(exercise))
                }
                .buttonStyle(.ngRow)
                menuButton(exercise, index: index, count: workout.exercises.count)
            }
        } else {
            HStack(spacing: 0) {
                Button { controller.makeCurrent(index) } label: {
                    exerciseLine(exercise, number: index + 1, state: isCurrent ? .current : .planned,
                                 detail: started ? progressSummary(exercise) : plannedSummary(exercise))
                }
                .buttonStyle(.ngRow)
                .accessibilityHint(isCurrent ? "" : "Als Nächstes machen")
                menuButton(exercise, index: index, count: workout.exercises.count)
            }
        }
    }

    private enum LineState { case done, current, planned }

    private func exerciseLine(_ exercise: WorkoutExerciseInput, number: Int, state: LineState, detail: String) -> some View {
        let record = state == .done && hasRecord(exercise)
        return HStack(spacing: NGSpace.s) {
            ZStack {
                switch state {
                case .done:
                    Circle().fill(NGColor.fillSoft)
                    NGIcon(name: .check, size: 13, strokeWidth: 2.4).foregroundStyle(NGColor.jadeLight)
                case .current:
                    Circle().fill(NGColor.copper)
                    Text("\(number)").font(NGFont.fixed(13, weight: 700)).foregroundStyle(NGColor.onGold)
                case .planned:
                    Circle().fill(NGColor.fillSoft)
                    Text("\(number)").font(NGFont.fixed(13, weight: 600)).foregroundStyle(NGColor.inkSoft)
                }
            }
            .frame(width: 26, height: 26)
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 8) {
                    Text(exercise.name)
                        .font(Font(NGFont.uiFont(size: 16, weight: 600, tabular: false)))
                        .foregroundStyle(NGColor.ink)
                        .lineLimit(1)
                    if record { NGBadge(text: "Bestwert", tone: .gold) }
                }
                Text(detail)
                    .ngFont(.meta)
                    .foregroundStyle(NGColor.inkMuted)
                    .lineLimit(1)
            }
            Spacer(minLength: NGSpace.xs)
        }
        .padding(.vertical, 12)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private func menuButton(_ exercise: WorkoutExerciseInput, index: Int, count: Int) -> some View {
        Menu {
            exerciseMenu(exercise, index: index, count: count)
        } label: {
            NGIcon(name: .dots, size: 18)
                .foregroundStyle(NGColor.inkMuted)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel("Optionen für \(exercise.name)")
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

    private func hasRecord(_ exercise: WorkoutExerciseInput) -> Bool {
        let done = exercise.sets.filter(\.isDone)
        guard let best = done.max(by: { ($0.kg ?? 0) < ($1.kg ?? 0) }) else { return false }
        return ActiveWorkoutController.isRecord(name: exercise.name, set: best, store: store)
    }

    private func doneSummary(_ exercise: WorkoutExerciseInput) -> String {
        let done = exercise.sets.filter(\.isDone)
        let top = done.compactMap(\.kg).max() ?? 0
        let sets = done.count == 1 ? "1 Satz" : "\(done.count) Sätze"
        return [sets, top > 0 ? "\(TrainingMath.kgText(top)) kg" : "Eigengewicht", "\(done.compactMap(\.reps).reduce(0, +)) Wdh."]
            .joined(separator: " · ")
    }

    private func progressSummary(_ exercise: WorkoutExerciseInput) -> String {
        let done = exercise.sets.filter(\.isDone)
        let top = done.compactMap(\.kg).max() ?? 0
        let sets = done.count == 1 ? "1 Satz" : "\(done.count) Sätze"
        return [sets, top > 0 ? "\(TrainingMath.kgText(top)) kg" : nil, "\(done.compactMap(\.reps).reduce(0, +)) Wdh."]
            .compactMap { $0 }.joined(separator: " · ")
    }

    private func plannedSummary(_ exercise: WorkoutExerciseInput) -> String {
        guard let reference = store.referenceSnapshot(forExercise: exercise.name) else {
            return exercise.sets.count == 1 ? "geplant 1 Satz" : "geplant \(exercise.sets.count) Sätze"
        }
        return "geplant \(exercise.sets.count) × \(reference.reps)" + (reference.kg > 0 ? " · \(TrainingMath.kgText(reference.kg)) kg" : "")
    }

    // MARK: Unten angedockt

    /// „Satz fertig · Pause 1:30“ in Gold, darunter „+ Satz“, „+ Übung“ und Halten zum Beenden; in der Pause die
    /// Pausen-Leiste.
    @ViewBuilder
    private func dock(_ workout: ActiveWorkout) -> some View {
        if let restEnd = workout.restEnd {
            restBar(workout, end: restEnd)
                .transition(.move(edge: .bottom).combined(with: .opacity))
        } else {
            VStack(spacing: NGSpace.s) {
                if restEndedPulse {
                    restEndedBar.transition(.opacity)
                }
                let exerciseIndex = workout.currentExercise
                if workout.exercises.indices.contains(exerciseIndex), let setIndex = workout.currentSetIndex {
                    let name = workout.exercises[exerciseIndex].name
                    NGGoldButton(title: "Satz fertig", icon: .check,
                                 sub: "Pause " + TrainingMath.clock(Double(controller.restSeconds(for: name)))) {
                        finishSet(exercise: exerciseIndex, set: setIndex)
                    }
                    HStack(spacing: NGSpace.xs) {
                        dockChip("Satz", icon: .plus) {
                            controller.update { current in
                                guard current.exercises.indices.contains(exerciseIndex) else { return }
                                current.exercises[exerciseIndex].sets.append(WorkoutSetInput())
                            }
                        }
                        dockChip("Übung", icon: .plus) { showingPicker = true }
                        Spacer(minLength: 0)
                        endButton(workout)
                    }
                } else {
                    if workout.exercises.isEmpty {
                        NGGoldButton(title: "Übung hinzufügen", icon: .plus) { showingPicker = true }
                        HStack {
                            NGTextButton("Abbrechen", role: .quiet) { confirmEnd = true }
                            Spacer()
                        }
                    } else {
                        HStack(spacing: NGSpace.xs) {
                            dockChip("Übung", icon: .plus) { showingPicker = true }
                            Spacer(minLength: 0)
                            endButton(workout)
                        }
                    }
                }
            }
        }
    }

    private func dockChip(_ title: String, icon: NGIconName, action: @escaping () -> Void) -> some View {
        Button {
            Feedback.ng(.veryLight)
            action()
        } label: {
            HStack(spacing: 6) {
                NGIcon(name: icon, size: 15, strokeWidth: 2.2)
                Text(title).ngFont(.callout)
            }
            .foregroundStyle(NGColor.ink)
            .padding(.horizontal, 16)
            .frame(height: 44)
            .ngGlassCapsule(interactive: true)
            .contentShape(Capsule())
        }
        .buttonStyle(.ngGlass)
    }

    /// Halten zum Beenden (ohne erledigten Satz mit Rückfrage).
    private func endButton(_ workout: ActiveWorkout) -> some View {
        NGHoldButton(accessibilityLabel: "Training beenden, gedrückt halten", size: 50) {
            if workout.doneSetCount == 0 { confirmEnd = true } else { controller.finish() }
        }
    }

    private func restBar(_ workout: ActiveWorkout, end: Date) -> some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let remaining = max(0, end.timeIntervalSince(context.date))
            let total = Double(max(workout.restTotal, 1))
            let bpm = controller.heartRate.currentBPM(now: context.date)
            VStack(alignment: .leading, spacing: NGSpace.s) {
                HStack(alignment: .firstTextBaseline, spacing: NGSpace.s) {
                    Text("Pause")
                        .ngFont(.callout)
                        .foregroundStyle(NGColor.inkSoft)
                    Text(TrainingMath.clock(remaining))
                        .font(NGFont.fixed(40, weight: 200))
                        .foregroundStyle(NGColor.ink)
                        .contentTransition(.numericText())
                    Spacer(minLength: 4)
                    restHeartText(peak: workout.lastSetPeak, bpm: bpm)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        Capsule().fill(NGColor.fillStrong)
                        Capsule()
                            .fill(NGColor.jade)
                            .frame(width: proxy.size.width * CGFloat(remaining / total))
                            .animation(.linear(duration: 1), value: remaining)
                    }
                }
                .frame(height: 6)
                HStack(spacing: NGSpace.xs) {
                    dockChip("30 s", icon: .plus) { controller.addRest(30) }
                    dockChip("Überspringen", icon: .arrow) { controller.skipRest() }
                    Spacer(minLength: 0)
                    endButton(workout)
                }
            }
            .padding(NGSpace.l)
            .ngLiveCard()
        }
    }

    @ViewBuilder
    private func restHeartText(peak: Int?, bpm: Int?) -> some View {
        if let bpm {
            let recovered = TrainingMath.isRecovered(current: bpm, peak: peak, maxHeartRate: controller.maxHeartRate)
            Text((peak.map { "Puls \($0) → " } ?? "Puls ") + "\(bpm)" + (recovered ? " · erholt" : " · erholt sich …"))
                .ngFont(.meta)
                .foregroundStyle(recovered ? NGColor.jadeLight : NGColor.inkSoft)
        } else {
            Text("bis zum nächsten Satz")
                .ngFont(.meta)
                .foregroundStyle(NGColor.inkSoft)
        }
    }

    private var restEndedBar: some View {
        HStack(spacing: NGSpace.xs) {
            NGIcon(name: .clock, size: 18).foregroundStyle(NGColor.jadeLight)
            Text("Pause vorbei – nächster Satz")
                .ngFont(.headline)
                .foregroundStyle(NGColor.ink)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 50)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(NGColor.jade.opacity(0.18)))
        .phaseAnimator([1.0, 1.03, 1.0], trigger: restEndedPulse) { content, scale in
            content.scaleEffect(scale)
        }
    }
}

/// ± als runder Knopf auf `fill`, mit Wiederholung beim langen Drücken.
private struct RepeatStepButton: View {
    let icon: NGIconName
    let action: () -> Void
    @State private var repeatTask: Task<Void, Never>?
    @State private var pressed = false

    var body: some View {
        NGIcon(name: icon, size: 16, strokeWidth: 2.2)
            .foregroundStyle(NGColor.ink)
            .frame(width: 34, height: 34)
            .background(Circle().fill(NGColor.fill))
            .frame(width: 40, height: 44)
            .scaleEffect(pressed ? 0.9 : 1)
            .opacity(pressed ? 0.7 : 1)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in
                        guard !pressed else { return }
                        pressed = true
                        action()
                        Feedback.ng(.veryLight)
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
            .accessibilityLabel(icon == .plus ? "Mehr" : "Weniger")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { action() }
    }
}
