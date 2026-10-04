import SwiftUI

/// Vollbild-Unterseite einer einzelnen Trainingseinheit – 1:1 nach der Referenzvorlage ("Lauftraining" /
/// "Krafttraining Beine"): Hero-Karte (Leitwert + Dauer/kcal/Ø/Max-Puls), Herzfrequenzverlauf mit Zonen-
/// Verlaufsfarbe, Zonenlinien und (bei Kraft) den einzelnen Sätzen, Zeit je Herzfrequenzzone, bei Kraft
/// "Sätze & Gewichte" mit Puls-Spitze und Pause je Satz, bei Läufen Kilometer-Splits, Trainingseffekt und
/// eine Einordnung in Worten.
///
/// Datenquellen: das aufgezeichnete Health-Workout (`entry.activity`, Zeitraum/kcal/Distanz), die
/// Herzfrequenz-Samples des Tages aus `strainHistory`, die manuell protokollierten Übungen/Sätze
/// (`entry.session`, bei live abgehakten Sätzen samt Zeitstempel – siehe `SetEntry.completedAt`) und für
/// Läufe `HealthKitManager.fetchRunDetails` (Splits/Kadenz/Höhenmeter). Alles, wofür keine Daten
/// vorliegen, wird ausgeblendet statt mit erfundenen Werten gefüllt.
///
/// Seit Teil 14 kommen Puls (1 Hz), Route und Splits einer in der App aufgezeichneten Einheit aus ihren
/// Rohdaten (`WorkoutTrackStore`), Satzbeginn und Pulsspitze je Satz direkt aus dem Satz.
///
/// Unten bleiben die bisherigen Funktionen erhalten: "Zählt zum Wochenziel", RPE/Notiz und Löschen.
struct WorkoutDetailView: View {
    let entry: WorkoutDisplayEntry
    @ObservedObject var store: TrainingAvatarStore
    var strainHistory: [StrainMetrics] = []
    var maxHeartRate: Double = UserProfile.default.estimatedMaxHeartRate()
    var restingHeartRate: Double?

    @Environment(\.dismiss) private var dismiss
    @State private var countsTowardGoal: Bool
    @State private var linkedSessionID: UUID?
    @State private var showingDeleteConfirm = false
    @State private var selectedExercise: Int?
    @State private var runDetails: RunDetails?

    /// Einmal beim Öffnen berechnet statt bei jedem Neuzeichnen (die Tages-Samples können mehrere Tausend
    /// Werte umfassen und werden von vielen Kennzahlen gebraucht) – als State, damit "Puls neu laden" sie
    /// ersetzen kann.
    private struct Loaded {
        let interval: DateInterval?
        let daySamples: [HeartRateSample]
        let samples: [HeartRateSample]
        let zoneDurations: [TimeInterval]
        /// Rohdaten der Aufzeichnung (Teil 14), falls in der App aufgezeichnet bzw. nachgetragen.
        let track: WorkoutTrack?
    }

    /// Erst beim Erscheinen geladen: `init` läuft bei jedem Neuzeichnen der Liste dahinter erneut – die
    /// Pulsdatei dort jedes Mal einzulesen, hat die App spürbar ausgebremst.
    @State private var loadedState: Loaded?
    /// Zeitraum steht schon vorher fest (günstig).
    private let initialInterval: DateInterval?
    @State private var refreshingPulse = false
    @State private var pulseRefreshNote: String?

    private var loaded: Loaded {
        loadedState ?? Loaded(interval: initialInterval, daySamples: [], samples: [], zoneDurations: Array(repeating: 0, count: 5), track: nil)
    }
    private var interval: DateInterval? { loaded.interval }
    private var daySamples: [HeartRateSample] { loaded.daySamples }
    private var samples: [HeartRateSample] { loaded.samples }
    private var zoneDurations: [TimeInterval] { loaded.zoneDurations }
    private var track: WorkoutTrack? { loaded.track }

    init(entry: WorkoutDisplayEntry, store: TrainingAvatarStore, strainHistory: [StrainMetrics] = [], maxHeartRate: Double = UserProfile.default.estimatedMaxHeartRate(), restingHeartRate: Double? = nil) {
        self.entry = entry
        self.store = store
        self.strainHistory = strainHistory
        self.maxHeartRate = maxHeartRate
        self.restingHeartRate = restingHeartRate
        _countsTowardGoal = State(initialValue: entry.countsTowardGoal)
        _linkedSessionID = State(initialValue: entry.session?.id)
        initialInterval = Self.trainingInterval(entry: entry)
    }

    private static func load(entry: WorkoutDisplayEntry, strainHistory: [StrainMetrics], maxHeartRate: Double) -> Loaded {
        let interval = Self.trainingInterval(entry: entry)
        let track = entry.session.flatMap { WorkoutTrackStore.load($0.id) }
        let calendar = Calendar.current
        let daySamples: [HeartRateSample]
        if let track, track.heartRate.count >= 2 {
            // Höchstens ein Wert pro Sekunde (ältere Einträge können doppelte Zeitstempel enthalten).
            var thinned: [HeartRateSample] = []
            thinned.reserveCapacity(track.heartRate.count)
            for point in track.heartRate.sorted(by: { $0.t < $1.t }) {
                if let last = thinned.last, point.t.timeIntervalSince(last.date) < 1 { continue }
                thinned.append(HeartRateSample(date: point.t, bpm: Double(point.bpm)))
            }
            daySamples = thinned
        } else {
            daySamples = interval.map { range in
                strainHistory
                    .filter { calendar.isDate($0.date, inSameDayAs: range.start) || calendar.isDate($0.date, inSameDayAs: range.end) }
                    .flatMap(\.heartRateSamples)
                    .sorted { $0.date < $1.date }
            } ?? []
        }
        let samples = interval.map { range in daySamples.filter { $0.date >= range.start && $0.date <= range.end } } ?? []
        // Zeit je Zone: aus den Samples (gleiche Logik wie der Strain-Score), sonst die beim Laden berechnete.
        let durations = samples.count >= 2
            ? HeartRateZoneCalculator.zoneDurations(for: samples, maxHeartRate: maxHeartRate)
            : (entry.activity?.zoneDurations ?? [])
        let zoneDurations = HeartRateZone.allCases.map { zone in durations.first { $0.zone == zone }?.duration ?? 0 }
        return Loaded(interval: interval, daySamples: daySamples, samples: samples, zoneDurations: zoneDurations, track: track)
    }

    /// Zeitraum der Einheit: aufgezeichnetes Workout, sonst die live abgehakten Sätze (± Aufwärmen/Auslaufen).
    /// Ohne beides (nachträglich eingetragen) ist der tatsächliche Trainingszeitraum unbekannt.
    private static func trainingInterval(entry: WorkoutDisplayEntry) -> DateInterval? {
        if let activity = entry.activity, activity.endDate > activity.startDate {
            return DateInterval(start: activity.startDate, end: activity.endDate)
        }
        // Live aufgezeichnet: exakter Start/Ende.
        if let session = entry.session, let endedAt = session.endedAt, endedAt > session.date {
            return DateInterval(start: session.date, end: endedAt)
        }
        let times = (entry.session?.exercises ?? []).flatMap(\.sets).filter(\.isDone).compactMap(\.completedAt)
        if let first = times.min(), let last = times.max(), last > first {
            return DateInterval(start: first.addingTimeInterval(-3 * 60), end: last.addingTimeInterval(2 * 60))
        }
        return nil
    }

    // MARK: - Farben (1:1 aus der Vorlage)

    fileprivate enum Tone {
        static let text = Color(hex: "#F2F2F5")
        static let muted = Color(hex: "#A7A7B4")
        static let faint = Color(hex: "#7A7A88")
        static let good = Color(hex: "#5CF0C0")
        static let bad = Color(hex: "#F59A8F")
        static let coral = Color(hex: "#FDB27E")
        static let purple = Color(hex: "#B79CF0")
        static let blue = Color(hex: "#8FD4FF")
        static let background = Color(hex: "#0A0A0D")
        /// Farben der Übungen (Punkt, Satz-Markierung im Pulsverlauf, Span-Leiste).
        static let exercises = ["#B79CF0", "#8FD4FF", "#5CF0C0", "#FDB27E", "#F59A8F"].map { Color(hex: $0) }
    }

    /// Die fünf Zonen der Vorlage (Grenzen = 50/60/70/80/90 % der maximalen Herzfrequenz, wie `HeartRateZone`).
    static let zoneNames = ["Regeneration", "Grundlage", "Aerob", "Schwelle", "Maximal"]
    static let zoneColors = ["#8FA6F0", "#8FD4FF", "#5CF0C0", "#FDB27E", "#F59A8F"].map { Color(hex: $0) }

