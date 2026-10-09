import SwiftUI

// MARK: - Ablauf

/// Teil 20 · Ziel anlegen (`1_ziel_anlegen.png`) als Vollbild-Ablauf ohne Tab-Leiste: Formular mit
/// AyriAI-Einschätzung → Plan entsteht (Lade-Animation) → Plan. "Schließen" führt zurück zum Ursprung, die
/// Eingaben bleiben beim Zurück aus dem Plan erhalten.
struct GoalFlowView: View {
    @ObservedObject var store: TrainingAvatarStore
    let maxHeartRate: Double
    /// Vorbelegung (Frag AyriAI, Einstellungen).
    var preset: GoalPreset? = nil
    /// "Plan übernehmen": Ziel mit Plan speichern (Wochenplan, Startseite, Kalender).
    let onAdopt: (TrainingGoal) -> Void
    /// Hinzufügen-Animation fertig → Ablauf schließen.
    let onFinished: () -> Void
    let onClose: () -> Void

    private enum Step { case form, loading, plan }

    @State private var step: Step = .form
    @State private var draft = GoalDraft()
    @State private var strengthDays: [Int] = []
    @State private var exerciseOptions: [String] = []
    @State private var prepared = false
    /// Ziel, für das gerade geplant wird (mit "heute möglich" als `startValue`).
    @State private var pendingGoal: TrainingGoal?
    @State private var plan: GoalPlan?
    @State private var planTask: Task<Void, Never>?
    @State private var attempt = 0

    var body: some View {
        ZStack {
            switch step {
            case .form:
                GoalFormView(
                    draft: $draft, history: store.history, maxHeartRate: maxHeartRate,
                    strengthDays: strengthDays, exerciseOptions: exerciseOptions,
                    onCreate: createPlan, onClose: onClose
                )
                .transition(.opacity)
            case .loading:
                if let goal = pendingGoal {
                    GoalPlanLoadingView(goal: goal, strengthDays: strengthDays, plan: plan, onCancel: backToForm) {
                        withAnimation(.premium(0.6)) { step = .plan }
                    }
                    .id(attempt)
                    .transition(.opacity)
                }
            case .plan:
                if let goal = pendingGoal, let plan {
                    GoalPlanView(goal: goal, plan: plan, strengthDays: strengthDays, onBack: backToForm, onAdopt: {
                        var adopted = goal
                        adopted.plan = plan
                        adopted.createdAt = Date()
                        onAdopt(adopted)
                    }, onAdoptFinished: onFinished)
                    .transition(.opacity)
                }
            }
        }
        .background(AppPalette.bgApp.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .onAppear(perform: prepare)
        .onDisappear { planTask?.cancel() }
    }

    private func prepare() {
        guard !prepared else { return }
        prepared = true
        strengthDays = GoalMath.strengthDays(history: store.history)
        exerciseOptions = Self.exercises(store: store)
        if let first = exerciseOptions.first { draft.exercise = first }
        draft.suggestTarget(history: store.history, maxHeartRate: maxHeartRate)
        if let preset { draft.apply(preset, history: store.history, maxHeartRate: maxHeartRate) }
    }

    private func createPlan(current: Double?) {
        let goal = draft.makeGoal(startValue: current)
        pendingGoal = goal
        plan = nil
        attempt += 1
        withAnimation(.premium(0.5)) { step = .loading }
        let input = GoalPlanner.Input(
            goal: goal, weeks: goal.weeks, current: current,
            weeklyKm: GoalMath.weeklyRunKm(history: store.history), strengthDays: strengthDays
        )
        planTask?.cancel()
        planTask = Task { @MainActor in
            let result = await GoalPlanner.makePlan(input)
            guard !Task.isCancelled else { return }
            plan = result
        }
    }

    private func backToForm() {
        planTask?.cancel()
        withAnimation(.premium(0.5)) { step = .form }
    }

    /// Übungen für das Kraft-Ziel: oft trainierte zuerst, dann Vorlagen, dann die Grundübungen.
    private static func exercises(store: TrainingAvatarStore) -> [String] {
        var counts: [String: Int] = [:]
        for session in store.history where session.type.isStrength {
            for exercise in session.exercises { counts[exercise.name, default: 0] += 1 }
        }
        var result = counts.sorted { $0.value > $1.value }.map(\.key)
        for name in store.templates.flatMap(\.exerciseNames) + ["Bankdrücken", "Kniebeuge", "Kreuzheben", "Schulterdrücken", "Klimmzüge"]
        where !result.contains(name) {
            result.append(name)
        }
        return Array(result.prefix(10))
    }
}

// MARK: - Entwurf

/// Eingaben in "Ziel anlegen".
struct GoalDraft: Equatable {
    var kind: GoalKind = .run
    var distanceKm: Double = 10
    var customDistance = false
    var targetSeconds: Double = 55 * 60
    var date = GoalDraft.defaultDate()
    var name = ""
    var addToCalendar = true
    var runDays: Set<Int> = [2, 4, 7]
    var exercise = "Bankdrücken"
    var targetKg: Double = 100
    var targetReps = 1
    var customTitle = "Klimmzüge am Stück"
    var customValue: Double = 10
    var customCurrent: Double = 5

