import SwiftUI
import UIKit

/// Vela · Einstellungen (Sheet): Titel mit „Fertig“, Profil mit Initialen, gruppierte Listen ohne Symbol-Kacheln – Profil, Ziele, Schlaf,
/// Kalender & AyriAI, Datenquelle, Mitteilungen und Hilfe (App-Tour). Ersetzt das frühere Einstellungs-
/// Sheet; alle Werte wirken direkt in der App (Ziele-/Training-Karte, Wochenplanung, Schlafplan …).
struct AppSettingsView: View {
    /// Direkt anspringen (aus "Startklar" der Tour).
    enum Section: String {
        case goals, sleep, calendar
    }

    let focus: Section?
    /// Vela: Hauptwert der Skala auf Heute.
    @AppStorage(TodayMainMetric.storageKey) private var todayMainRaw = TodayMainMetric.recovery.rawValue
    @ObservedObject var goalsStore: FitnessGoalsStore
    @ObservedObject var apiKeySettings: APIKeySettingsStore
    @ObservedObject var googleHealthAuth: GoogleHealthAuthManager
    @ObservedObject var planner: PlannerStore
    @ObservedObject var preferences: PremiumPreferences
    @ObservedObject var calendar: CalendarService
    /// Typische Aufwachzeit der letzten Nächte (für "Automatisch").
    let typicalWakeMinutes: Int
    let onSetWindDownReminder: (Bool) -> Void
    /// Erinnerungen neu planen (Los-Check, Bettzeit hängt am Schlafplan).
    let onRemindersChanged: () -> Void
    /// Profilwerte geändert (Grundbedarf, Größe, Geburtsdatum) → neu berechnen.
    let onProfileChanged: () -> Void
    let onStartTour: () -> Void
    /// Teil 15: Planer-Seite der aktuellen Phase (für "Planer anpassen").
    let plannerLayout: LayoutPage
    /// Teil 15: Bearbeiten-Modus einer Seite öffnen.
    let onCustomize: (LayoutPage) -> Void
    /// Teil 19: "Pause einlegen" bzw. eine Pause bearbeiten.
    let onPause: (PauseSheetRequest) -> Void
    let onClose: () -> Void
    @ObservedObject var layouts = LayoutStore.shared
    @ObservedObject var detectionStore = TrainingDetectionStore.shared
    @ObservedObject var pauses = PauseStore.shared
    /// Teil 20: Ziele mit Datum.
    @ObservedObject var trainingGoals = GoalStore.shared
    /// Teil 16: Kalorienziel aus Ernährung → Ziele (nur angezeigt).
    @ObservedObject var nutritionGoals = NutritionGoals.shared

    @AppStorage(AppSettings.userNameKey) private var userName = ""
    @AppStorage(AppSettings.wakeMinutesKey) private var wakeMinutes = -1
    @AppStorage(AppSettings.sleepNeedMinutesKey) private var sleepNeedMinutes = AppSettings.defaultSleepNeedMinutes
    @AppStorage("hm.ai.sendEventTitles") private var sendEventTitles = false
    /// Teil 22: angenommene Fokuszeiten aus "Tag planen" in den Kalender eintragen.
    @AppStorage(AppSettings.focusToCalendarKey) private var focusToCalendar = false
    @AppStorage(AppSettings.weekPlanReminderKey) private var weekPlanReminder = true
    @AppStorage(Feedback.soundsKey) private var soundsOn = true
    @AppStorage(Feedback.hapticsKey) private var hapticsOn = true
    /// Teil 14: Bildschirm bleibt während eines Trainings an.
    @AppStorage("hm.settings.keepScreenOn") private var keepScreenOn = true
    @AppStorage(AppSettings.autoMorningTourKey) private var autoMorningTour = true
    @AppStorage(AppSettings.autoEveningIntroKey) private var autoEveningIntro = true
    @AppStorage(AppSettings.closeGratefulKey) private var closeGrateful = false
    @AppStorage(AppSettings.goalsSetKey) private var goalsSet = false
    @AppStorage(AppSettings.sleepSetKey) private var sleepSet = false

    @State private var editor: Editor?

    enum Editor: String, Identifiable {
        case profile, workouts, weight, steps, calories, wake, sleepNeed, aiKey, claudeKey, tips, about, detection, goals
        var id: String { rawValue }
    }

