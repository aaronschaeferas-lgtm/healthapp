import CoreLocation
import Foundation
import SwiftUI
import UIKit
import UserNotifications

/// Kennungen der Mitteilung "Training noch aktiv?" – außerhalb des MainActors lesbar (`NotificationRouter`).
enum TrainingNotification {
    static let forgottenCategory = "hm.workout.forgotten"
    static let endAtLastActivityAction = "hm.workout.endAtLast"
}

/// Steuert das eine laufende Training (Teil 14) – vom Öffnen der Auswahl über Setup und Countdown bis zum
/// Abschluss: Aufzeichnung von Puls (Bluetooth, `HeartRateMonitor`), Route und Distanz (GPS,
/// `LocationTracker`), Schritten/Kadenz/Höhenmetern (`MotionTracker`), Pausen und Auto-Pause, Splits mit
/// Ansagen, Intervallen, Zonen-Hinweis und den Sätzen eines Krafttrainings. Der Zustand wird alle 5 s
/// lokal gesichert (`hm.activeWorkout`) und nach einem Neustart der App fortgesetzt.
@MainActor
final class ActiveWorkoutController: ObservableObject {
    static let shared = ActiveWorkoutController()

    enum Screen: Equatable {
        case picker
        case setup(WorkoutType)
        case countdown
        case live
        case summary
        /// Training nachtragen (Formular bzw. AyriAI).
        case log
        /// Teil 20: "Für dein Ziel" – nach einer Ziel-Einheit, vor der Zusammenfassung.
        case goalReview
    }

    /// Teil 20: Pace-Rückmeldung einer Intervall-Wiederholung.
    struct RepFeedback: Equatable {
        let round: Int
        /// Sekunden pro km.
        let pace: Double
        /// "passt", "zu schnell", "zu langsam".
        let verdict: String
        let onTarget: Bool
    }

    /// Setup → Countdown: gewählte Cardio-Art samt Einstellungen.
    struct PendingCardio: Equatable {
        var type: WorkoutType
        var prefs: CardioPrefs
    }

    @Published var isPresented = false
    @Published var screen: Screen = .picker
    @Published private(set) var workout: ActiveWorkout?
    @Published private(set) var pendingCardio: PendingCardio?
    /// "Training wiederhergestellt" nach einem Neustart der App.
    @Published var restoredNotice = false
    /// Kilometer-Hinweis (4 s).
    @Published private(set) var splitToast: WorkoutSplit?
    /// Puls war verbunden und ist weg ("Puls getrennt – verbinde neu …").
    @Published private(set) var heartRateLost = false
    /// Berührungen gesperrt (Tasche, Wasser).
    @Published var locked = false
    /// Aktuelle Geschwindigkeit (m/s) aus dem GPS.
    @Published private(set) var currentSpeed: Double?
    /// Ziel erreicht (einmal je Einheit).
    @Published private(set) var goalReached = false
    /// Nachtragen: Text, den AyriAI direkt auswerten soll (z. B. aus Frag AyriAI).
    @Published var logText: String?
    /// Nachtragen: fertiger Entwurf (aus dem Chat "Im Formular bearbeiten").
    @Published var logDraft: TrainingLogDraft?
    /// Teil 20: vorausgefülltes Cardio-Setup einer Ziel-Einheit.
    @Published private(set) var goalPreset: GoalProgress.Preset?
    /// Teil 20: Rückmeldung der letzten Intervall-Wiederholung.
    @Published private(set) var repFeedback: RepFeedback?

    /// Puls für einen Zeitraum (Google Health, sonst Apple Health) – von der Startseite gesetzt.
    var heartRateLookup: ((Date, Date) async -> (samples: [HeartRateSample], fromGoogle: Bool))?

    let location: LocationTracker
    private let motion: MotionTracker
    private let announcer: WorkoutAnnouncer
    var heartRate: HeartRateMonitor { .shared }

    // Kontext aus der Startseite (Profil, Gewicht, Ruhepuls).
    private(set) var profile = UserProfile.default
    private(set) var weightKg: Double?
    private(set) var restingHeartRate: Double?
    /// Erholung heute (für den AyriAI-Satz der Wochenplan-Karte).
    @Published private(set) var recoveryScore: Double?
    var maxHeartRate: Double { profile.estimatedMaxHeartRate() }

    private var ticker: Timer?
    private var lastPersist = Date.distantPast
    private var lastActivityUpdate = Date.distantPast
    private var lastGoodLocation: CLLocation?
    private var lastRouteAt: Date?
    private var gpsWeakSince: Date?
    private var lastPedometerMeters: Double?
    private var slowSince: Date?
    private var outOfZoneSince: Date?
    private var zoneWarned = false
    private var lastInterval: TrainingMath.IntervalState?
    /// Zuletzt angesagter Abschnitt der Steigerungen.
    private var lastStrideKey: String?
    private var repStartMeters: Double = 0
    private var repStartAt: Date?
    private var lastFiveMinBlock = 0
    private var lastActivityAt = Date()
    private var forgotNotified = false

    /// Schon einmal gefragt, ob das Training beendet werden soll ("noch aktiv?" bzw. Studio verlassen)?
    var endPromptSent: Bool { forgotNotified }

    /// Teil 18: "Training beenden?" beim Verlassen des Studios gesendet – die 15-Min.-Regel fragt dann
    /// nicht noch einmal.
    func markEndPromptSent() {
        forgotNotified = true
    }
    private var hadHeartRate = false
    private var relativeAltitude: Double?
    private var altitudeAtLastSplit: Double?
    private var toastTask: Task<Void, Never>?
    /// Distanz der letzten Minute (für die aktuelle Pace).
    private var distanceSamples: [(t: Date, meters: Double)] = []
    private var recoveryTask: Task<Void, Never>?

    static let restSecondsKey = "hm.restSeconds"
    static let keepScreenOnKey = "hm.settings.keepScreenOn"
    static let lastCardioKey = "hm.lastCardioType"
    static let forgottenCategory = TrainingNotification.forgottenCategory
    static let endAtLastActivityAction = TrainingNotification.endAtLastActivityAction
    private static let forgottenRequestID = "hm.workout.forgotten.request"

    static var keepScreenOn: Bool { UserDefaults.standard.object(forKey: keepScreenOnKey) as? Bool ?? true }

    private init() {
        location = LocationTracker()
        motion = MotionTracker()
        announcer = WorkoutAnnouncer()
    }

    // MARK: - Kontext & Öffnen

    func configure(profile: UserProfile, weightKg: Double?, restingHeartRate: Double?, recoveryScore: Double?) {
        self.profile = profile
        self.weightKg = weightKg
        self.restingHeartRate = restingHeartRate
        if self.recoveryScore != recoveryScore { self.recoveryScore = recoveryScore }
    }

    /// Einstiege "Training starten" / "Training fortsetzen".
    func open() {
        if let workout {
            screen = workout.endedAt == nil ? .live : .summary
        } else {
            screen = .picker
        }
        isPresented = true
    }

    /// "Training nachtragen" – optional mit Text für AyriAI.
    func openLog(text: String? = nil) {
        logText = text
        logDraft = nil
        screen = .log
        isPresented = true
    }

    /// Formular mit einem bereits erkannten Entwurf öffnen.
    func openLog(draft: TrainingLogDraft) {
        logText = nil
        logDraft = draft
        screen = .log
        isPresented = true
    }

    /// Nachtragen schließen: zurück zum laufenden Training bzw. ganz zu.
    func closeLog() {
        logText = nil
        logDraft = nil
        if workout != nil {
            screen = workout?.endedAt == nil ? .live : .summary
            isPresented = false
        } else {
            close()
        }
    }