    fileprivate func zoneIndex(for bpm: Double) -> Int {
        guard maxHeartRate > 0, let zone = HeartRateZoneCalculator.zone(forPercentOfMax: bpm / maxHeartRate) else { return 0 }
        return zone.rawValue - 1
    }

    // MARK: - Abgeleitete Daten

    /// Aktuelle Fassung der manuellen Einheit (nach Bestätigen eines Satzes o.ä. aus dem Store statt der
    /// beim Öffnen übergebenen Momentaufnahme).
    private var session: WorkoutSessionEntry? {
        guard let linkedSessionID else { return entry.session }
        return store.history.first { $0.id == linkedSessionID } ?? entry.session
    }

    private var doneSets: [(exercise: ExerciseEntry, sets: [SetEntry])] {
        (session?.exercises ?? []).compactMap { exercise in
            let sets = exercise.sets.filter { $0.isDone && ($0.reps ?? 0) > 0 }
            return sets.isEmpty ? nil : (exercise: exercise, sets: sets)
        }
    }

    private var setTimes: [Date] { doneSets.flatMap(\.sets).compactMap(\.completedAt) }

    private var hasHeartRate: Bool { samples.count >= 2 }
    private var isStrength: Bool { entry.type.isStrength || !doneSets.isEmpty }
    private var isCardio: Bool { !isStrength && entry.type.group == .cardio }

    private var totalDuration: TimeInterval {
        if let interval { return interval.duration }
        return TimeInterval(entry.durationMinutes * 60)
    }

    private var avgHeartRate: Double? {
        hasHeartRate ? Statistics.mean(samples.map(\.bpm)) : (entry.activity?.averageHeartRate ?? entry.avgHeartRate)
    }
    private var peakHeartRate: Double? { samples.map(\.bpm).max() ?? entry.activity?.maxHeartRate }

    private var totalZoneTime: TimeInterval { zoneDurations.reduce(0, +) }
    private var highIntensityTime: TimeInterval { zoneDurations[3] + zoneDurations[4] }

    // MARK: Kraft: Sätze

    fileprivate struct SetInfo {
        let exerciseIndex: Int
        let number: Int
        let set: SetEntry
        let start: Date?
        let end: Date?
        let peak: Double?
        let rest: TimeInterval?
        let drop: Double?
    }

    /// Geschätzte Dauer eines Satzes bis zum Abhaken (wie in der Vorlage: 25 s + 3 s je Wiederholung).
    private func setDuration(_ set: SetEntry) -> TimeInterval { 25 + Double(set.reps ?? 0) * 3 }

    private var setInfos: [SetInfo] {
        var infos: [SetInfo] = []
        for (exerciseIndex, item) in doneSets.enumerated() {
            for (setIndex, set) in item.sets.enumerated() {
                let end = set.completedAt
                let start = set.startedAt ?? end.map { $0.addingTimeInterval(-setDuration(set)) }
                var peak: Double? = set.peakHeartRate
                if peak == nil, let start, let end {
                    peak = samples.filter { $0.date >= start.addingTimeInterval(-5) && $0.date <= end.addingTimeInterval(10) }.map(\.bpm).max()
                }
                var rest: TimeInterval?
                var drop: Double?
                if setIndex + 1 < item.sets.count, let end, let nextEnd = item.sets[setIndex + 1].completedAt {
                    let nextStart = item.sets[setIndex + 1].startedAt ?? nextEnd.addingTimeInterval(-setDuration(item.sets[setIndex + 1]))
                    if nextStart > end {
                        rest = nextStart.timeIntervalSince(end)
                        if let peak, let lowest = samples.filter({ $0.date >= end && $0.date <= nextStart }).map(\.bpm).min() {
                            drop = peak - lowest
                        }
                    }
                }
                infos.append(SetInfo(exerciseIndex: exerciseIndex, number: setIndex + 1, set: set, start: start, end: end, peak: peak, rest: rest, drop: drop))
            }
        }
        return infos
    }

    private var totalVolume: Double {
        doneSets.flatMap(\.sets).reduce(0) { $0 + ($1.kg ?? 0) * Double($1.reps ?? 0) }
    }
    private var totalReps: Int { doneSets.flatMap(\.sets).reduce(0) { $0 + ($1.reps ?? 0) } }
    private var totalSetCount: Int { doneSets.reduce(0) { $0 + $1.sets.count } }

    /// Frühere Einheiten (vor dieser), für Bestwerte und Vergleiche.
    private var earlierSessions: [WorkoutSessionEntry] {
        guard let session else { return [] }
        return store.history.filter { $0.id != session.id && $0.date < session.date }.sorted { $0.date > $1.date }
    }

    /// Letzte Einheit mit demselben Namen (z.B. "Push Einheit"), sonst die letzte Krafteinheit.
    private var previousComparable: WorkoutSessionEntry? {
        guard let session else { return nil }
        let strength = earlierSessions.filter { $0.type.isStrength && !$0.exercises.isEmpty }
        return strength.first { $0.displayTitle == session.displayTitle } ?? strength.first
    }

    private func volume(of session: WorkoutSessionEntry) -> Double {
        session.exercises.flatMap(\.sets).filter(\.isDone).reduce(0) { $0 + ($1.kg ?? 0) * Double($1.reps ?? 0) }
    }

    private func previousMaxKg(for exerciseName: String) -> Double? {
        let weights = earlierSessions.flatMap(\.exercises).filter { $0.name == exerciseName }
            .flatMap(\.sets).filter(\.isDone).compactMap(\.kg)
        return weights.max()
    }

    private func previousSnapshot(for exerciseName: String) -> ExerciseSnapshot? {
        for earlier in earlierSessions {
            if let exercise = earlier.exercises.first(where: { $0.name == exerciseName }), let snapshot = ExerciseSnapshot.from(exercise) {
                return snapshot
            }
        }
        return nil
    }

    private var personalRecords: [String] {
        doneSets.compactMap { item in
            let top = item.sets.compactMap(\.kg).max() ?? 0
            guard top > 0, let previous = previousMaxKg(for: item.exercise.name), top > previous else { return nil }
            return item.exercise.name
        }
    }

    // MARK: Cardio

    private var distanceKm: Double? { entry.distanceKm.flatMap { $0 > 0 ? $0 : nil } }
    private var averagePace: Double? {
        guard let distanceKm, totalDuration > 0 else { return nil }
        return totalDuration / distanceKm
    }
    /// Splits: aus der Aufzeichnung in der App, sonst aus Apple Health.
    private var allSplits: [RunSplit] {
        if let track, !track.splits.isEmpty {
            return track.splits.map { RunSplit(distanceMeters: $0.meters, start: $0.endedAt.addingTimeInterval(-$0.seconds), end: $0.endedAt) }
        }
        return runDetails?.splits ?? []
    }
    private var fullSplits: [RunSplit] { allSplits.filter { $0.distanceMeters >= 999 } }
    private var isNegativeSplit: Bool {
        let paces = fullSplits.map(\.pace)
        guard paces.count >= 3 else { return false }
        return zip(paces, paces.dropFirst()).allSatisfy { $1 < $0 }
    }

    /// Ø-Pace des letzten Laufs gleicher Art vor diesem (aus den aufgezeichneten Workouts).
    private var previousRunPace: Double? {
        guard let activity = entry.activity else { return nil }
        let previous = strainHistory.flatMap(\.workouts)
            .filter { $0.startDate < activity.startDate && $0.activityName == activity.activityName && ($0.totalDistance ?? 0) > 500 }
            .max { $0.startDate < $1.startDate }
        guard let previous, let meters = previous.totalDistance else { return nil }
        return previous.endDate.timeIntervalSince(previous.startDate) / (meters / 1000)
    }

    /// Pulsabfall in der ersten Minute nach Ende (Herzfrequenz-Erholung).
    private var heartRateRecovery: Double? {
        if let measured = session?.heartRateRecovery { return measured }
        guard let interval, let endHR = samples.last(where: { $0.date >= interval.end.addingTimeInterval(-30) })?.bpm ?? samples.last?.bpm else { return nil }
        let after = daySamples.filter { $0.date >= interval.end.addingTimeInterval(45) && $0.date <= interval.end.addingTimeInterval(90) }
        guard let afterHR = after.first?.bpm else { return nil }
        return endHR - afterHR
    }

    // MARK: Trainingseffekt