    static let distances: [Double] = [5, 10, 21.0975, 42.195]

    var weeks: Int { GoalMath.weeks(until: date) }

    /// In 9 Wochen, auf den Sonntag gelegt.
    static func defaultDate(now: Date = Date()) -> Date {
        let calendar = Calendar.current
        let base = calendar.date(byAdding: .day, value: 9 * 7 - 6, to: calendar.startOfDay(for: now)) ?? now
        return calendar.date(byAdding: .day, value: 7 - GoalMath.mondayIndex(base), to: base) ?? base
    }

    /// Frühestes/spätestes Datum.
    static var dateRange: ClosedRange<Date> {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let first = calendar.date(byAdding: .day, value: 14, to: today) ?? today
        let last = calendar.date(byAdding: .day, value: 365, to: today) ?? today
        return first...last
    }

    /// Standard-Zielzeit je Distanz (ohne Lauf-Daten).
    static func defaultTarget(km: Double) -> Double {
        switch km {
        case 5: return 27 * 60 + 30
        case 10: return 55 * 60
        case 21.0975: return 2 * 3600
        case 42.195: return 4 * 3600 + 15 * 60
        default: return (km * 330 / 30).rounded() * 30
        }
    }

    var timeRange: ClosedRange<Double> { (distanceKm * 150)...(distanceKm * 600) }

    /// Zielzeit aus der Form (etwa 5 % schneller als heute möglich), sonst der Standard.
    mutating func suggestTarget(history: [WorkoutSessionEntry], maxHeartRate: Double) {
        if let estimate = GoalMath.runEstimate(distanceKm: distanceKm, history: history, maxHeartRate: maxHeartRate) {
            targetSeconds = min(max((estimate.seconds * 0.95 / 30).rounded() * 30, timeRange.lowerBound), timeRange.upperBound)
        } else {
            targetSeconds = Self.defaultTarget(km: distanceKm)
        }
    }

    /// Vorbelegung aus Frag AyriAI bzw. den Einstellungen übernehmen.
    mutating func apply(_ preset: GoalPreset, history: [WorkoutSessionEntry], maxHeartRate: Double) {
        kind = preset.kind
        if let km = preset.distanceKm {
            distanceKm = km
            customDistance = !Self.distances.contains(km)
            suggestTarget(history: history, maxHeartRate: maxHeartRate)
        }
        if let seconds = preset.targetSeconds { targetSeconds = min(max(seconds, timeRange.lowerBound), timeRange.upperBound) }
        if let date = preset.date {
            let range = Self.dateRange
            self.date = min(max(date, range.lowerBound), range.upperBound)
        }
        if let name = preset.name { self.name = name }
        if let exercise = preset.exercise {
            self.exercise = exercise
            suggestWeight(history: history)
        }
        if let kg = preset.targetKg {
            targetKg = kg
            targetReps = 1
        }
    }

    /// Kraft: knapp über dem geschätzten 1RM, auf 2,5 kg gerundet.
    mutating func suggestWeight(history: [WorkoutSessionEntry]) {
        guard let estimate = GoalMath.strengthEstimate(exercise: exercise, history: history) else { return }
        targetReps = 1
        targetKg = max(2.5, (estimate * 1.06 / 2.5).rounded(.up) * 2.5)
    }

    var isValid: Bool {
        switch kind {
        case .run: return distanceKm > 0 && targetSeconds > 0 && runDays.count >= 2
        case .strength: return !exercise.trimmingCharacters(in: .whitespaces).isEmpty && targetKg > 0
        case .custom: return !customTitle.trimmingCharacters(in: .whitespaces).isEmpty && customValue > 0
        }
    }

