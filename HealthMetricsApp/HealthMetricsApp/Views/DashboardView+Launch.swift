import SwiftUI

// Start-Ablauf: Auftakt (Nachtgold), danach am Morgen die Morgen-Tour; altes Abend-Intro (Teil 8) nur noch als Code.
extension DashboardView {
    // MARK: - Auftakt & Morgen-Tour

    /// Tour fällig: heute noch nicht gesehen und vor 14 Uhr (Startargument `-forceTour` erzwingt sie).
    static func tourDue(_ stored: String?, now: Date = Date()) -> Bool {
        if ProcessInfo.processInfo.arguments.contains("-forceTour") { return true }
        guard AppSettings.autoMorningTour else { return false }
        // Teil 19: Krank → keine Tour (die Krank-Karte fragt stattdessen).
        if let pause = PauseCenter.pauseAt(now), pause.type == .sick, pause.effects.tour { return false }
        return stored != CheckInDay.key(now) && Calendar.current.component(.hour, from: now) < 14
    }

    /// Jeder Start beginnt mit dem Auftakt; die Morgen-Tour öffnet sich erst danach (`finishLaunch`).
    static func initialLaunch(planner: PlannerStore) -> Launch { .splash }

    /// Der logische Tag, zu dem der Abend gehört (bis Wecker − 90 Min. noch der Vortag, Teil 13).
    static func eveningDay(_ now: Date = Date()) -> Date {
        PlannerPhaseCalculator.current(now: now).logicalDay
    }

    /// Abend-Intro fällig: Planer-Phase Abend (Teil 13), an diesem Abend noch nicht gezeigt, Tag nicht
    /// abgeschlossen und Abendroutine nicht komplett (Startargument `-forceEvening` erzwingt es).
    static func eveningDue(planner: PlannerStore, now: Date = Date()) -> Bool {
        if ProcessInfo.processInfo.arguments.contains("-forceEvening") { return true }
        let phase = PlannerPhaseCalculator.current(now: now)
        guard AppSettings.autoEveningIntro, phase.phase == .evening else { return false }
        let day = phase.logicalDay
        guard UserDefaults.standard.string(forKey: eveningDayKey) != CheckInDay.key(day) else { return false }
        let state = planner.state(for: day)
        let steps = planner.routines.evening
        let complete = !steps.isEmpty && steps.allSatisfy { state.checks["e:" + $0.id.uuidString] == true }
        return !state.closed && !complete
    }

    var eveningIntroContent: EveningIntroView.Content {
        let name = userName.trimmingCharacters(in: .whitespacesAndNewlines)
        let plan = sleepPlan
        let state = plannerStore.state(for: plannerPhase.logicalDay)
        let strain = dataStore.todayStrain
        return EveningIntroView.Content(
            dateText: PremiumFormat.headerDate(now),
            greeting: name.isEmpty ? "Guten Abend" : "Guten Abend, \(name)",
            bedtime: plan.bedtime,
            windDown: plan.windDown,
            wake: plan.wake,
            steps: strain?.steps.map { PremiumFormat.num($0) } ?? "–",
            strain: strain.map { PremiumFormat.fix($0.strainScore) } ?? "–",
            top3: state.top3.isEmpty ? "–" : "\(state.top3.filter(\.done).count)/\(state.top3.count)"
        )
    }

    func chooseEvening(_ choice: EveningIntroView.Choice) {
        eveningDate = CheckInDay.key(Self.eveningDay(now))
        homeResetToken += 1
        switch choice {
        case .review:
            // Teil 17: "Tag abschließen" → Tagesrückblick; dahinter baut sich die Startseite auf.
            tabRaw = RootTab.home.rawValue
            openDayReview(day: plannerPhase.logicalDay, origin: .intro)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { homeRevealed = true }
        case .dashboard:
            tabRaw = RootTab.home.rawValue
            homeRevealed = true
        }
    }

    // MARK: - Tagesrückblick (Teil 17)

    func openDayReview(day: Date, origin: DayReviewRequest.Origin) {
        withAnimation(.easeInOut(duration: reduceMotion ? 0.2 : 0.45)) {
            reviewRequest = DayReviewRequest(day: day, origin: origin)
        }
    }