    /// Banister-TRIMP (herzfrequenzreserve-gewichtete Minuten) → aerober Effekt 0–5, Zeit in Zone 4–5 (+ Sätze
    /// bei Kraft) → anaerober Effekt 0–5. Eine Näherung an Garmins/Polars "Training Effect" auf derselben Skala.
    private var trainingEffects: (aerobic: Double, anaerobic: Double)? {
        guard hasHeartRate, maxHeartRate > 0 else { return nil }
        let rest = restingHeartRate ?? 60
        let reserve = max(maxHeartRate - rest, 1)
        var trimp: Double = 0
        for (current, next) in zip(samples, samples.dropFirst()) {
            let minutes = next.date.timeIntervalSince(current.date) / 60
            guard minutes > 0, minutes <= 2 else { continue }
            let ratio = Statistics.clamp((current.bpm - rest) / reserve, 0, 1)
            trimp += minutes * ratio * 0.64 * exp(1.92 * ratio)
        }
        let aerobic = 5 * (1 - exp(-trimp / 70))
        let anaerobicLoad = zoneDurations[3] / 60 + 2 * zoneDurations[4] / 60 + (isStrength ? Double(totalSetCount) : 0)
        let anaerobic = 5 * (1 - exp(-anaerobicLoad / 20))
        return (Statistics.clamp(aerobic, 0, 5), Statistics.clamp(anaerobic, 0, 5))
    }

    // MARK: - Formatierung