    var body: some View {
        ZStack(alignment: .top) {
            VelaColor.bgRaised.ignoresSafeArea()
            VStack(spacing: 0) {
                header
                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(alignment: .leading, spacing: VelaSpace.s6) {
                            pauseGroup
                            profileCard
                            generalGroup
                            goalsGroup.id(Section.goals)
                            sleepGroup.id(Section.sleep)
                            calendarGroup.id(Section.calendar)
                            dataSourceGroup
                            notificationsGroup
                            flowsGroup
                            dayCloseGroup
                            trainingGroup
                            helpGroup
                        }
                        .padding(.horizontal, VelaLayout.margin)
                        .padding(.top, VelaSpace.s2)
                        .padding(.bottom, VelaSpace.s10)
                    }
                    .scrollIndicators(.hidden)
                    .onAppear {
                        guard let focus else { return }
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                            withAnimation(VelaMotion.standard(VelaMotion.slow)) { proxy.scrollTo(focus, anchor: .top) }
                        }
                    }
                }
            }
        }
        .sheet(item: $editor, onDismiss: {
            onProfileChanged()
            onRemindersChanged()
        }) { item in
            editorView(item)
                .presentationDragIndicator(.visible)
                .preferredColorScheme(.dark)
        }
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            Text("Einstellungen")
                .font(VelaFont.titleL)
                .foregroundStyle(VelaColor.textPrimary)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            Button("Fertig", action: onClose)
                .font(VelaFont.titleS)
                .foregroundStyle(VelaColor.textPrimary)
                .frame(minHeight: VelaLayout.hitTarget)
                .buttonStyle(.plain)
        }
        .padding(.horizontal, VelaLayout.margin)
        .padding(.top, VelaSpace.s6)
        .padding(.bottom, VelaSpace.s3)
    }

    // MARK: Gruppen

    private var initials: String {
        let name = userName.trimmed
        return name.isEmpty ? "Du" : VelaAvatar.initials(from: name)
    }

    private var profileCard: some View {
        Button { editor = .profile } label: {
            HStack(spacing: VelaSpace.s4) {
                VelaAvatar(content: .initials(initials), size: 56)
                VStack(alignment: .leading, spacing: 2) {
                    Text(userName.trimmed.isEmpty ? "Profil" : userName.trimmed)
                        .font(VelaFont.titleM)
                        .foregroundStyle(VelaColor.textPrimary)
                    Text("Name, Geburtsdatum, Größe – sonst aus Health")
                        .font(VelaFont.labelRegular)
                        .foregroundStyle(VelaColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: VelaSpace.s2)
                chevron
            }
            .padding(VelaSpace.s4)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .buttonStyle(VelaCardButtonStyle())
    }

    /// Teil 19: ganz oben – "Pause einlegen", laufende/geplante Pause und der Wochenend-Modus.
    private var pauseGroup: some View {
        group("Pause", footnote: "Ziele, Erinnerungen und Vorschläge machen Pause – gemessen wird weiter.") {
            row("pause.circle", VelaColor.accentRecovery, "Pause einlegen", nil) { onPause(PauseSheetRequest()) }
            if let active = PauseCenter.pauseAt(), let id = active.pauseID, let pause = pauses.pause(id) {
                divider
                row(pause.type.icon, pause.type.color, PauseText.bandTitle(active, now: Date()), pause.end.map { "bis \(PauseText.day($0.addingTimeInterval(-1)))" }) {
                    onPause(PauseSheetRequest(type: pause.type, editing: pause))
                }
            }
            if let upcoming = pauses.upcoming() {
                divider
                row(upcoming.type.icon, upcoming.type.color, "\(upcoming.title) geplant", "ab \(PauseText.day(upcoming.start))") {
                    onPause(PauseSheetRequest(type: upcoming.type, editing: upcoming))
                }
            }
            divider
            row(PauseType.weekend.icon, PauseType.weekend.color, "Wochenend-Modus", pauses.weekend.enabled ? pauses.weekend.summary : "aus") {
                onPause(PauseSheetRequest(type: .weekend))
            }
        }
    }

    private var generalGroup: some View {
        group("Allgemein", footnote: "Tipp: Halte im Tab Körper, auf AyriAge oder im Tab Tag eine Karte gedrückt, um Bereiche anzupassen.") {
            // Vela: Heute hat eine feste Struktur – wählbar ist nur der Hauptwert der Skala.
            Menu {
                Picker("Hauptwert auf Heute", selection: $todayMainRaw) {
                    ForEach(TodayMainMetric.allCases) { metric in
                        Text(metric.title).tag(metric.rawValue)
                    }
                }
            } label: {
                HStack(spacing: VelaSpace.s3) {
                    Text("Hauptwert auf Heute")
                        .font(VelaFont.bodyL)
                        .foregroundStyle(VelaColor.textPrimary)
                    Spacer(minLength: VelaSpace.s2)
                    Text(TodayMainMetric(stored: todayMainRaw).title)
                        .font(VelaFont.bodyM)
                        .foregroundStyle(VelaColor.textSecondary)
                    chevron
                }
                .padding(.horizontal, VelaSpace.s4)
                .frame(minHeight: 56)
                .contentShape(Rectangle())
            }
            divider
            row("waveform.path.ecg", VelaColor.accentRecovery, LayoutPage.body.settingsTitle, layouts.countText(.body)) { onCustomize(.body) }
            divider
            row("hourglass", VelaColor.mood, LayoutPage.age.settingsTitle, layouts.countText(.age)) { onCustomize(.age) }
            divider
            row("checklist", VelaColor.accentRecovery, plannerLayout.settingsTitle, layouts.countText(plannerLayout)) { onCustomize(plannerLayout) }
        }
    }

    private var goalsGroup: some View {
        group("Ziele") {
            row("scope", VelaColor.accentRecovery, "Training pro Woche", "\(goalsStore.targetWeeklyWorkouts)×") { editor = .workouts }
            divider
            row("scalemass", VelaColor.accentRecovery, "Zielgewicht", "\(Self.decimal(goalsStore.targetWeightKg)) kg") { editor = .weight }
            divider
            row("figure.walk", VelaColor.accentRecovery, "Schritte am Tag", PremiumFormat.num(Double(goalsStore.targetSteps))) { editor = .steps }
            divider
            row("flame", VelaColor.accentStrain, "Kalorien am Tag", "\(Int(nutritionGoals.baseTarget)) kcal") { editor = .calories }
        }
    }

    private var sleepGroup: some View {
        group("Schlaf") {
            row("alarm", VelaColor.accentRecovery, "Weckzeit", wakeMinutes >= 0 ? WeekPlan.timeText(wakeMinutes) : "Auto · \(WeekPlan.timeText(typicalWakeMinutes))") { editor = .wake }
            divider
            row("moon", VelaColor.accentRecovery, "Grundbedarf", "\(sleepNeedMinutes / 60):\(String(format: "%02d", sleepNeedMinutes % 60)) h") { editor = .sleepNeed }
        }
    }

    private var calendarGroup: some View {
        group("Kalender & AyriAI", footnote: "Termintitel aus: AyriAI sieht nur, wann du belegt bist – nicht, was du vorhast. AyriAI nutzt Gemini; antwortet Gemini nicht, springt Claude ein (falls hinterlegt).") {
            row("calendar", VelaColor.mood, "Kalender verbinden", calendarStatus) { connectCalendar() }
            divider
            toggleRow("lock", VelaColor.accentRecovery, "Termintitel an AyriAI senden", isOn: $sendEventTitles)
            divider
            toggleRow("calendar.badge.plus", VelaColor.accentStrain, "Fokuszeiten in den Kalender eintragen", isOn: $focusToCalendar)
            divider
            row("sparkle", VelaColor.accentRecovery, "Gemini-Schlüssel", apiKeySettings.hasGeminiKey ? "hinterlegt" : "hinterlegen") { editor = .aiKey }
            divider
            row("sparkles", VelaColor.accentStrain, "Claude-Schlüssel (Ersatz)", apiKeySettings.hasClaudeKey ? "hinterlegt" : "optional") { editor = .claudeKey }
        }
    }

    private var dataSourceGroup: some View {
        group("Datenquelle", footnote: "Google Health (Fitbit-/Wear-OS-Uhr) liefert Schlaf, Puls, Vitalwerte und Workouts; konsumierte Kalorien kommen aus Apple Health.") {
            row("heart.text.square", VelaColor.accentStrain, "Google Health", googleHealthAuth.isConnected ? "● verbunden" : "Verbinden",
                valueColor: googleHealthAuth.isConnected ? VelaColor.stateHighText : nil) {
                if googleHealthAuth.isConnected {
                    googleHealthAuth.disconnect()
                } else {
                    googleHealthAuth.startLogin()
                }
            }
        }
    }

    private var notificationsGroup: some View {
        group("Mitteilungen") {
            toggleRow("bell", VelaColor.accentStrain, "Los-Check", isOn: Binding(
                get: { planner.routines.remindDeparture },
                set: { value in
                    planner.routines.remindDeparture = value
                    onRemindersChanged()
                }
            ))
            divider
            toggleRow("bell", VelaColor.accentRecovery, "Abendroutine", isOn: Binding(
                get: { preferences.windDownReminder },
                set: { onSetWindDownReminder($0) }
            ))
            divider
            toggleRow("bell", VelaColor.accentRecovery, "Wochenplanung am Sonntag", isOn: Binding(
                get: { weekPlanReminder },
                set: { value in
                    weekPlanReminder = value
                    Task { await WeekPlanReminders.scheduleSundayPrompt(enabled: value, requestPermission: true) }
                }
            ))
            divider
            // Teil 12: Klang- & Haptik-Signatur.
            toggleRow("speaker.wave.2", VelaColor.accentRecovery, "Töne", isOn: Binding(
                get: { soundsOn },
                set: { value in
                    soundsOn = value
                    if value { Feedback.play(.success) }
                }
            ))
            divider
            toggleRow("iphone.radiowaves.left.and.right", VelaColor.mood, "Haptik", isOn: Binding(
                get: { hapticsOn },
                set: { value in
                    hapticsOn = value
                    if value { Feedback.play(.tick) }
                }
            ))
        }
    }

    /// Morgen-Tour und Abend-Intro lassen sich abwählen – dann bleibt der Start schlicht.
    private var flowsGroup: some View {
        group("Abläufe", footnote: "Aus: Die App startet direkt. Die Morgen-Tour bleibt über die Zeile auf der Startseite erreichbar.") {
            toggleRow("sun.max", VelaColor.accentStrain, "Morgen-Tour automatisch", isOn: $autoMorningTour)
            divider
            toggleRow("moon", VelaColor.accentRecovery, "Abend-Intro automatisch", isOn: $autoEveningIntro)
            divider
            toggleRow("iphone", VelaColor.accentRecovery, "Bildschirm an beim Training", isOn: $keepScreenOn)
        }
    }

    /// Teil 22: "Tag abschließen" – die Dankbarkeitsfrage ist optional.
    private var dayCloseGroup: some View {
        group("Tag abschließen", footnote: "An: Nach „Was lief gut?“ fragt der Abschluss zusätzlich nach Dankbarkeit (dann 6 Schritte).") {
            toggleRow("heart", VelaColor.accentRecovery, "„Wofür bist du dankbar?“", isOn: $closeGrateful)
        }
    }

    /// Teil 18: Trainingserkennung.
    private var trainingGroup: some View {
        group("Training", footnote: "Ziele mit Datum: AyriAI plant jede Woche darauf hin. Die Trainingserkennung fragt nach, wenn es nach Training aussieht.") {
            row("flag", VelaColor.accentStrain, "Ziele", goalsSummary) { editor = .goals }
            divider
            row("scope", VelaColor.accentRecovery, "Trainingserkennung", detectionStore.settings.enabled ? "An" : "Aus") { editor = .detection }
        }
    }

    /// "1 aktiv · 2 erreicht".
    private var goalsSummary: String {
        let active = trainingGoals.active.count
        let reached = trainingGoals.archive.filter { $0.result?.achieved == true }.count
        var parts: [String] = [active == 0 ? "Keins aktiv" : "\(active) aktiv"]
        if reached > 0 { parts.append("\(reached) erreicht") }
        return parts.joined(separator: " · ")
    }

    private var helpGroup: some View {
        group("Hilfe", footnote: "Die App-Tour zeigt dir in einer Minute die wichtigsten Bereiche.") {
            Button(action: onStartTour) {
                HStack(spacing: VelaSpace.s3) {
                    Text("App-Tour ansehen")
                        .font(VelaFont.bodyL)
                        .foregroundStyle(VelaColor.stateHighText)
                    Spacer()
                }
                .padding(.horizontal, VelaSpace.s4)
                .frame(minHeight: 56)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            divider
            row("questionmark.circle", VelaColor.textSecondary, "Tipps & Erklärungen", nil) { editor = .tips }
            divider
            row("info.circle", VelaColor.textSecondary, "Über Vela Health", AppSettings.appVersion) { editor = .about }
        }
    }

    // MARK: Bausteine

    private func group<Content: View>(_ title: String, footnote: String? = nil, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: VelaSpace.s2) {
            Text(title)
                .font(VelaFont.label)
                .foregroundStyle(VelaColor.textSecondary)
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) {
                content()
            }
            .velaSurface()
            if let footnote {
                Text(footnote)
                    .font(VelaFont.caption)
                    .foregroundStyle(VelaColor.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var divider: some View {
        VelaListDivider()
    }

    private var chevron: some View {
        VelaIcon(name: .chevronRight, size: 16)
            .foregroundStyle(VelaColor.textTertiary)
    }

    /// Zeile „Titel · Wert ›“ (Vela: ohne Symbol-Kachel; `icon`/`color` bleiben für spätere Varianten ungenutzt).
    private func row(_ icon: String, _ color: Color, _ title: String, _ value: String?, valueColor: Color? = nil,
                     action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: VelaSpace.s3) {
                Text(title)
                    .font(VelaFont.bodyL)
                    .foregroundStyle(VelaColor.textPrimary)
                    .lineLimit(2)
                Spacer(minLength: VelaSpace.s2)
                if let value {
                    Text(value)
                        .font(VelaFont.bodyM)
                        .foregroundStyle(valueColor ?? VelaColor.textSecondary)
                        .monospacedDigit()
                        .lineLimit(1)
                }
                chevron
            }
            .padding(.horizontal, VelaSpace.s4)
            .frame(minHeight: 56)
            .contentShape(Rectangle())
        }
        .buttonStyle(VelaRowButtonStyle())
    }

    private func toggleRow(_ icon: String, _ color: Color, _ title: String, isOn: Binding<Bool>) -> some View {
        HStack(spacing: VelaSpace.s3) {
            Text(title)
                .font(VelaFont.bodyL)
                .foregroundStyle(VelaColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: VelaSpace.s2)
            Toggle("", isOn: isOn)
                .labelsHidden()
                .toggleStyle(VelaToggleStyle())
                .fixedSize()
        }
        .padding(.horizontal, VelaSpace.s4)
        .frame(minHeight: 56)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(title)
    }

    private var calendarStatus: String {
        switch calendar.access {
        case .granted: return "Verbunden"
        case .denied: return "In iOS erlauben"
        case .unknown: return "Verbinden"
        }
    }

    /// Fragt nach dem Zugriff (EventKit – enthält auch abonnierte iCloud-/Google-Kalender) bzw. öffnet die
    /// iOS-Einstellungen, wenn der Zugriff abgelehnt wurde.
    private func connectCalendar() {
        switch calendar.access {
        case .unknown:
            Task { await calendar.refresh() }
        case .denied:
            if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
        case .granted:
            break
        }
    }

    static func decimal(_ value: Double) -> String {
        value.truncatingRemainder(dividingBy: 1) == 0 ? String(Int(value)) : String(format: "%.1f", value)
    }

    // MARK: Bearbeiten

    @ViewBuilder
    private func editorView(_ item: Editor) -> some View {
        switch item {
        case .profile:
            SettingsProfileEditor()
                .presentationDetents([.medium, .large])
        case .workouts:
            SettingsStepperEditor(title: "Training pro Woche", value: "\(goalsStore.targetWeeklyWorkouts)×",
                                  caption: "Wirkt auf Ziele, Training-Karte und Wochenplanung.") { step in
                goalsStore.adjustTargetWeeklyWorkouts(by: step)
                goalsSet = true
            }
            .presentationDetents([.height(300)])
        case .weight:
            SettingsStepperEditor(title: "Zielgewicht", value: "\(Self.decimal(goalsStore.targetWeightKg)) kg",
                                  caption: "In 0,5-kg-Schritten.") { step in
                goalsStore.adjustTargetWeight(by: 0.5 * Double(step))
                goalsSet = true
            }
            .presentationDetents([.height(300)])
        case .steps:
            SettingsStepperEditor(title: "Schritte am Tag", value: PremiumFormat.num(Double(goalsStore.targetSteps)),
                                  caption: "In 500er-Schritten.") { step in
                goalsStore.adjustTargetSteps(by: 500 * step)
                goalsSet = true
            }
            .presentationDetents([.height(300)])
        case .calories:
            // Teil 16: Das Kalorienziel wird aus Ziel, Tempo und Verbrauch berechnet (Ernährung → Ziele).
            VStack(spacing: 14) {
                Text("Kalorien am Tag")
                    .font(VelaFont.titleS)
                    .foregroundStyle(VelaColor.textPrimary)
                    .padding(.top, 24)
                Text("\(Int(nutritionGoals.baseTarget)) kcal")
                    .font(VelaFont.titleL)
                    .foregroundStyle(VelaColor.textPrimary)
                    .monospacedDigit()
                Text("Dein Ziel berechnet sich aus Grundumsatz, Alltag, Training und deinem Tempo. Ändern kannst du es unter Ernährung → Ziele.")
                    .font(VelaFont.labelRegular)
                    .foregroundStyle(VelaColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 28)
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity)
            .presentationDetents([.height(280)])
        case .wake:
            SettingsWakeEditor(wakeMinutes: $wakeMinutes, typicalWakeMinutes: typicalWakeMinutes) { sleepSet = true }
                .presentationDetents([.medium])
        case .sleepNeed:
            SettingsStepperEditor(title: "Grundbedarf", value: "\(sleepNeedMinutes / 60):\(String(format: "%02d", sleepNeedMinutes % 60)) h",
                                  caption: "Dein Schlafbedarf ohne Zuschläge für Belastung und Schlafschuld. Wirkt auf Bettzeit, Abend-Intro und Schlafleistung.") { step in
                sleepNeedMinutes = min(10 * 60, max(5 * 60, sleepNeedMinutes + 15 * step))
                sleepSet = true
            }
            .presentationDetents([.height(320)])
        case .aiKey:
            SettingsAIKeyEditor(settings: apiKeySettings, provider: .gemini)
                .presentationDetents([.medium])
        case .claudeKey:
            SettingsAIKeyEditor(settings: apiKeySettings, provider: .claude)
                .presentationDetents([.large])
        case .tips:
            SettingsTipsView()
                .presentationDetents([.large])
        case .about:
            SettingsAboutView()
                .presentationDetents([.medium, .large])
        case .detection:
            TrainingDetectionSettingsView(store: TrainingDetectionStore.shared) { editor = nil }
                .presentationDetents([.large])
        case .goals:
            // Teil 20: Ziele – öffnen bzw. anlegen führt in den Tab Training.
            GoalsSettingsView(
                onOpen: { id in
                    editor = nil
                    trainingGoals.request = .open(id)
                },
                onNew: {
                    editor = nil
                    trainingGoals.request = .create(nil)
                }
            )
            .presentationDetents([.large])
        }
    }
}

// MARK: - Editoren

/// Großer Wert mit − / + (z.B. Training pro Woche, Zielgewicht, Grundbedarf).
private struct SettingsStepperEditor: View {
    let title: String
    let value: String
    let caption: String
    let onStep: (Int) -> Void

    var body: some View {
        VStack(spacing: 18) {
            Text(title)
                .font(VelaFont.titleS)
                .foregroundStyle(VelaColor.textPrimary)
                .padding(.top, 24)
            HStack(spacing: 22) {
                stepButton("minus") { onStep(-1) }
                Text(value)
                    .font(VelaFont.titleL)
                    .foregroundStyle(VelaColor.textPrimary)
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .frame(minWidth: 140)
                stepButton("plus") { onStep(1) }
            }
            Text(caption)
                .font(VelaFont.labelRegular)
                .foregroundStyle(VelaColor.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 28)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity)
        .background(VelaColor.bgRaised.ignoresSafeArea())
        .animation(VelaMotion.standard(VelaMotion.fast), value: value)
    }

    private func stepButton(_ icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(VelaColor.textPrimary)
                .frame(width: 52, height: 52)
                .background(VelaColor.bgOverlay, in: Circle())
        }
        .buttonStyle(VelaPlainPressStyle())
    }
}

/// Weckzeit: automatisch (typische Aufwachzeit) oder fest.
private struct SettingsWakeEditor: View {
    @Binding var wakeMinutes: Int
    let typicalWakeMinutes: Int
    let onChange: () -> Void

    private var automatic: Binding<Bool> {
        Binding(
            get: { wakeMinutes < 0 },
            set: { isAuto in
                wakeMinutes = isAuto ? -1 : typicalWakeMinutes
                onChange()
            }
        )
    }

    private var time: Binding<Date> {
        Binding(
            get: {
                let minutes = wakeMinutes >= 0 ? wakeMinutes : typicalWakeMinutes
                return Calendar.current.startOfDay(for: Date()).addingTimeInterval(Double(minutes) * 60)
            },
            set: { date in
                let components = Calendar.current.dateComponents([.hour, .minute], from: date)
                wakeMinutes = (components.hour ?? 7) * 60 + (components.minute ?? 0)
                onChange()
            }
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Weckzeit")
                .font(VelaFont.titleS)
                .foregroundStyle(VelaColor.textPrimary)
                .frame(maxWidth: .infinity)
                .padding(.top, 24)
            Toggle(isOn: automatic) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Automatisch")
                        .font(VelaFont.bodyM)
                        .foregroundStyle(VelaColor.textPrimary)
                    Text("Typische Aufwachzeit der letzten Nächte: \(WeekPlan.timeText(typicalWakeMinutes))")
                        .font(VelaFont.labelRegular)
                        .foregroundStyle(VelaColor.textSecondary)
                }
            }
            .toggleStyle(VelaToggleStyle())
            if wakeMinutes >= 0 {
                DatePicker("Weckzeit", selection: time, displayedComponents: .hourAndMinute)
                    .datePickerStyle(.wheel)
                    .labelsHidden()
                    .environment(\.locale, Locale(identifier: "de_DE"))
                    .frame(maxWidth: .infinity)
            }
            Text("Wirkt auf Bettzeit, Abend-Intro und Abendroutine.")
                .font(VelaFont.labelRegular)
                .foregroundStyle(VelaColor.textTertiary)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 24)
        .background(VelaColor.bgRaised.ignoresSafeArea())
    }
}