    /// Nachgetragenes Training sichern: Eintrag mit Puls-Kennzahlen, Rohdaten und Apple-Health-Workout.
    /// `closing`: danach das Formular schließen (aus dem Chat heraus nicht).
    func saveLog(_ draft: TrainingLogDraft, heartRates: [HeartRateSample], fromGoogle: Bool, store: TrainingAvatarStore, closing: Bool = true) {
        let points = heartRates.map { HRPoint(t: $0.date, bpm: Int($0.bpm.rounded())) }
        let beats = points.map(\.bpm)
        let kcal = TrainingMath.calories(points, weightKg: weightKg ?? 75, age: Double(profile.age ?? 30), sex: profile.biologicalSex)
        let id = UUID()
        let exercises = draft.exercises.map { exercise in
            ExerciseEntry(name: exercise.name, sets: (0..<max(exercise.sets, 1)).map { _ in
                SetEntry(kg: exercise.kg ?? 0, reps: exercise.reps, isDone: true)
            })
        }
        var entry = WorkoutSessionEntry(
            id: id, type: draft.type, date: draft.start, name: draft.name,
            durationMinutes: max(1, Int((draft.duration / 60).rounded())), rpe: draft.rpe,
            exercises: draft.type.isStrength ? exercises : [],
            distanceKm: draft.type.isStrength ? nil : draft.distanceKm,
            avgHeartRate: beats.isEmpty ? nil : Double(beats.reduce(0, +)) / Double(beats.count),
            note: draft.note.trimmingCharacters(in: .whitespacesAndNewlines), countsTowardGoal: true
        )
        entry.endedAt = draft.end
        entry.source = .manual
        entry.activeSeconds = draft.duration
        entry.activeEnergyKcal = kcal > 0 ? kcal : nil
        entry.maxHeartRate = beats.max().map(Double.init)
        if !points.isEmpty {
            WorkoutTrackStore.save(WorkoutTrack(heartRate: points, route: [], splits: [], pauses: [], laps: []), for: id)
        }
        withAnimation(.premium(0.6)) { _ = store.logSession(entry, fromTemplate: store.templates.first { $0.name == draft.name }?.id) }

        let netKcal = WorkoutEnergyCalculator.activeEnergy(samples: heartRates, start: draft.start, end: draft.end, profile: profile, weightKg: weightKg)
        let export = AppWorkoutExport(
            sessionID: id, type: draft.type, start: draft.start, end: draft.end, heartRates: heartRates,
            writeHeartRates: fromGoogle, activeEnergyKcal: netKcal, distanceKm: draft.distanceKm
        )
        Task {
            do {
                try await HealthKitManager.shared.saveAppWorkout(export)
            } catch {
                #if DEBUG
                print("[Training] Apple Health (nachgetragen): \(error.localizedDescription)")
                #endif
            }
        }
        if closing { closeLog() }
    }

    // MARK: - Puls nachladen (nachgetragene Trainings)

    /// Lädt den Puls eines nachgetragenen Trainings erneut (Google Health synchronisiert die Uhr mit
    /// Verzögerung). Liefert die Anzahl der Werte, wenn es mehr als vorher sind, sonst `nil`.
    @discardableResult
    func refreshHeartRate(for session: WorkoutSessionEntry, store: TrainingAvatarStore) async -> Int? {
        guard let lookup = heartRateLookup, let end = session.endedAt else { return nil }
        let existing = WorkoutTrackStore.load(session.id)?.heartRate ?? []
        let result = await lookup(session.date, end)
        guard result.samples.count > existing.count else { return nil }
        let points = result.samples.map { HRPoint(t: $0.date, bpm: Int($0.bpm.rounded())) }
        let beats = points.map(\.bpm)
        WorkoutTrackStore.save(WorkoutTrack(heartRate: points, route: [], splits: [], pauses: [], laps: []), for: session.id)
        var updated = store.history.first { $0.id == session.id } ?? session
        updated.avgHeartRate = beats.isEmpty ? nil : Double(beats.reduce(0, +)) / Double(beats.count)
        updated.maxHeartRate = beats.max().map(Double.init)
        let kcal = TrainingMath.calories(points, weightKg: weightKg ?? 75, age: Double(profile.age ?? 30), sex: profile.biologicalSex)
        updated.activeEnergyKcal = kcal > 0 ? kcal : nil
        store.updateSession(updated)
        return points.count
    }

    /// Nachgetragene Trainings der letzten 3 Tage mit lückenhaftem Puls still nachladen.
    func refreshPendingHeartRates(store: TrainingAvatarStore) async {
        let cutoff = Date().addingTimeInterval(-72 * 3600)
        let candidates = store.history.filter { session in
            guard session.source == .manual, let end = session.endedAt, end > cutoff else { return false }
            let dates = WorkoutTrackStore.load(session.id)?.heartRate.map(\.t) ?? []
            return TrainingMath.coverage(dates, start: session.date, end: end) < 0.9
        }
        for session in candidates {
            await refreshHeartRate(for: session, store: store)
        }
    }

    /// Kraft-Live "Minimieren": Das Training läuft weiter.
    func minimize() {
        isPresented = false
    }

    /// Auswahl/Setup schließen, ohne zu starten.
    func close() {
        guard workout == nil else {
            isPresented = false
            return
        }
        pendingCardio = nil
        stopWarmUp()
        isPresented = false
    }

    // MARK: - Aufwärmen der Sensoren (Auswahl, Setup, Countdown)

    /// Puls (gemerktes Gerät) und – wenn eine Draußen-Art möglich ist – GPS schon vor dem Start.
    func warmUp(gps: Bool) {
        if heartRate.state == .idle, heartRate.hasSavedDevice { heartRate.connect() }
        if gps { location.start() }
    }

    func stopWarmUp() {
        guard workout == nil else { return }
        location.stop()
        if heartRate.state != .idle { heartRate.disconnect() }
    }

    // MARK: - Start

    func showSetup(_ type: WorkoutType) {
        if goalPreset?.type != type { goalPreset = nil }
        screen = .setup(type)
    }

    /// Teil 20: Ziel-Einheit starten – Lauf mit vorausgefülltem Cardio-Setup (Distanz bzw. Intervalle mit
    /// Pace-Vorgabe), Kraft mit Topsatz und Back-off-Sätzen in Kraft-Live.
    func startGoalSession(_ session: WeekPlan.Session, store: TrainingAvatarStore) {
        guard workout == nil else { return open() }
        guard let link = session.goal, let goal = GoalStore.shared.goals.first(where: { $0.id == link.goalID }) else {
            open()
            if !session.type.isStrength { showSetup(session.type) }
            return
        }
        if goal.kind == .run {
            goalPreset = GoalProgress.cardioPreset(for: session, goal: goal)
            screen = .setup(.laufen)
            isPresented = true
        } else {
            let now = Date()
            var new = ActiveWorkout(type: .kraft, name: session.template, templateID: nil, startedAt: now)
            new.exercises = GoalProgress.strengthExercises(for: session, goal: goal, history: store.history)
            new.goal = link
            new.setClock = now
            begin(new)
        }
    }

    /// Teil 20 · Event-Tag: Lauf mit Pace-Plan (Vorgabe je km, Ansagen an jedem Kilometer).
    func startEventRun(_ goal: TrainingGoal) {
        guard workout == nil else { return open() }
        let distance = goal.distanceKm ?? 10
        let plan = GoalLifecycle.pacePlan(for: goal)
        var prefs = CardioPrefs.load(for: .laufen)
        prefs.goal.kind = .distance
        prefs.goal.distanceKm = distance
        prefs.targetPace = Int((plan.aim / distance).rounded())
        prefs.pacePlan = plan.perKm
        prefs.announcements = .everyKm
        prefs.zoneHint = false
        let today = Date()
        let link = WeekPlanStorage.load(containing: today)?.sessions(on: today).first { $0.goal?.goalID == goal.id }?.goal
            ?? WeekPlan.GoalLink(goalID: goal.id, sessionID: UUID(), week: goal.planWeeks, kind: "race", key: true,
                                 detail: "Pace-Plan", km: distance)
        goalPreset = GoalProgress.Preset(type: .laufen, prefs: prefs, title: goal.eventName, link: link)
        screen = .setup(.laufen)
        isPresented = true
    }

