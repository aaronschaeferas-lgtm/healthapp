import SwiftUI
import UIKit

/// Einstellungen (Teil 11, `4_einstellungen.png`) als Vollbild-Ebene von unten: Profil, Ziele, Schlaf,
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
            ScreenGlow(style: .home)
            VStack(spacing: 0) {
                header
                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(alignment: .leading, spacing: 22) {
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
                        .padding(.horizontal, 16)
                        .padding(.top, 8)
                        .padding(.bottom, 40)
                    }
                    .scrollIndicators(.hidden)
                    .onAppear {
                        guard let focus else { return }
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                            withAnimation(PremiumMotion.ease(0.6)) { proxy.scrollTo(focus, anchor: .top) }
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
        ZStack {
            Text("Einstellungen")
                .font(AppPalette.font(17, .bold))
                .foregroundStyle(AppPalette.textPrimary)
            HStack {
                Spacer()
                Button("Fertig", action: onClose)
                    .font(AppPalette.font(16, .bold))
                    .foregroundStyle(AppPalette.fillSuccess)
                    .frame(minHeight: 44)
                    .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .padding(.bottom, 8)
    }

    // MARK: Gruppen

    private var profileCard: some View {
        Button { editor = .profile } label: {
            HStack(spacing: 14) {
                AuroraOrb(size: 52, showsHalo: false)
                VStack(alignment: .leading, spacing: 3) {
                    Text(userName.trimmed.isEmpty ? "Dein Profil" : userName.trimmed)
                        .font(AppPalette.font(18, .bold))
                        .foregroundStyle(AppPalette.textPrimary)
                    Text("Profil, Geburtsdatum, Größe")
                        .font(AppPalette.font(13))
                        .foregroundStyle(AppPalette.textSecondary)
                }
                Spacer()
                chevron
            }
            .padding(16)
            .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(Color.white.opacity(0.08), lineWidth: 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(PlayfulPressStyle(scale: 0.98))
    }

    /// Teil 19: ganz oben – "Pause einlegen", laufende/geplante Pause und der Wochenend-Modus.
    private var pauseGroup: some View {
        group("Pause", footnote: "Ziele, Erinnerungen und Vorschläge machen Pause – gemessen wird weiter.") {
            row("pause.circle", AppPalette.lilac, "Pause einlegen", nil) { onPause(PauseSheetRequest()) }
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
                HStack(spacing: 14) {
                    iconTile("scope", AppPalette.fillSuccess)
                    Text("Hauptwert auf Heute")
                        .font(AppPalette.font(15, .medium))
                        .foregroundStyle(AppPalette.textPrimary)
                    Spacer(minLength: 8)
                    Text(TodayMainMetric(stored: todayMainRaw).title)
                        .font(AppPalette.font(14))
                        .foregroundStyle(AppPalette.textSecondary)
                    chevron
                }
                .padding(.horizontal, 14)
                .frame(minHeight: 52)
                .contentShape(Rectangle())
            }
            divider
            row("waveform.path.ecg", AppPalette.accentBlue, LayoutPage.body.settingsTitle, layouts.countText(.body)) { onCustomize(.body) }
            divider
            row("hourglass", AppPalette.age, LayoutPage.age.settingsTitle, layouts.countText(.age)) { onCustomize(.age) }
            divider
            row("checklist", AppPalette.accentBlue, plannerLayout.settingsTitle, layouts.countText(plannerLayout)) { onCustomize(plannerLayout) }
        }
    }

    private var goalsGroup: some View {
        group("Ziele") {
            row("scope", AppPalette.fillSuccess, "Training pro Woche", "\(goalsStore.targetWeeklyWorkouts)×") { editor = .workouts }
            divider
            row("scalemass", AppPalette.fillSuccess, "Zielgewicht", "\(Self.decimal(goalsStore.targetWeightKg)) kg") { editor = .weight }
            divider
            row("figure.walk", AppPalette.accentBlue, "Schritte am Tag", PremiumFormat.num(Double(goalsStore.targetSteps))) { editor = .steps }
            divider
            row("flame", AppPalette.accentCoral, "Kalorien am Tag", "\(Int(nutritionGoals.baseTarget)) kcal") { editor = .calories }
        }
    }

    private var sleepGroup: some View {
        group("Schlaf") {
            row("alarm", AppPalette.accentBlue, "Weckzeit", wakeMinutes >= 0 ? WeekPlan.timeText(wakeMinutes) : "Auto · \(WeekPlan.timeText(typicalWakeMinutes))") { editor = .wake }
            divider
            row("moon", AppPalette.lilac, "Grundbedarf", "\(sleepNeedMinutes / 60):\(String(format: "%02d", sleepNeedMinutes % 60)) h") { editor = .sleepNeed }
        }
    }

    private var calendarGroup: some View {
        group("Kalender & AyriAI", footnote: "Termintitel aus: AyriAI sieht nur, wann du belegt bist – nicht, was du vorhast. AyriAI nutzt Gemini; antwortet Gemini nicht, springt Claude ein (falls hinterlegt).") {
            row("calendar", AppPalette.age, "Kalender verbinden", calendarStatus) { connectCalendar() }
            divider
            toggleRow("lock", AppPalette.lilac, "Termintitel an AyriAI senden", isOn: $sendEventTitles)
            divider
            toggleRow("calendar.badge.plus", AppPalette.accentCoral, "Fokuszeiten in den Kalender eintragen", isOn: $focusToCalendar)
            divider
            row("sparkle", AppPalette.lilac, "Gemini-Schlüssel", apiKeySettings.hasGeminiKey ? "hinterlegt" : "hinterlegen") { editor = .aiKey }
            divider
            row("sparkles", AppPalette.accentCoral, "Claude-Schlüssel (Ersatz)", apiKeySettings.hasClaudeKey ? "hinterlegt" : "optional") { editor = .claudeKey }
        }
    }

    private var dataSourceGroup: some View {
        group("Datenquelle", footnote: "Google Health (Fitbit-/Wear-OS-Uhr) liefert Schlaf, Puls, Vitalwerte und Workouts; konsumierte Kalorien kommen aus Apple Health.") {
            row("heart.text.square", AppPalette.accentRed, "Google Health", googleHealthAuth.isConnected ? "Verbunden" : "Verbinden") {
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
            toggleRow("bell", AppPalette.accentCoral, "Los-Check", isOn: Binding(
                get: { planner.routines.remindDeparture },
                set: { value in
                    planner.routines.remindDeparture = value
                    onRemindersChanged()
                }
            ))
            divider
            toggleRow("bell", AppPalette.lilac, "Abendroutine", isOn: Binding(
                get: { preferences.windDownReminder },
                set: { onSetWindDownReminder($0) }
            ))
            divider
            toggleRow("bell", AppPalette.fillSuccess, "Wochenplanung am Sonntag", isOn: Binding(
                get: { weekPlanReminder },
                set: { value in
                    weekPlanReminder = value
                    Task { await WeekPlanReminders.scheduleSundayPrompt(enabled: value, requestPermission: true) }
                }
            ))
            divider
            // Teil 12: Klang- & Haptik-Signatur.
            toggleRow("speaker.wave.2", AppPalette.accentBlue, "Töne", isOn: Binding(
                get: { soundsOn },
                set: { value in
                    soundsOn = value
                    if value { Feedback.play(.success) }
                }
            ))
            divider
            toggleRow("iphone.radiowaves.left.and.right", AppPalette.age, "Haptik", isOn: Binding(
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
            toggleRow("sun.max", AppPalette.accentCoral, "Morgen-Tour automatisch", isOn: $autoMorningTour)
            divider
            toggleRow("moon", AppPalette.accentBlue, "Abend-Intro automatisch", isOn: $autoEveningIntro)
            divider
            toggleRow("iphone", AppPalette.fillSuccess, "Bildschirm an beim Training", isOn: $keepScreenOn)
        }
    }

    /// Teil 22: "Tag abschließen" – die Dankbarkeitsfrage ist optional.
    private var dayCloseGroup: some View {
        group("Tag abschließen", footnote: "An: Nach „Was lief gut?“ fragt der Abschluss zusätzlich nach Dankbarkeit (dann 6 Schritte).") {
            toggleRow("heart", AppPalette.lilac, "„Wofür bist du dankbar?“", isOn: $closeGrateful)
        }
    }

    /// Teil 18: Trainingserkennung.
    private var trainingGroup: some View {
        group("Training", footnote: "Ziele mit Datum: AyriAI plant jede Woche darauf hin. Die Trainingserkennung fragt nach, wenn es nach Training aussieht.") {
            row("flag", AppPalette.accentCoral, "Ziele", goalsSummary) { editor = .goals }
            divider
            row("scope", AppPalette.fillSuccess, "Trainingserkennung", detectionStore.settings.enabled ? "An" : "Aus") { editor = .detection }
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
                HStack(spacing: 14) {
                    iconTile("sparkle", AppPalette.fillSuccess)
                    Text("App-Tour ansehen")
                        .font(AppPalette.font(15, .bold))
                        .foregroundStyle(AppPalette.fillSuccess)
                    Spacer()
                }
                .padding(.horizontal, 14)
                .frame(minHeight: 52)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            divider
            row("questionmark.circle", AppPalette.textSecondary, "Tipps & Erklärungen", nil) { editor = .tips }
            divider
            row("info.circle", AppPalette.textSecondary, "Über Vela Health", AppSettings.appVersion) { editor = .about }
        }
    }

    // MARK: Bausteine

    private func group<Content: View>(_ title: String, footnote: String? = nil, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title.uppercased())
                .font(AppPalette.font(10.5, .heavy))
                .tracking(1.4)
                .foregroundStyle(AppPalette.textMuted)
                .padding(.leading, 6)
            VStack(spacing: 0) {
                content()
            }
            .background(Color.white.opacity(0.035), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(Color.white.opacity(0.07), lineWidth: 1))
            if let footnote {
                Text(footnote)
                    .font(AppPalette.font(12))
                    .foregroundStyle(AppPalette.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 6)
            }
        }
    }

    private var divider: some View {
        Rectangle().fill(Color.white.opacity(0.06)).frame(height: 1).padding(.leading, 58)
    }

    private var chevron: some View {
        Image(systemName: "chevron.right")
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(AppPalette.textMuted)
    }

    private func iconTile(_ icon: String, _ color: Color) -> some View {
        Image(systemName: icon)
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(color)
            .frame(width: 30, height: 30)
            .background(color.opacity(0.14), in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))
    }

    private func row(_ icon: String, _ color: Color, _ title: String, _ value: String?, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 14) {
                iconTile(icon, color)
                Text(title)
                    .font(AppPalette.font(15, .medium))
                    .foregroundStyle(AppPalette.textPrimary)
                Spacer(minLength: 8)
                if let value {
                    Text(value)
                        .font(AppPalette.font(14))
                        .foregroundStyle(AppPalette.textSecondary)
                        .monospacedDigit()
                        .lineLimit(1)
                }
                chevron
            }
            .padding(.horizontal, 14)
            .frame(minHeight: 52)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func toggleRow(_ icon: String, _ color: Color, _ title: String, isOn: Binding<Bool>) -> some View {
        HStack(spacing: 14) {
            iconTile(icon, color)
            Toggle(isOn: isOn) {
                Text(title)
                    .font(AppPalette.font(15, .medium))
                    .foregroundStyle(AppPalette.textPrimary)
            }
            .tint(AppPalette.fillSuccess)
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 52)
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
                    .font(AppPalette.font(17, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                    .padding(.top, 24)
                Text("\(Int(nutritionGoals.baseTarget)) kcal")
                    .font(AppPalette.font(34, .semibold))
                    .foregroundStyle(AppPalette.textPrimary)
                    .monospacedDigit()
                Text("Dein Ziel berechnet sich aus Grundumsatz, Alltag, Training und deinem Tempo. Ändern kannst du es unter Ernährung → Ziele.")
                    .font(AppPalette.font(13))
                    .foregroundStyle(AppPalette.textSecondary)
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
                .font(AppPalette.font(17, .bold))
                .foregroundStyle(AppPalette.textPrimary)
                .padding(.top, 24)
            HStack(spacing: 22) {
                stepButton("minus") { onStep(-1) }
                Text(value)
                    .font(AppPalette.font(34, .semibold))
                    .foregroundStyle(AppPalette.textPrimary)
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .frame(minWidth: 140)
                stepButton("plus") { onStep(1) }
            }
            Text(caption)
                .font(AppPalette.font(13))
                .foregroundStyle(AppPalette.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 28)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity)
        .background(AppPalette.surface.ignoresSafeArea())
        .animation(.snappy, value: value)
    }

    private func stepButton(_ icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(AppPalette.textPrimary)
                .frame(width: 52, height: 52)
                .background(Color.white.opacity(0.08), in: Circle())
        }
        .buttonStyle(PlayfulPressStyle())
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
                .font(AppPalette.font(17, .bold))
                .foregroundStyle(AppPalette.textPrimary)
                .frame(maxWidth: .infinity)
                .padding(.top, 24)
            Toggle(isOn: automatic) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Automatisch")
                        .font(AppPalette.font(15, .semibold))
                        .foregroundStyle(AppPalette.textPrimary)
                    Text("Typische Aufwachzeit der letzten Nächte: \(WeekPlan.timeText(typicalWakeMinutes))")
                        .font(AppPalette.font(12.5))
                        .foregroundStyle(AppPalette.textSecondary)
                }
            }
            .tint(AppPalette.fillSuccess)
            if wakeMinutes >= 0 {
                DatePicker("Weckzeit", selection: time, displayedComponents: .hourAndMinute)
                    .datePickerStyle(.wheel)
                    .labelsHidden()
                    .environment(\.locale, Locale(identifier: "de_DE"))
                    .frame(maxWidth: .infinity)
            }
            Text("Wirkt auf Bettzeit, Abend-Intro und Abendroutine.")
                .font(AppPalette.font(12.5))
                .foregroundStyle(AppPalette.textMuted)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 24)
        .background(AppPalette.surface.ignoresSafeArea())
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
                    .font(AppPalette.font(17, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 24)

                field("Name") {
                    TextField("Dein Vorname (für Begrüßungen)", text: $userName)
                        .font(AppPalette.font(15))
                        .foregroundStyle(AppPalette.textPrimary)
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
                            .font(AppPalette.font(15, .semibold))
                            .foregroundStyle(AppPalette.textPrimary)
                            .monospacedDigit()
                    }
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
        .background(AppPalette.surface.ignoresSafeArea())
    }

    private func field<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            PremiumLabel(text: title)
            content()
                .padding(.horizontal, 14)
                .frame(minHeight: 48)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))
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
                .font(AppPalette.font(17, .bold))
                .foregroundStyle(AppPalette.textPrimary)
                .frame(maxWidth: .infinity)
                .padding(.top, 24)
            Text(provider.explanation)
                .font(AppPalette.font(13))
                .foregroundStyle(AppPalette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            if !stored.isEmpty {
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.circle.fill").font(.system(size: 12, weight: .bold))
                    Text("Hinterlegt · endet auf \(String(stored.suffix(4)))").font(AppPalette.font(12.5, .bold))
                }
                .foregroundStyle(AppPalette.fillSuccess)
            }
            SecureField(stored.isEmpty ? provider.placeholder : "Neuer Schlüssel", text: $draft)
                .font(AppPalette.font(15))
                .foregroundStyle(AppPalette.textPrimary)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .padding(.horizontal, 14)
                .frame(height: 48)
                .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))
            if provider == .claude {
                TextField("Workspace-ID (optional, wrkspc_…)", text: $workspace)
                    .font(AppPalette.font(15))
                    .foregroundStyle(AppPalette.textPrimary)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .padding(.horizontal, 14)
                    .frame(height: 48)
                    .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))
                Text("Nur nötig, wenn der Schlüssel keinem Workspace zugeordnet ist (Console → Settings → Workspaces).")
                    .font(AppPalette.font(12))
                    .foregroundStyle(AppPalette.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            WeekPlanPrimaryButton(title: trimmedDraft.isEmpty ? "Speichern" : (stored.isEmpty ? "Schlüssel speichern" : "Schlüssel ersetzen"), icon: "checkmark") {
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
                        .font(AppPalette.font(14.5, .bold))
                        .foregroundStyle(AppPalette.accentRed)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 24)
        .background(AppPalette.surface.ignoresSafeArea())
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
                            .font(AppPalette.font(15, .semibold))
                            .foregroundStyle(AppPalette.textPrimary)
                        Text(topic.summary)
                            .font(AppPalette.font(12.5))
                            .foregroundStyle(AppPalette.textSecondary)
                            .lineLimit(2)
                    }
                    .padding(.vertical, 4)
                }
                .listRowBackground(Color.white.opacity(0.04))
            }
            .scrollContentBackground(.hidden)
            .background(AppPalette.surface.ignoresSafeArea())
            .navigationTitle("Tipps & Erklärungen")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