    func closeDayReview() {
        withAnimation(.easeInOut(duration: reduceMotion ? 0.2 : 0.4)) { reviewRequest = nil }
    }

    /// Tageszahlen, Vorschläge ("Aus deinem Tag") und Abendroutine für den Tagesrückblick eines (logischen) Tags.
    func dayReviewContext(for day: Date) -> DayReviewFlowView.Context {
        let calendar = Calendar.current
        let state = plannerStore.state(for: day)
        let strain = dataStore.strainHistory.last { calendar.isDate($0.date, inSameDayAs: day) }
        let recovery = dataStore.recoveryHistory.last { calendar.isDate($0.date, inSameDayAs: day) }
        let doneTop3 = state.top3.filter(\.done).count

        var good: [IntroSuggestion] = []
        for row in workoutRows where calendar.isDate(row.date, inSameDayAs: day) {
            let title = row.title.trimmed
            guard !title.isEmpty else { continue }
            if row.type.isStrength {
                good.append(IntroSuggestion(title.lowercased().contains("training") ? "\(title) durchgezogen" : "\(title)-Training durchgezogen"))
            } else {
                good.append(IntroSuggestion("\(title) erledigt"))
            }
        }
        if let steps = strain?.steps, steps >= 1000 {
            good.append(IntroSuggestion("\(PremiumFormat.num(steps)) Schritte"))
        }
        if doneTop3 > 0 {
            good.append(IntroSuggestion("Top 3: \(doneTop3) erledigt"))
        }
        // Teil 16: Ernährungstagebuch des Tages.
        let nutritionKey = CheckInDay.key(day)
        let eaten = NutritionStore.shared.totals(on: nutritionKey)
        let nutritionTargets = NutritionGoals.shared.targets(on: nutritionKey)
        if eaten.kcal > 0, eaten.protein >= nutritionTargets.protein * 0.95 {
            good.append(IntroSuggestion("Protein-Ziel erreicht"))
        }

        var tomorrow: [IntroSuggestion] = state.top3.filter { !$0.done }.prefix(2).map {
            IntroSuggestion("Offen: \($0.title)", text: $0.title)
        }
        let plan = sleepPlan
        var tomorrowInfo: DayReviewFlowView.Tomorrow?
        if let nextDay = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: day)) {
            // Nach Mitternacht ist "morgen" schon der heutige Kalendertag.
            let events = calendar.isDate(nextDay, inSameDayAs: now) ? calendarService.today : calendarService.tomorrow
            let context = PlannerDayContext(date: nextDay, events: events, weather: nil, routines: plannerStore.routines)
            if let first = context.training ?? context.timedEvents.first {
                let text = "\(PlannerDayContext.shortTitle(first.title)) \(PremiumFormat.time(first.start))"
                tomorrow.append(IntroSuggestion(text))
            }
            // Teil 22 · "Morgen vorbereiten": erster Termin (Los-Zeit außer Haus), Training, gewohnter Wecker.
            let firstEvent = context.timedEvents.first { $0.kind != .training }
            let wakeTime = calendar.dateComponents([.hour, .minute], from: plan.wake)
            let plannedWake = calendar.date(bySettingHour: wakeTime.hour ?? 7, minute: wakeTime.minute ?? 0, second: 0, of: nextDay) ?? plan.wake
            tomorrowInfo = DayReviewFlowView.Tomorrow(
                date: nextDay,
                firstEvent: firstEvent,
                leaveAt: firstEvent.flatMap { $0.kind == .meeting ? $0.start.addingTimeInterval(-Double(plannerStore.routines.commuteMinutes) * 60) : nil },
                commute: plannerStore.routines.commuteMode,
                training: context.training,
                trainingFromPlan: context.training?.id.hasPrefix("weekplan-") ?? false,
                plannedWake: plannedWake
            )
        }
        tomorrow += state.thoughts.prefix(2).map { IntroSuggestion($0.text) }

        let steps = plannerStore.routines.evening
        let routineDone = steps.filter { state.checks["e:" + $0.id.uuidString] == true }.count
        return DayReviewFlowView.Context(
            recovery: recovery.map { "\(Int($0.recoveryScore.rounded())) %" } ?? "–",
            strain: strain.map { PremiumFormat.fix($0.strainScore) } ?? "–",
            calories: strain?.activeEnergyBurned.map { PremiumFormat.num($0) } ?? "–",
            nutrition: eaten.kcal > 0
                ? "Kalorien \(PremiumFormat.num(eaten.kcal)) / \(PremiumFormat.num(nutritionTargets.kcal)) · Protein \(PremiumFormat.num(eaten.protein)) g"
                : nil,
            top3: state.top3.isEmpty ? "–" : "\(doneTop3)/\(state.top3.count)",
            goodSuggestions: Array(good.prefix(4)),
            tomorrowSuggestions: Array(tomorrow.prefix(4)),
            routineDone: routineDone,
            routineTotal: steps.count,
            bedtime: plan.bedtime,
            wake: plan.wake,
            weekPlan: eveningWeekPlanOption,
            tomorrow: tomorrowInfo
        )
    }

    /// Abendroutine-Kasten: ab Beginn der Planer-Phase Abend, solange die Routine offen und der Tag nicht
    /// abgeschlossen ist.
    var showsEveningBox: Bool {
        guard isEvening else { return false }
        // Sonntagabend ersetzt die Wochenplanungs-Karte den Kasten, bis die Woche geplant ist.
        if Calendar.current.component(.weekday, from: now) == 1, weekPlans.needsPlanning(now: now) != nil { return false }
        let progress = eveningRoutineProgress
        guard progress.total > 0, progress.done < progress.total else { return false }
        return !plannerStore.state(for: plannerPhase.logicalDay).closed
    }

    /// Morgenroutine = Los-Check des Planers (immer dabei + heute automatisch ergänzt) und die Abfahrtszeit.
    var morningRoutineProgress: (done: Int, total: Int, departure: Date, departed: Bool) {
        let context = PlannerDayContext(date: now, events: calendarService.today, weather: weatherService.today, routines: plannerStore.routines)
        let state = plannerStore.state(for: now)
        let entries = context.allEntries
        let done = entries.filter { state.checks[$0.id.uuidString] == true }.count
        return (done, entries.count, context.departure, state.departedAt != nil)
    }

    /// Auftakt neu starten (Rückkehr nach mehr als 30 Min. im Hintergrund).
    func beginLaunch(_ mode: Launch) {
        launchToken += 1
        screen = nil
        dayPlanModel?.saveDraft()
        dayPlanModel = nil
        homeRevealed = false
        dataLoaded = false
        startupDone = false
        launchReady = false
        launchTone = nil
        launch = mode
        if mode == .splash { armSplashTimeout() }
    }

    /// Wie ein Kaltstart (nach mehr als 30 Min. im Hintergrund oder nach einem Start im Hintergrund): Auftakt,
    /// frisch laden und Trainings nachholen – der Auftakt wartet auf alles, danach ggf. die Morgen-Tour.
    func relaunch() {
        beginLaunch(.splash)
        let token = launchToken
        Task {
            await viewModel.resumeIfNeeded()
            // Nach einem Start im Hintergrund war Apple Health noch gesperrt – Übernahme jetzt nachholen.
            if dataStore.isAuthorized { await NutritionStore.shared.importFromHealthIfNeeded() }
            await catchUpTrainings()
            guard token == launchToken else { return }
            completeStartup()
        }
    }

    /// Teil 14b/18 nach dem Laden: fehlende Pulswerte nachgetragener Trainings (Google synchronisiert
    /// verzögert) und vergessene Trainings der letzten 48 h – beim Start noch unter dem Auftakt.
    /// Der Standortabgleich (bis zu 10 s GPS) läuft nebenher, ohne dass der Auftakt darauf wartet; ein noch
    /// offener Aufenthalt zählt für die Suche ohnehin bis jetzt.
    func catchUpTrainings() async {
        Task { await PlaceLocator.shared.checkPlaces() }
        await ActiveWorkoutController.shared.refreshPendingHeartRates(store: trainingStore)
        await TrainingDetector.scanIfNeeded(TrainingDetector.Context(
            sessions: trainingStore.history,
            templates: trainingStore.templates,
            restingHeartRate: dataStore.recoveryHistory.last(where: { $0.restingHeartRate != nil })?.restingHeartRate,
            heartRateLookup: ActiveWorkoutController.shared.heartRateLookup
        ))
    }

    /// Start-Arbeiten fertig: Der Auftakt übergibt, sobald auch kein Laden mehr läuft.
    func completeStartup() {
        startupDone = true
        if !viewModel.isLoading { dataLoaded = true }
        finishSplashIfReady()
    }

    /// Auftakt erst übergeben, wenn wirklich alles geladen ist – sonst ruckelt die Startseite beim ersten Wischen.
    func finishSplashIfReady() {
        guard launch == .splash, startupDone, !viewModel.isLoading else { return }
        launchReady = true
    }

    /// Sicherheitsnetz: Nach 15 s trotzdem übergeben; die Startseite lädt dann selbst weiter.
    func armSplashTimeout() {
        let token = launchToken
        DispatchQueue.main.asyncAfter(deadline: .now() + 15) {
            guard token == launchToken, launch == .splash else { return }
            launchReady = true
        }
    }

    /// Übergabe: Lichtstreif, darunter baut sich die Startseite mit ihrem normalen Eintritt auf.
    func revealAfterLaunch() {
        homeRevealed = true
    }

    /// Auftakt vorbei (1 s nach der Übergabe): am Morgen gleitet die Morgen-Tour hoch, sonst ist die Startseite frei.
    func finishLaunch() {
        launchTone = nil
        if tourStartsAfterLaunch {
            dataLoaded = true
            refreshTourContext()
            withAnimation(NGMotion.luxe(0.52)) { launch = .tour }
        } else {
            launch = .idle
        }
    }

    /// Tour fällig und es gibt Werte der Nacht (ohne Schlaf und Erholung bleibt sie über die Mitteilung erreichbar).
    var tourStartsAfterLaunch: Bool {
        guard Self.tourDue(tourDate, now: now) else { return false }
        return dataStore.today != nil || dataStore.todayRecovery != nil
    }

    // MARK: - Sätze des Auftakts

    /// Gruß nach Tageszeit, der Vorname leuchtet in Gold.
    var launchGreeting: NGBeat {
        let hour = Calendar.current.component(.hour, from: now)
        let salutation: String
        if hour < 5 { salutation = "Hallo" }
        else if hour < 11 { salutation = "Guten Morgen" }
        else if hour < 18 { salutation = "Guten Tag" }
        else { salutation = "Guten Abend" }
        let first = userName.trimmingCharacters(in: .whitespacesAndNewlines)
            .split(separator: " ").first.map(String.init) ?? ""
        if first.isEmpty {
            return NGBeat(key: "__gruss", text: salutation + ".", accent: nil, tone: .gold)
        }
        return NGBeat(key: "__gruss", text: "\(salutation), \(first).", accent: first, tone: .gold)
    }

    /// Je geladener Quelle ein Satz in Worten – keine Zahlen, keine Namen von Messwerten, ein betontes Wort.
    var launchFacts: [NGBeat] {
        var beats: [NGBeat] = []
        if let night = dataStore.today, night.timeAsleep > 0 {
            beats.append(NGTourData.sleepBeat(night))
        }
        if let recovery = dataStore.todayRecovery?.recoveryScore {
            beats.append(NGTourData.recoveryBeat(recovery))
            beats.append(NGTourData.loadBeat(recovery))
        }
        // Ernährung: Proteinziel gestern erreicht.
        if let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: now) {
            let key = CheckInDay.key(yesterday)
            let eaten = NutritionStore.shared.totals(on: key)
            let targets = NutritionGoals.shared.targets(on: key)
            if eaten.kcal > 0, targets.protein > 0, eaten.protein >= targets.protein * 0.95 {
                beats.append(NGBeat(key: "ernaehrung", text: "Gestern hast du gut gegessen.", accent: "gut", tone: .leaf))
            }
        }
        return beats
    }

    /// Sätze aus lokalen Daten, sofort da: füllen Lücken, wenn eine Quelle auf sich warten lässt.
    var launchMoments: [NGBeat] {
        var beats: [NGBeat] = []
        if let goal = GoalStore.shared.active.first(where: { ($0.name ?? "").trimmed.count >= 3 && $0.date > now }),
           let name = goal.name?.trimmed, name.count <= 18 {
            beats.append(NGBeat(key: "ziel", text: "\(name) rückt näher.", accent: name, tone: .copper))
        }
        let context = PlannerDayContext(date: now, events: calendarService.today, weather: weatherService.today, routines: plannerStore.routines)
        if let training = context.training {
            let title = PlannerDayContext.shortTitle(training.title)
            if title.count <= 18 {
                beats.append(NGBeat(key: "plan", text: "Heute wartet \(title).", accent: title, tone: .copper))
            } else {
                beats.append(NGBeat(key: "plan", text: "Heute wartet dein Training.", accent: "Training", tone: .copper))
            }
        } else if calendarService.access == .granted, context.timedEvents.isEmpty {
            beats.append(NGBeat(key: "kalender", text: "Dein Kalender ist heute frei.", accent: "frei", tone: .dawn))
        }
        if trainedEachOfLastWeeks(3) {
            beats.append(NGBeat(key: "serie", text: "Du bleibst dran, Woche für Woche.", accent: "dran", tone: .gold))
        }
        if beats.count < 2 {
            beats.append(NGBeat(key: "da", text: "Schön, dass du da bist.", accent: "Schön", tone: .gold))
        }
        return beats
    }

    /// In jeder der letzten `weeks` abgeschlossenen Wochen mindestens ein Training.
    private func trainedEachOfLastWeeks(_ weeks: Int) -> Bool {
        let calendar = Calendar(identifier: .iso8601)
        guard let thisWeek = calendar.dateInterval(of: .weekOfYear, for: now)?.start else { return false }
        let dates = workoutRows.map(\.date)
        for offset in 1...weeks {
            guard let start = calendar.date(byAdding: .weekOfYear, value: -offset, to: thisWeek),
                  let end = calendar.date(byAdding: .weekOfYear, value: 1, to: start) else { return false }
            if !dates.contains(where: { $0 >= start && $0 < end }) { return false }
        }
        return true
    }

    /// Kalender und Wetter für "Dein Tag" laden – nur, wenn die Freigaben schon erteilt sind.
    func refreshTourContext() {
        Task {
            await calendarService.refreshIfAuthorized(trainingNames: trainingStore.templates.map(\.name))
            await weatherService.refreshIfAuthorized()
        }
    }

    var tourData: NGTourData {
        NGTourData.make(
            name: userName,
            dataStore: dataStore,
            sleepPlan: sleepPlan,
            events: calendarService.today,
            calendarGranted: calendarService.access == .granted,
            weather: weatherService.today,
            planner: plannerStore,
            now: now
        )
    }

    /// Tour von Hand öffnen (Mitteilung auf Heute, Menü): das Fenster gleitet von unten herein.
    func startTourManually() {
        dataLoaded = true
        refreshTourContext()
        withAnimation(NGMotion.luxe(0.52)) { launch = .tour }
    }

    /// Tour schließen: „In den Tag“/„Nachfragen“ (`completed`) merkt sie sich für heute; das Kreuz verliert nichts
    /// (Antworten sind schon gespeichert), die Tour bleibt über die Mitteilung offen. „Nachfragen“ öffnet danach den
    /// Chat mit der Einschätzung als erster Nachricht.
    func closeTour(completed: Bool, ask: Bool) {
        if completed { tourDate = CheckInDay.key(Date()) }
        homeResetToken += 1
        homeRevealed = true
        withAnimation(NGMotion.luxe(0.48)) { launch = .idle }
        if ask {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.52) { openAyriChat() }
        }
    }

    /// AyriAI: dieselbe Anfrage wie "Neu erstellen" im Fitness-Briefing; das Ergebnis wird heutiges Briefing.
    func generateAyriBriefing() async throws -> String {
        let text = try await FitnessBriefingService.generateForNow(
            sleep: dataStore.today,
            recovery: dataStore.todayRecovery,
            todayStrain: dataStore.todayStrain,
            yesterdayStrain: dataStore.strainHistory.dropLast().last,
            recentRecovery: Array(dataStore.recoveryHistory.suffix(7)),
            recentStrain: Array(dataStore.strainHistory.suffix(7)),
            checkIn: checkInStore.todayEntry,
            apiKey: apiKeySettings.geminiApiKey
        )
        fitnessBriefingStore.save(text)
        return text
    }
}
