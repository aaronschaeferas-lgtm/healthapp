@preconcurrency import BackgroundTasks
import CoreLocation
import Foundation
import UIKit
import UserNotifications

/// Teil 18 · Etappe 2: Live-Erkennung.
/// - **Orte** (Region-Überwachung von `CLLocationManager`, weckt die App auch im Hintergrund): Ankunft im Studio → Karte oben in der App
///   bzw. Mitteilung "Im Studio angekommen" mit "Pull starten"/"Andere"; Verlassen bei laufendem
///   Krafttraining → "Training beenden?".
/// - **Bewegung** (bei offener App jede Minute, im Stromsparmodus alle 5 Minuten, sonst bei Ortsereignissen
///   und gelegentlichen Hintergrund-Prüfungen): ab Sicherheit 75 Mitteilung "Sieht nach Laufen aus" mit
///   "Aufzeichnen ab …", "Später entscheiden", "Kein Training"; ab 90 im Modus "Automatisch starten"
///   sofort aufzeichnen (mit "Verwerfen"). Höchstens eine Mitteilung je Einheit, nach 15 Minuten eine
///   leise Erinnerung.
@MainActor
final class LiveTrainingDetection: NSObject, ObservableObject, CLLocationManagerDelegate {
    static let shared = LiveTrainingDetection()

    nonisolated static let categoryPrefix = "hm.detect."
    nonisolated static let payloadKey = "hm.detect.payload"
    nonisolated static let refreshTaskID = "hm.trainingDetection.refresh"

    private static let liveCategory = "hm.detect.live"
    private static let studioCategory = "hm.detect.studio"
    private static let autoCategory = "hm.detect.auto"
    private static let recordAction = "hm.detect.record"
    private static let laterAction = "hm.detect.later"
    private static let rejectAction = "hm.detect.reject"
    private static let startTemplateAction = "hm.detect.startTemplate"
    private static let otherAction = "hm.detect.other"
    private static let discardAction = "hm.detect.discard"
    private static let notifiedKey = "hm.detect.notified"
    private static let studioPromptKey = "hm.detect.studioPrompted"

    /// Karte "Im Studio angekommen" (Dynamic-Island-Stil) bei offener App.
    struct StudioPrompt: Identifiable, Equatable {
        let id = UUID()
        let placeName: String
        let templateName: String?
        let exerciseCount: Int
    }

    @Published var studioPrompt: StudioPrompt?
    @Published private(set) var authorization: CLAuthorizationStatus = .notDetermined

    /// Daten der Startseite (Trainings, Vorlagen, Ruhepuls, Puls-Abfrage); im Hintergrund ohne Oberfläche leer.
    var contextProvider: (() -> TrainingDetector.Context)?

    private let manager = CLLocationManager()
    private static let regionPrefix = "hm.place."
    /// Absturzschutz: gesetzt während der Einrichtung der Ortsüberwachung.
    private static let regionSetupPendingKey = "hm.detect.regionSetupPending"
    /// Nach einer abgebrochenen Einrichtung aus, bis "Meine Orte" geändert werden.
    static let regionMonitoringPausedKey = "hm.detect.regionMonitoringPaused"
    private var regionSignature = ""
    private var timer: Timer?
    private var active = false
    private var checking = false
    /// Gemeldete Einheiten (ID → Zeitpunkt), damit es höchstens eine Mitteilung je Einheit gibt.
    private var notified: [String: Date]
    private var studioPrompted: [String: Date]

    private override init() {
        notified = (UserDefaults.standard.dictionary(forKey: Self.notifiedKey) as? [String: Date]) ?? [:]
        studioPrompted = (UserDefaults.standard.dictionary(forKey: Self.studioPromptKey) as? [String: Date]) ?? [:]
        super.init()
        manager.delegate = self
        authorization = manager.authorizationStatus
    }

    // MARK: Start

    /// Beim App-Start (auch bei einem Hintergrund-Start durch ein Ortsereignis): Ortsüberwachung aufnehmen.
    func activate() {
        Task { await syncRegions() }
    }

    private var context: TrainingDetector.Context {
        contextProvider?() ?? TrainingDetector.Context(sessions: [], templates: [], restingHeartRate: nil, heartRateLookup: nil)
    }

    // MARK: App aktiv / Hintergrund

