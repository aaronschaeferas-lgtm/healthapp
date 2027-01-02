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
            AppPalette.bgApp.ignoresSafeArea()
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
            guard old == .countdown, new == .live, let type = controller.workout?.type else { return }
            playBurst(type.color)
        }
        .preferredColorScheme(.dark)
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
        withAnimation(.timingCurve(0.16, 1, 0.3, 1, duration: 0.9)) { burstScale = 24 }
        withAnimation(.easeOut(duration: 0.45).delay(0.6)) { burstOpacity = 0 }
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
        ZStack(alignment: .top) {
            ScreenGlow(colors: (AppPalette.fillSuccess.opacity(0.14), AppPalette.accentCoral.opacity(0.06)))
            ScrollView {
                VStack(alignment: .leading, spacing: 26) {
                    header
                    pills
                    if let plannedToday { planCard(plannedToday) }
                    strengthSection
                    cardioSection
                    if let repeatInfo { repeatSection(repeatInfo) }
                    logCard
                }
                .padding(.horizontal, 16)
                .padding(.top, 18)
                .padding(.bottom, 40)
            }
            .scrollIndicators(.hidden)
        }
        .onAppear { controller.warmUp(gps: true) }
        .sheet(isPresented: $showingHeartRate) { HeartRateConnectSheet(monitor: controller.heartRate) }
        .sheet(isPresented: $showingTemplates) { TemplateManagerSheet(store: store) }
    }

    private var header: some View {
        HStack(alignment: .top) {
            TimelineView(.everyMinute) { context in
                VStack(alignment: .leading, spacing: 4) {
                    Text(Self.headerFormatter.string(from: context.date))
                        .font(AppPalette.font(15, .semibold))
                        .foregroundStyle(AppPalette.textSecondary)
                    Text("Training starten")
                        .font(AppPalette.headline(26, .bold))
                        .pulseHeadline(26)
                        .foregroundStyle(AppPalette.textPrimary)
                }
            }
            Spacer()
            IconCircleButton(systemImage: "xmark", accessibilityLabel: "Schließen") { controller.close() }
        }
    }

    private var pills: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                HeartRatePill(monitor: controller.heartRate) {
                    if controller.heartRate.state == .idle { controller.heartRate.connect() }
                    showingHeartRate = true
                }
                gpsPill
            }
        }
    }

    @ViewBuilder
    private var gpsPill: some View {
        switch location.status {
        case .ready: TrainingStatusPill(text: "GPS bereit", icon: "location.circle", color: AppPalette.fillSuccess)
        case .weak: TrainingStatusPill(text: "GPS schwach", icon: "location.circle", color: AppPalette.gold)
        case .waiting: TrainingStatusPill(text: "GPS sucht …", icon: "location.circle", color: AppPalette.textSecondary)
        case .denied: TrainingStatusPill(text: "Standort aus", icon: "location.slash", color: AppPalette.textMuted)
        case .off: EmptyView()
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
            if rec >= 67 { advice = "grünes Licht für schwere Sätze" }
            else if rec >= 34 { advice = "normales Training, sauber bleiben" }
            else { advice = "heute lieber locker oder Mobility" }
            sentence = "Erholung \(rec) % – \(advice)."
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
        var parts: [String] = []
        if let template, session.type.isStrength { parts.append("\(template.exerciseNames.count) Übungen") }
        parts.append("ca. \(session.durationMin) Min.")
        if let last = lastSession(named: session.template) { parts.append("zuletzt \(Self.relative(last.date))") }
        let sentence = planSentence(session)
        let color = session.type.color
        return VStack(alignment: .leading, spacing: 18) {
            HStack {
                PremiumLabel(text: "Laut Wochenplan · heute", color: AppPalette.fillSuccess, size: 11)
                Spacer()
                HStack(spacing: 5) {
                    Image(systemName: "sparkle").font(.system(size: 11, weight: .bold))
                    Text("AyriAI").font(AppPalette.font(13, .bold))
                }
                .foregroundStyle(AppPalette.textSecondary)
            }
            HStack(spacing: 16) {
                Image(systemName: session.icon)
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(color)
                    .frame(width: 64, height: 64)
                    .background(color.opacity(0.12), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(color.opacity(0.3), lineWidth: 1))
                VStack(alignment: .leading, spacing: 4) {
                    Text(session.template)
                        .font(AppPalette.font(28, .bold))
                        .foregroundStyle(AppPalette.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Text(parts.joined(separator: " · "))
                        .font(AppPalette.font(14.5))
                        .foregroundStyle(AppPalette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            if !sentence.isEmpty {
                Text(sentence)
                    .font(AppPalette.font(15.5))
                    .foregroundStyle(AppPalette.textPrimary.opacity(0.9))
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Button {
                if session.goal != nil {
                    // Teil 20: Ziel-Einheit mit vorausgefüllten Vorgaben.
                    controller.startGoalSession(session, store: store)
                } else if session.type.isStrength {
                    controller.startStrength(template: template ?? WorkoutTemplate(name: session.template, type: .kraft, exerciseNames: []), store: store)
                } else {
                    controller.showSetup(session.type)
                }
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "play.fill").font(.system(size: 14, weight: .bold))
                    Text("\(session.template) starten").font(AppPalette.font(17, .bold)).lineLimit(1)
                }
                .foregroundStyle(AppPalette.bgApp)
                .frame(maxWidth: .infinity)
                .frame(height: 56)
                .background(AppPalette.fillSuccess, in: Capsule())
            }
            .buttonStyle(PlayfulPressStyle())
        }
        .padding(22)
        .background(
            AppPalette.surface,
            in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous)
        )
        .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(AppPalette.fillSuccess.opacity(0.28), lineWidth: 1))
    }

    // MARK: Krafttraining

    private var strengthSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                PremiumLabel(text: "Krafttraining", color: AppPalette.textMuted, size: 12)
                Spacer()
                Button("Vorlagen bearbeiten") { showingTemplates = true }
                    .font(AppPalette.font(15, .bold))
                    .foregroundStyle(AppPalette.fillSuccess)
            }
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible())], spacing: 12) {
                ForEach(strengthTemplates) { template in
                    templateCard(template)
                }
                freeCard
            }
        }
    }

    private func templateCard(_ template: WorkoutTemplate) -> some View {
        Button { controller.startStrength(template: template, store: store) } label: {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Image(systemName: "dumbbell.fill")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(AppPalette.fillSuccess)
                        .frame(width: 46, height: 46)
                        .background(AppPalette.fillSuccess.opacity(0.12), in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous).strokeBorder(AppPalette.fillSuccess.opacity(0.25), lineWidth: 1))
                    Spacer()
                    Image(systemName: "play.fill")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(AppPalette.fillSuccess)
                        .frame(width: 40, height: 40)
                        .background(AppPalette.fillSuccess.opacity(0.12), in: Circle())
                }
                Spacer(minLength: 18)
                Text(template.name)
                    .font(AppPalette.font(20, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                Text("\(template.exerciseNames.count) Übungen")
                    .font(AppPalette.font(14.5))
                    .foregroundStyle(AppPalette.textSecondary)
                    .padding(.top, 2)
                Text(template.lastUsedAt.map { Self.relative($0) } ?? "noch nie")
                    .font(AppPalette.font(13.5))
                    .foregroundStyle(AppPalette.textMuted)
                    .padding(.top, 2)
            }
            .padding(18)
            .frame(maxWidth: .infinity, minHeight: 168, alignment: .leading)
            .background(Color.white.opacity(0.035), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(Color.white.opacity(0.07), lineWidth: 1))
        }
        .buttonStyle(PlayfulPressStyle())
    }

    private var freeCard: some View {
        Button { controller.startStrength(template: nil, store: store) } label: {
            VStack(alignment: .leading, spacing: 0) {
                Image(systemName: "plus")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(AppPalette.textSecondary)
                    .frame(width: 46, height: 46)
                    .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))
                Spacer(minLength: 18)
                Text("Frei")
                    .font(AppPalette.font(20, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                Text("Übungen unterwegs hinzufügen")
                    .font(AppPalette.font(14.5))
                    .foregroundStyle(AppPalette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 2)
            }
            .padding(18)
            .frame(maxWidth: .infinity, minHeight: 168, alignment: .leading)
            .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(Color.white.opacity(0.16), style: StrokeStyle(lineWidth: 1.2, dash: [5, 4])))
        }
        .buttonStyle(PlayfulPressStyle())
    }

    // MARK: Cardio

    private var cardioSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            PremiumLabel(text: "Cardio", color: AppPalette.textMuted, size: 12)
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible())], spacing: 12) {
                ForEach(WorkoutType.cardioTypes) { type in
                    Button { controller.showSetup(type) } label: {
                        HStack(spacing: 14) {
                            Image(systemName: type.systemImage)
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundStyle(type.color)
                                .frame(width: 50, height: 50)
                                .background(type.color.opacity(0.12), in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous).strokeBorder(type.color.opacity(0.25), lineWidth: 1))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(type.label)
                                    .font(AppPalette.font(17, .bold))
                                    .foregroundStyle(AppPalette.textPrimary)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.8)
                                Text(type.modeSubtitle)
                                    .font(AppPalette.font(13))
                                    .foregroundStyle(AppPalette.textMuted)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.8)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(14)
                        .frame(maxWidth: .infinity, minHeight: 80)
                        .background(Color.white.opacity(0.035), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(Color.white.opacity(0.07), lineWidth: 1))
                    }
                    .buttonStyle(PlayfulPressStyle())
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
        case .time: title += " · \(info.prefs.goal.minutes) Min."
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
                parts.append("\(last.durationMinutes) Min.")
            }
        }
        parts.append("gleiche Einstellungen")
        let color = info.type.color
        return VStack(alignment: .leading, spacing: 12) {
            PremiumLabel(text: "Wiederholen", color: AppPalette.textMuted, size: 12)
            HStack(spacing: 14) {
                Image(systemName: info.type.systemImage)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(color)
                    .frame(width: 44)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(AppPalette.font(17, .bold))
                        .foregroundStyle(AppPalette.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Text(parts.joined(separator: " · "))
                        .font(AppPalette.font(13.5))
                        .foregroundStyle(AppPalette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 4)
                Button { controller.beginCountdown(type: info.type, prefs: info.prefs) } label: {
                    Image(systemName: "play.fill")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(AppPalette.bgApp)
                        .frame(width: 52, height: 52)
                        .background(color, in: Circle())
                }
                .buttonStyle(PlayfulPressStyle())
                .accessibilityLabel("\(title) direkt starten")
            }
            .padding(16)
            .background(color.opacity(0.07), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(color.opacity(0.22), lineWidth: 1))
        }
    }

    // MARK: Nachtragen

    private var logCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            PremiumLabel(text: "Nachtragen", color: AppPalette.textMuted, size: 12)
            Button { controller.openLog() } label: {
                HStack(spacing: 14) {
                    Image(systemName: "sparkle")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(AppPalette.lilac)
                        .frame(width: 50, height: 50)
                        .background(AppPalette.lilac.opacity(0.12), in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Training nachtragen")
                            .font(AppPalette.font(17, .bold))
                            .foregroundStyle(AppPalette.textPrimary)
                        Text("Sag AyriAI, was du wann gemacht hast – Puls kommt aus Google Health.")
                            .font(AppPalette.font(13))
                            .foregroundStyle(AppPalette.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .multilineTextAlignment(.leading)
                    }
                    Spacer(minLength: 4)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(AppPalette.textMuted)
                }
                .padding(16)
                .background(AppPalette.lilac.opacity(0.06), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(AppPalette.lilac.opacity(0.22), lineWidth: 1))
            }
            .buttonStyle(PlayfulPressStyle())
        }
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

