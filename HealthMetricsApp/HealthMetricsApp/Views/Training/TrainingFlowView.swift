import SwiftUI

/// Vollbild-Ablauf "Training starten" (Teil 14): Auswahl → (Cardio: Setup → Countdown →) Live → Abschluss.
/// Es gibt immer nur ein laufendes Training (`ActiveWorkoutController`).
struct TrainingFlowView: View {
    @ObservedObject var controller: ActiveWorkoutController
    @ObservedObject var store: TrainingAvatarStore
    @ObservedObject var goalsStore: FitnessGoalsStore
    let recoveryScore: Double?

    /// Countdown → Live: Kreis in Typfarbe wächst über den Bildschirm.
    @State private var burstColor: Color?
    @State private var burstScale: CGFloat = 0.01
    @State private var burstOpacity: Double = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            NGTrainingBackdrop(oled: isOLED)
                .animation(.easeOut(duration: NGMotion.fade), value: isOLED)
            content
                .transition(.opacity)
            if let burstColor {
                Circle()
                    .fill(burstColor)
                    .frame(width: 80, height: 80)
                    .scaleEffect(burstScale)
                    .opacity(burstOpacity)
                    .allowsHitTesting(false)
                    .ignoresSafeArea()
            }
        }
        .animation(.premium(0.45), value: controller.screen)
        .onChange(of: controller.screen) { old, new in
            guard old == .countdown, new == .live, controller.workout != nil else { return }
            playBurst(NGColor.copper)
        }
        .preferredColorScheme(.dark)
    }

    /// Countdown und Live sind OLED-schwarz, alle anderen Fenster dunkel mit Kupfer-Plasma.
    private var isOLED: Bool {
        switch controller.screen {
        case .countdown, .live: return true
        default: return false
        }
    }

    @ViewBuilder
    private var content: some View {
        switch controller.screen {
        case .picker:
            TrainingPickerView(controller: controller, store: store, recoveryScore: recoveryScore)
        case .setup(let type):
            CardioSetupView(controller: controller, store: store, type: type)
                .transition(.move(edge: .trailing).combined(with: .opacity))
        case .countdown:
            CountdownView(controller: controller)
        case .live:
            if let workout = controller.workout, workout.isStrength {
                StrengthLiveView(controller: controller, store: store)
            } else {
                CardioLiveView(controller: controller)
            }
        case .goalReview:
            GoalReviewView(controller: controller, store: store)
                .transition(.opacity)
        case .summary:
            WorkoutSummaryView(controller: controller, store: store, goalsStore: goalsStore)
        case .log:
            TrainingLogView(controller: controller, store: store)
                .transition(.move(edge: .trailing).combined(with: .opacity))
        }
    }

    private func playBurst(_ color: Color) {
        guard !reduceMotion else { return }
        burstColor = color
        burstScale = 0.01
        burstOpacity = 1
        withAnimation(NGMotion.luxe(0.52)) { burstScale = 24 }
        withAnimation(.easeOut(duration: 0.45).delay(0.56)) { burstOpacity = 0 }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(1100))
            burstColor = nil
        }
    }
}

// MARK: - Auswahl

/// "Training starten" (`1_auswahl.png`): Status-Pillen, Wochenplan-Einheit von heute, Kraft-Vorlagen,
/// Cardio-Arten und "Wiederholen".
struct TrainingPickerView: View {
    @ObservedObject var controller: ActiveWorkoutController
    @ObservedObject var store: TrainingAvatarStore
    @ObservedObject private var weekPlans = WeekPlanStore.shared
    @ObservedObject private var location: LocationTracker
    let recoveryScore: Double?

    @State private var showingHeartRate = false
    @State private var showingTemplates = false

    init(controller: ActiveWorkoutController, store: TrainingAvatarStore, recoveryScore: Double?) {
        self.controller = controller
        self.store = store
        self.recoveryScore = recoveryScore
        _location = ObservedObject(wrappedValue: controller.location)
    }