    func setActive(_ isActive: Bool) {
        active = isActive
        timer?.invalidate()
        timer = nil
        guard isActive else {
            scheduleRefresh()
            return
        }
        let interval: TimeInterval = ProcessInfo.processInfo.isLowPowerModeEnabled ? 300 : 60
        timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                await self.check()
            }
        }
        timer?.tolerance = interval * 0.2
        Task { await check() }
    }

    /// Gelegentliche Hintergrund-Prüfung (`BGAppRefreshTask`, das System bestimmt den Zeitpunkt).
    /// Hintergrund-Prüfung nur, wenn Kennung und Hintergrundmodus in der Info.plist stehen – eine nicht
    /// erlaubte Kennung anzumelden beendet die App sonst beim Start.
    nonisolated static var backgroundRefreshAvailable: Bool {
        let permitted = Bundle.main.object(forInfoDictionaryKey: "BGTaskSchedulerPermittedIdentifiers") as? [String] ?? []
        let modes = Bundle.main.object(forInfoDictionaryKey: "UIBackgroundModes") as? [String] ?? []
        return permitted.contains(refreshTaskID) && modes.contains("fetch")
    }

    /// Beim App-Start (vor dem Ende des Startvorgangs) anmelden.
    nonisolated static func registerBackgroundTask() {
        guard backgroundRefreshAvailable else { return }
        BGTaskScheduler.shared.register(forTaskWithIdentifier: refreshTaskID, using: .main) { task in
            let work = Task { @MainActor in
                await LiveTrainingDetection.shared.backgroundRefresh()
                if !Task.isCancelled { task.setTaskCompleted(success: true) }
            }
            task.expirationHandler = {
                work.cancel()
                task.setTaskCompleted(success: false)
            }
        }
    }

    func scheduleRefresh() {
        guard Self.backgroundRefreshAvailable, TrainingDetectionStore.shared.settings.enabled else { return }
        let request = BGAppRefreshTaskRequest(identifier: Self.refreshTaskID)
        request.earliestBeginDate = Date().addingTimeInterval(15 * 60)
        try? BGTaskScheduler.shared.submit(request)
    }

    func backgroundRefresh() async {
        await check()
        scheduleRefresh()
    }

    // MARK: Bewegung

    /// Läuft gerade etwas? Ab 75 Mitteilung, ab 90 + "Automatisch starten" sofort aufzeichnen.
    func check(now: Date = Date()) async {
        let store = TrainingDetectionStore.shared
        guard store.settings.enabled, !checking, ActiveWorkoutController.shared.workout == nil else { return }
        // Teil 19: Krank → aus, Urlaub → still (nur Karte beim nächsten Öffnen).
        let pauseMode = PauseCenter.detectionMode(at: now)
        guard pauseMode != .off else { return }
        checking = true
        defer { checking = false }
        guard let candidate = await TrainingDetector.ongoing(context, now: now), candidate.score >= 75 else { return }
        guard notified[candidate.id] == nil else { return }
        markNotified(candidate.id)
        guard pauseMode == .normal else { return }
        if store.settings.autoStart, candidate.score >= 90 {
            startRecording(candidate)
            await notifyAutoStarted(candidate)
        } else {
            await notifyLive(candidate)
        }
    }

    private func markNotified(_ id: String) {
        notified[id] = Date()
        let cutoff = Date().addingTimeInterval(-3 * 86_400)
        notified = notified.filter { $0.value >= cutoff }
        UserDefaults.standard.set(notified, forKey: Self.notifiedKey)
    }

    private func notifyLive(_ candidate: DetectedWorkout) async {
        let minutes = max(1, Int(Date().timeIntervalSince(candidate.start) / 60))
        var facts = ["Seit \(minutes) Min. in Bewegung"]
        if let bpm = candidate.heartRate.last?.bpm { facts.append("Puls \(bpm)") }
        if let meters = candidate.distanceMeters, meters > 200 { facts.append("ca. \(PremiumFormat.fix(meters / 1000)) km") }
        let start = PremiumFormat.time(candidate.start)
        let category = Self.liveCategory + "." + start.replacingOccurrences(of: ":", with: "")
        let actions = [
            UNNotificationAction(identifier: Self.recordAction, title: "Aufzeichnen ab \(start)", options: [.foreground]),
            UNNotificationAction(identifier: Self.laterAction, title: "Später entscheiden", options: []),
            UNNotificationAction(identifier: Self.rejectAction, title: "Kein Training", options: [.destructive]),
        ]
        await NotificationCategories.add(
            [UNNotificationCategory(identifier: category, actions: actions, intentIdentifiers: [])],
            removingPrefix: Self.liveCategory + "."
        )
        let content = UNMutableNotificationContent()
        content.title = "Sieht nach \(candidate.type.label) aus"
        content.body = facts.joined(separator: " · ") + ". Soll ich das Training aufzeichnen? Die ersten Minuten werden übernommen."
        content.sound = .default
        content.categoryIdentifier = category
        content.threadIdentifier = "hm.detect"
        content.userInfo = [Self.payloadKey: Self.encode(candidate)]
        await deliver(content, id: candidate.id, reminder: true)
    }

    private func notifyAutoStarted(_ candidate: DetectedWorkout) async {
        let actions = [
            UNNotificationAction(identifier: Self.discardAction, title: "Verwerfen", options: [.destructive]),
        ]
        await NotificationCategories.add([UNNotificationCategory(identifier: Self.autoCategory, actions: actions, intentIdentifiers: [])])
        let content = UNMutableNotificationContent()
        content.title = "\(candidate.type.label) wird aufgezeichnet"
        content.body = "Automatisch gestartet ab \(PremiumFormat.time(candidate.start)). Nicht trainiert? Dann einfach verwerfen."
        content.sound = .default
        content.categoryIdentifier = Self.autoCategory
        content.threadIdentifier = "hm.detect"
        content.userInfo = [Self.payloadKey: Self.encode(candidate)]
        await deliver(content, id: candidate.id, reminder: false)
    }

    /// Mitteilung sofort, dazu optional eine leise Erinnerung nach 15 Minuten.
    private func deliver(_ content: UNMutableNotificationContent, id: String, reminder: Bool) async {
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        if settings.authorizationStatus == .notDetermined {
            _ = try? await center.requestAuthorization(options: [.alert, .sound])
        }
        try? await center.add(UNNotificationRequest(identifier: "hm.detect.\(id)", content: content, trigger: nil))
        guard reminder, let copy = content.mutableCopy() as? UNMutableNotificationContent else { return }
        copy.sound = nil
        copy.interruptionLevel = .passive
        copy.subtitle = "Noch offen"
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 15 * 60, repeats: false)
        try? await center.add(UNNotificationRequest(identifier: "hm.detect.\(id).reminder", content: copy, trigger: trigger))
    }

    private func clearNotifications(for id: String) {
        let center = UNUserNotificationCenter.current()
        let ids = ["hm.detect.\(id)", "hm.detect.\(id).reminder"]
        center.removePendingNotificationRequests(withIdentifiers: ids)
        center.removeDeliveredNotifications(withIdentifiers: ids)
    }

    private func startRecording(_ candidate: DetectedWorkout) {
        let controller = ActiveWorkoutController.shared
        guard controller.workout == nil else { return controller.open() }
        TrainingDetectionStore.shared.accept(candidate, as: candidate.type)
        clearNotifications(for: candidate.id)
        controller.startDetected(type: candidate.type, since: candidate.start)
    }

    // MARK: Antworten

    func handle(category: String, action: String, payload: String?, requestID: String) {
        let candidate = payload.flatMap(Self.decode)
        let store = TrainingDetectionStore.shared
        if category.hasPrefix(Self.liveCategory) {
            guard let candidate else { return }
            clearNotifications(for: candidate.id)
            switch action {
            case Self.recordAction:
                startRecording(candidate)
            case Self.rejectAction:
                store.reject(candidate)
            default:
                // "Später entscheiden": als Karte (Startseite, Tab Training). Antippen öffnet zusätzlich
                // den Tab Training mit "Training übernehmen" (Teil 21).
                store.merge([candidate])
                if action == UNNotificationDefaultActionIdentifier {
                    NotificationRouter.shared.pendingTab = .training
                    NotificationRouter.shared.pendingDetectedID = candidate.id
                }
            }
        } else if category == Self.autoCategory {
            if let candidate { clearNotifications(for: candidate.id) }
            if action == Self.discardAction {
                let controller = ActiveWorkoutController.shared
                if controller.workout?.endedAt == nil, controller.workout != nil { controller.discard() }
                if let candidate { store.reject(candidate) }
            } else {
                ActiveWorkoutController.shared.open()
            }
        } else if category == Self.studioCategory {
            UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: [requestID, requestID + ".reminder"])
            UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [requestID + ".reminder"])
            let template = payload
            switch action {
            case Self.startTemplateAction:
                startStrength(templateName: template)
            case Self.otherAction:
                ActiveWorkoutController.shared.open()
            default:
                // Antippen: Karte in der App zeigen.
                if let place = TrainingDetectionStore.shared.places.first(where: { $0.kind == .studio }) {
                    showStudioPrompt(place: place)
                }
            }
        }
    }

    /// "Pull starten": über den bestehenden Weg der Trainings-Erinnerung (Vorlage → Kraft-Live).
    func startStrength(templateName: String?) {
        studioPrompt = nil
        let controller = ActiveWorkoutController.shared
        guard controller.workout == nil else { return controller.open() }
        if let templateName, !templateName.isEmpty {
            NotificationRouter.shared.pendingTemplate = templateName
        } else {
            controller.open()
        }
    }

    // MARK: Orte

    /// Ortsüberwachung nur mit Standort "Immer" (sonst bei offener App über `PlaceLocator`).
    func requestAlwaysIfNeeded() {
        switch manager.authorizationStatus {
        case .notDetermined, .authorizedWhenInUse:
            manager.requestAlwaysAuthorization()
        default:
            break
        }
    }

    /// Überwachte Orte = "Meine Orte" (wenn Erkennung, Signal "Orte" und Standort "Immer" an sind) über die
    /// bewährte Region-Überwachung (max. 20 Regionen). Ändert sich nichts, passiert nichts.
    func syncRegions() async {
        let defaults = UserDefaults.standard
        // Lief die letzte Einrichtung nicht durch (App beendet), nicht endlos erneut versuchen.
        if defaults.bool(forKey: Self.regionSetupPendingKey) {
            defaults.set(false, forKey: Self.regionSetupPendingKey)
            defaults.set(true, forKey: Self.regionMonitoringPausedKey)
        }
        guard !defaults.bool(forKey: Self.regionMonitoringPausedKey),
              CLLocationManager.isMonitoringAvailable(for: CLCircularRegion.self) else { return }
        let store = TrainingDetectionStore.shared
        let allowed = store.settings.enabled && store.settings.usePlaces && manager.authorizationStatus == .authorizedAlways
        let places = allowed ? Array(store.places.prefix(TrainingDetectionStore.maxPlaces)) : []
        let signature = places.map { "\($0.id)\($0.latitude)\($0.longitude)\($0.radius)" }.joined()
        guard signature != regionSignature else { return }
        regionSignature = signature

        defaults.set(true, forKey: Self.regionSetupPendingKey)
        for region in manager.monitoredRegions where region.identifier.hasPrefix(Self.regionPrefix) {
            manager.stopMonitoring(for: region)
        }
        for place in places {
            let region = CLCircularRegion(
                center: place.coordinate,
                radius: min(max(place.radius, 50), manager.maximumRegionMonitoringDistance),
                identifier: Self.regionPrefix + place.id.uuidString
            )
            region.notifyOnEntry = true
            region.notifyOnExit = true
            manager.startMonitoring(for: region)
        }
        defaults.set(false, forKey: Self.regionSetupPendingKey)
    }

    /// "Meine Orte" geändert → Ortsüberwachung wieder zulassen.
    func resumeRegionMonitoring() {
        UserDefaults.standard.set(false, forKey: Self.regionMonitoringPausedKey)
        regionSignature = ""
    }

    private func regionEvent(_ identifier: String, entered: Bool) {
        guard identifier.hasPrefix(Self.regionPrefix),
              let id = UUID(uuidString: String(identifier.dropFirst(Self.regionPrefix.count))),
              let place = TrainingDetectionStore.shared.place(id) else { return }
        if entered { arrived(at: place) } else { left(place, date: Date()) }
    }

    /// Ankunft an einem Ort (Ortsereignis oder Standort bei offener App).
    func arrived(at place: TrainingPlace, date: Date = Date()) {
        let store = TrainingDetectionStore.shared
        store.recordArrival(at: place.id, date: date)
        guard store.settings.enabled, place.kind == .studio, store.settings.detectStrength,
              ActiveWorkoutController.shared.workout == nil, PauseCenter.detectionMode(at: date) == .normal else {
            Task { await check() }
            return
        }
        // Höchstens einmal je Besuch (3 Stunden).
        let key = place.id.uuidString
        if let last = studioPrompted[key], date.timeIntervalSince(last) < 3 * 3600 { return }
        studioPrompted[key] = date
        UserDefaults.standard.set(studioPrompted, forKey: Self.studioPromptKey)

        if UIApplication.shared.applicationState == .active {
            showStudioPrompt(place: place)
        } else {
            Task { await notifyStudio(place) }
        }
    }

    private func left(_ place: TrainingPlace, date: Date) {
        TrainingDetectionStore.shared.recordDeparture(from: place.id, date: date)
        studioPrompt = nil
        let controller = ActiveWorkoutController.shared
        guard place.kind == .studio, let workout = controller.workout, workout.endedAt == nil, workout.isStrength,
              !controller.endPromptSent else { return }
        // Studio verlassen bei laufendem Krafttraining → "Training beenden?" – nur eine Nachfrage je Training
        // (ersetzt dann die 15-Min.-Regel).
        controller.markEndPromptSent()
        Task {
            let time = PremiumFormat.time(date)
            let action = UNNotificationAction(identifier: TrainingNotification.endAtLastActivityAction, title: "Beenden um \(time)", options: [.foreground])
            await NotificationCategories.add([UNNotificationCategory(identifier: TrainingNotification.forgottenCategory, actions: [action], intentIdentifiers: [])])
            let content = UNMutableNotificationContent()
            content.title = "Training beenden?"
            content.body = "Du hast \(place.name) um \(time) verlassen – das Krafttraining läuft noch."
            content.sound = .default
            content.categoryIdentifier = TrainingNotification.forgottenCategory
            content.userInfo = ["endAt": date.timeIntervalSince1970]
            try? await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "hm.detect.leave", content: content, trigger: nil))
        }
    }

    private func plannedTemplate(on date: Date = Date()) -> (name: String, exercises: Int)? {
        guard let plan = WeekPlanStorage.load(containing: date), plan.adoptedAt != nil,
              let session = plan.sessions(on: Calendar.current.startOfDay(for: date)).first(where: { $0.type.isStrength }) else { return nil }
        let count = contextProvider?().templates.first { $0.name == session.template }?.exerciseNames.count ?? 0
        return (session.template, count)
    }

    func showStudioPrompt(place: TrainingPlace) {
        let planned = plannedTemplate()
        studioPrompt = StudioPrompt(placeName: place.name, templateName: planned?.name, exerciseCount: planned?.exercises ?? 0)
        Feedback.play(.soft)
    }

    private func notifyStudio(_ place: TrainingPlace) async {
        let planned = plannedTemplate()
        let startTitle = planned.map { "\($0.name) starten" } ?? "Krafttraining starten"
        let category = Self.studioCategory
        let actions = [
            UNNotificationAction(identifier: Self.startTemplateAction, title: startTitle, options: [.foreground]),
            UNNotificationAction(identifier: Self.otherAction, title: "Andere", options: [.foreground]),
        ]
        await NotificationCategories.add([UNNotificationCategory(identifier: category, actions: actions, intentIdentifiers: [])])
        let content = UNMutableNotificationContent()
        content.title = "Im \(place.name.isEmpty ? "Studio" : place.name) angekommen"
        if let planned {
            content.body = "Laut Wochenplan heute: \(planned.name)" + (planned.exercises > 0 ? " · \(planned.exercises) Übungen" : "")
        } else {
            content.body = "Training aufzeichnen? Puls und Sätze landen direkt im Verlauf."
        }
        content.sound = .default
        content.categoryIdentifier = category
        content.threadIdentifier = "hm.detect"
        content.userInfo = [Self.payloadKey: planned?.name ?? ""]
        let id = "studio-\(place.id.uuidString)-\(Int(Date().timeIntervalSince1970 / 3600))"
        await deliver(content, id: id, reminder: true)
    }

    // MARK: Delegate (Manager auf dem Main-Thread angelegt → Aufrufe kommen dort an)

    nonisolated func locationManager(_ manager: CLLocationManager, didEnterRegion region: CLRegion) {
        let identifier = region.identifier
        MainActor.assumeIsolated { self.regionEvent(identifier, entered: true) }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didExitRegion region: CLRegion) {
        let identifier = region.identifier
        MainActor.assumeIsolated { self.regionEvent(identifier, entered: false) }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, monitoringDidFailFor region: CLRegion?, withError error: Error) {}

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {}

    // MARK: Berechtigung

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        MainActor.assumeIsolated {
            self.authorization = status
            Task { await self.syncRegions() }
        }
    }

    // MARK: Kodierung

    private static func encode(_ candidate: DetectedWorkout) -> String {
        (try? JSONEncoder().encode(candidate)).map { $0.base64EncodedString() } ?? ""
    }

    private static func decode(_ text: String) -> DetectedWorkout? {
        guard let data = Data(base64Encoded: text) else { return nil }
        return try? JSONDecoder().decode(DetectedWorkout.self, from: data)
    }
}