    private static let deNumber: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.numberStyle = .decimal
        return formatter
    }()

    fileprivate static func num(_ value: Double, _ decimals: Int = 0) -> String {
        deNumber.minimumFractionDigits = decimals
        deNumber.maximumFractionDigits = decimals
        return deNumber.string(from: NSNumber(value: value)) ?? "\(value)"
    }

    fileprivate static func clock(_ seconds: TimeInterval) -> String {
        let total = Int(seconds.rounded())
        let h = total / 3600, m = (total % 3600) / 60, s = total % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%d:%02d", m, s)
    }

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.dateFormat = "HH:mm"
        return formatter
    }()
    private static let headerDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.dateFormat = "EEEE, d. MMMM"
        return formatter
    }()
    private static let shortDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.dateFormat = "dd.MM."
        return formatter
    }()

    fileprivate static func time(_ date: Date) -> String { timeFormatter.string(from: date) }

    private var whenLabel: String {
        let calendar = Calendar.current
        let day = calendar.isDateInToday(entry.date) ? "Heute" : calendar.isDateInYesterday(entry.date) ? "Gestern" : Self.shortDateFormatter.string(from: entry.date)
        guard let interval else { return day }
        return "\(day) · \(Self.time(interval.start))–\(Self.time(interval.end))"
    }

    // MARK: - Body

    var body: some View {
        ZStack {
            backdrop.ignoresSafeArea()
            VStack(spacing: 14) {
                header
                    .padding(.horizontal, 14)
                    .padding(.top, 22)
                FocusStackView(bottomReserve: 20) {
                    let color = sectionColor
                    FocusSection("Überblick", color: color) { heroCard }
                    if hasHeartRate {
                        FocusSection("Puls", color: color) { heartRateCard }
                    }
                    if totalZoneTime > 0 {
                        FocusSection("Zonen", color: color) { zonesCard }
                    }
                    if isStrength && !doneSets.isEmpty {
                        FocusSection("Sätze", color: color) { setsCard }
                    }
                    if let route = track?.route, route.count > 1 {
                        FocusSection("Route", color: color) { routeCard(route) }
                    }
                    if isCardio && !allSplits.isEmpty {
                        FocusSection("Splits", color: color) { splitsCard }
                    }
                    if let effects = trainingEffects {
                        FocusSection("Effekt", color: color) { effectCard(effects) }
                    }
                    if !insight.isEmpty {
                        FocusSection("Einordnung", color: color) { insightCard }
                    }
                    FocusSection("Einstellungen", color: color) { settingsCard }
                }
            }
        }
        .onAppear {
            if loadedState == nil {
                loadedState = Self.load(entry: entry, strainHistory: strainHistory, maxHeartRate: maxHeartRate)
            }
        }
        .task(id: loadedState == nil) {
            guard loadedState != nil, isCardio, distanceKm != nil, let interval, (track?.splits.isEmpty ?? true) else { return }
            runDetails = try? await HealthKitManager.shared.fetchRunDetails(from: interval.start, to: interval.end)
        }
        .alert("Workout löschen?", isPresented: $showingDeleteConfirm, actions: {
            Button("Löschen", role: .destructive) {
                if let session { store.deleteSession(session) }
                dismiss()
            }
            Button("Abbrechen", role: .cancel) {}
        }, message: {
            Text("Dieser Eintrag wird dauerhaft entfernt.")
        })
    }

    /// Farbe der Leiste rechts – passend zu den Lichthöfen im Hintergrund.
    private var sectionColor: Color {
        if isStrength { return AppPalette.lilac }
        return entry.type.group == .mobility ? AppPalette.accentBlue : AppPalette.accentCoral
    }

    /// Hintergrund wie in der Vorlage: dunkle Fläche mit zwei farbigen Lichthöfen in der Akzentfarbe der
    /// Einheit (Kraft lila/blau, Cardio orange) plus einem blauen unten links.
    private var backdrop: some View {
        let accents: (Color, Color) = isStrength
            ? (Color(red: 183 / 255, green: 156 / 255, blue: 240 / 255), Color(red: 111 / 255, green: 140 / 255, blue: 232 / 255))
            : entry.type.group == .mobility
                ? (Color(red: 143 / 255, green: 212 / 255, blue: 255 / 255), Color(red: 111 / 255, green: 140 / 255, blue: 232 / 255))
                : (Color(red: 253 / 255, green: 178 / 255, blue: 126 / 255), Color(red: 240 / 255, green: 150 / 255, blue: 91 / 255))
        return GeometryReader { proxy in
            let w = proxy.size.width, h = proxy.size.height
            ZStack {
                Tone.background
                RadialGradient(colors: [accents.0.opacity(0.32), .clear], center: UnitPoint(x: 0.1, y: -0.1), startRadius: 0, endRadius: w * 1.1)
                RadialGradient(colors: [accents.1.opacity(0.22), .clear], center: UnitPoint(x: 1.1, y: 0.45), startRadius: 0, endRadius: w * 0.9)
                RadialGradient(colors: [Color(red: 111 / 255, green: 140 / 255, blue: 232 / 255).opacity(0.18), .clear], center: UnitPoint(x: -0.1, y: 1.0), startRadius: 0, endRadius: max(w * 0.8, h * 0.4))
            }
        }
    }

    private var header: some View {
        HStack(spacing: 10) {
            Button { dismiss() } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(Tone.text)
                    .frame(width: 44, height: 44)
                    .glassPill()
            }
            .buttonStyle(PlayfulPressStyle())

            VStack(spacing: 3) {
                GlassLabel(Self.headerDateFormatter.string(from: entry.date))
                Text(entry.title)
                    .font(AppPalette.font(16, .heavy))
                    .foregroundStyle(Tone.text)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)

            Color.clear.frame(width: 40, height: 40)
        }
    }

    // MARK: Hero

    private var hero: (value: String, unit: String, sub: String) {
        if isStrength, totalSetCount > 0 {
            let exercises = doneSets.count
            let sub = "\(totalSetCount) Sätze · \(totalReps) Wiederholungen · \(exercises) Übung\(exercises == 1 ? "" : "en")"
            if totalVolume > 0 { return (Self.num(totalVolume), "kg Volumen", sub) }
            return ("\(totalReps)", "Wiederholungen", sub)
        }
        if let distanceKm {
            var sub = averagePace.map { "Ø \(Self.clock($0)) /km" } ?? entry.type.label
            if isNegativeSplit { sub += " · jeder Kilometer schneller als der vorherige" }
            return (Self.num(distanceKm, 2), "km", sub)
        }
        return ("\(Int((totalDuration / 60).rounded()))", "min", entry.type.label)
    }

    private var heroCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                GlassLabel(whenLabel)
                Spacer(minLength: 0)
                HStack(spacing: 6) {
                    Circle().fill(sourceIsApp ? Tone.good : Tone.muted).frame(width: 6, height: 6)
                    Text(sourceLabel)
                        .font(AppPalette.font(10.5, .bold))
                        .foregroundStyle(sourceIsApp ? Tone.good : Tone.muted)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .glassPill()
            }

            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(hero.value)
                    .font(AppPalette.font(52, .heavy))
                    .tracking(-1.5)
                    .foregroundStyle(Tone.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text(hero.unit)
                    .font(AppPalette.font(16, .bold))
                    .foregroundStyle(Tone.muted)
            }
            .padding(.top, 14)

            Text(hero.sub)
                .font(AppPalette.font(13))
                .foregroundStyle(Tone.muted)
                .padding(.top, 8)

            HStack(spacing: 8) {
                CenterStatBox(value: totalDuration > 0 ? Self.clock(totalDuration) : "–", label: "Dauer", color: Tone.text)
                CenterStatBox(value: (session?.activeEnergyKcal ?? entry.activity?.totalEnergyBurned).map { Self.num($0) } ?? "–", label: "kcal", color: Tone.coral)
                CenterStatBox(value: avgHeartRate.map { Self.num($0) } ?? "–", label: "Ø bpm", color: Tone.text)
                CenterStatBox(value: peakHeartRate.map { Self.num($0) } ?? "–", label: "Max bpm", color: Tone.bad)
            }
            .padding(.top, 18)
        }
        .playfulCard(padding: 22)
    }

    // MARK: Herzfrequenz

    private var heartRateHint: String {
        if isStrength { return setTimes.isEmpty ? "Sätze nicht live erfasst" : "Hinterlegt: deine Sätze" }
        guard totalDuration > 0 else { return "" }
        return "\(Int((highIntensityTime / max(totalZoneTime, 1) * 100).rounded())) % in Zone 4–5"
    }

    private var chartSetSpans: [WorkoutHeartRateChart.Span] {
        setInfos.compactMap { info in
            guard let start = info.start, let end = info.end else { return nil }
            let color = Tone.exercises[info.exerciseIndex % Tone.exercises.count]
            return WorkoutHeartRateChart.Span(start: start, end: end, color: selectedExercise == info.exerciseIndex ? color.opacity(0.26) : Color.white.opacity(0.05))
        }
    }

    private var exerciseSpans: [WorkoutHeartRateChart.Span] {
        doneSets.indices.compactMap { index in
            let infos = setInfos.filter { $0.exerciseIndex == index }
            guard let start = infos.compactMap(\.start).min(), let end = infos.compactMap(\.end).max() else { return nil }
            let color = Tone.exercises[index % Tone.exercises.count]
            return WorkoutHeartRateChart.Span(start: start, end: end, color: selectedExercise == nil || selectedExercise == index ? color : Color.white.opacity(0.12))
        }
    }

    private var heartRateStats: [(label: String, value: String)] {
        let avg = avgHeartRate.map { "\(Self.num($0)) bpm" } ?? "–"
        if isStrength {
            let peaks = setInfos.compactMap(\.peak)
            let drops = setInfos.compactMap(\.drop)
            let active = setInfos.compactMap { info -> TimeInterval? in
                guard let start = info.start, let end = info.end else { return nil }
                return end.timeIntervalSince(start)
            }.reduce(0, +)
            return [
                ("Ø Puls", avg),
                ("Ø Spitze je Satz", peaks.isEmpty ? "–" : "\(Self.num(Statistics.mean(peaks))) bpm"),
                ("Ø Abfall in Pausen", drops.isEmpty ? "–" : "−\(Self.num(Statistics.mean(drops))) bpm"),
                ("Aktive Satzzeit", active > 0 && totalDuration > 0 ? "\(Int((active / totalDuration * 100).rounded())) %" : "–"),
            ]
        }
        return [
            ("Ø Puls", avg),
            ("Zeit in Zone 4–5", Self.clock(highIntensityTime)),
            ("Erholung nach 1 min", heartRateRecovery.map { "−\(Self.num(max(0, $0))) bpm" } ?? "–"),
            ("Tiefster Puls", samples.map(\.bpm).min().map { "\(Self.num($0)) bpm" } ?? "–"),
        ]
    }

    @ViewBuilder
    private var heartRateCard: some View {
        if let interval {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline) {
                    CardTitle("Herzfrequenz")
                    Spacer(minLength: 10)
                    Text(heartRateHint)
                        .font(AppPalette.font(11))
                        .foregroundStyle(Tone.muted)
                }
                .padding(.bottom, 12)

                WorkoutHeartRateChart(
                    samples: samples, interval: interval, maxHeartRate: maxHeartRate,
                    zoneColors: Self.zoneColors, setSpans: chartSetSpans
                )
                .frame(height: 150)

                if isStrength && !exerciseSpans.isEmpty {
                    GeometryReader { proxy in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color.white.opacity(0.05))
                            ForEach(Array(exerciseSpans.enumerated()), id: \.offset) { _, span in
                                let x0 = proxy.size.width * CGFloat(span.start.timeIntervalSince(interval.start) / interval.duration)
                                let x1 = proxy.size.width * CGFloat(span.end.timeIntervalSince(interval.start) / interval.duration)
                                Capsule().fill(span.color).frame(width: max(2, x1 - x0)).offset(x: x0)
                            }
                        }
                    }
                    .frame(height: 6)
                    .padding(.top, 8)
                }

                HStack {
                    Text(Self.time(interval.start))
                    Spacer()
                    Text(Self.time(interval.start.addingTimeInterval(interval.duration / 2)))
                    Spacer()
                    Text(Self.time(interval.end))
                }
                .font(AppPalette.font(10))
                .foregroundStyle(Tone.faint)
                .padding(.top, 8)

                LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                    ForEach(heartRateStats, id: \.label) { stat in
                        LeftStatBox(label: stat.label, value: stat.value)
                    }
                }
                .padding(.top, 16)
            }
            .playfulCard(padding: 18)
        }
    }

    // MARK: Zonen

    private var zonesCard: some View {
        let maxZone = max(zoneDurations.max() ?? 1, 1)
        return VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                CardTitle("Herzfrequenzzonen")
                Spacer(minLength: 10)
                Text("Max. HF \(Self.num(maxHeartRate)) bpm")
                    .font(AppPalette.font(11))
                    .foregroundStyle(Tone.faint)
            }
            .padding(.bottom, 14)

            VStack(spacing: 12) {
                ForEach((0..<5).reversed(), id: \.self) { index in
                    let zone = HeartRateZone.allCases[index]
                    let lower = Int((maxHeartRate * zone.lowerBoundPercent).rounded())
                    let upper = index == 4 ? Int(maxHeartRate.rounded()) : Int((maxHeartRate * zone.upperBoundPercent).rounded()) - 1
                    HStack(spacing: 10) {
                        Text("Z\(index + 1)")
                            .font(AppPalette.font(11, .heavy))
                            .foregroundStyle(Self.zoneColors[index])
                            .frame(width: 30, alignment: .leading)
                        VStack(spacing: 5) {
                            HStack {
                                Text(Self.zoneNames[index]).font(AppPalette.font(12, .semibold)).foregroundStyle(Tone.text)
                                Spacer(minLength: 8)
                                Text("\(lower)–\(upper) bpm").font(AppPalette.font(10.5)).foregroundStyle(Tone.faint)
                            }
                            GeometryReader { proxy in
                                ZStack(alignment: .leading) {
                                    RoundedRectangle(cornerRadius: 4).fill(Color.white.opacity(0.06))
                                    RoundedRectangle(cornerRadius: 4).fill(Self.zoneColors[index])
                                        .frame(width: proxy.size.width * CGFloat(zoneDurations[index] / maxZone))
                                }
                            }
                            .frame(height: 8)
                        }
                        VStack(alignment: .trailing, spacing: 2) {
                            Text(Self.clock(zoneDurations[index])).font(AppPalette.font(13, .heavy)).foregroundStyle(Tone.text)
                            Text("\(Int((zoneDurations[index] / max(totalZoneTime, 1) * 100).rounded())) %").font(AppPalette.font(10)).foregroundStyle(Tone.faint)
                        }
                        .frame(width: 56, alignment: .trailing)
                    }
                }
            }
        }
        .playfulCard(padding: 18)
    }

    // MARK: Sätze & Gewichte

    private var flagCount: Int { doneSets.flatMap(\.sets).filter { $0.isEstimated == true }.count }

    private var setsSummary: [(label: String, value: String, color: Color)] {
        var items: [(label: String, value: String, color: Color)] = [
            ("Sätze", "\(totalSetCount)", Tone.text),
            ("Wdh.", "\(totalReps)", Tone.text),
            ("Bestwerte", "\(personalRecords.count)", Tone.good),
        ]
        if let previous = previousComparable, volume(of: previous) > 0, totalVolume > 0 {
            let pct = Int(((totalVolume / volume(of: previous) - 1) * 100).rounded())
            items.append(("vs. \(Self.shortDateFormatter.string(from: previous.date))", "\(pct >= 0 ? "+" : "−")\(abs(pct)) %", pct >= 0 ? Tone.good : Tone.bad))
        } else {
            items.append(("vs. letzte", "–", Tone.muted))
        }
        return items
    }

    private var setsCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                CardTitle("Sätze & Gewichte")
                Spacer(minLength: 10)
                Text(flagCount > 0 ? "\(flagCount) Wert\(flagCount == 1 ? "" : "e") prüfen" : "Alle Werte bestätigt")
                    .font(AppPalette.font(10.5, .bold))
                    .foregroundStyle(Tone.purple)
            }
            Text(setTimes.isEmpty
                ? "Übungen, Sätze und Wiederholungen aus deinem Protokoll. Puls und Pause je Satz erscheinen, wenn du die Sätze während des Trainings abhakst."
                : "Übungen, Sätze und Wiederholungen aus deinem Protokoll, der Puls je Satz aus der Aufzeichnung. Tippe auf eine Übung, um ihre Sätze im Pulsverlauf zu sehen.")
                .font(AppPalette.font(12))
                .foregroundStyle(Tone.muted)
                .lineSpacing(3)
                .padding(.top, 6)
                .padding(.bottom, 14)

            HStack(spacing: 8) {
                ForEach(setsSummary, id: \.label) { item in
                    CenterStatBox(value: item.value, label: item.label, color: item.color, valueSize: 15, labelSize: 7.5, radius: 14)
                }
            }
            .padding(.bottom, 14)

            VStack(spacing: 10) {
                ForEach(Array(doneSets.enumerated()), id: \.offset) { index, item in
                    exerciseCard(index: index, exercise: item.exercise, sets: item.sets)
                }
            }
        }
        .playfulCard(padding: 18)
    }

    @ViewBuilder
    private func exerciseCard(index: Int, exercise: ExerciseEntry, sets: [SetEntry]) -> some View {
        let color: Color = Tone.exercises[index % Tone.exercises.count]
        let top: Double = sets.compactMap(\.kg).max() ?? 0
        let bodyweight: Bool = top <= 0
        let reps: Int = sets.reduce(0) { $0 + ($1.reps ?? 0) }
        let volume: Double = sets.reduce(0.0) { $0 + ($1.kg ?? 0) * Double($1.reps ?? 0) }
        let topReps: Int = sets.filter { ($0.kg ?? 0) == top }.compactMap(\.reps).max() ?? 0
        let previous: ExerciseSnapshot? = previousSnapshot(for: exercise.name)
        let isPR: Bool = personalRecords.contains(exercise.name)
        let prSetIndex: Int? = isPR ? sets.firstIndex(where: { ($0.kg ?? 0) == top }) : nil
        let infos: [SetInfo] = setInfos.filter { $0.exerciseIndex == index }
        let selected: Bool = selectedExercise == index

        VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(.playfulQuick) { selectedExercise = selected ? nil : index }
            } label: {
                HStack(spacing: 10) {
                    Circle().fill(color).frame(width: 9, height: 9)
                    Text(exercise.name)
                        .font(AppPalette.font(14, .heavy))
                        .foregroundStyle(Tone.text)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if let previous {
                        let delta: Double = bodyweight ? Double(reps - previous.reps * previous.sets) : top - previous.kg
                        Text(Self.deltaLabel(delta, bodyweight: bodyweight))
                            .font(AppPalette.font(12, .heavy))
                            .foregroundStyle(Self.deltaColor(delta))
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(PlayfulPressStyle(scale: 0.98))

            Text(exerciseMeta(setCount: sets.count, reps: reps, volume: volume, top: top, topReps: topReps, bodyweight: bodyweight))
                .font(AppPalette.font(11))
                .foregroundStyle(Tone.faint)
                .padding(.leading, 19)
                .padding(.top, 5)
                .padding(.bottom, 10)

            setColumns(GlassLabel("Satz", size: 8), GlassLabel("Last", size: 8), GlassLabel("Puls max", size: 8), GlassLabel("Pause", size: 8))
            .padding(.bottom, 6)
            .overlay(alignment: .bottom) { Rectangle().fill(Color.white.opacity(0.07)).frame(height: 1) }

            ForEach(Array(sets.enumerated()), id: \.offset) { setIndex, set in
                setRow(
                    set: set, number: setIndex + 1, bodyweight: bodyweight,
                    showsPR: prSetIndex == setIndex,
                    info: infos.first(where: { $0.number == setIndex + 1 })
                )
            }
        }
        .padding(14)
        .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(selected ? color : Color.white.opacity(0.1), lineWidth: 1))
    }

    // Kleine Hilfsfunktionen für `exerciseCard` – als ein einziger verschachtelter Ausdruck war die Karte
    // für den Swift-Type-Checker zu komplex ("unable to type-check this expression in reasonable time").

    private static func weightText(_ kg: Double) -> String {
        num(kg, kg.truncatingRemainder(dividingBy: 1) == 0 ? 0 : 1)
    }

    private static func deltaLabel(_ delta: Double, bodyweight: Bool) -> String {
        let sign = delta > 0 ? "+" : (delta < 0 ? "−" : "±")
        let amount = bodyweight ? num(abs(delta)) : weightText(abs(delta))
        return sign + amount + (bodyweight ? " Wdh." : " kg")
    }

    private static func deltaColor(_ delta: Double) -> Color {
        if delta > 0 { return Tone.good }
        if delta < 0 { return Tone.bad }
        return Tone.muted
    }

    private func exerciseMeta(setCount: Int, reps: Int, volume: Double, top: Double, topReps: Int, bodyweight: Bool) -> String {
        if bodyweight { return "\(setCount) Sätze · \(reps) Wdh. · Körpergewicht" }
        let oneRepMax: Double = top * (1 + Double(topReps) / 30)
        return "\(setCount) Sätze · \(Self.num(volume)) kg Volumen · e1RM \(Self.num(oneRepMax)) kg"
    }

    @ViewBuilder
    private func setRow(set: SetEntry, number: Int, bodyweight: Bool, showsPR: Bool, info: SetInfo?) -> some View {
        let loadText: String = (bodyweight ? "KG" : Self.weightText(set.kg ?? 0) + " kg") + " × \(set.reps ?? 0)"
        let pulseText: String = info?.peak.map { "♥ " + Self.num($0) } ?? "–"
        let pulseColor: Color = info?.peak.map { Self.zoneColors[zoneIndex(for: $0)] } ?? Tone.faint
        let restText: String = info?.rest.map { Self.clock($0) } ?? "–"

        VStack(alignment: .leading, spacing: 0) {
            setColumns(setNumberBadge(number), loadCell(loadText, showsPR: showsPR), Text(pulseText)
                .font(AppPalette.font(12, .bold))
                .foregroundStyle(pulseColor), Text(restText)
                .font(AppPalette.font(11.5))
                .foregroundStyle(Tone.muted))
            if set.isEstimated == true, let sessionID = session?.id {
                confirmButton(setID: set.id, sessionID: sessionID)
            }
        }
        .padding(.vertical, 8)
        .overlay(alignment: .bottom) { Rectangle().fill(Color.white.opacity(0.05)).frame(height: 1) }
    }

    private func setNumberBadge(_ number: Int) -> some View {
        Text("\(number)")
            .font(AppPalette.font(10, .heavy))
            .foregroundStyle(Tone.text)
            .frame(width: 20, height: 20)
            .background(Color.white.opacity(0.08), in: Circle())
    }

    private func loadCell(_ text: String, showsPR: Bool) -> some View {
        HStack(spacing: 6) {
            Text(text)
                .font(AppPalette.font(13.5, .bold))
                .foregroundStyle(Tone.text)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            if showsPR {
                Text("PR")
                    .font(AppPalette.font(9, .heavy))
                    .foregroundStyle(Tone.good)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Tone.good.opacity(0.16), in: Capsule())
            }
        }
    }

    private func confirmButton(setID: UUID, sessionID: UUID) -> some View {
        Button {
            withAnimation(.playfulQuick) { store.confirmSet(setID, in: sessionID) }
        } label: {
            Text("Werte aus letzter Einheit übernommen · Tippen zum Bestätigen")
                .font(AppPalette.font(11, .bold))
                .foregroundStyle(Tone.coral)
                .multilineTextAlignment(.leading)
        }
        .buttonStyle(PlayfulPressStyle(scale: 0.98))
        .padding(.leading, 34)
        .padding(.top, 7)
    }

    /// Spaltenraster der Satz-Tabelle wie in der Vorlage: 26 pt | flexibel | 58 pt | 44 pt.
    private func setColumns<A: View, B: View, C: View, D: View>(_ number: A, _ load: B, _ pulse: C, _ rest: D) -> some View {
        HStack(spacing: 8) {
            number.frame(width: 26, alignment: .leading)
            load.frame(maxWidth: .infinity, alignment: .leading)
            pulse.frame(width: 58, alignment: .leading)
            rest.frame(width: 44, alignment: .trailing)
        }
    }

    // MARK: Kilometer-Splits

    private var splitsCard: some View {
        let splits = allSplits
        let paces = splits.map(\.pace)
        let fastest = paces.min() ?? 0
        let slowest = paces.max() ?? 0
        return VStack(alignment: .leading, spacing: 0) {
            CardTitle("Kilometer-Splits").padding(.bottom, 12)

            HStack(spacing: 10) {
                GlassLabel("KM", size: 8).frame(width: 30, alignment: .leading)
                GlassLabel("Pace", size: 8).frame(maxWidth: .infinity, alignment: .leading)
                GlassLabel("Ø Puls", size: 8).frame(width: 52, alignment: .trailing)
            }
            .padding(.bottom, 6)
            .overlay(alignment: .bottom) { Rectangle().fill(Color.white.opacity(0.07)).frame(height: 1) }

            ForEach(Array(splits.enumerated()), id: \.offset) { index, split in
                let isFastest = split.pace == fastest
                let hr = samples.filter { $0.date >= split.start && $0.date <= split.end }.map(\.bpm)
                let width = slowest > fastest ? 0.55 + 0.45 * (slowest - split.pace) / (slowest - fastest) : 1
                HStack(spacing: 10) {
                    Text(split.distanceMeters >= 999 ? "\(index + 1)" : Self.num(split.distanceMeters / 1000, 1))
                        .font(AppPalette.font(12, .bold))
                        .foregroundStyle(Tone.muted)
                        .frame(width: 30, alignment: .leading)
                    GeometryReader { proxy in
                        Text(Self.clock(split.pace))
                            .font(AppPalette.font(12, .heavy))
                            .foregroundStyle(isFastest ? Tone.background : Tone.text)
                            .padding(.horizontal, 10)
                            .frame(width: proxy.size.width * CGFloat(width), height: 24, alignment: .leading)
                            .background(isFastest ? Tone.coral : Tone.coral.opacity(0.22), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                    .frame(height: 24)
                    Text(hr.isEmpty ? "–" : Self.num(Statistics.mean(hr)))
                        .font(AppPalette.font(12, .bold))
                        .foregroundStyle(hr.isEmpty ? Tone.faint : Self.zoneColors[zoneIndex(for: Statistics.mean(hr))])
                        .frame(width: 52, alignment: .trailing)
                }
                .padding(.vertical, 7)
            }

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                LeftStatBox(label: "Ø Pace", value: averagePace.map { "\(Self.clock($0)) /km" } ?? "–")
                LeftStatBox(label: "Kadenz", value: cadenceLabel)
                LeftStatBox(label: "Höhenmeter", value: (session?.elevationGainMeters ?? runDetails?.elevationGainMeters).map { "↑ \(Self.num($0)) m" } ?? "–")
                if let averagePace, let previousRunPace {
                    let diff = averagePace - previousRunPace
                    LeftStatBox(label: "vs. letzter Lauf", value: "\(diff > 0 ? "+" : diff < 0 ? "−" : "±")\(Self.num(abs(diff))) s /km", valueColor: diff <= 0 ? Tone.good : Tone.bad)
                } else {
                    LeftStatBox(label: "vs. letzter Lauf", value: "–")
                }
            }
            .padding(.top, 14)
        }
        .playfulCard(padding: 18)
    }

    private var cadenceLabel: String {
        if let cadence = session?.cadence, cadence > 0 { return "\(cadence) spm" }
        guard let steps = runDetails?.steps, steps > 0, totalDuration > 0 else { return "–" }
        return "\(Self.num(steps / (totalDuration / 60))) spm"
    }

    // MARK: Trainingseffekt

    private static func effectStatus(_ value: Double) -> String {
        switch value {
        case ..<1: return "Kein Effekt"
        case ..<2: return "Gering"
        case ..<3: return "Erhaltend"
        case ..<4: return "Verbessernd"
        default: return "Stark verbessernd"
        }
    }

    private func effectCard(_ effects: (aerobic: Double, anaerobic: Double)) -> some View {
        let rows: [(label: String, value: Double, color: Color)] = isStrength
            ? [("Anaerob", effects.anaerobic, Tone.purple), ("Aerob", effects.aerobic, Tone.blue)]
            : [("Aerob", effects.aerobic, Tone.coral), ("Anaerob", effects.anaerobic, Tone.bad)]
        return VStack(alignment: .leading, spacing: 14) {
            CardTitle("Trainingseffekt")
            ForEach(rows, id: \.label) { row in
                VStack(spacing: 7) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(row.label).font(AppPalette.font(13, .bold)).foregroundStyle(Tone.text)
                        Spacer()
                        (Text(Self.num(row.value, 1)).font(AppPalette.font(15, .heavy)).foregroundColor(Tone.text)
                            + Text(" · \(Self.effectStatus(row.value))").font(AppPalette.font(12)).foregroundColor(Tone.muted))
                    }
                    HStack(spacing: 4) {
                        ForEach(0..<5, id: \.self) { segment in
                            GeometryReader { proxy in
                                ZStack(alignment: .leading) {
                                    RoundedRectangle(cornerRadius: 4).fill(Color.white.opacity(0.07))
                                    RoundedRectangle(cornerRadius: 4).fill(row.color)
                                        .frame(width: proxy.size.width * CGFloat(Statistics.clamp(row.value - Double(segment), 0, 1)))
                                }
                                .clipShape(RoundedRectangle(cornerRadius: 4))
                            }
                            .frame(height: 7)
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .playfulCard(padding: 18)
    }

    // MARK: Einordnung

    private var insight: String {
        var parts: [String] = []
        if isStrength && !doneSets.isEmpty {
            if let previous = previousComparable, volume(of: previous) > 0, totalVolume > 0 {
                let pct = Int(((totalVolume / volume(of: previous) - 1) * 100).rounded())
                parts.append("Das Volumen lag \(abs(pct)) % \(pct >= 0 ? "über" : "unter") deiner letzten Einheit „\(previous.displayTitle)“ am \(Self.shortDateFormatter.string(from: previous.date)).")
            }
            let records = personalRecords
            parts.append(records.isEmpty ? "Keine neuen Bestwerte in dieser Einheit." : "Neue Bestwerte: \(records.joined(separator: " und ")).")
            let drops = setInfos.compactMap(\.drop)
            if !drops.isEmpty {
                let avgDrop = Statistics.mean(drops)
                parts.append("In den Pausen fiel dein Puls im Schnitt um \(Self.num(avgDrop)) bpm – \(avgDrop >= 20 ? "die Pausenlänge reichte also zur Erholung zwischen den Sätzen." : "etwas längere Pausen würden dir mehr Erholung zwischen den Sätzen geben.")")
            }
            if let hardest = setInfos.filter({ $0.peak != nil }).max(by: { ($0.peak ?? 0) < ($1.peak ?? 0) }), let peak = hardest.peak {
                parts.append("\(doneSets[hardest.exerciseIndex].exercise.name) war mit Spitzen um \(Self.num(peak)) bpm der intensivste Teil der Einheit.")
            }
        } else if isCardio {
            let paces = fullSplits.map(\.pace)
            if isNegativeSplit, let first = paces.first, let best = paces.min() {
                parts.append("Negativer Split: Du bist mit \(Self.clock(first)) /km gestartet und hast zuletzt \(Self.clock(best)) /km erreicht.")
            } else if let averagePace {
                parts.append("Du warst im Schnitt mit \(Self.clock(averagePace)) /km unterwegs.")
            }
            if totalZoneTime > 0 {
                let pct = Int((highIntensityTime / totalZoneTime * 100).rounded())
                parts.append(pct >= 40
                    ? "\(pct) % der Zeit lagen in Zone 4–5, das verbessert vor allem die Laktatschwelle."
                    : "\(pct) % der Zeit lagen in Zone 4–5 – überwiegend Grundlagenbereich, gut für die aerobe Basis.")
            }
            if let recovery = heartRateRecovery, recovery > 0 {
                parts.append("Dein Puls fiel eine Minute nach dem Ende um \(Self.num(recovery)) bpm. \(recovery > 25 ? "Ein Abfall über 25 bpm spricht für eine gute kardiovaskuläre Erholung." : "Ein Abfall unter 25 bpm kann auf Ermüdung hindeuten.")")
            }
        } else if totalZoneTime > 0, let avgHeartRate {
            parts.append("Ø \(Self.num(avgHeartRate)) bpm über \(Self.clock(totalDuration)), davon \(Self.clock(highIntensityTime)) in Zone 4–5.")
        }
        return parts.joined(separator: " ")
    }

    private var insightCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            GlassLabel("Einordnung", color: Tone.good)
            Text(insight)
                .font(AppPalette.font(13))
                .foregroundStyle(Color(hex: "#D4D4DC"))
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .playfulCard(padding: 18)
    }

    // MARK: Einstellungen (Wochenziel, RPE/Notiz, Löschen)

    private var settingsCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Zählt zum Wochenziel")
                        .font(AppPalette.font(15, .semibold))
                        .foregroundStyle(Tone.text)
                    Text(countsTowardGoal ? "Wird auf dein Wochenziel angerechnet." : "Wird nicht mitgezählt.")
                        .font(AppPalette.font(12.5))
                        .foregroundStyle(Tone.muted)
                }
                Spacer()
                Toggle("", isOn: $countsTowardGoal)
                    .labelsHidden()
                    .tint(Tone.good)
                    .onChange(of: countsTowardGoal) { _, newValue in applyCountsTowardGoal(newValue) }
            }

            if let session, session.source == .manual { pulseRefreshRow(session) }

            if let rpe = session?.rpe {
                HStack {
                    GlassLabel("Intensität (RPE)")
                    Spacer()
                    Text("\(rpe) / 10").font(AppPalette.font(14, .heavy)).foregroundStyle(Tone.text)
                }
            }
            if let note = session?.note, !note.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    GlassLabel("Notiz")
                    Text(note).font(AppPalette.font(13)).foregroundStyle(Color(hex: "#D4D4DC"))
                }
            }

            if linkedSessionID != nil {
                Button(role: .destructive) {
                    showingDeleteConfirm = true
                } label: {
                    Text("Workout löschen")
                        .font(AppPalette.font(15, .semibold))
                        .foregroundStyle(AppPalette.accentRed)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(AppPalette.accentRed.opacity(0.12), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .buttonStyle(PlayfulPressStyle())
            }
        }
        .playfulCard(padding: 18)
    }

    private func applyCountsTowardGoal(_ newValue: Bool) {
        guard let sessionID = linkedSessionID else { return }
        store.setCountsTowardGoal(newValue, for: sessionID)
    }

    // MARK: Puls nachladen (nachgetragene Trainings)

    private func pulseRefreshRow(_ session: WorkoutSessionEntry) -> some View {
        let coverage = interval.map { TrainingMath.coverage(samples.map(\.date), start: $0.start, end: $0.end) } ?? 0
        let minutes = Int(((interval?.duration ?? 0) / 60).rounded())
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "heart.text.square")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(coverage >= 0.9 ? Tone.good : Tone.coral)
                VStack(alignment: .leading, spacing: 3) {
                    GlassLabel("Puls aus Google Health")
                    Text(coverage >= 0.9
                         ? "Vollständig für \(minutes) Min."
                         : "Puls für ca. \(Int((coverage * Double(minutes)).rounded())) von \(minutes) Min. – fehlende Werte werden automatisch nachgeladen, sobald Google Health sie hat.")
                        .font(AppPalette.font(12.5))
                        .foregroundStyle(Color(hex: "#D4D4DC"))
                        .fixedSize(horizontal: false, vertical: true)
                    if let pulseRefreshNote {
                        Text(pulseRefreshNote)
                            .font(AppPalette.font(12))
                            .foregroundStyle(Tone.muted)
                    }
                }
            }
            Button {
                refreshPulse(session)
            } label: {
                HStack(spacing: 8) {
                    if refreshingPulse { ProgressView().tint(Tone.text) } else { Image(systemName: "arrow.clockwise") }
                    Text(refreshingPulse ? "Lade …" : "Puls neu laden")
                }
                .font(AppPalette.font(14, .bold))
                .foregroundStyle(Tone.text)
                .padding(.horizontal, 16)
                .frame(height: 40)
                .background(Color.white.opacity(0.08), in: Capsule())
            }
            .buttonStyle(PlayfulPressStyle())
            .disabled(refreshingPulse)
        }
    }

    private func refreshPulse(_ session: WorkoutSessionEntry) {
        refreshingPulse = true
        pulseRefreshNote = nil
        Task { @MainActor in
            let count = await ActiveWorkoutController.shared.refreshHeartRate(for: session, store: store)
            let updatedEntry = store.history.first { $0.id == session.id }.map(WorkoutDisplayEntry.init(session:)) ?? entry
            withAnimation(.premium(0.4)) {
                loadedState = Self.load(entry: updatedEntry, strainHistory: strainHistory, maxHeartRate: maxHeartRate)
            }
            pulseRefreshNote = count.map { "\($0) Pulswerte geladen." } ?? "Keine neuen Werte – Google Health hat noch nichts nachgeliefert."
            refreshingPulse = false
        }
    }

    // MARK: Herkunft & Route (Teil 14)

    private var sourceIsApp: Bool { session?.source == .app }

    private var sourceLabel: String {
        if entry.isImported { return "Importiert" }
        if session?.source == .manual { return "Nachgetragen" }
        if session?.source == .detected { return "Automatisch erkannt" }
        if sourceIsApp { return "In der App aufgezeichnet" }
        return session?.endedAt != nil ? "Live erfasst" : "Manuell erfasst"
    }

    private func routeCard(_ route: [RoutePoint]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            GlassLabel("Route · Farbe = Pulszone")
            RouteCanvas(route: route, maxHeartRate: maxHeartRate)
                .frame(height: 220)
        }
        .playfulCard(padding: 18)
    }
}