/// Profil: Name (Begrüßungen), Geburtsdatum (AyriAge, Maximalpuls), Größe (BMI, Grundumsatz).
private struct SettingsProfileEditor: View {
    @AppStorage(AppSettings.userNameKey) private var userName = ""
    @AppStorage(AppSettings.birthDateKey) private var birthDate: Double = 0
    @AppStorage(AppSettings.heightCmKey) private var heightCm: Double = 0

    private var birthBinding: Binding<Date> {
        Binding(
            get: { birthDate > 0 ? Date(timeIntervalSince1970: birthDate) : (Calendar.current.date(byAdding: .year, value: -30, to: Date()) ?? Date()) },
            set: { birthDate = $0.timeIntervalSince1970 }
        )
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Profil")
                    .font(VelaFont.titleS)
                    .foregroundStyle(VelaColor.textPrimary)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 24)

                field("Name") {
                    TextField("Dein Vorname (für Begrüßungen)", text: $userName)
                        .font(VelaFont.bodyM)
                        .foregroundStyle(VelaColor.textPrimary)
                        .textInputAutocapitalization(.words)
                        .autocorrectionDisabled()
                }
                field("Geburtsdatum") {
                    DatePicker("Geburtsdatum", selection: birthBinding, in: ...Date(), displayedComponents: .date)
                        .labelsHidden()
                        .environment(\.locale, Locale(identifier: "de_DE"))
                }
                field("Größe") {
                    Stepper(value: Binding(get: { heightCm > 0 ? heightCm : 175 }, set: { heightCm = $0 }), in: 120...220, step: 1) {
                        Text(heightCm > 0 ? "\(Int(heightCm)) cm" : "aus Apple Health")
                            .font(VelaFont.bodyM)
                            .foregroundStyle(VelaColor.textPrimary)
                            .monospacedDigit()
                    }
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
        .background(VelaColor.bgRaised.ignoresSafeArea())
    }

