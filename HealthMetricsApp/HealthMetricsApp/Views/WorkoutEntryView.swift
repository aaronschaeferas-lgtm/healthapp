import SwiftUI

/// Vollbild-Unterseite "Workout hinzufügen" (1:1 nach Referenzvorlage): Vorlagen-Schnellstart, Art-Auswahl
/// (Kraft/Laufen/Radfahren/Schwimmen/HIIT/Mobility/Gehen/Sonstiges), Name/Dauer, bei Cardio Distanz/Ø
/// Herzfrequenz, bei Krafttraining eine Übungsliste mit Sätzen (samt Pausentimer – siehe
/// `RestTimerActivityController`, übernommen aus dem früheren `WorkoutSheetView`), RPE-Skala, Notiz und
/// ein Schalter "Zählt zum Wochenziel".
///
/// Live-Modus (nur Krafttraining): "Training live starten" lässt die Trainingszeit mitlaufen, speichert zu
/// jedem abgehakten Satz die Uhrzeit, zeigt Dauer + Pause auf Sperrbildschirm/Dynamic Island
/// (`LiveWorkoutActivityController`) und sichert den Zwischenstand laufend (`LiveWorkoutDraft`), sodass
/// das Formular minimiert oder die App beendet werden kann. Beim Beenden wird die Einheit lokal
/// gespeichert und – sobald der Puls der Uhr vollständig vorliegt – als Krafttraining nach Apple Health
/// übertragen (`DashboardViewModel.exportPendingLiveWorkouts`).
///
/// Live-Cardio (Laufen/Rad/Schwimmen/Gehen/HIIT): Die Zeit läuft mit, der Puls kommt live über Bluetooth
/// (`HeartRateMonitor`, z.B. Fitbit Air mit "Herzfrequenz teilen" oder ein Brustgurt) und Ø-Puls/Dauer
/// werden beim Beenden übernommen. Nach Apple Health wird dabei nichts geschrieben – das Workout samt
/// Pulsverlauf kommt wie gewohnt von der Uhr/Google Health und wird der Einheit zugeordnet.
struct WorkoutEntryView: View {
    @ObservedObject var store: TrainingAvatarStore
    @ObservedObject var goalsStore: FitnessGoalsStore
    var initialTemplate: WorkoutTemplate?
    /// Für die Pulszonen im Live-Cardio-Modus.
    var maxHeartRate: Double

    @Environment(\.dismiss) private var dismiss
    /// Die Live-Puls-Karte beobachtet den Monitor selbst – das Formular muss nicht jede Sekunde neu rendern.
    private var heartRate: HeartRateMonitor { .shared }

    @State private var type: WorkoutType = .kraft
    @State private var name: String = ""
    @State private var durationText: String = ""
    @State private var exercises: [WorkoutExerciseInput] = []
    @State private var distanceText = ""
    @State private var avgHRText = ""
    @State private var rpe: Int = 5
    @State private var note = ""
    @State private var countsTowardGoal = true
    @State private var appliedTemplateID: UUID?
    @State private var showingExercisePicker = false
    /// Start des Live-Trainings, `nil` solange nicht live aufgezeichnet wird.
    @State private var liveStartedAt: Date?
    @State private var showingLiveExitDialog = false
    private var isLive: Bool { liveStartedAt != nil }

    @State private var restEndDate: Date?
    @State private var restExerciseName = ""
    @State private var restTotal = 0
    @State private var tickTrigger = 0
    private static let restSeconds = 90
    private let restTicker = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    private var restRemaining: Int {
        guard let restEndDate else { return 0 }
        return max(0, Int(restEndDate.timeIntervalSinceNow.rounded()))
    }

    init(store: TrainingAvatarStore, goalsStore: FitnessGoalsStore, initialTemplate: WorkoutTemplate? = nil,
         maxHeartRate: Double = UserProfile.default.estimatedMaxHeartRate()) {
        self.store = store
        self.goalsStore = goalsStore
        self.initialTemplate = initialTemplate
        self.maxHeartRate = maxHeartRate
    }