// MARK: - Bausteine (1:1 nach den Vorlagen-Klassen lg-lbl / lg-box / lg-pill)

/// `lg-lbl`: kleine, gesperrte Großbuchstaben-Beschriftung.
private struct GlassLabel: View {
    let text: String
    var size: CGFloat = 9.5
    var color: Color = WorkoutDetailView.Tone.muted

    init(_ text: String, size: CGFloat = 9.5, color: Color = WorkoutDetailView.Tone.muted) {
        self.text = text
        self.size = size
        self.color = color
    }

    var body: some View {
        Text(text.uppercased())
            .font(AppPalette.font(size, .bold))
            .tracking(size * 0.13)
            .foregroundStyle(color)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
    }
}

private struct CardTitle: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(text)
            .font(AppPalette.font(15, .heavy))
            .foregroundStyle(WorkoutDetailView.Tone.text)
    }
}

/// `lg-box` mit zentriertem Wert über kleiner Beschriftung (Hero-Kacheln, Satz-Zusammenfassung).
private struct CenterStatBox: View {
    let value: String
    let label: String
    let color: Color
    var valueSize: CGFloat = 16
    var labelSize: CGFloat = 8
    var radius: CGFloat = 16

    var body: some View {
        VStack(spacing: 4) {
            Text(value)
                .font(AppPalette.font(valueSize, .heavy))
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            GlassLabel(label, size: labelSize)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 11)
        .padding(.horizontal, 6)
        .glassBox(radius: radius)
    }
}