    func makeGoal(startValue: Double?) -> TrainingGoal {
        var goal = TrainingGoal(kind: kind, date: date)
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        goal.name = trimmedName.isEmpty ? nil : trimmedName
        goal.addToCalendar = addToCalendar
        goal.startValue = startValue
        switch kind {
        case .run:
            goal.distanceKm = distanceKm
            goal.targetSeconds = targetSeconds
            goal.runDays = runDays.sorted()
        case .strength:
            goal.exercise = exercise.trimmingCharacters(in: .whitespacesAndNewlines)
            goal.targetKg = targetKg
            goal.targetReps = targetReps
        case .custom:
            let title = customTitle.trimmingCharacters(in: .whitespacesAndNewlines)
            goal.customTitle = title
            goal.customUnit = title
            goal.customValue = customValue
        }
        return goal
    }
}

// MARK: - Einschätzung

/// AyriAI-Einschätzung: heute möglich, Ziel, nötige Verbesserung. Die Grenzen aus dem Briefing (< 5 %,
/// 5–10 %, > 10 %) gelten für 9 Wochen; bei mehr Zeit ist entsprechend mehr realistisch (4–20 Wochen),
/// darum hilft der Vorschlag "späteres Datum" wirklich. Eigene Ziele (Wiederholungen) steigen schneller,
/// dort gilt das Vierfache.
struct GoalAssessment {
    var current: Double?
    var source: String
    /// Nötige Verbesserung in % (positiv = noch zu verbessern).
    var needed: Double?
    var rating: GoalMath.Rating?
    var laterDate: Date?
    /// Leichteres Ziel (Lauf: Sekunden, Kraft: kg, Eigenes: Wert).
    var easierTarget: Double?

    private static func timeScale(_ weeks: Int, kind: GoalKind) -> Double {
        Double(min(max(weeks, 4), 20)) / 9 * (kind == .custom ? 4 : 1)
    }

    static func make(_ draft: GoalDraft, history: [WorkoutSessionEntry], maxHeartRate: Double) -> GoalAssessment {
        let scale = timeScale(draft.weeks, kind: draft.kind)
        let allowed = 10 * scale
        switch draft.kind {
        case .run:
            guard let estimate = GoalMath.runEstimate(distanceKm: draft.distanceKm, history: history, maxHeartRate: maxHeartRate) else {
                return GoalAssessment(
                    current: nil,
                    source: "Kein zügiger Lauf in den letzten 6 Wochen – darum steht in Woche 1 ein 5-km-Testlauf. Danach rechnet AyriAI deine Prognose."
                )
            }
            let needed = (estimate.seconds - draft.targetSeconds) / estimate.seconds * 100
            var result = GoalAssessment(current: estimate.seconds, source: estimate.source, needed: needed,
                                        rating: GoalMath.rating(neededPercent: needed / scale))
            if result.rating == .very {
                result.laterDate = laterDate(needed: needed, draft: draft)
                result.easierTarget = (estimate.seconds * (1 - allowed / 100) / 30).rounded(.up) * 30
            }
            return result
        case .strength:
            let target = GoalMath.epley(kg: draft.targetKg, reps: draft.targetReps)
            guard let estimate = GoalMath.strengthEstimate(exercise: draft.exercise, history: history) else {
                return GoalAssessment(
                    current: nil,
                    source: "Kein Satz \(draft.exercise) in den letzten 14 Tagen. AyriAI plant mit 90 % des Ziels – nach deiner ersten Einheit wird die Schätzung genauer."
                )
            }
            let needed = (target - estimate) / estimate * 100
            var result = GoalAssessment(current: estimate, source: "Geschätztes 1RM aus deinem besten Satz der letzten 14 Tage.",
                                        needed: needed, rating: GoalMath.rating(neededPercent: needed / scale))
            if result.rating == .very {
                result.laterDate = laterDate(needed: needed, draft: draft)
                let oneRM = estimate * (1 + allowed / 100)
                let kg = draft.targetReps > 1 ? oneRM / (1 + Double(draft.targetReps) / 30) : oneRM
                let rounded = (kg / 2.5).rounded(.down) * 2.5
                result.easierTarget = rounded > 0 ? rounded : nil
            }
            return result
        case .custom:
            let current = draft.customCurrent
            guard current > 0 else {
                return GoalAssessment(current: nil, source: "Trag ein, was du heute schaffst – dann schätzt AyriAI, wie realistisch dein Ziel ist.")
            }
            let needed = (draft.customValue - current) / current * 100
            var result = GoalAssessment(current: current, source: "Dein Startwert: \(GoalFormat.number(current)) \(draft.customTitle).",
                                        needed: needed, rating: GoalMath.rating(neededPercent: needed / scale))
            if result.rating == .very {
                result.laterDate = laterDate(needed: needed / 4, draft: draft)
                let easier = (current * (1 + allowed / 100)).rounded(.down)
                result.easierTarget = easier > current ? easier : nil
            }
            return result
        }
    }

    /// Datum, ab dem die Verbesserung höchstens "ambitioniert" ist (max. 20 Wochen).
    private static func laterDate(needed: Double, draft: GoalDraft) -> Date? {
        let weeksNeeded = Int((needed * 0.9).rounded(.up))
        guard weeksNeeded <= 20, weeksNeeded > draft.weeks else { return nil }
        return Calendar.current.date(byAdding: .day, value: (weeksNeeded - draft.weeks) * 7, to: draft.date)
    }