    /// Setup verlassen: Vorgaben der Ziel-Einheit verwerfen.
    func dropGoalPreset() {
        goalPreset = nil
    }

    func startStrength(template: WorkoutTemplate?, store: TrainingAvatarStore) {
        guard workout == nil else { return open() }
        let now = Date()
        var new = ActiveWorkout(type: .kraft, name: template?.name ?? "", templateID: template?.id, startedAt: now)
        new.exercises = (template?.exerciseNames ?? []).map { name in
            let sets = store.lastSnapshot(forExercise: name)?.sets ?? 3
            return WorkoutExerciseInput(name: name, sets: (0..<max(sets, 1)).map { _ in WorkoutSetInput() })
        }
        new.setClock = now
        begin(new)
    }

    /// Setup → Countdown. Die Einstellungen werden je Art gemerkt.
    func beginCountdown(type: WorkoutType, prefs: CardioPrefs) {
        // Vorgaben einer Ziel-Einheit überschreiben nicht die gemerkten Einstellungen.
        if goalPreset?.type != type { prefs.save(for: type) }
        pendingCardio = PendingCardio(type: type, prefs: prefs)
        warmUp(gps: prefs.mode.usesGPS)
        screen = .countdown
    }

    func cancelCountdown() {
        guard let pendingCardio else {
            screen = .picker
            return
        }
        screen = .setup(pendingCardio.type)
    }

    /// "Los": Die Aufzeichnung beginnt jetzt.
    func startCardio() {
        guard workout == nil, let pending = pendingCardio else { return }
        var name = pending.type == .sonst ? pending.prefs.customName.trimmingCharacters(in: .whitespacesAndNewlines) : ""
        let preset = goalPreset?.type == pending.type ? goalPreset : nil
        if let preset { name = preset.title }
        var new = ActiveWorkout(type: pending.type, name: name, templateID: nil, startedAt: Date())
        new.prefs = pending.prefs
        new.goal = preset?.link
        pendingCardio = nil
        goalPreset = nil
        begin(new)
    }

    private func begin(_ new: ActiveWorkout) {
        workout = new
        screen = .live
        isPresented = true
        locked = false
        goalReached = false
        heartRateLost = false
        hadHeartRate = false
        forgotNotified = false
        lastActivityAt = new.startedAt
        lastFiveMinBlock = 0
        lastInterval = nil
        lastStrideKey = nil
        repStartMeters = 0
        repStartAt = nil
        repFeedback = nil
        altitudeAtLastSplit = nil
        relativeAltitude = nil
        lastPedometerMeters = nil
        lastGoodLocation = nil
        lastRouteAt = nil
        distanceSamples = []
        if heartRate.state == .idle { heartRate.connect() }
        startSensors()
        LiveWorkoutActivityController.shared.start(workoutName: new.title, startDate: new.startedAt)
        updateLiveActivity(now: Date(), force: true)
        persist()
    }

    // MARK: - Sensoren

    private func startSensors() {
        guard let workout, workout.endedAt == nil else { return }
        heartRate.onSample = { [weak self] point in self?.record(point) }
        if workout.mode?.usesGPS == true {
            location.onLocation = { [weak self] location in self?.handle(location) }
            location.start()
            location.setRecording(true)
        } else {
            location.stop()
        }
        if workout.isStrength == false, [.laufen, .gehen, .rad].contains(workout.type), workout.mode != .indoor {
            motion.onPedometer = { [weak self] steps, meters, cadence in self?.pedometer(steps: steps, meters: meters, cadence: cadence) }
            motion.onElevation = { [weak self] gain, relative in self?.elevation(gain: gain, relative: relative) }
            motion.start(from: workout.startedAt, elevationGain: workout.elevationGain)
        }
        ticker?.invalidate()
        ticker = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        ticker?.tolerance = 0.1
        UIApplication.shared.isIdleTimerDisabled = Self.keepScreenOn
    }

    private func stopSensors() {
        ticker?.invalidate()
        ticker = nil
        location.onLocation = nil
        location.stop()
        motion.stop()
        motion.onPedometer = nil
        motion.onElevation = nil
        announcer.stop()
        UIApplication.shared.isIdleTimerDisabled = false
    }

    // MARK: - Aufzeichnung

    private func record(_ point: HeartRatePoint) {
        guard var current = workout, current.endedAt == nil, current.isActive(at: point.date) else { return }
        current.heartRate.append(HRPoint(t: point.date, bpm: point.bpm))
        workout = current
        hadHeartRate = true
        if heartRateLost { heartRateLost = false }
        if let rest = restingHeartRate, Double(point.bpm) > rest + 25 { lastActivityAt = point.date }
        // Bluetooth weckt die App auch im Hintergrund – dabei gleich Pausen, Intervalle usw. prüfen.
        tick(now: point.date)
    }

    private func handle(_ location: CLLocation) {
        guard var current = workout, current.endedAt == nil, current.mode == .outdoor else { return }
        let now = location.timestamp
        currentSpeed = location.speed >= 0 ? location.speed : nil
        if location.speed > 0.5 { lastActivityAt = now }
        guard current.isActive(at: now) else {
            lastGoodLocation = nil
            return
        }
        guard location.horizontalAccuracy >= 0, location.horizontalAccuracy <= 25 else {
            if gpsWeakSince == nil { gpsWeakSince = now }
            return
        }
        // Nach längerem schwachem GPS hat der Schrittzähler die Strecke übernommen – nicht doppelt zählen.
        let weakLong = gpsWeakSince.map { now.timeIntervalSince($0) > 10 } ?? false
        if let last = lastGoodLocation, !weakLong {
            let meters = location.distance(from: last)
            let seconds = now.timeIntervalSince(last.timestamp)
            if seconds > 0, meters / seconds < 30 { current.distanceMeters += meters }
        }
        gpsWeakSince = nil
        lastGoodLocation = location
        if lastRouteAt.map({ now.timeIntervalSince($0) >= 2 }) ?? true {
            current.route.append(RoutePoint(
                t: now, lat: location.coordinate.latitude, lon: location.coordinate.longitude,
                alt: location.verticalAccuracy >= 0 ? location.altitude : nil, bpm: current.heartRate.last?.bpm
            ))
            lastRouteAt = now
        }
        workout = current
        checkSplits(now: now)
    }

    private func pedometer(steps: Int, meters: Double?, cadence: Int?) {
        guard var current = workout, current.endedAt == nil else { return }
        let now = Date()
        if steps > current.steps { lastActivityAt = now }
        current.steps = steps
        current.cadence = cadence
        if let meters {
            let delta = max(0, meters - (lastPedometerMeters ?? meters))
            lastPedometerMeters = meters
            if current.isActive(at: now) {
                if current.mode == .treadmill {
                    current.distanceMeters += delta
                } else if current.mode == .outdoor, let since = gpsWeakSince, now.timeIntervalSince(since) > 10 {
                    // GPS schwach: Distanz läuft über den Schrittzähler weiter.
                    current.distanceMeters += delta
                }
            }
        }
        workout = current
        checkSplits(now: now)
    }