private struct SettingsAboutView: View {
    var body: some View {
        VStack(spacing: 14) {
            AuroraOrb(size: 72)
                .padding(.top, 32)
            Text("Vela Health")
                .font(AppPalette.headline(22, .bold))
                .pulseHeadline(22)
                .foregroundStyle(AppPalette.textPrimary)
            Text("Version \(AppSettings.appVersion)")
                .font(AppPalette.font(13))
                .foregroundStyle(AppPalette.textSecondary)
                .monospacedDigit()
            Text("Erholung, Schlaf, Belastung und dein Tag – mit AyriAI als Coach. Gesundheitsdaten bleiben auf deinem Gerät; an AyriAI gehen nur kompakte Zusammenfassungen.")
                .font(AppPalette.font(13.5))
                .foregroundStyle(AppPalette.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 28)
            // Teil 16: Quelle der Markenprodukte (Lizenz verlangt Namensnennung).
            VStack(spacing: 4) {
                Text("Datenquellen")
                    .font(AppPalette.font(12, .bold))
                    .foregroundStyle(AppPalette.textMuted)
                Text("Markenprodukte und Barcodes: Open Food Facts (openfoodfacts.org), Daten unter der Open Database License (ODbL).")
                    .font(AppPalette.font(12.5))
                    .foregroundStyle(AppPalette.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 28)
            .padding(.top, 6)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity)
        .background(AppPalette.surface.ignoresSafeArea())
    }
}