    func sentence(_ draft: GoalDraft) -> String {
        guard let needed, let rating else { return source }
        if needed <= 0 { return "\(source) Das schaffst du heute schon – der Plan hält dich bis zum Ziel in Form." }
        let percent = max(1, Int(needed.rounded()))
        let weeks = draft.weeks
        let span = "\(percent) % in \(weeks) Woche\(weeks == 1 ? "" : "n")"
        switch rating {
        case .easy:
            return "\(source) \(span) sind gut machbar – der Plan hält dich frisch bis zum Tag X."
        case .ambitious:
            switch draft.kind {
            case .run: return "\(source) Mit \(draft.runDays.count) Läufen pro Woche sind \(span) realistisch – wenn die langen Läufe sitzen."
            case .strength: return "\(source) \(span) sind ambitioniert – mit einem schweren Topsatz pro Woche machbar."
            case .custom: return "\(source) \(span) sind ambitioniert – mit 2–3 Einheiten pro Woche machbar."
            }
        case .very:
            return "\(source) \(span) sind sehr viel. Mit mehr Zeit oder einem etwas leichteren Ziel wird es realistisch."
        }
    }
}

// MARK: - Formular

struct GoalFormView: View {
    @Binding var draft: GoalDraft
    let history: [WorkoutSessionEntry]
    let maxHeartRate: Double
    let strengthDays: [Int]
    let exerciseOptions: [String]
    /// "Plan erstellen" mit "heute möglich".
    let onCreate: (Double?) -> Void
    let onClose: () -> Void

    @ObservedObject private var goals = GoalStore.shared
    @State private var showingDate = false
    @State private var askingExercise = false
    @State private var exerciseInput = ""
    @State private var touchedKinds: Set<GoalKind> = [.run]

    private static let peach = AppPalette.accentCoral

    private var currentAssessment: GoalAssessment {
        GoalAssessment.make(draft, history: history, maxHeartRate: maxHeartRate)
    }

    /// Ein neues Ziel ersetzt ein aktives derselben Gruppe.
    private var replacing: TrainingGoal? {
        draft.kind == .run ? goals.runGoal : goals.otherGoal
    }