    private func elevation(gain: Double, relative: Double) {
        relativeAltitude = relative
        guard var current = workout, current.endedAt == nil, current.isActive(at: Date()) else { return }
        current.elevationGain = gain
        workout = current
    }

    // MARK: - Splits & Ansagen

    /// Aktuelle Pace (s/km) aus der Strecke der letzten 30 s.
    func currentPace(now: Date = Date()) -> Double? {
        guard let speed = currentSpeedMetersPerSecond(now: now), speed > 0.3 else { return nil }
        return 1000 / speed
    }

    /// Aktuelle Geschwindigkeit (m/s) aus der Strecke der letzten 30 s.
    func currentSpeedMetersPerSecond(now: Date = Date()) -> Double? {
        guard let last = distanceSamples.last, now.timeIntervalSince(last.t) < 15,
              let first = distanceSamples.first(where: { now.timeIntervalSince($0.t) <= 30 }) else { return nil }
        let seconds = last.t.timeIntervalSince(first.t)
        guard seconds >= 8 else { return nil }
        return (last.meters - first.meters) / seconds
    }

    private func checkSplits(now: Date) {
        if let meters = workout?.distanceMeters, distanceSamples.last?.meters != meters {
            distanceSamples.append((now, meters))
            distanceSamples.removeAll { now.timeIntervalSince($0.t) > 60 }
        }
        guard var current = workout, current.type.measuresDistance else { return }
        let length = current.type.splitMeters
        var latest: WorkoutSplit?
        while current.distanceMeters >= Double(current.splits.count + 1) * length {
            let active = current.activeTime(at: now)
            let previous = current.splits.reduce(0) { $0 + $1.seconds }
            let since = current.splits.last?.endedAt ?? current.startedAt
            let beats = current.heartRate.filter { $0.t >= since }.map(\.bpm)
            let elevation = relativeAltitude.map { $0 - (altitudeAtLastSplit ?? 0) }
            altitudeAtLastSplit = relativeAltitude
            let split = WorkoutSplit(
                index: current.splits.count + 1, meters: length, seconds: max(1, active - previous),
                avgBPM: beats.isEmpty ? nil : beats.reduce(0, +) / beats.count, elevation: elevation, endedAt: now
            )
            current.splits.append(split)
            latest = split
        }
        guard let latest else { return }
        workout = current
        persist()
        showToast(latest)
        if current.prefs?.announcements == .everyKm { announceSplit(latest, type: current.type) }
        checkGoal(current, now: now)
    }