    private func field<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            PremiumLabel(text: title)
            content()
                .padding(.horizontal, 14)
                .frame(minHeight: 48)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(VelaColor.bgBase, in: RoundedRectangle(cornerRadius: VelaRadius.md, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: VelaRadius.md, style: .continuous).strokeBorder(VelaColor.borderDefault, lineWidth: 1))
        }
    }
}

/// Schlüssel für Gemini (Standard) bzw. Claude (Ersatz) hinterlegen, ändern oder entfernen. Beide bleiben nur
/// im Schlüsselbund dieses Geräts.
private struct SettingsAIKeyEditor: View {
    enum Provider {
        case gemini, claude

        var title: String { self == .gemini ? "Gemini-Schlüssel" : "Claude-Schlüssel" }
        var placeholder: String { self == .gemini ? "Gemini-API-Schlüssel" : "Claude-API-Schlüssel (sk-ant-…)" }
        var explanation: String {
            switch self {
            case .gemini:
                return "AyriAI nutzt standardmäßig Gemini – für Briefing, Morgen-Tour, Wochenplanung und mehr. Den Schlüssel gibt es kostenlos in Google AI Studio (aistudio.google.com)."
            case .claude:
                return "Optionaler Ersatz: Antwortet Gemini nicht (Überlastung, Fehler, Zeitüberschreitung), versucht AyriAI es automatisch über Claude. Ohne Gemini-Schlüssel läuft alles über Claude. Den Schlüssel gibt es unter console.anthropic.com – Claude wird nach Verbrauch abgerechnet."
            }
        }
    }