    private var trimmedName: String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? type.label : trimmed
    }

    private var goal: Int { goalsStore.targetWeeklyWorkouts }
    private var doneCount: Int { store.doneCount() }

    var body: some View {
        ZStack {
            ScreenGlow(style: .home)
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    header
                    if !isLive {
                        templateStarter
                        typePicker
                        if type.isStrength {
                            liveStartCard
                        } else if type.isCardio {
                            cardioLiveStartCard
                        }
                    }
                    if let liveStartedAt, type.isCardio {
                        LiveHeartRateCard(monitor: heartRate, startedAt: liveStartedAt, maxHeartRate: maxHeartRate)
                    }
                    detailsSection
                    if type.isStrength {
                        exercisesSection
                    }
                    rpeSection
                    noteSection
                    goalToggle

                    if restRemaining > 0 {
                        restTimerBar
                    }

                    Button {
                        save()
                    } label: {
                        Text(isLive ? "Training beenden & sichern" : "Workout sichern")
                            .font(AppPalette.font(16, .bold))
                            .foregroundStyle(AppPalette.bgApp)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 15)
                            .background(AppPalette.fillSuccess, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    }
                    .buttonStyle(PlayfulPressStyle())
                }
                .padding(20)
                .padding(.bottom, 24)
            }
        }
        .onAppear {
            if let draft = store.liveDraft {
                restoreLiveDraft(draft)
            } else if let initialTemplate {
                applyTemplate(initialTemplate)
            }
        }
        .onReceive(restTicker) { _ in
            guard let restEndDate else { return }
            if restEndDate.timeIntervalSinceNow <= 0 {
                self.restEndDate = nil
                endRestActivity()
            } else {
                tickTrigger += 1
            }
        }
        .onDisappear {
            // Ein laufendes Live-Training läuft minimiert weiter (Aktivität bleibt, Entwurf ist gesichert).
            if !isLive { RestTimerActivityController.shared.end() }
        }
        .onChange(of: exercises) { _, _ in persistLiveDraft() }
        .onChange(of: name) { _, _ in persistLiveDraft() }
        .onChange(of: rpe) { _, _ in persistLiveDraft() }
        .onChange(of: note) { _, _ in persistLiveDraft() }
        .onChange(of: countsTowardGoal) { _, _ in persistLiveDraft() }
        .onChange(of: distanceText) { _, _ in persistLiveDraft() }
        .confirmationDialog("Live-Training läuft", isPresented: $showingLiveExitDialog, titleVisibility: .visible) {
            Button("Im Hintergrund weiterlaufen lassen") { dismiss() }
            Button("Training verwerfen", role: .destructive) {
                store.clearLiveDraft()
                if type.isCardio { heartRate.disconnect() }
                LiveWorkoutActivityController.shared.endAll()
                dismiss()
            }
            Button("Zurück", role: .cancel) {}
        } message: {
            Text("Du kannst das Training jederzeit über „Training fortsetzen“ auf der Startseite wieder öffnen.")
        }
    }

    // MARK: - Live-Modus

    private var liveStartCard: some View {
        Button {
            startLive()
        } label: {
            HStack(spacing: 14) {
                Image(systemName: "record.circle")
                    .font(.system(size: 26, weight: .semibold))
                    .foregroundStyle(AppPalette.fillSuccess)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Training live starten")
                        .font(AppPalette.font(16, .bold))
                        .foregroundStyle(AppPalette.textPrimary)
                    Text("Zeit läuft mit, Sätze bekommen ihre Uhrzeit, Dauer und Pause auf dem Sperrbildschirm. Danach wird es mit Puls in Apple Health gespeichert.")
                        .font(AppPalette.font(12))
                        .foregroundStyle(AppPalette.textSecondary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .padding(16)
            .background(AppPalette.fillSuccess.opacity(0.1), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(AppPalette.fillSuccess.opacity(0.45), lineWidth: 1))
        }
        .buttonStyle(PlayfulPressStyle())
    }

    private var cardioLiveStartCard: some View {
        Button {
            startLive()
        } label: {
            HStack(spacing: 14) {
                Image(systemName: "heart.circle")
                    .font(.system(size: 26, weight: .semibold))
                    .foregroundStyle(AppPalette.accentCoral)
                VStack(alignment: .leading, spacing: 3) {
                    Text("\(type.shortLabel) live starten")
                        .font(AppPalette.font(16, .bold))
                        .foregroundStyle(AppPalette.textPrimary)
                    Text("Zeit läuft mit, dein Puls kommt live per Bluetooth – von der Fitbit Air („Herzfrequenz teilen“) oder einem Pulsgurt. Ø-Puls und Dauer werden danach übernommen.")
                        .font(AppPalette.font(12))
                        .foregroundStyle(AppPalette.textSecondary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .padding(16)
            .background(AppPalette.accentCoral.opacity(0.1), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(AppPalette.accentCoral.opacity(0.45), lineWidth: 1))
        }
        .buttonStyle(PlayfulPressStyle())
    }

    private func startLive() {
        let now = Date()
        if !type.isCardio { type = .kraft }
        liveStartedAt = now
        persistLiveDraft()
        LiveWorkoutActivityController.shared.start(workoutName: trimmedName, startDate: now)
        if type.isCardio {
            heartRate.resetSamples()
            heartRate.connect()
        }
    }

    private func restoreLiveDraft(_ draft: LiveWorkoutDraft) {
        type = draft.type ?? .kraft
        distanceText = draft.distanceText ?? ""
        name = draft.name
        exercises = draft.exercises
        rpe = draft.rpe
        note = draft.note
        countsTowardGoal = draft.countsTowardGoal
        appliedTemplateID = draft.templateID
        liveStartedAt = draft.startedAt
        LiveWorkoutActivityController.shared.start(workoutName: trimmedName, startDate: draft.startedAt)
        // Nach einem App-Neustart mitten im Lauf das bekannte Gerät wieder verbinden (ohne Dialog).
        if type.isCardio, heartRate.state == .idle, heartRate.hasSavedDevice {
            heartRate.connect()
        }
    }

    private func persistLiveDraft() {
        guard let liveStartedAt else { return }
        store.saveLiveDraft(LiveWorkoutDraft(
            startedAt: liveStartedAt, name: name, exercises: exercises, rpe: rpe, note: note,
            countsTowardGoal: countsTowardGoal, templateID: appliedTemplateID,
            type: type, distanceText: type.isCardio ? distanceText : nil
        ))
    }

    private func startRestActivity(exerciseName: String, endDate: Date) {
        if isLive {
            LiveWorkoutActivityController.shared.updateRest(endDate: endDate, exerciseName: exerciseName)
        } else {
            RestTimerActivityController.shared.start(categoryLabel: trimmedName, exerciseName: exerciseName, endDate: endDate)
        }
    }

    private func updateRestActivity(exerciseName: String, endDate: Date) {
        if isLive {
            LiveWorkoutActivityController.shared.updateRest(endDate: endDate, exerciseName: exerciseName)
        } else {
            RestTimerActivityController.shared.update(exerciseName: exerciseName, endDate: endDate)
        }
    }

    private func endRestActivity() {
        if isLive {
            LiveWorkoutActivityController.shared.updateRest(endDate: nil, exerciseName: nil)
        } else {
            RestTimerActivityController.shared.end()
        }
    }

    private func elapsedLabel(since start: Date, now: Date) -> String {
        let total = max(0, Int(now.timeIntervalSince(start)))
        let h = total / 3600, m = (total % 3600) / 60, sec = total % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, sec) : String(format: "%02d:%02d", m, sec)
    }

    private var header: some View {
        HStack {
            Button(isLive ? "Schließen" : "Abbrechen") {
                if isLive { showingLiveExitDialog = true } else { dismiss() }
            }
            .font(AppPalette.font(16))
            .foregroundStyle(AppPalette.textSecondary)
            Spacer()
            if let liveStartedAt {
                TimelineView(.periodic(from: liveStartedAt, by: 1)) { context in
                    HStack(spacing: 6) {
                        Circle().fill(AppPalette.accentRed).frame(width: 8, height: 8)
                        Text(elapsedLabel(since: liveStartedAt, now: context.date))
                            .font(AppPalette.font(17, .bold))
                            .monospacedDigit()
                            .foregroundStyle(AppPalette.textPrimary)
                    }
                }
            } else {
                Text("Workout hinzufügen")
                    .font(AppPalette.font(17, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
            }
            Spacer()
            Button(isLive ? "Beenden" : "Sichern") { save() }
                .font(AppPalette.font(16, .bold))
                .foregroundStyle(AppPalette.fillSuccess)
        }
    }

    private var templateStarter: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("AUS VORLAGE STARTEN")
                .font(AppPalette.font(11.5, .bold))
                .tracking(1)
                .foregroundStyle(AppPalette.textMuted)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(store.templates) { template in
                        Button { applyTemplate(template) } label: {
                            Text(template.name)
                                .font(AppPalette.font(13.5, .semibold))
                                .foregroundStyle(appliedTemplateID == template.id ? AppPalette.fillSuccess : AppPalette.textPrimary)
                                .padding(.horizontal, 15)
                                .padding(.vertical, 9)
                                .background(appliedTemplateID == template.id ? AppPalette.fillSuccess.opacity(0.12) : Color.white.opacity(0.04), in: Capsule())
                                .overlay(Capsule().stroke(appliedTemplateID == template.id ? AppPalette.fillSuccess.opacity(0.4) : Color.white.opacity(0.12), lineWidth: 1))
                        }
                        .buttonStyle(PlayfulPressStyle())
                    }
                    Button {
                        appliedTemplateID = nil
                        exercises = []
                        name = ""
                    } label: {
                        Text("Leer")
                            .font(AppPalette.font(13.5, .medium))
                            .foregroundStyle(AppPalette.textSecondary)
                            .padding(.horizontal, 15)
                            .padding(.vertical, 9)
                            .overlay(Capsule().stroke(style: StrokeStyle(lineWidth: 1, dash: [4, 3])).foregroundStyle(Color.white.opacity(0.2)))
                    }
                    .buttonStyle(PlayfulPressStyle())
                }
            }
        }
    }

    private func applyTemplate(_ template: WorkoutTemplate) {
        appliedTemplateID = template.id
        type = template.type
        name = template.name
        exercises = template.exerciseNames.map { exerciseName in
            let lastSnapshot = store.lastSnapshot(forExercise: exerciseName)
            let setCount = lastSnapshot?.sets ?? 3
            return WorkoutExerciseInput(name: exerciseName, sets: (0..<setCount).map { _ in WorkoutSetInput() })
        }
    }

    private var typePicker: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("ART")
                .font(AppPalette.font(11.5, .bold))
                .tracking(1)
                .foregroundStyle(AppPalette.textMuted)

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                ForEach(WorkoutType.allCases) { t in
                    Button { type = t } label: {
                        VStack(spacing: 6) {
                            Image(systemName: t.systemImage).font(.system(size: 19, weight: .medium))
                            Text(t.shortLabel).font(AppPalette.font(11.5, .semibold))
                        }
                        .foregroundStyle(t == type ? t.color : AppPalette.textPrimary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 78)
                        .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(t == type ? t.color : Color.white.opacity(0.06), lineWidth: t == type ? 2 : 1))
                    }
                    .buttonStyle(PlayfulPressStyle())
                }
            }
        }
    }

    private var detailsSection: some View {
        VStack(spacing: 10) {
            VStack(spacing: 0) {
                fieldRow(label: "Name") {
                    TextField(type.label, text: $name)
                        .multilineTextAlignment(.trailing)
                }
                if !isLive {
                    Divider().overlay(Color.white.opacity(0.06))
                    fieldRow(label: "Dauer") {
                        TextField("0", text: $durationText)
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing)
                        Text("min").foregroundStyle(AppPalette.textMuted)
                    }
                }
            }
            .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 20, style: .continuous))

            if type.isCardio {
                VStack(spacing: 0) {
                    fieldRow(label: "Distanz") {
                        TextField("0,0 km", text: $distanceText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                    }
                    if !isLive {
                        Divider().overlay(Color.white.opacity(0.06))
                        fieldRow(label: "Ø Herzfrequenz") {
                            TextField("bpm", text: $avgHRText)
                                .keyboardType(.numberPad)
                                .multilineTextAlignment(.trailing)
                        }
                    }
                }
                .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            }
        }
    }

    @ViewBuilder
    private func fieldRow<Content: View>(label: String, @ViewBuilder content: () -> Content) -> some View {
        HStack(spacing: 12) {
            Text(label).font(AppPalette.font(15)).foregroundStyle(AppPalette.textPrimary)
            Spacer()
            content()
                .font(AppPalette.font(15))
                .foregroundStyle(AppPalette.textPrimary)
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 52)
    }

    // MARK: - Übungen (Krafttraining)

    private var exercisesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("ÜBUNGEN")
                    .font(AppPalette.font(11.5, .bold))
                    .tracking(1)
                    .foregroundStyle(AppPalette.textMuted)
                Spacer()
                Button("+ Übung") { showingExercisePicker = true }
                    .font(AppPalette.font(13.5, .semibold))
                    .foregroundStyle(AppPalette.fillSuccess)
            }

            VStack(spacing: 10) {
                ForEach($exercises) { $exercise in
                    exerciseCard($exercise)
                }
                if exercises.isEmpty {
                    Text("Noch keine Übungen – über \"+ Übung\" hinzufügen oder oben eine Vorlage wählen.")
                        .font(AppPalette.font(13))
                        .foregroundStyle(AppPalette.textMuted)
                        .padding(.vertical, 8)
                }
            }
        }
        .sheet(isPresented: $showingExercisePicker) {
            ExercisePickerSheet(store: store, alreadyAdded: Set(exercises.map(\.name))) { pickedName in
                addExercise(pickedName)
            }
        }
    }

    private func addExercise(_ name: String) {
        let lastSnapshot = store.lastSnapshot(forExercise: name)
        let setCount = lastSnapshot?.sets ?? 3
        exercises.append(WorkoutExerciseInput(name: name, sets: (0..<setCount).map { _ in WorkoutSetInput() }))
    }

    @ViewBuilder
    private func exerciseCard(_ exercise: Binding<WorkoutExerciseInput>) -> some View {
        let lastSnapshot = store.lastSnapshot(forExercise: exercise.wrappedValue.name)
        // Gemerktes Ziel aus der Trainingsentwicklung hat Vorrang vor der letzten Einheit.
        let referenceSnapshot = store.referenceSnapshot(forExercise: exercise.wrappedValue.name)
        let target = store.exerciseTargets[exercise.wrappedValue.name]

        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 8) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(exercise.wrappedValue.name)
                        .font(AppPalette.font(14.5, .semibold))
                        .foregroundStyle(AppPalette.textPrimary)
                    if let target {
                        Text("Ziel: \(target.text)")
                            .font(AppPalette.font(11.5, .bold))
                            .foregroundStyle(AppPalette.age)
                    }
                    Text(lastSnapshot.map { "Letztes Mal: \($0.sets) × \($0.reps) · \(weightLabel($0.kg))" } ?? "Noch keine Referenz")
                        .font(AppPalette.font(11.5))
                        .foregroundStyle(AppPalette.textMuted)
                }
                Spacer()
                Button {
                    exercises.removeAll { $0.id == exercise.wrappedValue.id }
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(AppPalette.textMuted)
                        .frame(width: 22, height: 22)
                        .background(Color.white.opacity(0.08), in: Circle())
                }
                .buttonStyle(PlayfulPressStyle())
            }
            .padding(.bottom, 10)

            HStack(spacing: 8) {
                Text("#").frame(width: 18, alignment: .leading)
                Text("KG").frame(width: 56, alignment: .center)
                Text("WDH.").frame(width: 56, alignment: .center)
                Text("OK").frame(maxWidth: .infinity, alignment: .trailing)
            }
            .font(AppPalette.font(9.5))
            .tracking(0.4)
            .foregroundStyle(AppPalette.textMuted)
            .padding(.bottom, 6)

            VStack(spacing: 6) {
                ForEach(exercise.sets) { $set in
                    setRow($set, index: (exercise.wrappedValue.sets.firstIndex(where: { $0.id == set.id }) ?? 0) + 1, lastSnapshot: referenceSnapshot)
                }
            }

            Button {
                exercise.wrappedValue.sets.append(WorkoutSetInput())
            } label: {
                Text("+ Satz")
                    .font(AppPalette.font(11.5))
                    .foregroundStyle(AppPalette.textMuted)
                    .padding(.top, 9)
            }
            .buttonStyle(PlayfulPressStyle())
        }
        .padding(12)
        .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    @ViewBuilder
    private func setRow(_ set: Binding<WorkoutSetInput>, index: Int, lastSnapshot: ExerciseSnapshot?) -> some View {
        HStack(spacing: 8) {
            Text("\(index)")
                .font(AppPalette.font(12))
                .foregroundStyle(AppPalette.textMuted)
                .frame(width: 18, alignment: .leading)

            TextField(lastSnapshot.map { weightPlaceholder($0.kg) } ?? "KG", text: set.kgText)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.center)
                .font(AppPalette.font(14))
                .foregroundStyle(AppPalette.textPrimary)
                .frame(width: 56)
                .padding(.vertical, 7)
                .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.white.opacity(0.1), lineWidth: 1))

            TextField(lastSnapshot.map { "\($0.reps)" } ?? "Wdh.", text: set.repsText)
                .keyboardType(.numberPad)
                .multilineTextAlignment(.center)
                .font(AppPalette.font(14))
                .foregroundStyle(AppPalette.textPrimary)
                .frame(width: 56)
                .padding(.vertical, 7)
                .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.white.opacity(0.1), lineWidth: 1))

            Spacer(minLength: 2)

            Button {
                withAnimation(.playfulQuick) { toggleSetDone(set) }
            } label: {
                ZStack {
                    Circle()
                        .strokeBorder(set.wrappedValue.isDone ? AppPalette.fillSuccess : Color.white.opacity(0.16), lineWidth: 1.5)
                        .background(Circle().fill(set.wrappedValue.isDone ? AppPalette.fillSuccess : .clear))
                        .frame(width: 30, height: 30)
                    if set.wrappedValue.isDone {
                        Image(systemName: "checkmark")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(AppPalette.bgApp)
                    }
                }
            }
            .buttonStyle(PlayfulPressStyle())
        }
    }

    private func toggleSetDone(_ set: Binding<WorkoutSetInput>) {
        let willDo = !set.wrappedValue.isDone
        set.wrappedValue.isDone = willDo
        set.wrappedValue.completedAt = willDo ? Date() : nil
        guard willDo else {
            set.wrappedValue.isEstimated = false
            return
        }

        guard let exerciseName = exercises.first(where: { $0.sets.contains(where: { $0.id == set.wrappedValue.id }) })?.name else { return }
        let lastSnapshot = store.referenceSnapshot(forExercise: exerciseName)

        if set.wrappedValue.kgText.isEmpty, let lastSnapshot, lastSnapshot.kg > 0 {
            set.wrappedValue.kgText = weightLabel(lastSnapshot.kg, includeUnit: false)
            set.wrappedValue.isEstimated = true
        }
        if set.wrappedValue.repsText.isEmpty, let lastSnapshot {
            set.wrappedValue.repsText = String(lastSnapshot.reps)
            set.wrappedValue.isEstimated = true
        }

        restTotal = Self.restSeconds
        restExerciseName = exerciseName
        let endDate = Date().addingTimeInterval(TimeInterval(Self.restSeconds))
        restEndDate = endDate
        startRestActivity(exerciseName: exerciseName, endDate: endDate)
    }

    private var restTimerBar: some View {
        HStack(spacing: 12) {
            Text(String(format: "%d:%02d", restRemaining / 60, restRemaining % 60))
                .font(AppPalette.font(12.5, .semibold))
                .foregroundStyle(AppPalette.fillSuccess)
                .frame(width: 38, height: 38)
                .overlay(Circle().stroke(AppPalette.fillSuccess, lineWidth: 2))

            VStack(alignment: .leading, spacing: 6) {
                Text("Pause bis zum nächsten Satz")
                    .font(AppPalette.font(12))
                    .foregroundStyle(AppPalette.textSecondary)
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.08))
                    Capsule().fill(AppPalette.fillSuccess)
                        .scaleEffect(x: restTotal > 0 ? Double(restRemaining) / Double(restTotal) : 0, y: 1, anchor: .leading)
                }
                .frame(height: 4)
            }

            Button("+30 s") {
                let newEndDate = (restEndDate ?? Date()).addingTimeInterval(30)
                restEndDate = newEndDate
                restTotal += 30
                updateRestActivity(exerciseName: restExerciseName, endDate: newEndDate)
            }
            .font(AppPalette.font(11.5))
            .foregroundStyle(AppPalette.accentBlue)

            Button("Skip") {
                restEndDate = nil
                endRestActivity()
            }
            .font(AppPalette.font(11.5))
            .foregroundStyle(AppPalette.textMuted)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    // MARK: - RPE / Notiz / Ziel

    private static let rpeLabels = ["Sehr leicht", "Sehr leicht", "Leicht", "Moderat", "Moderat", "Fordernd", "Anstrengend", "Sehr anstrengend", "Extrem", "Maximal"]

    private var rpeSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("INTENSITÄT (RPE)")
                    .font(AppPalette.font(11.5, .bold))
                    .tracking(1)
                    .foregroundStyle(AppPalette.textMuted)
                Spacer()
                Text("\(rpe) · \(Self.rpeLabels[rpe - 1])")
                    .font(AppPalette.font(13, .semibold))
                    .foregroundStyle(AppPalette.fillSuccess)
            }

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 10), spacing: 4) {
                ForEach(1...10, id: \.self) { n in
                    Button { rpe = n } label: {
                        Text("\(n)")
                            .font(AppPalette.font(13.5, .bold))
                            .foregroundStyle(n <= rpe ? AppPalette.bgApp : AppPalette.textSecondary)
                            .frame(maxWidth: .infinity)
                            .frame(height: 40)
                            .background(n <= rpe ? (n >= 8 ? AppPalette.accentCoral : AppPalette.fillSuccess) : Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                    }
                    .buttonStyle(PlayfulPressStyle())
                }
            }

            HStack {
                Text("Sehr leicht")
                Spacer()
                Text("Maximal")
            }
            .font(AppPalette.font(11.5))
            .foregroundStyle(AppPalette.textMuted)
        }
    }

    private var noteSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("NOTIZ")
                .font(AppPalette.font(11.5, .bold))
                .tracking(1)
                .foregroundStyle(AppPalette.textMuted)
            TextEditor(text: $note)
                .font(AppPalette.font(14.5))
                .foregroundStyle(AppPalette.textPrimary)
                .scrollContentBackground(.hidden)
                .frame(height: 80)
                .padding(10)
                .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(
                    Group {
                        if note.isEmpty {
                            Text("Wie hat sich das Training angefühlt?")
                                .font(AppPalette.font(14.5))
                                .foregroundStyle(AppPalette.textMuted)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 18)
                                .allowsHitTesting(false)
                        }
                    },
                    alignment: .topLeading
                )
        }
    }

    private var goalToggle: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Zählt zum Wochenziel")
                    .font(AppPalette.font(15, .semibold))
                    .foregroundStyle(AppPalette.textPrimary)
                Text(countsTowardGoal ? "Danach \(min(doneCount + 1, goal)) von \(goal) Einheiten" : "Wird nicht mitgezählt")
                    .font(AppPalette.font(12.5))
                    .foregroundStyle(AppPalette.textSecondary)
            }
            Spacer()
            Toggle("", isOn: $countsTowardGoal)
                .labelsHidden()
                .tint(AppPalette.fillSuccess)
        }
        .padding(14)
        .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    // MARK: - Speichern

    /// Mindestspanne zwischen erstem und letztem abgehakten Satz, ab der die Einheit als live mitgeschrieben
    /// gilt. Werden alle Sätze erst hinterher in einem Rutsch abgehakt, sagen die Zeitstempel nichts über das
    /// Training aus und werden verworfen (sonst zeigte die Detailansicht falsche Puls-/Pausenwerte je Satz).
    private static let liveLoggingMinimumSpan: TimeInterval = 5 * 60

    private var liveSetTimes: (first: Date, last: Date)? {
        let times = exercises.flatMap(\.sets).filter(\.isDone).compactMap(\.completedAt)
        guard let first = times.min(), let last = times.max(), last.timeIntervalSince(first) >= Self.liveLoggingMinimumSpan else { return nil }
        return (first, last)
    }

    private func buildExerciseEntries(keepTimestamps: Bool) -> [ExerciseEntry] {
        exercises.map { input in
            ExerciseEntry(name: input.name, sets: input.sets.map {
                SetEntry(
                    kg: Double($0.kgText.replacingOccurrences(of: ",", with: ".")), reps: Int($0.repsText), isDone: $0.isDone,
                    completedAt: keepTimestamps && $0.isDone ? $0.completedAt : nil,
                    isEstimated: $0.isDone && $0.isEstimated ? true : nil
                )
            })
        }
    }

    private func weightLabel(_ kg: Double, includeUnit: Bool = true) -> String {
        guard kg > 0 else { return "Körpergewicht" }
        let text = kg.truncatingRemainder(dividingBy: 1) == 0 ? String(Int(kg)) : String(format: "%.1f", kg)
        return includeUnit ? "\(text) kg" : text
    }

    private func weightPlaceholder(_ kg: Double) -> String {
        kg > 0 ? (kg.truncatingRemainder(dividingBy: 1) == 0 ? String(Int(kg)) : String(format: "%.1f", kg)) : "KG"
    }

    private func save() {
        if let liveStartedAt {
            saveLive(startedAt: liveStartedAt)
            return
        }
        // Live mitgeschrieben: Die Einheit beginnt kurz vor dem ersten Satz (Aufwärmen) statt zum
        // Speicherzeitpunkt – wichtig für die Zuordnung zum Uhr-Workout (`WorkoutMatcher`) und den
        // Pulsverlauf in der Detailansicht. Ohne eingetragene Dauer ergibt sie sich aus den Sätzen.
        let live = type.isStrength ? liveSetTimes : nil
        let startDate = live.map { $0.first.addingTimeInterval(-3 * 60) } ?? Date()
        let derivedMinutes = live.map { Int(($0.last.timeIntervalSince(startDate) / 60).rounded()) + 2 }
        let entry = WorkoutSessionEntry(
            type: type,
            date: startDate,
            name: name,
            durationMinutes: Int(durationText) ?? derivedMinutes ?? 0,
            rpe: rpe,
            exercises: type.isStrength ? buildExerciseEntries(keepTimestamps: live != nil) : [],
            distanceKm: type.isCardio ? Double(distanceText.replacingOccurrences(of: ",", with: ".")) : nil,
            avgHeartRate: type.isCardio ? Double(avgHRText) : nil,
            note: note.trimmingCharacters(in: .whitespacesAndNewlines),
            countsTowardGoal: countsTowardGoal
        )
        store.logSession(entry, fromTemplate: appliedTemplateID)
        RestTimerActivityController.shared.end()
        dismiss()
    }

    /// Beendet ein Live-Training: exakter Start/Ende, Satz-Zeitstempel bleiben immer erhalten, und die
    /// Einheit wird für die Übertragung nach Apple Health vorgemerkt (sobald der Puls vollständig ist).
    private func saveLive(startedAt: Date) {
        if type.isCardio {
            saveLiveCardio(startedAt: startedAt)
            return
        }
        let endedAt = Date()
        var entry = WorkoutSessionEntry(
            type: .kraft,
            date: startedAt,
            name: name,
            durationMinutes: max(1, Int((endedAt.timeIntervalSince(startedAt) / 60).rounded())),
            rpe: rpe,
            exercises: buildExerciseEntries(keepTimestamps: true),
            note: note.trimmingCharacters(in: .whitespacesAndNewlines),
            countsTowardGoal: countsTowardGoal
        )
        entry.endedAt = endedAt
        entry.healthExport = .pending
        store.logSession(entry, fromTemplate: appliedTemplateID)
        store.clearLiveDraft()
        LiveWorkoutActivityController.shared.endAll()
        RestTimerActivityController.shared.end()
        dismiss()
    }

    /// Beendet eine Live-Cardio-Einheit: exakter Start/Ende, Ø-Puls aus den Live-Werten (sonst leer). Keine
    /// Übertragung nach Apple Health – das Workout der Uhr wird der Einheit über `WorkoutMatcher` zugeordnet.
    private func saveLiveCardio(startedAt: Date) {
        let endedAt = Date()
        let values = heartRate.samples(since: startedAt).map(\.bpm)
        var entry = WorkoutSessionEntry(
            type: type,
            date: startedAt,
            name: name,
            durationMinutes: max(1, Int((endedAt.timeIntervalSince(startedAt) / 60).rounded())),
            rpe: rpe,
            exercises: [],
            distanceKm: Double(distanceText.replacingOccurrences(of: ",", with: ".")),
            avgHeartRate: values.isEmpty ? nil : Double(values.reduce(0, +)) / Double(values.count),
            note: note.trimmingCharacters(in: .whitespacesAndNewlines),
            countsTowardGoal: countsTowardGoal
        )
        entry.endedAt = endedAt
        store.logSession(entry, fromTemplate: appliedTemplateID)
        store.clearLiveDraft()
        heartRate.disconnect()
        LiveWorkoutActivityController.shared.endAll()
        RestTimerActivityController.shared.end()
        dismiss()
    }
}

/// "+ Übung"-Auswahl: bekannte Übungen aus den Krafttraining-Vorlagen, gruppiert, plus freie Eingabe.
private struct ExercisePickerSheet: View {
    @ObservedObject var store: TrainingAvatarStore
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
                    Image(systemName: "xmark").font(AppPalette.display(16, weight: .semibold)).foregroundStyle(AppPalette.textMuted)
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

                    ForEach(store.templates.filter(\.type.isStrength)) { template in
                        let available = template.exerciseNames.filter { !alreadyAdded.contains($0) }
                        if !available.isEmpty {
                            VStack(alignment: .leading, spacing: 8) {
                                Text(template.name.uppercased())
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
                                                Text(name).font(AppPalette.body(14)).foregroundStyle(AppPalette.textPrimary)
                                                Spacer()
                                                Image(systemName: "plus").font(AppPalette.body(12, weight: .semibold)).foregroundStyle(AppPalette.accentBlue)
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

#Preview {
    WorkoutEntryView(store: TrainingAvatarStore(), goalsStore: FitnessGoalsStore())
}