/// `lg-box` mit Beschriftung oben links und größerem Wert darunter (Puls-/Lauf-Kennzahlen).
private struct LeftStatBox: View {
    let label: String
    let value: String
    var valueColor: Color = WorkoutDetailView.Tone.text

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            GlassLabel(label, size: 8.5)
            Text(value)
                .font(AppPalette.font(17, .heavy))
                .foregroundStyle(valueColor)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 12)
        .padding(.horizontal, 14)
        .glassBox(radius: 16)
    }
}

private extension View {
    func glassBox(radius: CGFloat) -> some View {
        background(Material.ultraThinMaterial.opacity(0.6), in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).stroke(Color.white.opacity(0.14), lineWidth: 1))
            .environment(\.colorScheme, .dark)
    }

    func glassPill() -> some View {
        background(Color.white.opacity(0.08), in: Capsule())
            .background(Material.ultraThinMaterial.opacity(0.6), in: Capsule())
            .overlay(Capsule().stroke(Color.white.opacity(0.14), lineWidth: 1))
            .environment(\.colorScheme, .dark)
    }
}

// MARK: - Herzfrequenz-Diagramm

/// Pulsverlauf wie in der Vorlage: Linie und leichte Fläche mit Verlaufsfarbe nach Herzfrequenzzone
/// (harte Übergänge an den Zonengrenzen), gestrichelte Zonenlinien mit Z1–Z5-Beschriftung rechts,
/// hinterlegte Satz-Zeiträume (Kraft) und eine Markierung am Maximalwert.
struct WorkoutHeartRateChart: View {
    struct Span {
        let start: Date
        let end: Date
        let color: Color
    }