    @ObservedObject var settings: APIKeySettingsStore
    let provider: Provider
    @Environment(\.dismiss) private var dismiss
    @State private var draft = ""
    @State private var workspace = ""
    @State private var loaded = false

    private var stored: String {
        provider == .gemini ? settings.geminiApiKey : settings.claudeApiKey
    }

    private var trimmedDraft: String { draft.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var trimmedWorkspace: String { workspace.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// Neuer Schlüssel oder (bei Claude) geänderte Workspace-ID.
    private var canSave: Bool {
        !trimmedDraft.isEmpty || (provider == .claude && trimmedWorkspace != settings.claudeWorkspaceID)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(provider.title)
                .font(VelaFont.titleS)
                .foregroundStyle(VelaColor.textPrimary)
                .frame(maxWidth: .infinity)
                .padding(.top, 24)
            Text(provider.explanation)
                .font(VelaFont.labelRegular)
                .foregroundStyle(VelaColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            if !stored.isEmpty {
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.circle.fill").font(.footnote)
                    Text("Hinterlegt · endet auf \(String(stored.suffix(4)))").font(VelaFont.label)
                }
                .foregroundStyle(VelaColor.accentRecovery)
            }
            SecureField(stored.isEmpty ? provider.placeholder : "Neuer Schlüssel", text: $draft)
                .font(VelaFont.bodyM)
                .foregroundStyle(VelaColor.textPrimary)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .padding(.horizontal, 14)
                .frame(height: 48)
                .background(VelaColor.bgBase, in: RoundedRectangle(cornerRadius: VelaRadius.md, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: VelaRadius.md, style: .continuous).strokeBorder(VelaColor.borderDefault, lineWidth: 1))
            if provider == .claude {
                TextField("Workspace-ID (optional, wrkspc_…)", text: $workspace)
                    .font(VelaFont.bodyM)
                    .foregroundStyle(VelaColor.textPrimary)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .padding(.horizontal, 14)
                    .frame(height: 48)
                    .background(VelaColor.bgBase, in: RoundedRectangle(cornerRadius: VelaRadius.md, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: VelaRadius.md, style: .continuous).strokeBorder(VelaColor.borderDefault, lineWidth: 1))
                Text("Nur nötig, wenn der Schlüssel keinem Workspace zugeordnet ist (Console → Settings → Workspaces).")
                    .font(VelaFont.caption)
                    .foregroundStyle(VelaColor.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            WeekPlanPrimaryButton(title: trimmedDraft.isEmpty ? "Speichern" : (stored.isEmpty ? "Schlüssel speichern" : "Schlüssel ersetzen")) {
                if !trimmedDraft.isEmpty { save(trimmedDraft) }
                if provider == .claude { settings.claudeWorkspaceID = trimmedWorkspace }
                dismiss()
            }
            .disabled(!canSave)
            .opacity(canSave ? 1 : 0.5)
            if !stored.isEmpty {
                Button(role: .destructive) {
                    save("")
                    dismiss()
                } label: {
                    Text("Schlüssel entfernen")
                        .font(VelaFont.bodyM)
                        .foregroundStyle(VelaColor.accentStrain)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 24)
        .background(VelaColor.bgRaised.ignoresSafeArea())
        .onAppear {
            guard !loaded else { return }
            loaded = true
            workspace = settings.claudeWorkspaceID
        }
    }

    private func save(_ value: String) {
        switch provider {
        case .gemini: settings.geminiApiKey = value
        case .claude: settings.claudeApiKey = value
        }
    }
}

/// Alle Erklärungen der ⓘ-Symbole an einem Ort.
private struct SettingsTipsView: View {
    private static let topics: [MetricInfo] = [
        .dayForm, .recovery, .sleep, .strain, .stress, .vitals, .goals,
        .trainingWeek, .development, .exercise, .ayriAge, .bedtime, .departure,
    ]

    var body: some View {
        NavigationStack {
            List(Self.topics) { topic in
                NavigationLink {
                    MetricInfoSheet(info: topic, values: [])
                } label: {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(topic.title)
                            .font(VelaFont.bodyM)
                            .foregroundStyle(VelaColor.textPrimary)
                        Text(topic.summary)
                            .font(VelaFont.labelRegular)
                            .foregroundStyle(VelaColor.textSecondary)
                            .lineLimit(2)
                    }
                    .padding(.vertical, 4)
                }
                .listRowBackground(VelaColor.bgSurface)
            }
            .scrollContentBackground(.hidden)
            .background(VelaColor.bgRaised.ignoresSafeArea())
            .navigationTitle("Tipps & Erklärungen")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

private struct SettingsAboutView: View {
    var body: some View {
        VStack(spacing: 14) {
            VelaAvatar(content: .ayri, size: 72)
                .padding(.top, 32)
            Text("Vela Health")
                .font(VelaFont.titleM)
                .foregroundStyle(VelaColor.textPrimary)
            Text("Version \(AppSettings.appVersion)")
                .font(VelaFont.labelRegular)
                .foregroundStyle(VelaColor.textSecondary)
                .monospacedDigit()
            Text("Erholung, Schlaf, Belastung und dein Tag – mit AyriAI als Coach. Gesundheitsdaten bleiben auf deinem Gerät; an AyriAI gehen nur kompakte Zusammenfassungen.")
                .font(VelaFont.labelRegular)
                .foregroundStyle(VelaColor.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 28)
            // Teil 16: Quelle der Markenprodukte (Lizenz verlangt Namensnennung).
            VStack(spacing: 4) {
                Text("Datenquellen")
                    .font(VelaFont.caption)
                    .foregroundStyle(VelaColor.textTertiary)
                Text("Markenprodukte und Barcodes: Open Food Facts (openfoodfacts.org), Daten unter der Open Database License (ODbL).")
                    .font(VelaFont.labelRegular)
                    .foregroundStyle(VelaColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 28)
            .padding(.top, 6)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity)
        .background(VelaColor.bgRaised.ignoresSafeArea())
    }
}