    private static let headerFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.dateFormat = "EE, d. MMM · HH:mm"
        return formatter
    }()

    private var strengthTemplates: [WorkoutTemplate] { store.templates.filter(\.type.isStrength) }

    /// Heute geplante, noch offene Einheit aus dem übernommenen Wochenplan (Teil 10).
    private var plannedToday: WeekPlan.Session? {
        guard let plan = weekPlans.plan(containing: Date()), plan.adoptedAt != nil else { return nil }
        // Teil 20: Ziel-Einheiten zuerst.
        let open = plan.sessions(on: Date()).filter { $0.status == .planned }
        return open.first { $0.goal != nil } ?? open.first
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                VStack(alignment: .leading, spacing: NGSpace.m) {
                    header
                    pills
                }
                if let plannedToday { planCard(plannedToday) }
                strengthSection
                cardioSection
                if let repeatInfo { repeatSection(repeatInfo) }
                logCard
            }
            .padding(.horizontal, NGLayout.margin)
            .padding(.top, 12)
            .padding(.bottom, 40)
        }
        .scrollIndicators(.hidden)
        .onAppear { controller.warmUp(gps: true) }
        .sheet(isPresented: $showingHeartRate) { HeartRateConnectSheet(monitor: controller.heartRate) }
        .sheet(isPresented: $showingTemplates) { TemplateManagerSheet(store: store) }
    }

    private var header: some View {
        TimelineView(.everyMinute) { context in
            NGWindowHead(kicker: Self.headerFormatter.string(from: context.date), title: "Training starten",
                         onClose: { controller.close() })
        }
    }

    private var pills: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: NGSpace.xs) {
                NGHeartRatePill(monitor: controller.heartRate) {
                    if controller.heartRate.state == .idle { controller.heartRate.connect() }
                    showingHeartRate = true
                }
                NGGPSPill(location: location)
            }
        }
    }

    // MARK: Wochenplan

    private func template(named name: String) -> WorkoutTemplate? {
        store.templates.first { $0.name.caseInsensitiveCompare(name) == .orderedSame }
    }

    private func lastSession(named name: String) -> WorkoutSessionEntry? {
        store.history.first { $0.displayTitle.caseInsensitiveCompare(name) == .orderedSame }
    }

    /// AyriAI-Satz ohne API: Erholung + letzter Wert der ersten Übung.
    private func planSentence(_ session: WeekPlan.Session) -> String {
        var sentence = ""
        if let recoveryScore {
            let rec = Int(recoveryScore.rounded())
            let advice: String
            if rec >= 67 { advice = "grünes Licht für harte Sätze und Wiederholungen" }
            else if rec >= 34 { advice = "normales Training, sauber bleiben" }
            else { advice = "heute lieber locker oder Mobility" }
            sentence = "Erholung \(rec) – \(advice)."
        }
        if session.type.isStrength, let first = template(named: session.template)?.exerciseNames.first,
           let snapshot = store.lastSnapshot(forExercise: first) {
            let weight = snapshot.kg > 0 ? "\(TrainingMath.kgText(snapshot.kg)) kg" : "Körpergewicht"
            sentence += (sentence.isEmpty ? "" : " ") + "Beim \(first) lagst du zuletzt bei \(weight) × \(snapshot.reps)."
        }
        return sentence
    }

    private func planCard(_ session: WeekPlan.Session) -> some View {
        let template = template(named: session.template)
        var parts = [session.startText, "ca. \(session.durationMin) min"]
        if let link = session.goal, !link.detail.isEmpty {
            parts.append(link.detail)
        } else if let template, session.type.isStrength {
            parts.append(template.exerciseNames.count == 1 ? "1 Übung" : "\(template.exerciseNames.count) Übungen")
        }
        if let last = lastSession(named: session.template) { parts.append("zuletzt \(Self.relative(last.date))") }
        let sentence = planSentence(session)
        return VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                NGTypeIcon(type: session.type, mini: true)
                Text("Laut Wochenplan · heute")
                    .ngFont(.meta)
                    .foregroundStyle(NGColor.inkSoft)
                NGBadge(text: "AyriAI")
                Spacer(minLength: 0)
            }
            Text(session.template)
                .ngFont(.title)
                .foregroundStyle(NGColor.ink)
                .lineLimit(2)
                .minimumScaleFactor(0.7)
            NGSessionShape(segments: shape(session, template: template), height: 52,
                           accessibilityText: "Ablauf: " + parts.joined(separator: ", "))
            Text(parts.joined(separator: " · "))
                .ngFont(.meta)
                .foregroundStyle(NGColor.inkMuted)
                .fixedSize(horizontal: false, vertical: true)
            if !sentence.isEmpty {
                Text(sentence)
                    .ngFont(.body)
                    .foregroundStyle(NGColor.inkBody)
                    .fixedSize(horizontal: false, vertical: true)
            }
            NGGoldButton(title: "\(session.template) starten", icon: .play) {
                if session.goal != nil {
                    // Teil 20: Ziel-Einheit mit vorausgefüllten Vorgaben.
                    controller.startGoalSession(session, store: store)
                } else if session.type.isStrength {
                    controller.startStrength(template: template ?? WorkoutTemplate(name: session.template, type: .kraft, exerciseNames: []), store: store)
                } else {
                    controller.showSetup(session.type)
                }
            }
            .padding(.top, 2)
        }
        .padding(NGSpace.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .ngMaterial()
    }

    /// Form der Einheit für die Plan-Karte.
    private func shape(_ session: WeekPlan.Session, template: WorkoutTemplate?) -> [NGShapeSegment] {
        if let template, template.type.isStrength, !template.exerciseNames.isEmpty {
            let kgs = template.exerciseNames.map { name -> Double in
                let kg = store.lastSnapshot(forExercise: name)?.kg ?? 0
                return kg > 0 ? kg : 20
            }
            return NGSessionShapes.strength(kgs: kgs)
        }
        if let link = session.goal {
            let text = session.template + " " + link.detail
            let pace = GoalProgress.paceSeconds(in: link.detail) ?? 300
            if let reps = GoalProgress.repetitions(in: text, pace: pace), reps.rounds > 1 {
                let rest = Double(GoalProgress.restSeconds(in: text, pace: pace) ?? 120)
                return NGSessionShapes.intervals(rounds: reps.rounds, workSeconds: Double(reps.workSeconds),
                                                 restSeconds: rest, edgeSeconds: max(120, min(10, Double(session.durationMin) / 4) * 60))
            }
        }
        return NGSessionShapes.steady
    }

    // MARK: Krafttraining

    private var strengthSection: some View {
        NGWindowSection(title: "Kraft", action: (title: "Vorlagen bearbeiten", run: { showingTemplates = true })) {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: NGSpace.s), GridItem(.flexible())], spacing: NGSpace.s) {
                ForEach(strengthTemplates) { template in
                    NGStartTile(icon: .training, title: template.name, sub: templateSub(template)) {
                        controller.startStrength(template: template, store: store)
                    }
                    .accessibilityLabel("\(template.name) starten, \(templateSub(template))")
                }
                NGStartTile(icon: .plus, iconTone: .gold, title: "Frei", sub: "Übungen unterwegs hinzufügen", dashed: true) {
                    controller.startStrength(template: nil, store: store)
                }
            }
        }
    }

    private func templateSub(_ template: WorkoutTemplate) -> String {
        let count = template.exerciseNames.count == 1 ? "1 Übung" : "\(template.exerciseNames.count) Übungen"
        return count + " · " + (template.lastUsedAt.map { Self.relative($0) } ?? "noch nie")
    }

    // MARK: Cardio

    private var cardioSection: some View {
        NGWindowSection(title: "Cardio") {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: NGSpace.s), GridItem(.flexible())], spacing: NGSpace.s) {
                ForEach(WorkoutType.cardioTypes) { type in
                    NGStartTile(icon: type.ngIcon, title: type.label, sub: type.modeSubtitle, minHeight: 104) {
                        controller.showSetup(type)
                    }
                }
            }
        }
    }

    // MARK: Wiederholen

    private struct RepeatInfo {
        let type: WorkoutType
        let prefs: CardioPrefs
        let last: WorkoutSessionEntry?
    }

    private var repeatInfo: RepeatInfo? {
        guard let raw = UserDefaults.standard.string(forKey: ActiveWorkoutController.lastCardioKey),
              let type = WorkoutType(rawValue: raw), !type.isStrength else { return nil }
        let last = store.history.first { $0.type == type && $0.source != .import }
        return RepeatInfo(type: type, prefs: CardioPrefs.load(for: type), last: last)
    }

    private func repeatSection(_ info: RepeatInfo) -> some View {
        var title = info.type.label
        if info.prefs.mode == .outdoor { title += " draußen" } else if info.type.cardioModes.count > 1 { title += " · \(info.prefs.mode.label)" }
        switch info.prefs.goal.kind {
        case .distance: title += " · \(TrainingMath.decimal(info.prefs.goal.distanceKm, info.prefs.goal.distanceKm.truncatingRemainder(dividingBy: 1) == 0 ? 0 : 1)) km"
        case .time: title += " · \(info.prefs.goal.minutes) min"
        case .intervals: title += " · \(info.prefs.goal.rounds) × \(info.prefs.goal.workSeconds)/\(info.prefs.goal.restSeconds) s"
        default: break
        }
        var parts: [String] = []
        if let last = info.last {
            parts.append(Self.weekday.string(from: last.date))
            if let km = last.distanceKm, km > 0 {
                parts.append("\(TrainingMath.decimal(km, 1)) km")
                if info.type.usesPace { parts.append("Ø \(TrainingMath.pace(Double(last.durationMinutes * 60) / km)) /km") }
            } else {
                parts.append("\(last.durationMinutes) min")
            }
        }
        parts.append("gleiche Einstellungen")
        return NGWindowSection(title: "Wiederholen") {
            HStack(spacing: 14) {
                NGTypeIcon(type: info.type)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(Font(NGFont.uiFont(size: 16, weight: 600, tabular: false)))
                        .foregroundStyle(NGColor.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Text(parts.joined(separator: " · "))
                        .ngFont(.meta)
                        .foregroundStyle(NGColor.inkMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 4)
                NGPlayButton(label: "\(title) direkt starten") {
                    controller.beginCountdown(type: info.type, prefs: info.prefs)
                }
            }
            .padding(14)
            .ngMaterial(radius: 22)
        }
    }

    // MARK: Nachtragen

    private var logCard: some View {
        Button { controller.openLog() } label: {
            HStack(spacing: 14) {
                NGAiOrb(size: 28)
                    .frame(width: 36, height: 36)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Training nachtragen")
                        .font(Font(NGFont.uiFont(size: 16, weight: 600, tabular: false)))
                        .foregroundStyle(NGColor.ink)
                    Text("Sag AyriAI, was du wann gemacht hast – der Puls kommt aus deinen Gesundheitsdaten.")
                        .ngFont(.meta)
                        .foregroundStyle(NGColor.inkMuted)
                        .fixedSize(horizontal: false, vertical: true)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 4)
                NGIcon(name: .chevron, size: 16)
                    .foregroundStyle(NGColor.inkMuted)
            }
            .padding(14)
            .ngMaterial(radius: 22)
            .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .buttonStyle(.ngCard)
    }

    // MARK: Hilfen

    private static let weekday: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.dateFormat = "EE"
        return formatter
    }()

    /// "heute", "gestern", "zuletzt Mo" (diese Woche) bzw. "vor 8 Tagen".
    static func relative(_ date: Date, now: Date = Date()) -> String {
        let calendar = DateHelpers.mondayFirstCalendar
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: calendar.startOfDay(for: now)).day ?? 0
        if days <= 0 { return "heute" }
        if days == 1 { return "gestern" }
        if calendar.isDate(date, equalTo: now, toGranularity: .weekOfYear) { return "zuletzt \(weekday.string(from: date))" }
        return "vor \(days) Tagen"
    }
}