    private func showToast(_ split: WorkoutSplit) {
        Feedback.play(.soft)
        withAnimation(.premium(0.5)) { splitToast = split }
        toastTask?.cancel()
        toastTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(4))
            guard !Task.isCancelled else { return }
            withAnimation(.premium(0.5)) { self?.splitToast = nil }
        }
    }

    private func announceSplit(_ split: WorkoutSplit, type: WorkoutType) {
        let km = Int((Double(split.index) * split.meters / 1000).rounded())
        var text = "Kilometer \(km)."
        if type.usesPace {
            text += " Pace \(TrainingMath.spokenPace(split.pace))."
        } else if split.seconds > 0 {
            text += " \(Int((split.meters / split.seconds * 3.6).rounded())) Kilometer pro Stunde."
        }
        if let bpm = heartRate.currentBPM() ?? split.avgBPM { text += " Puls \(bpm)." }
        // Teil 20 · Event-Tag: Vergleich mit dem Pace-Plan.
        if let plan = workout?.prefs?.pacePlan, km >= 1, km <= plan.count, split.pace > 0 {
            let target = Double(plan[km - 1])
            let deviation = (split.pace - target) / target
            let verdict = deviation < -0.02 ? "etwas zu schnell" : (deviation > 0.02 ? "etwas zu langsam" : "genau im Plan")
            text += " Plan \(TrainingMath.spokenPace(target)), \(verdict)."
        }
        announcer.speak(text)
    }

    private func fiveMinuteText(_ current: ActiveWorkout, minutes: Int, bpm: Int?) -> String {
        var text = "\(minutes) Minuten."
        if current.type.measuresDistance, current.distanceMeters > 50 {
            text += " \(TrainingMath.decimal(current.distanceKm, 2).replacingOccurrences(of: ",", with: " Komma ")) Kilometer."
        }
        if let bpm { text += " Puls \(bpm)." }
        return text
    }

    // MARK: - Takt (1 s, zusätzlich bei Puls/GPS)

    func tick(now: Date = Date()) {
        guard var current = workout, current.endedAt == nil else { return }
        var changed = false
        let bpm = heartRate.currentBPM(now: now)

        if bpm == nil, hadHeartRate, !heartRateLost {
            heartRateLost = true
            Feedback.play(.error)
        }

        // Ende der Satzpause: Haptik + Ton.
        if let restEnd = current.restEnd, now >= restEnd {
            current.restEnd = nil
            changed = true
            Feedback.play(.success)
            updateLiveActivity(now: now, force: true)
        }

        if !current.isStrength, let prefs = current.prefs {
            // Auto-Pause: unter 1 km/h für 5 s → Pause, über 3 km/h → weiter (nur draußen).
            if prefs.mode == .outdoor, prefs.autoPause, let speed = currentSpeed {
                let kmh = speed * 3.6
                if !current.isPaused {
                    if kmh < 1 {
                        let since = slowSince ?? now
                        slowSince = since
                        if now.timeIntervalSince(since) >= 5 {
                            current.pauses.append(WorkoutPause(start: since, auto: true))
                            slowSince = nil
                            lastGoodLocation = nil
                            changed = true
                            Feedback.play(.soft)
                        }
                    } else {
                        slowSince = nil
                    }
                } else if current.isAutoPaused, kmh > 3 {
                    current.pauses[current.pauses.count - 1].end = now
                    lastGoodLocation = nil
                    changed = true
                    Feedback.play(.soft)
                }
            }

            // Zonen-Hinweis: Zielzone (sonst Zone 2–4) länger als 20 s verlassen → Haptik; in Intervall-Pausen
            // und ab den Steigerungen nicht.
            if prefs.zoneHint, !current.isPaused, let bpm {
                let zone = (TrainingMath.zoneIndex(bpm: Double(bpm), maxHeartRate: maxHeartRate) ?? -1) + 1
                var inRange = prefs.hintZones.contains(zone)
                if prefs.goal.kind == .intervals, let state = lastInterval, !state.isWork { inRange = true }
                if current.stridesFrom != nil { inRange = true }
                if inRange {
                    outOfZoneSince = nil
                    zoneWarned = false
                } else {
                    let since = outOfZoneSince ?? now
                    outOfZoneSince = since
                    if !zoneWarned, now.timeIntervalSince(since) > 20 {
                        zoneWarned = true
                        Feedback.play(.error)
                    }
                }
            }

            // Intervalle: Phasenwechsel spürbar machen.
            if prefs.goal.kind == .intervals {
                let state = TrainingMath.intervalState(
                    activeSeconds: current.activeTime(at: now), work: prefs.goal.workSeconds,
                    rest: prefs.goal.restSeconds, rounds: prefs.goal.rounds
                )
                if let last = lastInterval, last.isWork != state.isWork || last.finished != state.finished {
                    // Teil 20: Ende einer Wiederholung mit Pace-Vorgabe → Rückmeldung per Ansage und Haptik.
                    let feedback = last.isWork ? repResult(current, round: last.round, prefs: prefs, now: now) : nil
                    if let feedback {
                        current.intervalPaces = (current.intervalPaces ?? []) + [feedback.pace]
                        if let bpm = feedback.bpm { current.intervalBPM = (current.intervalBPM ?? []) + [bpm] }
                        changed = true
                        repFeedback = feedback.result
                        if state.finished { VelaHaptic.milestone.play() } else if feedback.result.onTarget { VelaHaptic.phaseChange.play() } else { VelaHaptic.error.play() }
                        if prefs.announcements != .off {
                            announcer.speak("Runde \(last.round): \(TrainingMath.spokenPace(feedback.pace)), \(feedback.result.verdict)."
                                            + (state.finished ? " Geschafft." : ""))
                        }
                    } else {
                        if state.finished { VelaHaptic.milestone.play() } else { VelaHaptic.phaseChange.play() }
                        if prefs.announcements != .off {
                            announcer.speak(state.finished ? "Geschafft." : (state.isWork ? "Los." : "Pause."))
                        }
                    }
                    if state.finished { goalReached = true }
                }
                if state.isWork, !state.finished, !(lastInterval?.isWork ?? false) || lastInterval?.round != state.round {
                    repStartMeters = current.distanceMeters
                    repStartAt = now
                }
                lastInterval = state
            }

            // Steigerungen: nach der lockeren Strecke Ansage, dann Steigerung und locker im Wechsel.
            if let strides = prefs.strides, prefs.goal.kind == .distance {
                let active = current.activeTime(at: now)
                if current.stridesFrom == nil, current.distanceKm >= prefs.goal.distanceKm {
                    current.stridesFrom = active + PlanTerms.strideLeadIn
                    changed = true
                    Feedback.play(.pr)
                    if prefs.announcements != .off {
                        announcer.speak("Lockere Strecke geschafft. Jetzt \(strides.count) Steigerungen über je \(strides.seconds) Sekunden: "
                                        + "zügig, aber locker, kein Sprint. Die erste in \(Int(PlanTerms.strideLeadIn)) Sekunden.")
                    }
                }
                if let from = current.stridesFrom {
                    let phase = PlanTerms.stridePhase(elapsed: active - from, plan: strides)
                    if let lastKey = lastStrideKey, lastKey != phase.key {
                        announceStride(phase, plan: strides, speak: prefs.announcements != .off)
                    }
                    lastStrideKey = phase.key
                }
            }

            // Ansage alle 5 Min.
            if prefs.announcements == .every5Min {
                let block = Int(current.activeTime(at: now) / 300)
                if block > lastFiveMinBlock {
                    lastFiveMinBlock = block
                    announcer.speak(fiveMinuteText(current, minutes: block * 5, bpm: bpm))
                }
            }

            checkGoal(current, now: now)
        }

        checkForgotten(current, now: now, bpm: bpm)

        if changed { workout = current }
        if now.timeIntervalSince(lastPersist) >= 5 { persist() }
        updateLiveActivity(now: now)
    }

    /// Neuer Abschnitt der Steigerungen → Haptik und (falls an) kurze Ansage.
    private func announceStride(_ phase: PlanTerms.StridePhase, plan: CardioStrides, speak: Bool) {
        switch phase {
        case .stride(let number, _):
            VelaHaptic.phaseChange.play()
            if speak { announcer.speak(number == 1 ? "Steigerung 1. Zügig, nicht sprinten." : "Steigerung \(number) von \(plan.count).") }
        case .easy:
            VelaHaptic.phaseChange.play()
            if speak { announcer.speak("Locker.") }
        case .done:
            Feedback.play(.pr)
            if speak { announcer.speak("Steigerungen geschafft. Locker auslaufen.") }
        case .leadIn:
            break
        }
    }

    /// Pace und Ø Puls der gerade beendeten Wiederholung gegen die Vorgabe (± 3 % "passt").
    private func repResult(_ current: ActiveWorkout, round: Int, prefs: CardioPrefs, now: Date)
        -> (pace: Double, bpm: Int?, result: RepFeedback)? {
        guard let target = prefs.targetPace, target > 0, let start = repStartAt else { return nil }
        let meters = current.distanceMeters - repStartMeters
        guard meters >= 30 else { return nil }
        let pace = Double(prefs.goal.workSeconds) / (meters / 1000)
        let bpms = current.heartRate.filter { $0.t >= start && $0.t <= now }.map(\.bpm)
        let bpm = bpms.isEmpty ? nil : bpms.reduce(0, +) / bpms.count
        let deviation = (pace - Double(target)) / Double(target)
        let verdict = deviation < -0.03 ? "zu schnell" : (deviation > 0.03 ? "zu langsam" : "passt")
        return (pace, bpm, RepFeedback(round: round, pace: pace, verdict: verdict, onTarget: abs(deviation) <= 0.03))
    }

    /// Ziel erreicht → einmal Haptik + Ton (und Ansage, falls an).
    private func checkGoal(_ current: ActiveWorkout, now: Date) {
        guard !goalReached, let goal = current.prefs?.goal else { return }
        let reached: Bool
        switch goal.kind {
        case .distance: reached = current.distanceKm >= goal.distanceKm
        case .time: reached = current.activeTime(at: now) >= Double(goal.minutes * 60)
        case .laps: reached = current.poolLaps >= goal.laps
        default: reached = false
        }
        guard reached else { return }
        goalReached = true
        // Mit Steigerungen übernimmt deren Ansage ("Lockere Strecke geschafft …").
        if goal.kind == .distance, current.prefs?.strides != nil { return }
        Feedback.play(.pr)
        if current.prefs?.announcements != .off { announcer.speak("Ziel erreicht.") }
    }

    /// 15 Min. ohne Bewegung und mit Puls nahe Ruhepuls → Mitteilung "Training noch aktiv?".
    private func checkForgotten(_ current: ActiveWorkout, now: Date, bpm: Int?) {
        guard !forgotNotified, now.timeIntervalSince(lastActivityAt) > 15 * 60 else { return }
        if let bpm, let rest = restingHeartRate, Double(bpm) > rest + 15 { return }
        forgotNotified = true
        let endTime = PremiumFormat.time(lastActivityAt)
        let center = UNUserNotificationCenter.current()
        let action = UNNotificationAction(identifier: Self.endAtLastActivityAction, title: "Beenden um \(endTime)", options: [.foreground])
        let category = UNNotificationCategory(identifier: Self.forgottenCategory, actions: [action], intentIdentifiers: [])
        let content = UNMutableNotificationContent()
        content.title = "Training noch aktiv?"
        content.body = "Seit 15 Minuten keine Bewegung. Tippe auf „Beenden um \(endTime)“, um das Training dort zu beenden."
        content.categoryIdentifier = Self.forgottenCategory
        content.sound = .default
        content.userInfo = ["endAt": lastActivityAt.timeIntervalSince1970]
        let request = UNNotificationRequest(identifier: Self.forgottenRequestID, content: content, trigger: nil)
        Task {
            await NotificationCategories.add([category])
            try? await center.add(request)
        }
    }

    // MARK: - Steuerung

    func pause() {
        guard var current = workout, current.endedAt == nil, !current.isPaused else { return }
        current.pauses.append(WorkoutPause(start: Date()))
        workout = current
        lastGoodLocation = nil
        slowSince = nil
        lastActivityAt = Date()
        persist()
        updateLiveActivity(now: Date(), force: true)
    }

    func resume() {
        guard var current = workout, current.endedAt == nil, current.isPaused else { return }
        current.pauses[current.pauses.count - 1].end = Date()
        workout = current
        lastGoodLocation = nil
        lastActivityAt = Date()
        persist()
        updateLiveActivity(now: Date(), force: true)
    }

    func lap() {
        update { $0.laps.append(Date()) }
        Feedback.play(.tick)
    }

    func addPoolLap() {
        update { $0.poolLaps += 1 }
        Feedback.play(.tick)
        if let current = workout { checkGoal(current, now: Date()) }
    }

    /// Kleine Änderung am laufenden Training (Sätze, Notiz, Korrekturen im Abschluss).
    func update(_ change: (inout ActiveWorkout) -> Void) {
        guard var current = workout else { return }
        change(&current)
        workout = current
        lastActivityAt = Date()
        if Date().timeIntervalSince(lastPersist) >= 2 { persist() }
    }

    /// Beenden (nach Halten) – oder aus der Mitteilung zum Zeitpunkt der letzten Aktivität.
    func finish(at end: Date? = nil) {
        guard var current = workout, current.endedAt == nil else { return }
        let endDate = max(end ?? Date(), current.startedAt)
        if current.isPaused {
            current.pauses[current.pauses.count - 1].end = max(endDate, current.pauses[current.pauses.count - 1].start)
        }
        current.pauses = current.pauses.filter { $0.start < endDate }
        current.endedAt = endDate
        current.restEnd = nil
        current.heartRate.removeAll { $0.t > endDate }
        current.route.removeAll { $0.t > endDate }
        workout = current
        stopSensors()
        heartRate.onSample = nil
        UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: [Self.forgottenRequestID])
        LiveWorkoutActivityController.shared.endAll()
        RestTimerActivityController.shared.end()
        locked = false
        // Teil 20: Ziel-Einheit → erst "Für dein Ziel", dann die Zusammenfassung.
        screen = current.goal != nil ? .goalReview : .summary
        isPresented = true
        persist()
        Feedback.play(.success)
        if end == nil { measureRecovery(after: endDate) } else { heartRate.disconnect() }
    }

    /// Puls-Erholung: Abfall in der ersten Minute nach dem Ende.
    private func measureRecovery(after end: Date) {
        recoveryTask?.cancel()
        recoveryTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(65))
            guard !Task.isCancelled, let self else { return }
            let samples = self.heartRate.samples
            let atEnd = samples.filter { $0.date <= end && $0.date >= end.addingTimeInterval(-10) }.map(\.bpm)
            let after = samples.filter { $0.date >= end.addingTimeInterval(55) && $0.date <= end.addingTimeInterval(65) }.map(\.bpm)
            if !atEnd.isEmpty, !after.isEmpty, self.workout?.endedAt == end {
                let drop = atEnd.reduce(0, +) / atEnd.count - after.reduce(0, +) / after.count
                self.update { $0.recoveryDrop = drop }
            }
            if self.workout?.endedAt != nil || self.workout == nil { self.heartRate.disconnect() }
        }
    }

    /// Verwerfen (nach Bestätigung).
    func discard() {
        clear()
    }

    private func clear() {
        stopSensors()
        heartRate.onSample = nil
        heartRate.disconnect()
        recoveryTask?.cancel()
        toastTask?.cancel()
        LiveWorkoutActivityController.shared.endAll()
        RestTimerActivityController.shared.end()
        UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: [Self.forgottenRequestID])
        workout = nil
        pendingCardio = nil
        goalPreset = nil
        repFeedback = nil
        splitToast = nil
        locked = false
        goalReached = false
        heartRateLost = false
        restoredNotice = false
        currentSpeed = nil
        isPresented = false
        screen = .picker
        Self.removePersisted()
    }

    // MARK: - Kraft

    /// Gemerkte Pausenlänge je Übung (Standard 90 s).
    func restSeconds(for exercise: String) -> Int {
        (UserDefaults.standard.dictionary(forKey: Self.restSecondsKey) as? [String: Int])?[exercise] ?? 90
    }

    private func rememberRest(_ seconds: Int, for exercise: String) {
        var stored = (UserDefaults.standard.dictionary(forKey: Self.restSecondsKey) as? [String: Int]) ?? [:]
        stored[exercise] = seconds
        UserDefaults.standard.set(stored, forKey: Self.restSecondsKey)
    }

    /// "Satz fertig" bzw. OK-Haken: setzt Haken, `t0`/`t1`, Pulsspitze und startet die Pause. Liefert, ob
    /// der Satz ein neuer Bestwert ist.
    @discardableResult
    func completeSet(exercise exerciseIndex: Int, set setIndex: Int, store: TrainingAvatarStore) -> Bool {
        guard var current = workout, current.exercises.indices.contains(exerciseIndex),
              current.exercises[exerciseIndex].sets.indices.contains(setIndex) else { return false }
        let now = Date()
        let name = current.exercises[exerciseIndex].name
        var set = current.exercises[exerciseIndex].sets[setIndex]
        guard !set.isDone else { return false }
        // Leere Felder mit der Vorbelegung (letztes Mal) füllen – genau die Werte, die die Karte zeigt.
        let reference = store.referenceSnapshot(forExercise: name)
        if set.kgText.isEmpty { set.kgText = TrainingMath.kgText(reference?.kg ?? 0) }
        if set.repsText.isEmpty, let reference { set.repsText = String(reference.reps) }
        let start = min(current.setClock ?? current.startedAt, now)
        set.isDone = true
        set.completedAt = now
        set.startedAt = start
        set.peak = current.heartRate.filter { $0.t >= start }.map(\.bpm).max()
        current.exercises[exerciseIndex].sets[setIndex] = set
        current.lastSetPeak = set.peak

        let rest = restSeconds(for: name)
        current.restTotal = rest
        current.restEnd = now.addingTimeInterval(TimeInterval(rest))
        current.restExercise = name
        current.setClock = current.restEnd

        // Übung fertig → zur nächsten offenen.
        if exerciseIndex == current.currentExercise, !current.exercises[exerciseIndex].sets.contains(where: { !$0.isDone }) {
            let open = current.exercises.indices.filter { index in current.exercises[index].sets.contains { !$0.isDone } }
            if let next = open.first(where: { $0 > exerciseIndex }) ?? open.first { current.currentExercise = next }
        }
        workout = current
        lastActivityAt = now
        persist()
        updateLiveActivity(now: now, force: true)

        // Pulsspitze bis 15 s nach dem Satz nachtragen.
        let setID = set.id
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(16))
            self?.finalizePeak(setID: setID, from: start, to: now.addingTimeInterval(15))
        }

        let isRecord = Self.isRecord(name: name, set: set, store: store)
        if isRecord { VelaHaptic.milestone.play() } else { VelaHaptic.confirm.play() }
        return isRecord
    }

    private func finalizePeak(setID: UUID, from start: Date, to end: Date) {
        guard var current = workout else { return }
        let peak = current.heartRate.filter { $0.t >= start && $0.t <= end }.map(\.bpm).max()
        for exerciseIndex in current.exercises.indices {
            if let setIndex = current.exercises[exerciseIndex].sets.firstIndex(where: { $0.id == setID }) {
                guard let peak, peak != current.exercises[exerciseIndex].sets[setIndex].peak else { return }
                current.exercises[exerciseIndex].sets[setIndex].peak = peak
                if current.lastSetPeak != nil { current.lastSetPeak = peak }
                workout = current
                return
            }
        }
    }

    /// Haken in der Tabelle entfernen.
    func undoSet(exercise exerciseIndex: Int, set setIndex: Int) {
        update { current in
            guard current.exercises.indices.contains(exerciseIndex),
                  current.exercises[exerciseIndex].sets.indices.contains(setIndex) else { return }
            current.exercises[exerciseIndex].sets[setIndex].isDone = false
            current.exercises[exerciseIndex].sets[setIndex].completedAt = nil
            current.exercises[exerciseIndex].sets[setIndex].startedAt = nil
            current.exercises[exerciseIndex].sets[setIndex].peak = nil
        }
    }

    func addRest(_ seconds: Int) {
        guard let current = workout, let end = current.restEnd else { return }
        update {
            $0.restEnd = end.addingTimeInterval(TimeInterval(seconds))
            $0.restTotal += seconds
            $0.setClock = $0.restEnd
        }
        if let name = current.restExercise { rememberRest(current.restTotal + seconds, for: name) }
        updateLiveActivity(now: Date(), force: true)
    }

    func skipRest() {
        update {
            $0.restEnd = nil
            $0.setClock = Date()
        }
        updateLiveActivity(now: Date(), force: true)
    }

    func addExercise(_ name: String, store: TrainingAvatarStore) {
        let sets = store.lastSnapshot(forExercise: name)?.sets ?? 3
        update { current in
            current.exercises.append(WorkoutExerciseInput(name: name, sets: (0..<max(sets, 1)).map { _ in WorkoutSetInput() }))
            let hasOpenCurrent = current.exercises.indices.contains(current.currentExercise)
                && current.exercises[current.currentExercise].sets.contains { !$0.isDone }
            if !hasOpenCurrent { current.currentExercise = current.exercises.count - 1 }
            if current.restEnd == nil, current.exercises.count == 1 { current.setClock = Date() }
        }
    }

    func removeExercise(id: UUID) {
        update { current in
            guard let index = current.exercises.firstIndex(where: { $0.id == id }) else { return }
            current.exercises.remove(at: index)
            if current.currentExercise > index || current.currentExercise >= current.exercises.count {
                current.currentExercise = max(0, current.currentExercise - 1)
            }
        }
    }

    func moveExercise(id: UUID, by offset: Int) {
        update { current in
            guard let index = current.exercises.firstIndex(where: { $0.id == id }) else { return }
            let target = index + offset
            guard current.exercises.indices.contains(target) else { return }
            let currentID = current.exercises.indices.contains(current.currentExercise) ? current.exercises[current.currentExercise].id : nil
            current.exercises.swapAt(index, target)
            if let currentID, let newIndex = current.exercises.firstIndex(where: { $0.id == currentID }) { current.currentExercise = newIndex }
        }
    }

    func makeCurrent(_ index: Int) {
        update { current in
            guard current.exercises.indices.contains(index) else { return }
            current.currentExercise = index
            if current.restEnd == nil { current.setClock = Date() }
        }
        updateLiveActivity(now: Date(), force: true)
    }

    /// Bestwert (wie Teil 6): mehr Gewicht als je zuvor bei dieser Übung, oder gleich viel mit mehr Wiederholungen.
    static func isRecord(name: String, set: WorkoutSetInput, store: TrainingAvatarStore) -> Bool {
        guard let kg = set.kg, let reps = set.reps, reps > 0 else { return false }
        let previous = store.history.flatMap(\.exercises).filter { $0.name == name }.flatMap(\.sets).filter(\.isDone)
        guard !previous.isEmpty else { return false }
        let bestKg = previous.compactMap(\.kg).max() ?? 0
        if kg > bestKg + 0.01 { return kg > 0 }
        if abs(kg - bestKg) < 0.01 {
            let bestReps = previous.filter { abs(($0.kg ?? 0) - bestKg) < 0.01 }.compactMap(\.reps).max() ?? 0
            return reps > bestReps
        }
        return false
    }

    // MARK: - Abschluss

    /// Teil 18: Live erkannte Einheit aufzeichnen – Startzeit = erkannter Beginn. Bereits vorhandener Puls wird
    /// übernommen, die Distanz bis zum GPS-Start aus dem Schrittzähler geschätzt.
    func startDetected(type: WorkoutType, since: Date) {
        guard workout == nil else { return open() }
        var prefs = CardioPrefs.load(for: type)
        if [.laufen, .rad, .gehen].contains(type) { prefs.mode = .outdoor }
        var new = ActiveWorkout(type: type, name: "", templateID: nil, startedAt: since)
        new.prefs = prefs
        if type.isStrength { new.setClock = since }
        begin(new)
        let id = new.id
        let lookup = heartRateLookup
        Task { @MainActor [weak self] in
            if let lookup {
                let earlier = await lookup(since, Date()).samples
                let points = earlier.map { HRPoint(t: $0.date, bpm: Int($0.bpm.rounded())) }
                if self?.workout?.id == id, !points.isEmpty {
                    self?.update { workout in
                        let first = workout.heartRate.first?.t ?? .distantFuture
                        workout.heartRate = points.filter { $0.t < first } + workout.heartRate
                    }
                }
            }
            if [.laufen, .gehen].contains(type), let meters = await MotionTracker.distance(from: since, to: Date()), meters > 0,
               self?.workout?.id == id {
                self?.update { $0.distanceMeters += meters }
            }
        }
    }

    /// Teil 18: Erkannte Einheit direkt in den Abschluss (RPE, Notiz, Wochenziel, "Training sichern").
    func presentDetected(_ detected: ActiveWorkout) {
        guard workout == nil else {
            open()
            return
        }
        workout = detected
        locked = false
        screen = .summary
        isPresented = true
        persist()
    }

    func summaryStats() -> WorkoutSummaryStats? {
        guard let workout else { return nil }
        return WorkoutSummaryStats(workout: workout, maxHeartRate: maxHeartRate, profile: profile, weightKg: weightKg)
    }

    /// "Training sichern": Eintrag anlegen, Rohdaten ablegen, nach Apple Health schreiben.
    func save(store: TrainingAvatarStore) {
        guard let current = workout, let end = current.endedAt, let stats = summaryStats() else { return }
        var entry = WorkoutSessionEntry(
            id: current.id, type: current.type, date: current.startedAt, name: current.name,
            durationMinutes: max(1, Int((stats.activeSeconds / 60).rounded())), rpe: current.rpe,
            exercises: current.isStrength ? Self.exerciseEntries(current) : [],
            distanceKm: stats.distanceKm, avgHeartRate: stats.avgHeartRate,
            note: current.note.trimmingCharacters(in: .whitespacesAndNewlines), countsTowardGoal: current.countsTowardGoal
        )
        entry.endedAt = end
        entry.source = current.detected == true ? .detected : .app
        entry.activeEnergyKcal = stats.calories > 0 ? stats.calories : nil
        entry.maxHeartRate = stats.maxHeartRate
        entry.elevationGainMeters = current.elevationGain > 0 ? current.elevationGain : nil
        entry.cadence = stats.cadence
        entry.steps = current.steps > 0 ? current.steps : nil
        entry.poolLaps = current.type == .schwimmen ? current.poolLaps : nil
        entry.activeSeconds = stats.activeSeconds
        entry.modeLabel = current.modeLabel
        entry.heartRateRecovery = current.recoveryDrop.map(Double.init)
        entry.watts = current.watts
        let efforts = stats.bestEfforts
        entry.bestEfforts = efforts.isEmpty ? nil : Dictionary(uniqueKeysWithValues: efforts.map { (String($0.key), $0.value) })

        WorkoutTrackStore.save(
            WorkoutTrack(heartRate: current.heartRate, route: current.route, splits: current.splits, pauses: current.pauses, laps: current.laps),
            for: current.id
        )
        withAnimation(.premium(0.6)) { _ = store.logSession(entry, fromTemplate: current.templateID) }
        if !current.isStrength { UserDefaults.standard.set(current.type.rawValue, forKey: Self.lastCardioKey) }
        // Teil 20: Prognosen neu berechnen; nach einer Ziel-Einheit zurück in den Tab Training.
        GoalProgress.record(workout: current, history: store.history, maxHeartRate: maxHeartRate)
        // Event-Tag bzw. Testtag → Ergebnis-Karte auf Heute, sonst nach einer Ziel-Einheit zurück ins Training.
        let result = GoalLifecycle.checkResult(workout: current, history: store.history)
        if result || current.goal != nil {
            WeekPlanStore.shared.refreshStatuses(workouts: WorkoutDisplayEntry.rows(store: store))
            NotificationRouter.shared.pendingTab = result ? .home : .training
        }

        // Apple Health: Aktivenergie ohne Grundumsatz (wie Apple sie führt).
        let samples = current.heartRate.map { HeartRateSample(date: $0.t, bpm: Double($0.bpm)) }
        let netKcal = WorkoutEnergyCalculator.activeEnergy(samples: samples, start: current.startedAt, end: end, profile: profile, weightKg: weightKg)
        let export = AppWorkoutExport(workout: current, end: end, activeEnergyKcal: netKcal)
        Task {
            do {
                try await HealthKitManager.shared.saveAppWorkout(export)
            } catch {
                #if DEBUG
                print("[Training] Apple Health: \(error.localizedDescription)")
                #endif
            }
        }
        clear()
    }

    static func exerciseEntries(_ workout: ActiveWorkout) -> [ExerciseEntry] {
        workout.exercises.map { input in
            ExerciseEntry(name: input.name, sets: input.sets.map { set in
                SetEntry(
                    kg: set.kg, reps: set.reps, isDone: set.isDone,
                    completedAt: set.isDone ? set.completedAt : nil,
                    isEstimated: set.isDone && set.isEstimated ? true : nil,
                    startedAt: set.isDone ? set.startedAt : nil,
                    peakHeartRate: set.peak.map(Double.init)
                )
            })
        }
    }

    /// AyriAI-Einordnung (2–3 Sätze, JSON `{text}`) – ohne Schlüssel/Netz der Regeltext.
    static func assessment(for stats: WorkoutSummaryStats) async -> String {
        let key = APIKeySettingsStore.currentKey
        guard APIKeySettingsStore.hasAnyKey else { return stats.ruleText }
        do {
            let raw = try await FitnessBriefingService.generateJSON(
                prompt: stats.aiPrompt, apiKey: key, maxOutputTokens: 400, thinkingBudget: 0, timeout: 15, retryOnTimeout: false
            )
            if let data = raw.data(using: .utf8),
               let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
               let text = json["text"] as? String, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return text.trimmingCharacters(in: .whitespacesAndNewlines)
            }
        } catch {}
        return stats.ruleText
    }

    // MARK: - Live-Aktivität

    private func updateLiveActivity(now: Date, force: Bool = false) {
        guard let current = workout, current.endedAt == nil else { return }
        guard force || now.timeIntervalSince(lastActivityUpdate) >= 5 else { return }
        lastActivityUpdate = now
        var state = LiveWorkoutAttributes.ContentState()
        state.heartRate = heartRate.currentBPM(now: now)
        state.timerStart = current.startedAt.addingTimeInterval(current.pausedDuration(until: now))
        state.pausedSeconds = current.isPaused ? current.activeTime(at: now) : nil
        if current.isStrength {
            if let restEnd = current.restEnd, restEnd > now {
                state.restEndDate = restEnd
                state.exerciseName = current.restExercise
            }
            if current.exercises.indices.contains(current.currentExercise) {
                let exercise = current.exercises[current.currentExercise]
                let number = (current.currentSetIndex ?? exercise.sets.count - 1) + 1
                state.detail = "\(exercise.name) · Satz \(number) von \(exercise.sets.count)"
            }
        } else if let strides = current.prefs?.strides, let from = current.stridesFrom {
            switch PlanTerms.stridePhase(elapsed: current.activeTime(at: now) - from, plan: strides) {
            case .leadIn: state.detail = "Gleich: \(strides.count) Steigerungen"
            case .stride(let number, _): state.detail = "Steigerung \(number)/\(strides.count) · zügig"
            case .easy(let next, _): state.detail = "Locker · gleich Steigerung \(next)/\(strides.count)"
            case .done: state.detail = "\(TrainingMath.decimal(current.distanceKm, 2)) km · Steigerungen geschafft"
            }
        } else if let goal = current.prefs?.goal, goal.kind == .intervals {
            let interval = TrainingMath.intervalState(activeSeconds: current.activeTime(at: now), work: goal.workSeconds, rest: goal.restSeconds, rounds: goal.rounds)
            state.detail = interval.finished ? "Intervalle geschafft" : "Runde \(interval.round)/\(interval.rounds) · \(interval.isWork ? "Arbeit" : "Pause")"
        } else if current.type == .schwimmen {
            state.detail = "\(current.poolLaps) Bahnen"
        } else if current.type.measuresDistance {
            state.detail = "\(TrainingMath.decimal(current.distanceKm, 2)) km"
        } else {
            state.detail = current.type.label
        }
        LiveWorkoutActivityController.shared.update(state)
    }

    // MARK: - Sichern & Wiederherstellen

    private static var fileURL: URL? {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
            .appendingPathComponent("hm.activeWorkout.json")
    }

    /// Schreiben und Löschen in fester Reihenfolge – sonst könnte ein später fertiger Schreibvorgang die
    /// Datei nach dem Sichern wieder anlegen.
    private static let ioQueue = DispatchQueue(label: "hm.activeWorkout.io", qos: .utility)

    func persist() {
        lastPersist = Date()
        guard let workout, let url = Self.fileURL, let data = try? JSONEncoder().encode(workout) else { return }
        Self.ioQueue.async {
            try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? data.write(to: url, options: .atomic)
        }
    }

    private static func removePersisted() {
        guard let url = fileURL else { return }
        ioQueue.async { try? FileManager.default.removeItem(at: url) }
    }

    /// Beim App-Start: laufendes Training fortsetzen ("Training wiederhergestellt"), sonst ein früheres
    /// Live-Krafttraining (vor Teil 14) übernehmen.
    func restore() {
        guard workout == nil else { return }
        if let url = Self.fileURL, let data = try? Data(contentsOf: url),
           let saved = try? JSONDecoder().decode(ActiveWorkout.self, from: data) {
            resumeRestored(saved)
            return
        }
        guard let data = UserDefaults.standard.data(forKey: LegacyLiveWorkoutDraft.key) else { return }
        UserDefaults.standard.removeObject(forKey: LegacyLiveWorkoutDraft.key)
        guard let legacy = try? JSONDecoder().decode(LegacyLiveWorkoutDraft.self, from: data), (legacy.type ?? .kraft).isStrength else { return }
        var migrated = ActiveWorkout(type: .kraft, name: legacy.name, templateID: legacy.templateID, startedAt: legacy.startedAt)
        migrated.exercises = legacy.exercises
        migrated.rpe = legacy.rpe
        migrated.note = legacy.note
        migrated.countsTowardGoal = legacy.countsTowardGoal
        migrated.currentExercise = legacy.exercises.firstIndex { $0.sets.contains { !$0.isDone } } ?? 0
        migrated.setClock = Date()
        resumeRestored(migrated)
        persist()
    }

    private func resumeRestored(_ saved: ActiveWorkout) {
        workout = saved
        isPresented = true
        if saved.endedAt == nil {
            screen = .live
            restoredNotice = true
            lastActivityAt = Date()
            lastFiveMinBlock = Int(saved.activeTime(at: Date()) / 300)
            goalReached = false
            if let goal = saved.prefs?.goal {
                switch goal.kind {
                case .distance: goalReached = saved.distanceKm >= goal.distanceKm
                case .time: goalReached = saved.activeTime(at: Date()) >= Double(goal.minutes * 60)
                case .laps: goalReached = saved.poolLaps >= goal.laps
                default: break
                }
            }
            if heartRate.hasSavedDevice { heartRate.connect() }
            startSensors()
            LiveWorkoutActivityController.shared.start(workoutName: saved.title, startDate: saved.startedAt)
            updateLiveActivity(now: Date(), force: true)
        } else {
            screen = .summary
        }
    }
}
