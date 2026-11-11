import SwiftUI
import UIKit

/// Cardio-Setup (`2_cardio_setup.png`): Modus, Karte (nur draußen), Ziel mit Editor, Ansagen/Zonen-Hinweis/
/// Auto-Pause und der große Start-Knopf. Die Einstellungen werden je Art gemerkt.
struct CardioSetupView: View {
    @ObservedObject var controller: ActiveWorkoutController
    @ObservedObject var store: TrainingAvatarStore
    let type: WorkoutType
    @ObservedObject private var location: LocationTracker
    @State private var prefs: CardioPrefs
    @State private var showingHeartRate = false

    init(controller: ActiveWorkoutController, store: TrainingAvatarStore, type: WorkoutType) {
        self.controller = controller
        self.store = store
        self.type = type
        _location = ObservedObject(wrappedValue: controller.location)
        // Teil 20: Ziel-Einheit → vorausgefüllte Vorgaben.
        let preset = controller.goalPreset?.type == type ? controller.goalPreset : nil
        _prefs = State(initialValue: preset?.prefs ?? CardioPrefs.load(for: type))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: NGSpace.m) {
                header
                if let preset = controller.goalPreset, preset.type == type { goalBanner(preset) }
                if type.cardioModes.count > 1 { modePicker }
                if prefs.mode == .outdoor { mapCard }
                if type == .sonst { nameField }
                if type == .schwimmen { poolPicker }
                goalSection
                optionsCard
            }
            .padding(.horizontal, NGLayout.margin)
            .padding(.top, 12)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .safeAreaInset(edge: .bottom) { startButton }
        .onAppear { applyGPS() }
        .onChange(of: prefs.mode) { _, _ in applyGPS() }
        .sheet(isPresented: $showingHeartRate) { HeartRateConnectSheet(monitor: controller.heartRate) }
    }

    private func applyGPS() {
        if prefs.mode.usesGPS {
            controller.warmUp(gps: true)
        } else {
            controller.warmUp(gps: false)
            controller.location.stop()
        }
    }

    // MARK: Kopf

    private var header: some View {
        NGWindowHead(title: type.label, small: true, onBack: {
            controller.dropGoalPreset()
            controller.screen = .picker
        }) {
            NGHeartRatePill(monitor: controller.heartRate) {
                if controller.heartRate.state == .idle { controller.heartRate.connect() }
                showingHeartRate = true
            }
        }
    }

    /// Teil 20: Ziel-Einheit mit Vorgabe, Zone, Zusatz und Pace-Plan; ⓘ erklärt die Begriffe.
    private func goalBanner(_ preset: GoalProgress.Preset) -> some View {
        var parts: [String] = []
        if let pace = preset.prefs.targetPace { parts.append("Pace \(TrainingMath.pace(Double(pace))) /km") }
        if preset.link.kind == "easy" || preset.link.kind == "long" { parts.append("Zone 2") }
        if let strides = preset.prefs.strides { parts.append("danach \(strides.text) (je \(strides.easySeconds) s locker)") }
        if preset.prefs.pacePlan != nil { parts.append("Pace-Plan mit Ansage je km") }
        return HStack(alignment: .top, spacing: 12) {
            NGIcon(name: .flag, size: 18)
                .foregroundStyle(NGColor.goldLight)
                .frame(width: 36, height: 36)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(NGColor.gold.opacity(0.18)))
            VStack(alignment: .leading, spacing: 2) {
                Text("Ziel-Einheit · \(preset.title)")
                    .ngFont(.meta)
                    .foregroundStyle(NGColor.goldLight)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text(preset.prefs.goalText)
                    .font(Font(NGFont.uiFont(size: 17, weight: 600, tabular: true)))
                    .foregroundStyle(NGColor.ink)
                if !parts.isEmpty {
                    Text(parts.joined(separator: " · "))
                        .ngFont(.meta)
                        .foregroundStyle(NGColor.inkMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
            PlanTermInfoButton(text: "\(preset.title) · \(preset.link.detail)")
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(LinearGradient(colors: [NGColor.gold.opacity(0.14), NGColor.gold.opacity(0.03)],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
        )
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(NGColor.gold.opacity(0.24), lineWidth: 1))
    }

    private var modePicker: some View {
        NGSegmented(options: type.cardioModes.map { (value: $0, label: $0.label) }, selection: $prefs.mode,
                    accessibilityLabel: "Ort")
    }

    /// Stilisierte Karte mit eigener Position und GPS-Genauigkeit.
    private var mapCard: some View {
        ZStack(alignment: .bottomLeading) {
            Canvas { context, size in
                let line = Color(ngRed: 247, 243, 236, 0.07)
                var road = Path()
                road.move(to: CGPoint(x: 0, y: size.height * 0.72))
                road.addCurve(to: CGPoint(x: size.width, y: size.height * 0.5),
                              control1: CGPoint(x: size.width * 0.35, y: size.height * 0.45),
                              control2: CGPoint(x: size.width * 0.7, y: size.height * 0.62))
                context.stroke(road, with: .color(line), lineWidth: 12)
                var street = Path()
                street.move(to: CGPoint(x: size.width * 0.34, y: 0))
                street.addQuadCurve(to: CGPoint(x: size.width * 0.3, y: size.height), control: CGPoint(x: size.width * 0.38, y: size.height * 0.5))
                street.move(to: CGPoint(x: size.width * 0.72, y: 0))
                street.addLine(to: CGPoint(x: size.width * 0.76, y: size.height))
                context.stroke(street, with: .color(line), lineWidth: 6)
                let park = Path(ellipseIn: CGRect(x: size.width * 0.58, y: size.height * 0.62, width: size.width * 0.3, height: size.height * 0.32))
                context.fill(park, with: .color(NGColor.jade.opacity(0.14)))
            }
            ZStack {
                Circle().fill(NGColor.gold.opacity(0.22)).frame(width: 34, height: 34)
                Circle().fill(NGColor.goldLight).frame(width: 14, height: 14)
                    .overlay(Circle().stroke(NGColor.ground, lineWidth: 2))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .opacity(location.status == .ready || location.status == .weak ? 1 : 0.35)
            Text(location.label)
                .ngFont(.meta)
                .foregroundStyle(NGColor.ink)
                .padding(.horizontal, 10)
                .frame(height: 26)
                .background(Capsule(style: .continuous).fill(NGColor.scrimPill))
                .padding(12)
        }
        .frame(height: 150)
        .background(NGColor.fillFaint)
        .clipShape(RoundedRectangle(cornerRadius: NGRadius.card, style: .continuous))
        .ngMaterial()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(location.label)
    }

    private var nameField: some View {
        TextField("Name, z. B. Tennis", text: $prefs.customName)
            .ngFont(.body)
            .foregroundStyle(NGColor.ink)
            .padding(.horizontal, NGSpace.l)
            .frame(height: 52)
            .ngMaterial(radius: 22)
    }

    private var poolPicker: some View {
        NGSegmented(options: [(value: 25, label: "Becken 25 m"), (value: 50, label: "Becken 50 m")],
                    selection: $prefs.poolLength, accessibilityLabel: "Becken")
    }

    // MARK: Ziel

    private var goalSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Ziel")
                .ngFont(.sectionTitle)
                .foregroundStyle(NGColor.ink)
                .accessibilityAddTraits(.isHeader)
            if type.goalKinds.count > 1 {
                NGChipRow(options: type.goalKinds.map { (value: $0, label: $0.label, icon: NGIconName?.none) },
                          isOn: { $0 == prefs.goal.kind }, wrap: true) { kind in
                    withAnimation(NGMotion.luxe(0.3)) { prefs.goal.kind = kind }
                }
            }
            goalEditor
        }
        .padding(NGSpace.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .ngMaterial()
    }

    @ViewBuilder
    private var goalEditor: some View {
        switch prefs.goal.kind {
        case .open:
            Text(type.measuresDistance ? "Ohne Ziel – Distanz und Zeit laufen einfach mit." : "Ohne Ziel – die Zeit läuft einfach mit.")
                .ngFont(.meta)
                .foregroundStyle(NGColor.inkMuted)
        case .distance:
            bigStepper(name: "Distanz", value: TrainingMath.decimal(prefs.goal.distanceKm, 1), unit: "km", caption: distanceEstimate) { delta in
                prefs.goal.distanceKm = min(max(prefs.goal.distanceKm + Double(delta) * (type == .rad ? 5 : 0.5), 0.5), 300)
            }
        case .time:
            bigStepper(name: "Zeit", value: "\(prefs.goal.minutes)", unit: "min", caption: nil) { delta in
                prefs.goal.minutes = min(max(prefs.goal.minutes + delta * 5, 5), 600)
            }
        case .pace:
            bigStepper(name: "Pace", value: TrainingMath.pace(Double(prefs.goal.paceSeconds)), unit: "/km",
                       caption: "Haptik, wenn du deutlich langsamer wirst") { delta in
                prefs.goal.paceSeconds = min(max(prefs.goal.paceSeconds + delta * 5, 150), 1200)
            }
        case .zone:
            zoneEditor
        case .intervals:
            VStack(spacing: 14) {
                smallStepper(name: "Arbeit", value: "\(prefs.goal.workSeconds)", unit: "s") { delta in
                    prefs.goal.workSeconds = min(max(prefs.goal.workSeconds + delta * 5, 5), 1800)
                }
                smallStepper(name: "Pause", value: "\(prefs.goal.restSeconds)", unit: "s") { delta in
                    prefs.goal.restSeconds = min(max(prefs.goal.restSeconds + delta * 5, 0), 1800)
                }
                smallStepper(name: "Runden", value: "\(prefs.goal.rounds)", unit: nil) { delta in
                    prefs.goal.rounds = min(max(prefs.goal.rounds + delta, 1), 50)
                }
                Text(intervalTotal)
                    .ngFont(.meta)
                    .foregroundStyle(NGColor.inkMuted)
                    .frame(maxWidth: .infinity)
            }
        case .laps:
            bigStepper(name: "Bahnen", value: "\(prefs.goal.laps)", unit: "Bahnen", caption: "= \(prefs.goal.laps * prefs.poolLength) m") { delta in
                prefs.goal.laps = min(max(prefs.goal.laps + delta * 2, 2), 400)
            }
        }
    }

    private var intervalTotal: String {
        let total = prefs.goal.rounds * (prefs.goal.workSeconds + prefs.goal.restSeconds) - prefs.goal.restSeconds
        return "insgesamt \(TrainingMath.clock(Double(max(total, 0))))"
    }

    /// "bei Ø 5:44 /km etwa 29 min" aus der letzten Einheit derselben Art.
    private var distanceEstimate: String? {
        guard let last = store.history.first(where: { $0.type == type && ($0.distanceKm ?? 0) > 0.5 }),
              let km = last.distanceKm else { return nil }
        let seconds = last.activeSeconds ?? Double(last.durationMinutes * 60)
        guard seconds > 0 else { return nil }
        let minutes = Int((seconds / km * prefs.goal.distanceKm / 60).rounded())
        if type.usesPace { return "bei Ø \(TrainingMath.pace(seconds / km)) /km etwa \(minutes) min" }
        return "bei Ø \(Int((km / (seconds / 3600)).rounded())) km/h etwa \(minutes) min"
    }

    private var zoneEditor: some View {
        let maxHR = controller.maxHeartRate
        let index = prefs.goal.zone - 1
        let lower = TrainingMath.zoneLower(index, maxHeartRate: maxHR)
        let upper = index == 4 ? Int(maxHR.rounded()) : TrainingMath.zoneLower(index + 1, maxHeartRate: maxHR) - 1
        return VStack(spacing: 12) {
            HStack(spacing: 8) {
                ForEach(1...5, id: \.self) { zone in
                    let on = prefs.goal.zone == zone
                    let tint = NGColor.pulseZones[zone - 1]
                    Button {
                        Feedback.ng(.veryLight)
                        prefs.goal.zone = zone
                    } label: {
                        Text("\(zone)")
                            .font(NGFont.fixed(20, weight: 600))
                            .foregroundStyle(on ? NGColor.onGold : NGColor.ink)
                            .frame(maxWidth: .infinity)
                            .frame(height: 48)
                            .background(RoundedRectangle(cornerRadius: NGRadius.chip, style: .continuous)
                                .fill(on ? tint : tint.opacity(0.18)))
                    }
                    .buttonStyle(.ngCard)
                    .accessibilityLabel("Zone \(zone)")
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            Text("Zone \(prefs.goal.zone) · \(TrainingStyle.zoneNames[index]) · \(lower)–\(upper) bpm")
                .ngFont(.meta)
                .foregroundStyle(NGColor.inkMuted)
        }
    }

    /// Große Zahl dünn mit Einheit, ± links und rechts, darunter ein Satz.
    private func bigStepper(name: String, value: String, unit: String, caption: String?, change: @escaping (Int) -> Void) -> some View {
        VStack(spacing: 6) {
            NGStepper(accessibilityName: name, onStep: { delta in
                change(delta)
                Feedback.ng(.veryLight)
            }) {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(value)
                        .font(NGFont.fixed(64, weight: 200))
                        .tracking(-2)
                        .foregroundStyle(NGColor.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .contentTransition(.numericText())
                    Text(unit)
                        .font(NGFont.fixed(20, weight: 300))
                        .foregroundStyle(NGColor.inkSoft)
                }
                .accessibilityElement(children: .combine)
            }
            if let caption {
                Text(caption)
                    .ngFont(.meta)
                    .foregroundStyle(NGColor.inkMuted)
                    .multilineTextAlignment(.center)
            }
        }
    }

    private func smallStepper(name: String, value: String, unit: String?, change: @escaping (Int) -> Void) -> some View {
        HStack {
            Text(name)
                .ngFont(.body)
                .fontWeight(.semibold)
                .foregroundStyle(NGColor.ink)
            Spacer()
            NGStepper(accessibilityName: name, compact: true, onStep: { delta in
                change(delta)
                Feedback.ng(.veryLight)
            }) {
                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text(value)
                        .font(NGFont.fixed(20, weight: 400))
                        .foregroundStyle(NGColor.ink)
                    if let unit {
                        Text(unit)
                            .ngFont(.meta)
                            .foregroundStyle(NGColor.inkMuted)
                    }
                }
            }
        }
    }

    // MARK: Optionen

    private var announcementOptions: [AnnouncementInterval] {
        type.measuresDistance ? AnnouncementInterval.allCases : [.off, .every5Min]
    }

    private func announcementLabel(_ option: AnnouncementInterval) -> String {
        switch option {
        case .off: return "Aus"
        case .everyKm: return "Jeder km"
        case .every5Min: return "Alle 5 min"
        }
    }

    private var optionsCard: some View {
        VStack(spacing: 0) {
            NGOptionRow(label: "Ansagen", sub: type.usesPace ? "Pace und Puls über Kopfhörer" : (type == .rad ? "Tempo und Puls über Kopfhörer" : "Zeit und Puls über Kopfhörer")) {
                EmptyView()
            }
            NGSegmented(options: announcementOptions.map { (value: $0, label: announcementLabel($0)) },
                        selection: $prefs.announcements, small: true, accessibilityLabel: "Ansagen")
                .padding(.bottom, 10)
            divider
            NGOptionRow(label: "Zonen-Hinweis",
                        sub: prefs.goal.kind == .zone ? "Haptik beim Verlassen von Zone \(prefs.goal.zone)" : "Haptik beim Verlassen") {
                Toggle("Zonen-Hinweis", isOn: $prefs.zoneHint).labelsHidden().toggleStyle(.ng)
            }
            .padding(.vertical, 6)
            if prefs.mode == .outdoor {
                divider
                NGOptionRow(label: "Auto-Pause", sub: "Unter 1 km/h für 5 s") {
                    Toggle("Auto-Pause", isOn: $prefs.autoPause).labelsHidden().toggleStyle(.ng)
                }
                .padding(.vertical, 6)
            }
        }
        .padding(.horizontal, NGSpace.l)
        .padding(.vertical, 6)
        .ngMaterial()
        .onAppear {
            if !announcementOptions.contains(prefs.announcements) { prefs.announcements = .off }
        }
    }

    private var divider: some View {
        Rectangle().fill(NGColor.hairline).frame(height: 0.5)
    }

    // MARK: Start

    private var startTitle: String {
        switch type {
        case .laufen: return "Lauf starten"
        case .rad: return "Fahrt starten"
        case .gehen: return "Gehen starten"
        case .schwimmen: return "Schwimmen starten"
        case .hiit: return "HIIT starten"
        case .yoga: return "Mobility starten"
        case .kraft, .sonst: return "Training starten"
        }
    }

    private var startButton: some View {
        VStack(spacing: 10) {
            NGGoldButton(title: startTitle, icon: .play) {
                controller.beginCountdown(type: type, prefs: prefs)
            }
            TimelineView(.periodic(from: .now, by: 2)) { context in
                Text(statusLine(now: context.date))
                    .ngFont(.meta)
                    .foregroundStyle(NGColor.inkMuted)
            }
        }
        .padding(.horizontal, NGLayout.margin)
        .padding(.top, 14)
        .padding(.bottom, 8)
        .background(
            LinearGradient(colors: [NGColor.ground.opacity(0), NGColor.ground.opacity(0.9)], startPoint: .top, endPoint: .center)
                .ignoresSafeArea()
        )
    }

    private func statusLine(now: Date) -> String {
        let pulse = controller.heartRate.currentBPM(now: now).map { "Puls \($0)" } ?? "Puls nicht verbunden"
        guard prefs.mode == .outdoor else { return pulse }
        switch location.status {
        case .ready: return pulse + " · GPS bereit"
        case .weak: return pulse + " · GPS schwach"
        case .denied: return pulse + " · Standort aus"
        default: return pulse + " · Warte auf GPS …"
        }
    }
}

// MARK: - Countdown

/// Countdown 3 · 2 · 1 auf OLED-Schwarz: jede Ziffer kommt groß und dünn herein, ein Kranz aus 60 Teilstrichen verliert
/// je Sekunde ein Drittel. Bei „Los“ füllt Kupfer den Schirm (die Fensterebene blendet Live darüber). Haptik je Sekunde
/// kurz, bei „Los“ kräftig. Tippen überspringt. Die Aufzeichnung beginnt bei „Los“.
struct CountdownView: View {
    @ObservedObject var controller: ActiveWorkoutController
    @State private var number = 3
    @State private var remaining = 60
    @State private var started = false
    @State private var sequence: Task<Void, Never>?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var type: WorkoutType { controller.pendingCardio?.type ?? .laufen }
    private var prefs: CardioPrefs? { controller.pendingCardio?.prefs }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack(spacing: 0) {
                HStack {
                    NGGlassButton(label: "Abbrechen", icon: .close, size: 44) {
                        sequence?.cancel()
                        controller.cancelCountdown()
                    }
                    Spacer()
                }
                .padding(.horizontal, NGLayout.margin)
                .padding(.top, 8)
                VStack(spacing: 6) {
                    HStack(spacing: 8) {
                        NGTypeIcon(type: type, mini: true)
                        Text(prefs?.headline(type) ?? type.label)
                            .ngFont(.meta)
                            .foregroundStyle(NGColor.inkSoft)
                    }
                    if let goal = prefs?.goalText, !goal.isEmpty {
                        Text(goal)
                            .ngFont(.title)
                            .foregroundStyle(NGColor.ink)
                    }
                }
                .padding(.top, 32)
                Spacer()
                ZStack {
                    ForEach(0..<60, id: \.self) { index in
                        let major = index % 5 == 0
                        RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                            .fill(index < remaining ? NGColor.copperLight : NGColor.tickOff)
                            .frame(width: major ? 2.8 : 1.9, height: major ? 16 : 10)
                            .offset(y: -130)
                            .rotationEffect(.degrees(Double(index) * 6))
                            .animation(.easeOut(duration: 0.3), value: remaining)
                    }
                    Text("\(number)")
                        .font(NGFont.fixed(150, weight: 200))
                        .foregroundStyle(NGColor.ink)
                        .id(number)
                        .transition(reduceMotion ? AnyTransition.opacity : AnyTransition.asymmetric(
                            insertion: AnyTransition.scale(scale: 1.35).combined(with: .opacity),
                            removal: AnyTransition.scale(scale: 0.7).combined(with: .opacity)
                        ))
                }
                .frame(width: 280, height: 280)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Start in \(number)")
                Spacer()
                VStack(spacing: 8) {
                    TimelineView(.periodic(from: .now, by: 1)) { context in
                        Text(statusLine(now: context.date))
                            .ngFont(.meta)
                            .foregroundStyle(NGColor.inkSoft)
                    }
                    Text("Tippen zum Überspringen")
                        .ngFont(.meta)
                        .foregroundStyle(NGColor.inkMuted)
                }
                .padding(.bottom, 40)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { go() }
        .onAppear(perform: run)
        .onDisappear { sequence?.cancel() }
        .accessibilityAction(named: "Sofort starten") { go() }
    }

    private func statusLine(now: Date) -> String {
        var parts = [controller.heartRate.currentBPM(now: now).map { "Puls \($0)" } ?? "Puls nicht verbunden"]
        if prefs?.mode == .outdoor { parts.append(controller.location.label) }
        return parts.joined(separator: " · ")
    }

    private func run() {
        guard sequence == nil else { return }
        sequence = Task { @MainActor in
            for value in [3, 2, 1] {
                guard !Task.isCancelled else { return }
                withAnimation(NGMotion.luxe(0.42)) { number = value }
                Feedback.ng(.veryLight)
                try? await Task.sleep(for: .milliseconds(160))
                remaining = value * 20 - 20
                try? await Task.sleep(for: .milliseconds(840))
            }
            guard !Task.isCancelled else { return }
            go()
        }
    }

    /// „Los“: Haptik kräftig, Aufzeichnung startet.
    private func go() {
        guard !started else { return }
        started = true
        sequence?.cancel()
        Feedback.play(.success)
        controller.startCardio()
    }
}