    var body: some View {
        let assessment = currentAssessment
        ZStack {
            ScreenGlow(colors: (Self.peach.opacity(0.12), AppPalette.lilac.opacity(0.08)))
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    topBar
                    intro
                    kindTiles
                    targetCard
                    if draft.kind == .run { runDaysSection }
                    assessmentCard(assessment)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .safeAreaInset(edge: .bottom) { createButton(assessment) }
        }
        .sheet(isPresented: $showingDate) {
            GoalDateSheet(draft: $draft)
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
        .alert("Eigene Übung", isPresented: $askingExercise) {
            TextField("z. B. Frontkniebeuge", text: $exerciseInput)
            Button("Übernehmen") {
                let name = exerciseInput.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !name.isEmpty else { return }
                draft.exercise = name
                draft.suggestWeight(history: history)
            }
            Button("Abbrechen", role: .cancel) {}
        }
    }

    // MARK: Kopf

    private var topBar: some View {
        ZStack {
            Text("Ziel")
                .font(AppPalette.font(17, .bold))
                .foregroundStyle(AppPalette.textPrimary)
            HStack {
                IconCircleButton(systemImage: "xmark", accessibilityLabel: "Schließen", action: onClose)
                Spacer()
            }
        }
        .padding(.top, 8)
    }

    private var intro: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Neues Ziel")
                .font(AppPalette.font(32, .bold))
                .tracking(-0.8)
                .foregroundStyle(AppPalette.textPrimary)
            Text("Ein Ziel mit Datum – AyriAI plant jede Woche darauf hin.")
                .font(AppPalette.font(15))
                .foregroundStyle(AppPalette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var kindTiles: some View {
        HStack(spacing: 8) {
            ForEach(GoalKind.allCases) { kind in
                kindTile(kind)
            }
        }
    }

    private func kindTile(_ kind: GoalKind) -> some View {
        let selected = draft.kind == kind
        let shape = RoundedRectangle(cornerRadius: 20, style: .continuous)
        return Button { select(kind) } label: {
            VStack(alignment: .leading, spacing: 8) {
                Image(systemName: kind.icon)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(kind.color)
                    .frame(height: 22)
                VStack(alignment: .leading, spacing: 2) {
                    Text(kind.title)
                        .font(AppPalette.font(14.5, .bold))
                        .foregroundStyle(AppPalette.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Text(kind.subtitle)
                        .font(AppPalette.font(11.5))
                        .foregroundStyle(AppPalette.textMuted)
                        .lineLimit(2, reservesSpace: true)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(selected ? Self.peach.opacity(0.08) : Color.white.opacity(0.035), in: shape)
            .overlay(shape.strokeBorder(selected ? Self.peach.opacity(0.85) : Color.white.opacity(0.07), lineWidth: selected ? 1.5 : 1))
            .contentShape(shape)
        }
        .buttonStyle(PlayfulPressStyle())
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func select(_ kind: GoalKind) {
        guard draft.kind != kind else { return }
        Feedback.play(.select)
        withAnimation(.premium(0.35)) {
            draft.kind = kind
            if !touchedKinds.contains(kind) {
                touchedKinds.insert(kind)
                if kind == .strength { draft.suggestWeight(history: history) }
            }
        }
    }

    // MARK: Ziel

    private var targetCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Ziel")
                .font(AppPalette.font(17, .bold))
                .foregroundStyle(AppPalette.textPrimary)
            switch draft.kind {
            case .run: runTarget
            case .strength: strengthTarget
            case .custom: customTarget
            }
            Rectangle().fill(Color.white.opacity(0.07)).frame(height: 1)
            dateRow
        }
        .playfulCard(padding: 18)
    }

    private var runTarget: some View {
        VStack(spacing: 16) {
            HStack(spacing: 6) {
                ForEach(GoalDraft.distances, id: \.self) { km in
                    chip(Self.distanceLabel(km), selected: !draft.customDistance && draft.distanceKm == km) {
                        setDistance(km, custom: false)
                    }
                }
                chip("Eigene", selected: draft.customDistance) {
                    setDistance(draft.customDistance ? draft.distanceKm : 15, custom: true)
                }
            }
            if draft.customDistance {
                smallStepper(title: "Distanz", value: "\(GoalFormat.number(draft.distanceKm)) km") {
                    setDistance(max(1, draft.distanceKm - 1), custom: true)
                } plus: {
                    setDistance(min(100, draft.distanceKm + 1), custom: true)
                }
            }
            bigStepper(
                label: "Zielzeit unter",
                value: GoalFormat.time(draft.targetSeconds),
                caption: "Pace \(GoalFormat.pace(seconds: draft.targetSeconds, km: draft.distanceKm))",
                minus: { changeTime(by: -30) },
                plus: { changeTime(by: 30) }
            )
        }
    }

    private static func distanceLabel(_ km: Double) -> String {
        switch km {
        case 21.0975: return "Halb"
        case 42.195: return "Marathon"
        default: return "\(Int(km)) km"
        }
    }

    private func setDistance(_ km: Double, custom: Bool) {
        Feedback.play(.select)
        withAnimation(.premium(0.3)) {
            draft.customDistance = custom
            draft.distanceKm = km
            draft.suggestTarget(history: history, maxHeartRate: maxHeartRate)
        }
    }

    private func changeTime(by seconds: Double) {
        let next = draft.targetSeconds + seconds
        guard draft.timeRange.contains(next) else {
            Feedback.play(.error)
            return
        }
        Feedback.play(.tick)
        withAnimation(.premium(0.25)) { draft.targetSeconds = next }
    }

    private var strengthTarget: some View {
        VStack(spacing: 16) {
            ScrollView(.horizontal) {
                HStack(spacing: 6) {
                    ForEach(exerciseList, id: \.self) { name in
                        chip(name, selected: draft.exercise == name) {
                            draft.exercise = name
                            draft.suggestWeight(history: history)
                        }
                    }
                    chip("Andere …", selected: false) {
                        exerciseInput = ""
                        askingExercise = true
                    }
                }
                .padding(.horizontal, 1)
            }
            .scrollIndicators(.hidden)
            bigStepper(
                label: draft.exercise,
                value: GoalFormat.kg(draft.targetKg),
                caption: strengthCaption,
                minus: { changeWeight(by: -2.5) },
                plus: { changeWeight(by: 2.5) }
            )
            smallStepper(title: "Wiederholungen", value: "\(draft.targetReps)") {
                changeReps(by: -1)
            } plus: {
                changeReps(by: 1)
            }
        }
    }

    private var strengthCaption: String {
        guard draft.targetReps > 1 else { return "1 Wiederholung (1RM)" }
        let oneRM = (GoalMath.epley(kg: draft.targetKg, reps: draft.targetReps) * 2).rounded() / 2
        return "× \(draft.targetReps) Wdh. · entspricht ca. \(GoalFormat.kg(oneRM)) 1RM"
    }

    /// Ausgewählte eigene Übung bleibt sichtbar.
    private var exerciseList: [String] {
        exerciseOptions.contains(draft.exercise) ? exerciseOptions : [draft.exercise] + exerciseOptions
    }

    private func changeWeight(by kg: Double) {
        let next = draft.targetKg + kg
        guard (2.5...500).contains(next) else {
            Feedback.play(.error)
            return
        }
        Feedback.play(.tick)
        withAnimation(.premium(0.25)) { draft.targetKg = next }
    }

    private func changeReps(by step: Int) {
        let next = draft.targetReps + step
        guard (1...12).contains(next) else {
            Feedback.play(.error)
            return
        }
        Feedback.play(.tick)
        withAnimation(.premium(0.25)) { draft.targetReps = next }
    }

    private var customTarget: some View {
        VStack(spacing: 16) {
            TextField("Was? z. B. Klimmzüge am Stück", text: $draft.customTitle)
                .font(AppPalette.font(16, .semibold))
                .foregroundStyle(AppPalette.textPrimary)
                .padding(.horizontal, 14)
                .frame(height: 48)
                .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Color.white.opacity(0.08), lineWidth: 1))
            bigStepper(
                label: "Ziel",
                value: GoalFormat.number(draft.customValue),
                caption: draft.customTitle,
                minus: { changeCustom(\.customValue, by: -1, lower: 1) },
                plus: { changeCustom(\.customValue, by: 1, lower: 1) }
            )
            smallStepper(title: "Heute schaffe ich", value: GoalFormat.number(draft.customCurrent)) {
                changeCustom(\.customCurrent, by: -1, lower: 0)
            } plus: {
                changeCustom(\.customCurrent, by: 1, lower: 0)
            }
        }
    }

    private func changeCustom(_ keyPath: WritableKeyPath<GoalDraft, Double>, by step: Double, lower: Double) {
        let next = draft[keyPath: keyPath] + step
        guard next >= lower, next <= 999 else {
            Feedback.play(.error)
            return
        }
        Feedback.play(.tick)
        withAnimation(.premium(0.25)) { draft[keyPath: keyPath] = next }
    }

    private var dateRow: some View {
        Button { showingDate = true } label: {
            HStack(spacing: 14) {
                Image(systemName: "calendar")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(Self.peach)
                    .frame(width: 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text(GoalFormat.day(draft.date))
                        .font(AppPalette.font(16, .bold))
                        .foregroundStyle(AppPalette.textPrimary)
                    Text(dateSubtitle)
                        .font(AppPalette.font(13))
                        .foregroundStyle(AppPalette.textSecondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(AppPalette.textMuted)
            }
            .frame(minHeight: 48)
            .contentShape(Rectangle())
        }
        .buttonStyle(PlayfulPressStyle(scale: 0.98))
    }

    private var dateSubtitle: String {
        let name = draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
        let weeks = draft.weeks
        let span = "in \(weeks) Woche\(weeks == 1 ? "" : "n")"
        return name.isEmpty ? "\(span) · Name hinzufügen" : "\(name) · \(span)"
    }

    // MARK: Lauftage

    private var runDaysSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                PremiumLabel(text: "Lauftage")
                Spacer()
                Text(strengthDays.isEmpty ? "Kraft planst du flexibel" : "Kraft bleibt " + strengthDays.map { GoalPlanSession.weekdayNames[$0 - 1] }.joined(separator: " · "))
                    .font(AppPalette.font(12.5))
                    .foregroundStyle(AppPalette.textMuted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            .padding(.horizontal, 4)
            HStack(spacing: 6) {
                ForEach(1...7, id: \.self) { day in
                    dayChip(day)
                }
            }
        }
    }

    private func dayChip(_ day: Int) -> some View {
        let selected = draft.runDays.contains(day)
        return Button { toggle(day) } label: {
            Text(GoalPlanSession.weekdayNames[day - 1])
                .font(AppPalette.font(14, .bold))
                .foregroundStyle(selected ? AppPalette.bgApp : AppPalette.textSecondary)
                .frame(maxWidth: .infinity)
                .frame(height: 44)
                .background(selected ? Self.peach : Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .contentShape(Rectangle())
        }
        .buttonStyle(PlayfulPressStyle())
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func toggle(_ day: Int) {
        if draft.runDays.contains(day) {
            guard draft.runDays.count > 2 else {
                Feedback.play(.error)
                return
            }
            draft.runDays.remove(day)
        } else {
            draft.runDays.insert(day)
        }
        Feedback.play(.select)
    }

    // MARK: Einschätzung

    private func assessmentCard(_ assessment: GoalAssessment) -> some View {
        let shape = RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous)
        let lilac = AppPalette.lilac
        return VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .center, spacing: 8) {
                Image(systemName: "sparkle")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(lilac)
                PremiumLabel(text: "AyriAI-Einschätzung", color: lilac)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 6)
                ratingPill(assessment)
            }
            HStack(spacing: 8) {
                tile("Heute möglich", value: currentText(assessment), color: AppPalette.textPrimary)
                tile("Ziel", value: targetText, color: Self.peach)
                tile("Nötig", value: neededText(assessment), color: assessment.rating?.color ?? AppPalette.textSecondary)
            }
            Text(assessment.sentence(draft))
                .font(AppPalette.font(14))
                .foregroundStyle(AppPalette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            if assessment.laterDate != nil || assessment.easierTarget != nil {
                suggestions(assessment)
            }
        }
        .padding(18)
        .background(
            LinearGradient(colors: [lilac.opacity(0.10), Color.white.opacity(0.02)], startPoint: .topLeading, endPoint: .bottomTrailing),
            in: shape
        )
        .overlay(shape.strokeBorder(lilac.opacity(0.22), lineWidth: 1))
        .animation(.premium(0.35), value: assessment.rating)
    }

    @ViewBuilder
    private func ratingPill(_ assessment: GoalAssessment) -> some View {
        let title: String = {
            if let rating = assessment.rating { return rating.title }
            switch draft.kind {
            case .run: return "Testlauf zuerst"
            case .strength: return "Schätzung folgt"
            case .custom: return "Startwert fehlt"
            }
        }()
        let color = assessment.rating?.color ?? AppPalette.lilac
        Text(title)
            .font(AppPalette.font(12.5, .heavy))
            .foregroundStyle(color)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .padding(.horizontal, 11)
            .frame(height: 28)
            .background(color.opacity(0.14), in: Capsule())
    }

    private func tile(_ label: String, value: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            PremiumLabel(text: label, size: 9.5)
                .lineLimit(2)
                .minimumScaleFactor(0.85)
            Text(value)
                .font(AppPalette.font(20, .bold))
                .monospacedDigit()
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .contentTransition(.numericText())
        }
        .frame(maxWidth: .infinity, minHeight: 64, alignment: .topLeading)
        .subTile(padding: 12)
    }

    private func currentText(_ assessment: GoalAssessment) -> String {
        guard let current = assessment.current else { return "–" }
        switch draft.kind {
        case .run: return GoalFormat.time(current)
        case .strength: return GoalFormat.kg((current * 2).rounded() / 2)
        case .custom: return GoalFormat.number(current)
        }
    }

    private var targetText: String {
        switch draft.kind {
        case .run: return GoalFormat.time(draft.targetSeconds)
        case .strength: return GoalFormat.kg(draft.targetKg) + (draft.targetReps > 1 ? " × \(draft.targetReps)" : "")
        case .custom: return GoalFormat.number(draft.customValue)
        }
    }

    private func neededText(_ assessment: GoalAssessment) -> String {
        guard let needed = assessment.needed else { return "–" }
        guard needed > 0 else { return "✓" }
        let percent = max(1, Int(needed.rounded()))
        return draft.kind == .run ? "−\(percent) %" : "+\(percent) %"
    }

    private func suggestions(_ assessment: GoalAssessment) -> some View {
        HStack(spacing: 8) {
            if let later = assessment.laterDate {
                suggestionButton("Später: \(GoalFormat.dayShort(later))") {
                    draft.date = later
                }
            }
            if let easier = assessment.easierTarget {
                suggestionButton(easierLabel(easier)) {
                    switch draft.kind {
                    case .run: draft.targetSeconds = easier
                    case .strength: draft.targetKg = easier
                    case .custom: draft.customValue = easier
                    }
                }
            }
        }
    }

    private func easierLabel(_ value: Double) -> String {
        switch draft.kind {
        case .run: return "Zielzeit \(GoalFormat.time(value))"
        case .strength: return "Ziel \(GoalFormat.kg(value))"
        case .custom: return "Ziel \(GoalFormat.number(value))"
        }
    }

    private func suggestionButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button {
            Feedback.play(.select)
            withAnimation(.premium(0.35)) { action() }
        } label: {
            Text(title)
                .font(AppPalette.font(13, .bold))
                .foregroundStyle(AppPalette.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .padding(.horizontal, 12)
                .frame(maxWidth: .infinity)
                .frame(height: 40)
                .background(Color.white.opacity(0.07), in: Capsule())
                .overlay(Capsule().strokeBorder(Color.white.opacity(0.1), lineWidth: 1))
        }
        .buttonStyle(PlayfulPressStyle())
    }

    // MARK: Plan erstellen

    private func createButton(_ assessment: GoalAssessment) -> some View {
        VStack(spacing: 8) {
            if let replacing {
                Text("Ersetzt dein Ziel „\(replacing.title)“ – es wandert ins Archiv.")
                    .font(AppPalette.font(12.5))
                    .foregroundStyle(AppPalette.textMuted)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Button {
                Feedback.play(.press)
                onCreate(assessment.current)
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "sparkle").font(.system(size: 15, weight: .bold))
                    Text("Plan erstellen").font(AppPalette.font(17, .heavy))
                }
                .foregroundStyle(AppPalette.bgApp)
                .frame(maxWidth: .infinity)
                .frame(height: 56)
                .background(AppPalette.textPrimary, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
            .buttonStyle(PlayfulPressStyle())
            .disabled(!draft.isValid)
            .opacity(draft.isValid ? 1 : 0.4)
        }
        .padding(.horizontal, 16)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .background(
            LinearGradient(colors: [AppPalette.bgApp.opacity(0), AppPalette.bgApp.opacity(0.92), AppPalette.bgApp],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
        )
    }

    // MARK: Bausteine

    private func chip(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(AppPalette.font(14.5, .bold))
                .foregroundStyle(selected ? AppPalette.bgApp : AppPalette.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .padding(.horizontal, 10)
                .frame(minWidth: 44)
                .frame(height: 40)
                .background(selected ? Self.peach : Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                .contentShape(Rectangle())
        }
        .buttonStyle(PlayfulPressStyle())
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func bigStepper(label: String, value: String, caption: String,
                            minus: @escaping () -> Void, plus: @escaping () -> Void) -> some View {
        HStack(spacing: 8) {
            roundButton("minus", label: "Weniger", action: minus)
            VStack(spacing: 2) {
                PremiumLabel(text: label, color: AppPalette.textMuted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(value)
                    .font(AppPalette.font(50, .light))
                    .monospacedDigit()
                    .foregroundStyle(AppPalette.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .contentTransition(.numericText())
                Text(caption)
                    .font(AppPalette.font(13.5, .semibold))
                    .foregroundStyle(Self.peach)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .frame(maxWidth: .infinity)
            roundButton("plus", label: "Mehr", action: plus)
        }
    }

    private func smallStepper(title: String, value: String, minus: @escaping () -> Void, plus: @escaping () -> Void) -> some View {
        HStack(spacing: 10) {
            Text(title)
                .font(AppPalette.font(14, .semibold))
                .foregroundStyle(AppPalette.textSecondary)
            Spacer()
            roundButton("minus", label: "\(title) weniger", size: 36, action: minus)
            Text(value)
                .font(AppPalette.font(16, .bold))
                .monospacedDigit()
                .foregroundStyle(AppPalette.textPrimary)
                .frame(minWidth: 44)
                .contentTransition(.numericText())
            roundButton("plus", label: "\(title) mehr", size: 36, action: plus)
        }
        .frame(minHeight: 44)
    }

    private func roundButton(_ icon: String, label: String, size: CGFloat = 50, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: size > 40 ? 17 : 14, weight: .semibold))
                .foregroundStyle(AppPalette.textPrimary)
                .frame(width: size, height: size)
                .background(Color.white.opacity(0.06), in: Circle())
                .overlay(Circle().strokeBorder(Color.white.opacity(0.09), lineWidth: 1))
                .frame(width: max(size, 44), height: max(size, 44))
                .contentShape(Circle())
        }
        .buttonStyle(PlayfulPressStyle())
        .buttonRepeatBehavior(.enabled)
        .accessibilityLabel(label)
    }
}

// MARK: - Datum & Name

private struct GoalDateSheet: View {
    @Binding var draft: GoalDraft
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("Datum & Name")
                    .font(AppPalette.font(20, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                    .padding(.top, 24)
                DatePicker("", selection: $draft.date, in: GoalDraft.dateRange, displayedComponents: .date)
                    .datePickerStyle(.graphical)
                    .labelsHidden()
                    .tint(AppPalette.accentCoral)
                    .environment(\.locale, Locale(identifier: "de_DE"))
                    .subTile(padding: 8)
                VStack(alignment: .leading, spacing: 8) {
                    PremiumLabel(text: "Name (optional)")
                    TextField("z. B. Stadtlauf", text: $draft.name)
                        .font(AppPalette.font(16, .semibold))
                        .foregroundStyle(AppPalette.textPrimary)
                        .submitLabel(.done)
                        .padding(.horizontal, 14)
                        .frame(height: 48)
                        .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Color.white.opacity(0.08), lineWidth: 1))
                }
                Toggle(isOn: $draft.addToCalendar) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("In Kalender eintragen")
                            .font(AppPalette.font(15, .semibold))
                            .foregroundStyle(AppPalette.textPrimary)
                        Text("Termin am \(GoalFormat.day(draft.date)), sobald du den Plan übernimmst.")
                            .font(AppPalette.font(12.5))
                            .foregroundStyle(AppPalette.textMuted)
                    }
                }
                .tint(AppPalette.accentCoral)
                Button {
                    Feedback.play(.select)
                    dismiss()
                } label: {
                    Text("Fertig")
                        .font(AppPalette.font(16, .bold))
                        .foregroundStyle(AppPalette.bgApp)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(AppPalette.textPrimary, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
                .buttonStyle(PlayfulPressStyle())
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(AppPalette.surface.ignoresSafeArea())
        .preferredColorScheme(.dark)
    }
}