    /// Für die Darstellung ausgedünnt (höchstens ~360 Punkte) – ein Training aus Google Health hat
    /// leicht 7.000+ Werte, mehr Punkte als Pixel bringen nichts und kosten nur Zeit.
    let samples: [HeartRateSample]
    let interval: DateInterval
    let maxHeartRate: Double
    let zoneColors: [Color]
    var setSpans: [Span] = []
    /// Spitze aus allen Werten (nicht aus den ausgedünnten).
    private let peak: HeartRateSample?
    private let yTop: Double
    private let yBottom: Double
    private let zoneBounds: [Double]

    /// Antippen/Wischen zeigt Uhrzeit und Puls an der Fingerposition.
    @State private var scrub: Double?

    private let chartHeight: CGFloat = 150

    init(samples: [HeartRateSample], interval: DateInterval, maxHeartRate: Double, zoneColors: [Color], setSpans: [Span] = []) {
        self.samples = Self.thinned(samples, maxPoints: 360)
        self.interval = interval
        self.maxHeartRate = maxHeartRate
        self.zoneColors = zoneColors
        self.setSpans = setSpans
        peak = samples.max { $0.bpm < $1.bpm }
        // Einmal statt für jeden Punkt neu berechnen.
        let values = samples.map(\.bpm)
        yTop = max(maxHeartRate, (values.max() ?? 0) + 5)
        yBottom = min(maxHeartRate * 0.42, (values.min() ?? maxHeartRate) - 8)
        zoneBounds = HeartRateZone.allCases.map { maxHeartRate * $0.lowerBoundPercent }
    }