/// Bestehende Vorlagenverwaltung: Kraft-Vorlagen ansehen, löschen und neu anlegen.
struct TemplateManagerSheet: View {
    @ObservedObject var store: TrainingAvatarStore
    @Environment(\.dismiss) private var dismiss
    @State private var showingNew = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Vorlagen")
                    .font(AppPalette.font(22, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                Spacer()
                IconCircleButton(systemImage: "xmark", accessibilityLabel: "Schließen") { dismiss() }
            }
            ScrollView {
                VStack(spacing: 10) {
                    ForEach(store.templates.filter(\.type.isStrength)) { template in
                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(template.name)
                                    .font(AppPalette.font(16, .bold))
                                    .foregroundStyle(AppPalette.textPrimary)
                                Text(template.exerciseNames.joined(separator: " · "))
                                    .font(AppPalette.font(12.5))
                                    .foregroundStyle(AppPalette.textSecondary)
                                    .lineLimit(2)
                            }
                            Spacer()
                            Button {
                                withAnimation(.premium(0.3)) { store.deleteTemplate(template) }
                            } label: {
                                Image(systemName: "trash")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(AppPalette.accentRed)
                                    .frame(width: 40, height: 40)
                                    .background(AppPalette.accentRed.opacity(0.1), in: Circle())
                            }
                            .buttonStyle(PlayfulPressStyle())
                            .accessibilityLabel("\(template.name) löschen")
                        }
                        .padding(14)
                        .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
                    }
                }
            }
            Button { showingNew = true } label: {
                HStack(spacing: 8) {
                    Image(systemName: "plus").font(.system(size: 15, weight: .bold))
                    Text("Neue Vorlage").font(AppPalette.font(16, .bold))
                }
                .foregroundStyle(AppPalette.bgApp)
                .frame(maxWidth: .infinity)
                .frame(height: 52)
                .background(AppPalette.fillSuccess, in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
            }
            .buttonStyle(PlayfulPressStyle())
        }
        .padding(20)
        .background(AppPalette.bgApp.ignoresSafeArea())
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .sheet(isPresented: $showingNew) {
            NewTemplateSheet { name, type, exercises in
                store.addTemplate(name: name, type: type, exerciseNames: exercises)
            }
        }
    }
}
