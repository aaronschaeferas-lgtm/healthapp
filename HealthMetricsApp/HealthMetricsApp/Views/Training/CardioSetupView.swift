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

    private var color: Color { type.color }

    var body: some View {
        ZStack(alignment: .top) {
            ScreenGlow(colors: (color.opacity(0.16), color.opacity(0.05)))
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    header
                    if let preset = controller.goalPreset, preset.type == type { goalBanner(preset) }
                    if type.cardioModes.count > 1 { modePicker }
                    if prefs.mode == .outdoor { mapCard }
                    if type == .sonst { nameField }
                    if type == .schwimmen { poolPicker }
                    goalSection
                    optionsCard
                }
                .padding(.horizontal, 16)
                .padding(.top, 18)
                .padding(.bottom, 24)
            }
            .scrollIndicators(.hidden)
        }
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
        HStack(spacing: 14) {
            IconCircleButton(systemImage: "chevron.left", accessibilityLabel: "Zurück") {
                controller.dropGoalPreset()
                controller.screen = .picker
            }
            Image(systemName: type.systemImage)
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(color)
            Text(type.label)
                .font(AppPalette.headline(26, .bold))
                .pulseHeadline(26)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .foregroundStyle(AppPalette.textPrimary)
            Spacer()
            HeartRatePill(monitor: controller.heartRate) {
                if controller.heartRate.state == .idle { controller.heartRate.connect() }
                showingHeartRate = true
            }
            .scaleEffect(0.86, anchor: .trailing)
        }
    }

    /// Teil 20: "Ziel-Einheit · 5 × 1.000 m · Pace 5:10" über den Einstellungen.
    private func goalBanner(_ preset: GoalProgress.Preset) -> some View {
        let peach = AppPalette.accentCoral
        var parts = [preset.prefs.goalText]
        if let pace = preset.prefs.targetPace { parts.append("Pace \(TrainingMath.pace(Double(pace))) /km") }
        if preset.link.kind == "easy" || preset.link.kind == "long" { parts.append("Zone 2") }
        if let strides = preset.prefs.strides { parts.append("danach \(strides.text) (je \(strides.easySeconds) s locker)") }
        if preset.prefs.pacePlan != nil { parts.append("Pace-Plan mit Ansage je km") }
        return HStack(spacing: 12) {
            Image(systemName: "flag")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(peach)
                .frame(width: 40, height: 40)
                .background(peach.opacity(0.14), in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text("Ziel-Einheit · \(preset.title)")
                    .font(AppPalette.font(15, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text(parts.joined(separator: " · "))
                    .font(AppPalette.font(12.5))
                    .foregroundStyle(AppPalette.textSecondary)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            PlanTermInfoButton(text: "\(preset.title) · \(preset.link.detail)")
        }
        .padding(12)
        .background(peach.opacity(0.07), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(peach.opacity(0.22), lineWidth: 1))
    }

    private var modePicker: some View {
        HStack(spacing: 6) {
            ForEach(type.cardioModes) { mode in
                Button {
                    withAnimation(.premium(0.35)) { prefs.mode = mode }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: mode.icon).font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(prefs.mode == mode ? color : AppPalette.textSecondary)
                        Text(mode.label).font(AppPalette.font(16, .bold))
                            .foregroundStyle(prefs.mode == mode ? AppPalette.textPrimary : AppPalette.textSecondary)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 46)
                    .background(prefs.mode == mode ? Color.white.opacity(0.1) : .clear, in: Capsule())
                }
                .buttonStyle(PlayfulPressStyle())
            }
        }
        .padding(4)
        .background(Color.white.opacity(0.04), in: Capsule())
        .overlay(Capsule().strokeBorder(Color.white.opacity(0.07), lineWidth: 1))
    }

    /// Stilisierte Karte mit eigener Position und GPS-Genauigkeit.
    private var mapCard: some View {
        ZStack(alignment: .bottomLeading) {
            Canvas { context, size in
                var grid = Path()
                stride(from: CGFloat(0), through: size.width, by: 34).forEach { x in
                    grid.move(to: CGPoint(x: x, y: 0))
                    grid.addLine(to: CGPoint(x: x, y: size.height))
                }
                stride(from: CGFloat(0), through: size.height, by: 34).forEach { y in
                    grid.move(to: CGPoint(x: 0, y: y))
                    grid.addLine(to: CGPoint(x: size.width, y: y))
                }
                context.stroke(grid, with: .color(Color.white.opacity(0.04)), lineWidth: 1)
                var road = Path()
                road.move(to: CGPoint(x: 0, y: size.height * 0.72))
                road.addCurve(to: CGPoint(x: size.width, y: size.height * 0.55),
                              control1: CGPoint(x: size.width * 0.35, y: size.height * 0.2),
                              control2: CGPoint(x: size.width * 0.7, y: size.height * 0.95))
                context.stroke(road, with: .color(Color.white.opacity(0.07)), lineWidth: 14)
                var path = Path()
                path.move(to: CGPoint(x: size.width * 0.34, y: 0))
                path.addQuadCurve(to: CGPoint(x: size.width * 0.58, y: size.height), control: CGPoint(x: size.width * 0.6, y: size.height * 0.4))
                context.stroke(path, with: .color(Color.white.opacity(0.05)), lineWidth: 10)
            }
            LocationDot()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .opacity(location.status == .ready || location.status == .weak ? 1 : 0.35)
            TrainingStatusPill(
                text: location.label, icon: "location.circle",
                color: location.status == .ready ? AppPalette.fillSuccess : (location.status == .weak ? AppPalette.gold : AppPalette.textSecondary)
            )
            .padding(14)
        }
        .frame(height: 150)
        .background(Color.white.opacity(0.03), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(Color.white.opacity(0.07), lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
    }

    private var nameField: some View {
        TextField("Name, z. B. Tennis", text: $prefs.customName)
            .font(AppPalette.font(16, .semibold))
            .foregroundStyle(AppPalette.textPrimary)
            .padding(.horizontal, 16)
            .frame(height: 52)
            .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
    }

    private var poolPicker: some View {
        HStack(spacing: 6) {
            ForEach([25, 50], id: \.self) { length in
                Button { prefs.poolLength = length } label: {
                    Text("Becken \(length) m")
                        .font(AppPalette.font(16, .bold))
                        .foregroundStyle(prefs.poolLength == length ? AppPalette.textPrimary : AppPalette.textSecondary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 46)
                        .background(prefs.poolLength == length ? Color.white.opacity(0.1) : .clear, in: Capsule())
                }
                .buttonStyle(PlayfulPressStyle())
            }
        }
        .padding(4)
        .background(Color.white.opacity(0.04), in: Capsule())
    }

    // MARK: Ziel

    private var goalSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            PremiumLabel(text: "Ziel", color: AppPalette.textMuted, size: 12)
            if type.goalKinds.count > 1 {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(type.goalKinds) { kind in
                            Button {
                                withAnimation(.premium(0.3)) { prefs.goal.kind = kind }
                            } label: {
                                Text(kind.label)
                                    .font(AppPalette.font(16, .bold))
                                    .foregroundStyle(prefs.goal.kind == kind ? color : AppPalette.textSecondary)
                                    .padding(.horizontal, 18)
                                    .frame(height: 44)
                                    .background(prefs.goal.kind == kind ? color.opacity(0.12) : Color.white.opacity(0.04), in: Capsule())
                                    .overlay(Capsule().strokeBorder(prefs.goal.kind == kind ? color.opacity(0.5) : Color.white.opacity(0.08), lineWidth: 1))
                            }
                            .buttonStyle(PlayfulPressStyle())
                        }
                    }
                }
            }
            goalEditor
        }
    }

    @ViewBuilder
    private var goalEditor: some View {
        switch prefs.goal.kind {
        case .open:
            Text(type.measuresDistance ? "Ohne Ziel – Distanz und Zeit laufen einfach mit." : "Ohne Ziel – die Zeit läuft einfach mit.")
                .font(AppPalette.font(14))
                .foregroundStyle(AppPalette.textMuted)
                .padding(.horizontal, 4)
        case .distance:
            stepperCard(value: TrainingMath.decimal(prefs.goal.distanceKm, 1), unit: "km", caption: distanceEstimate) { delta in
                prefs.goal.distanceKm = min(max(prefs.goal.distanceKm + Double(delta) * (type == .rad ? 5 : 0.5), 0.5), 300)
            }
        case .time:
            stepperCard(value: "\(prefs.goal.minutes)", unit: "Min.", caption: nil) { delta in
                prefs.goal.minutes = min(max(prefs.goal.minutes + delta * 5, 5), 600)
            }
        case .pace:
            stepperCard(value: TrainingMath.pace(Double(prefs.goal.paceSeconds)), unit: "/km", caption: "Haptik, wenn du deutlich langsamer wirst") { delta in
                prefs.goal.paceSeconds = min(max(prefs.goal.paceSeconds + delta * 5, 150), 1200)
            }
        case .zone:
            zoneEditor
        case .intervals:
            VStack(spacing: 10) {
                stepperCard(value: "\(prefs.goal.workSeconds)", unit: "s Arbeit", caption: nil) { delta in
                    prefs.goal.workSeconds = min(max(prefs.goal.workSeconds + delta * 5, 5), 1800)
                }
                stepperCard(value: "\(prefs.goal.restSeconds)", unit: "s Pause", caption: nil) { delta in
                    prefs.goal.restSeconds = min(max(prefs.goal.restSeconds + delta * 5, 0), 1800)
                }
                stepperCard(value: "\(prefs.goal.rounds)", unit: "Runden", caption: intervalTotal) { delta in
                    prefs.goal.rounds = min(max(prefs.goal.rounds + delta, 1), 50)
                }
            }
        case .laps:
            stepperCard(value: "\(prefs.goal.laps)", unit: "Bahnen", caption: "= \(prefs.goal.laps * prefs.poolLength) m") { delta in
                prefs.goal.laps = min(max(prefs.goal.laps + delta * 2, 2), 400)
            }
        }
    }

    private var intervalTotal: String {
        let total = prefs.goal.rounds * (prefs.goal.workSeconds + prefs.goal.restSeconds) - prefs.goal.restSeconds
        return "insgesamt \(TrainingMath.clock(Double(max(total, 0))))"
    }

    /// "bei Ø 5:44 /km ca. 29 Min." aus der letzten Einheit derselben Art.
    private var distanceEstimate: String? {
        guard let last = store.history.first(where: { $0.type == type && ($0.distanceKm ?? 0) > 0.5 }),
              let km = last.distanceKm else { return nil }
        let seconds = last.activeSeconds ?? Double(last.durationMinutes * 60)
        guard seconds > 0 else { return nil }
        let minutes = Int((seconds / km * prefs.goal.distanceKm / 60).rounded())
        if type.usesPace { return "bei Ø \(TrainingMath.pace(seconds / km)) /km ca. \(minutes) Min." }
        return "bei Ø \(Int((km / (seconds / 3600)).rounded())) km/h ca. \(minutes) Min."
    }

    private var zoneEditor: some View {
        let maxHR = controller.maxHeartRate
        return VStack(spacing: 14) {
            HStack(spacing: 8) {
                ForEach(1...5, id: \.self) { zone in
                    Button { prefs.goal.zone = zone } label: {
                        Text("\(zone)")
                            .font(AppPalette.font(20, .bold))
                            .foregroundStyle(prefs.goal.zone == zone ? AppPalette.bgApp : TrainingStyle.zoneColors[zone - 1])
                            .frame(maxWidth: .infinity)
                            .frame(height: 50)
                            .background(prefs.goal.zone == zone ? TrainingStyle.zoneColors[zone - 1] : TrainingStyle.zoneColors[zone - 1].opacity(0.12),
                                        in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))
                    }
                    .buttonStyle(PlayfulPressStyle())
                }
            }
            let index = prefs.goal.zone - 1
            let lower = TrainingMath.zoneLower(index, maxHeartRate: maxHR)
            let upper = index == 4 ? Int(maxHR.rounded()) : TrainingMath.zoneLower(index + 1, maxHeartRate: maxHR) - 1
            Text("Zone \(prefs.goal.zone) · \(TrainingStyle.zoneNames[index]) · \(lower)–\(upper) bpm")
                .font(AppPalette.font(14.5, .semibold))
                .foregroundStyle(AppPalette.textSecondary)
        }
        .padding(16)
        .background(Color.white.opacity(0.035), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(Color.white.opacity(0.07), lineWidth: 1))
    }

    private func stepperCard(value: String, unit: String, caption: String?, change: @escaping (Int) -> Void) -> some View {
        HStack {
            roundStepButton("minus") { change(-1) }
            Spacer(minLength: 8)
            VStack(spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(value)
                        .font(AppPalette.font(46, .light))
                        .monospacedDigit()
                        .foregroundStyle(AppPalette.textPrimary)
                        .rollingNumber(value)
                    Text(unit)
                        .font(AppPalette.font(18, .bold))
                        .foregroundStyle(AppPalette.textSecondary)
                }
                if let caption {
                    Text(caption)
                        .font(AppPalette.font(13.5))
                        .foregroundStyle(AppPalette.textMuted)
                        .multilineTextAlignment(.center)
                }
            }
            Spacer(minLength: 8)
            roundStepButton("plus") { change(1) }
        }
        .padding(16)
        .background(Color.white.opacity(0.035), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(Color.white.opacity(0.07), lineWidth: 1))
    }

    private func roundStepButton(_ icon: String, action: @escaping () -> Void) -> some View {
        Button {
            action()
            Feedback.play(.tick)
        } label: {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(AppPalette.textPrimary)
                .frame(width: 56, height: 56)
                .background(Color.white.opacity(0.06), in: Circle())
                .overlay(Circle().strokeBorder(Color.white.opacity(0.08), lineWidth: 1))
        }
        .buttonStyle(PlayfulPressStyle())
    }

    // MARK: Optionen

    private var announcementOptions: [AnnouncementInterval] {
        type.measuresDistance ? AnnouncementInterval.allCases : [.off, .every5Min]
    }

    private var optionsCard: some View {
        VStack(spacing: 0) {
            Menu {
                ForEach(announcementOptions) { option in
                    Button(option.label) { prefs.announcements = option }
                }
            } label: {
                optionRow(icon: "speaker.wave.2", iconColor: AppPalette.accentBlue, title: "Ansagen",
                          subtitle: type.usesPace ? "Pace & Puls über Kopfhörer" : (type == .rad ? "Tempo & Puls über Kopfhörer" : "Zeit & Puls über Kopfhörer")) {
                    HStack(spacing: 6) {
                        Text(announcementOptions.contains(prefs.announcements) ? prefs.announcements.label : AnnouncementInterval.off.label)
                            .font(AppPalette.font(16, .bold))
                            .foregroundStyle(AppPalette.textSecondary)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(AppPalette.textMuted)
                    }
                }
            }
            divider
            optionRow(icon: "heart", iconColor: AppPalette.accentRed, title: "Zonen-Hinweis",
                      subtitle: prefs.goal.kind == .zone ? "Haptik beim Verlassen von Zone \(prefs.goal.zone)" : "Haptik beim Verlassen von Zone 2–4") {
                Toggle("", isOn: $prefs.zoneHint).labelsHidden().tint(color)
            }
            if prefs.mode == .outdoor {
                divider
                optionRow(icon: "pause", iconColor: AppPalette.textSecondary, title: "Auto-Pause", subtitle: "bei Stillstand, z. B. an der Ampel") {
                    Toggle("", isOn: $prefs.autoPause).labelsHidden().tint(color)
                }
            }
        }
        .background(Color.white.opacity(0.035), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(Color.white.opacity(0.07), lineWidth: 1))
        .onAppear {
            if !announcementOptions.contains(prefs.announcements) { prefs.announcements = .off }
        }
    }

    private var divider: some View {
        Rectangle().fill(Color.white.opacity(0.06)).frame(height: 1).padding(.leading, 56)
    }

    private func optionRow<Trailing: View>(icon: String, iconColor: Color, title: String, subtitle: String, @ViewBuilder trailing: () -> Trailing) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(iconColor)
                .frame(width: 26)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(AppPalette.font(17, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                Text(subtitle)
                    .font(AppPalette.font(13.5))
                    .foregroundStyle(AppPalette.textSecondary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
            }
            Spacer(minLength: 8)
            trailing()
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 70)
        .contentShape(Rectangle())
    }

    // MARK: Start

    private var startButton: some View {
        VStack(spacing: 12) {
            Button {
                controller.beginCountdown(type: type, prefs: prefs)
            } label: {
                Image(systemName: "play.fill")
                    .font(.system(size: 30, weight: .bold))
                    .foregroundStyle(AppPalette.bgApp)
                    .frame(width: 92, height: 92)
                    .background(color, in: Circle())
                    .background(Circle().fill(color.opacity(0.18)).frame(width: 112, height: 112))
            }
            .buttonStyle(PlayfulPressStyle(scale: 0.94))
            .accessibilityLabel("\(type.label) starten")
            TimelineView(.periodic(from: .now, by: 2)) { context in
                HStack(spacing: 8) {
                    PulsingDot(color: AppPalette.accentRed.opacity(0.7), size: 7)
                    Text(statusLine(now: context.date))
                        .font(AppPalette.font(15, .bold))
                        .foregroundStyle(AppPalette.textSecondary)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 10)
        .padding(.bottom, 8)
        .background(
            LinearGradient(colors: [AppPalette.bgApp.opacity(0), AppPalette.bgApp], startPoint: .top, endPoint: .center)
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

/// Countdown 3 · 2 · 1 (`3_countdown.png`): Ziffern mit Unschärfe ein- und klein ausblenden, ein Ring in
/// Typfarbe läuft in 3 s leer. Tippen überspringt. Die Aufzeichnung beginnt bei "Los".
struct CountdownView: View {
    @ObservedObject var controller: ActiveWorkoutController
    @State private var number = 3
    @State private var ring: CGFloat = 1
    @State private var tick = false
    @State private var started = false
    @State private var sequence: Task<Void, Never>?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var type: WorkoutType { controller.pendingCardio?.type ?? .laufen }
    private var prefs: CardioPrefs? { controller.pendingCardio?.prefs }

    var body: some View {
        let color = type.color
        ZStack {
            RadialGradient(colors: [color.opacity(0.10), AppPalette.bgApp], center: .center, startRadius: 10, endRadius: 360)
                .ignoresSafeArea()
            VStack(spacing: 0) {
                HStack {
                    IconCircleButton(systemImage: "xmark", accessibilityLabel: "Abbrechen") {
                        sequence?.cancel()
                        controller.cancelCountdown()
                    }
                    Spacer()
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                VStack(spacing: 8) {
                    PremiumLabel(text: prefs?.headline(type) ?? type.label, color: color, size: 13)
                    Text(prefs?.goalText ?? "")
                        .font(AppPalette.font(19))
                        .foregroundStyle(AppPalette.textSecondary)
                }
                .padding(.top, 40)
                Spacer()
                ZStack {
                    Circle()
                        .stroke(Color.white.opacity(0.08), lineWidth: 6)
                    Circle()
                        .trim(from: 0, to: ring)
                        .stroke(color, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    Text("\(number)")
                        .font(AppPalette.font(132, .ultraLight))
                        .monospacedDigit()
                        .foregroundStyle(AppPalette.textPrimary)
                        .id(number)
                        .transition(reduceMotion ? AnyTransition.opacity : AnyTransition.asymmetric(
                            insertion: AnyTransition.modifier(active: DigitEffect(scale: 1.5, blur: 10, opacity: 0), identity: DigitEffect(scale: 1, blur: 0, opacity: 1)),
                            removal: AnyTransition.modifier(active: DigitEffect(scale: 0.6, blur: 4, opacity: 0), identity: DigitEffect(scale: 1, blur: 0, opacity: 1))
                        ))
                }
                .frame(width: 200, height: 200)
                .scaleEffect(tick ? 1.04 : 1)
                Spacer()
                VStack(spacing: 10) {
                    TimelineView(.periodic(from: .now, by: 1)) { context in
                        HStack(spacing: 8) {
                            PulsingDot(color: AppPalette.accentRed.opacity(0.7), size: 7)
                            Text(statusLine(now: context.date))
                                .font(AppPalette.font(16, .bold))
                                .foregroundStyle(AppPalette.textSecondary)
                        }
                    }
                    Text("Tippen zum Überspringen")
                        .font(AppPalette.font(14))
                        .foregroundStyle(AppPalette.textMuted)
                }
                .padding(.bottom, 40)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { go() }
        .onAppear(perform: run)
        .onDisappear { sequence?.cancel() }
    }

    private func statusLine(now: Date) -> String {
        var parts = [controller.heartRate.currentBPM(now: now).map { "Puls \($0)" } ?? "Puls nicht verbunden"]
        if prefs?.mode == .outdoor { parts.append(controller.location.label) }
        return parts.joined(separator: " · ")
    }

    private func run() {
        guard sequence == nil else { return }
        withAnimation(.linear(duration: 3)) { ring = 0 }
        sequence = Task { @MainActor in
            for value in [3, 2, 1] {
                guard !Task.isCancelled else { return }
                withAnimation(.easeOut(duration: 0.35)) { number = value }
                if Feedback.hapticsEnabled { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
                withAnimation(.easeOut(duration: 0.12)) { tick = true }
                try? await Task.sleep(for: .milliseconds(140))
                withAnimation(.easeOut(duration: 0.3)) { tick = false }
                try? await Task.sleep(for: .milliseconds(860))
            }
            guard !Task.isCancelled else { return }
            go()
        }
    }

    /// "Los": Ton + Haptik, Aufzeichnung startet.
    private func go() {
        guard !started else { return }
        started = true
        sequence?.cancel()
        Feedback.play(.success)
        controller.startCardio()
    }
}

/// Ziffern-Übergang: Skalierung, Unschärfe, Deckkraft.
private struct DigitEffect: ViewModifier {
    let scale: CGFloat
    let blur: CGFloat
    let opacity: Double

    func body(content: Content) -> some View {
        content
            .scaleEffect(scale)
            .blur(radius: blur)
            .opacity(opacity)
    }
}