    /// Gleich lange Zeitabschnitte, je Abschnitt der Mittelwert (die Spitze bleibt separat erhalten).
    static func thinned(_ samples: [HeartRateSample], maxPoints: Int) -> [HeartRateSample] {
        guard samples.count > maxPoints, let first = samples.first?.date, let last = samples.last?.date, last > first else { return samples }
        let bucket = last.timeIntervalSince(first) / Double(maxPoints)
        var result: [HeartRateSample] = []
        result.reserveCapacity(maxPoints + 1)
        var index = 0
        while index < samples.count {
            let bucketIndex = floor(samples[index].date.timeIntervalSince(first) / bucket)
            var sum = 0.0, count = 0.0
            var dateSum = 0.0
            while index < samples.count, floor(samples[index].date.timeIntervalSince(first) / bucket) == bucketIndex {
                sum += samples[index].bpm
                dateSum += samples[index].date.timeIntervalSince(first)
                count += 1
                index += 1
            }
            result.append(HeartRateSample(date: first.addingTimeInterval(dateSum / count), bpm: sum / count))
        }
        return result
    }

    private func y(_ bpm: Double) -> CGFloat {
        6 + CGFloat((yTop - Statistics.clamp(bpm, yBottom, yTop)) / max(yTop - yBottom, 1)) * 138
    }
    private func x(_ date: Date, width: CGFloat) -> CGFloat {
        width * CGFloat(Statistics.clamp(date.timeIntervalSince(interval.start) / max(interval.duration, 1), 0, 1))
    }

    /// Harte Farbwechsel an den Zonengrenzen (von oben Z5 nach unten Z1), in Einheiten der Diagrammhöhe.
    private var gradient: Gradient {
        var stops: [Gradient.Stop] = []
        var previous: CGFloat = 0
        for index in stride(from: 4, through: 1, by: -1) {
            let location = Statistics.clamp(y(zoneBounds[index]) / chartHeight, previous, 1)
            stops.append(.init(color: zoneColors[index], location: previous))
            stops.append(.init(color: zoneColors[index], location: location))
            previous = location
        }
        stops.append(.init(color: zoneColors[0], location: previous))
        stops.append(.init(color: zoneColors[0], location: 1))
        return Gradient(stops: stops)
    }

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let points = samples.map { CGPoint(x: x($0.date, width: width), y: y($0.bpm)) }

            ZStack(alignment: .topLeading) {
                Canvas { context, size in
                    for span in setSpans {
                        let x0 = x(span.start, width: size.width), x1 = x(span.end, width: size.width)
                        context.fill(Path(roundedRect: CGRect(x: x0, y: 0, width: max(1.5, x1 - x0), height: chartHeight), cornerRadius: 2), with: .color(span.color))
                    }
                    for bound in zoneBounds {
                        var line = Path()
                        line.move(to: CGPoint(x: 0, y: y(bound)))
                        line.addLine(to: CGPoint(x: size.width, y: y(bound)))
                        context.stroke(line, with: .color(Color.white.opacity(0.1)), style: StrokeStyle(lineWidth: 1, dash: [3, 5]))
                    }
                    guard points.count >= 2 else { return }
                    let shading = GraphicsContext.Shading.linearGradient(gradient, startPoint: .zero, endPoint: CGPoint(x: 0, y: chartHeight))

                    var area = Path()
                    area.move(to: CGPoint(x: points[0].x, y: chartHeight))
                    points.forEach { area.addLine(to: $0) }
                    area.addLine(to: CGPoint(x: points[points.count - 1].x, y: chartHeight))
                    area.closeSubpath()
                    var areaContext = context
                    areaContext.opacity = 0.16
                    areaContext.fill(area, with: shading)

                    var line = Path()
                    line.addLines(points)
                    context.stroke(line, with: shading, style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))
                }

                ForEach(0..<5, id: \.self) { index in
                    Text("Z\(index + 1)")
                        .font(AppPalette.font(9, .bold))
                        .foregroundStyle(zoneColors[index])
                        .position(x: width - 8, y: y(zoneBounds[index]) - 7)
                }

                if let scrub, let sample = nearestSample(to: interval.start.addingTimeInterval(interval.duration * scrub)) {
                    let point = CGPoint(x: x(sample.date, width: width), y: y(sample.bpm))
                    Rectangle()
                        .fill(Color.white.opacity(0.3))
                        .frame(width: 1, height: chartHeight)
                        .position(x: point.x, y: chartHeight / 2)
                    Circle()
                        .fill(AppPalette.textPrimary)
                        .overlay(Circle().stroke(Color(hex: "#0A0A0D"), lineWidth: 2))
                        .frame(width: 11, height: 11)
                        .position(point)
                } else if let peak {
                    let point = CGPoint(x: x(peak.date, width: width), y: y(peak.bpm))
                    Circle()
                        .fill(Color(hex: "#F59A8F"))
                        .overlay(Circle().stroke(Color(hex: "#0A0A0D"), lineWidth: 2))
                        .frame(width: 10, height: 10)
                        .position(point)
                    Text("\(Int(peak.bpm.rounded())) bpm")
                        .font(AppPalette.font(10, .heavy))
                        .foregroundStyle(Color(hex: "#F59A8F"))
                        .fixedSize()
                        .position(x: Statistics.clamp(point.x, 28, width - 28), y: point.y - 14)
                }
            }
        }
        .frame(height: chartHeight)
        .chartScrub($scrub)
        .overlay {
            if let scrub, let sample = nearestSample(to: interval.start.addingTimeInterval(interval.duration * scrub)) {
                TooltipLayer(
                    anchor: Statistics.clamp(sample.date.timeIntervalSince(interval.start) / max(interval.duration, 1), 0, 1),
                    title: PremiumFormat.time(sample.date),
                    lines: [TooltipLine(text: "\(Int(sample.bpm.rounded())) bpm", color: zoneColor(for: sample.bpm))],
                    yOffset: -22
                )
            }
        }
        .appHaptic(.selection, trigger: scrub.flatMap { nearestSample(to: interval.start.addingTimeInterval(interval.duration * $0)) }?.id)
    }

    private func nearestSample(to date: Date) -> HeartRateSample? {
        samples.min { abs($0.date.timeIntervalSince(date)) < abs($1.date.timeIntervalSince(date)) }
    }

    private func zoneColor(for bpm: Double) -> Color {
        guard let zone = HeartRateZoneCalculator.zone(forPercentOfMax: bpm / max(maxHeartRate, 1)),
              zoneColors.indices.contains(zone.rawValue - 1) else { return AppPalette.textPrimary }
        return zoneColors[zone.rawValue - 1]
    }
}
