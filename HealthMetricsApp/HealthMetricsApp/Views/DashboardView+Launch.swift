import SwiftUI

// Start-Ablauf: Auftakt (Nachtgold), danach am Morgen die Morgen-Tour.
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

    /// Auftakt neu starten (Rückkehr nach mehr als 30 Min. im Hintergrund).
    func beginLaunch(_ mode: Launch) {
        launchToken += 1
        screen = nil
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