// MARK: - Vorlagen bearbeiten

/// Nachtgold · Vorlagen (TemplatesPage): alle Vorlagen in der Reihenfolge, in der sie in „Training starten“ und
/// „Alle Workouts“ stehen. Je Vorlage: Bearbeiten, Nach oben/unten, Löschen (mit Rückfrage); „Neue Vorlage“ in Gold.
struct TemplateManagerSheet: View {
    @ObservedObject var store: TrainingAvatarStore
    @Environment(\.dismiss) private var dismiss
    @State private var showingNew = false
    @State private var editing: WorkoutTemplate?
    @State private var pendingDelete: WorkoutTemplate?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: NGSpace.m) {
                NGWindowHead(title: "Vorlagen", onClose: { dismiss() })
                if store.templates.isEmpty {
                    Text("Noch keine Vorlagen. Leg eine an, dann startest du sie mit einem Tipp.")
                        .ngFont(.body)
                        .foregroundStyle(NGColor.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(store.templates.enumerated()), id: \.element.id) { index, template in
                            row(template, index: index)
                                .overlay(alignment: .top) {
                                    if index > 0 { Rectangle().fill(NGColor.hairline).frame(height: 0.5) }
                                }
                        }
                    }
                    .padding(.horizontal, NGSpace.l)
                    .ngMaterial()
                    Text("Übungen bleiben Freitext. Bisherige Workouts ändern sich nicht.")
                        .ngFont(.meta)
                        .foregroundStyle(NGColor.inkMuted)
                        .padding(.horizontal, 4)
                }
            }
            .padding(.horizontal, NGLayout.margin)
            .padding(.top, 20)
            .padding(.bottom, 24)
        }
        .safeAreaInset(edge: .bottom) {
            NGGoldButton(title: "Neue Vorlage", icon: .plus) { showingNew = true }
                .padding(.horizontal, NGLayout.margin)
                .padding(.bottom, 8)
        }
        .ngSheetBackground()
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showingNew) {
            NewTemplateSheet { name, type, exercises in
                store.addTemplate(name: name, type: type, exerciseNames: exercises)
            }
        }
        .sheet(item: $editing) { template in
            NewTemplateSheet(initial: template) { name, type, exercises in
                var changed = template
                changed.name = name
                changed.type = type
                changed.exerciseNames = exercises
                store.updateTemplate(changed)
            }
        }
        .confirmationDialog("Vorlage „\(pendingDelete?.name ?? "")“ löschen?",
                            isPresented: Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }),
                            titleVisibility: .visible) {
            Button("Löschen", role: .destructive) {
                if let template = pendingDelete {
                    withAnimation(NGMotion.luxe(0.3)) { store.deleteTemplate(template) }
                }
                pendingDelete = nil
            }
            Button("Abbrechen", role: .cancel) { pendingDelete = nil }
        } message: {
            Text("Bisherige Workouts bleiben erhalten.")
        }
    }

    private func row(_ template: WorkoutTemplate, index: Int) -> some View {
        HStack(spacing: NGSpace.s) {
            NGTypeIcon(type: template.type)
            Button { editing = template } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text(template.name)
                        .font(Font(NGFont.uiFont(size: 16, weight: 600, tabular: false)))
                        .foregroundStyle(NGColor.ink)
                    Text(template.type.isStrength
                         ? (template.exerciseNames.isEmpty ? "Noch keine Übungen" : template.exerciseNames.joined(separator: " · "))
                         : template.type.label)
                        .ngFont(.meta)
                        .foregroundStyle(NGColor.inkMuted)
                        .lineLimit(2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("Bearbeiten")
            Menu {
                Button { editing = template } label: { Label("Bearbeiten", systemImage: "pencil") }
                if index > 0 {
                    Button { withAnimation(NGMotion.luxe(0.3)) { store.moveTemplate(id: template.id, by: -1) } } label: {
                        Label("Nach oben", systemImage: "arrow.up")
                    }
                }
                if index < store.templates.count - 1 {
                    Button { withAnimation(NGMotion.luxe(0.3)) { store.moveTemplate(id: template.id, by: 1) } } label: {
                        Label("Nach unten", systemImage: "arrow.down")
                    }
                }
                Button(role: .destructive) { pendingDelete = template } label: { Label("Löschen", systemImage: "trash") }
            } label: {
                NGIcon(name: .dots, size: 18)
                    .foregroundStyle(NGColor.inkMuted)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Optionen für \(template.name)")
        }
        .padding(.vertical, 10)
    }
}
