import SwiftUI

/// Cardio-Live (`4_cardio_live.png`): drei seitlich wischbare Seiten – Übersicht, Puls & Zonen, Karte –
/// mit Runde, Pause und "Beenden nur per Halten" unten, Sperre gegen versehentliche Berührungen und dem
/// Kilometer-Hinweis von oben.
struct CardioLiveView: View {
    @ObservedObject var controller: ActiveWorkoutController
    @ObservedObject private var heartRate: HeartRateMonitor
    @State private var page = 0
    @State private var showingHeartRate = false

    init(controller: ActiveWorkoutController) {
        self.controller = controller
        _heartRate = ObservedObject(wrappedValue: controller.heartRate)
    }

    var body: some View {
        if let workout = controller.workout {
            content(workout)
        } else {
            Color.clear
        }
    }

    private func content(_ workout: ActiveWorkout) -> some View {
        let color = workout.type.color
        return ZStack(alignment: .top) {
            ScreenGlow(colors: (color.opacity(0.16), color.opacity(0.05)))
            VStack(spacing: 0) {
                topBar(workout)
                    .padding(.horizontal, 16)
                    .padding(.top, 10)
                if controller.heartRateLost || controller.restoredNotice {
                    noticeRow
                        .padding(.horizontal, 16)
                        .padding(.top, 10)
                }
                TabView(selection: $page) {
                    TimelineView(.periodic(from: workout.startedAt, by: 1)) { context in
                        CardioBoardPage(controller: controller, workout: workout, now: context.date)
                    }
                    .tag(0)
                    TimelineView(.periodic(from: workout.startedAt, by: 1)) { context in
                        CardioHeartPage(controller: controller, workout: workout, now: context.date)
                    }
                    .tag(1)
                    CardioMapPage(controller: controller, workout: workout)
                        .tag(2)
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                controls(workout)
                    .padding(.bottom, 8)
            }
            if workout.isPaused { pausedOverlay(workout) }
            if let split = controller.splitToast { splitToast(split, workout: workout) }
            if controller.locked { LockedOverlay { controller.locked = false } }
        }
        .sheet(isPresented: $showingHeartRate) { HeartRateConnectSheet(monitor: heartRate) }
        .animation(.premium(0.35), value: workout.isPaused)
        .animation(.premium(0.35), value: controller.locked)
    }

    // MARK: Kopf

    private func topBar(_ workout: ActiveWorkout) -> some View {
        let color = workout.type.color
        return HStack(spacing: 10) {
            IconCircleButton(systemImage: "chevron.down", accessibilityLabel: "Minimieren") { controller.minimize() }
            HStack(spacing: 8) {
                Circle().fill(color).frame(width: 9, height: 9)
                Text([workout.title, workout.modeLabel].compactMap { $0 }.joined(separator: " · "))
                    .font(AppPalette.headline(13, .bold))
                    .pulseHeadline(13)
                    .foregroundStyle(AppPalette.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .padding(.horizontal, 14)
            .frame(height: 40)
            .background(AppPalette.surface, in: Capsule())
            .overlay(Capsule().strokeBorder(AppPalette.border, lineWidth: 1))
            Spacer(minLength: 4)
            HStack(spacing: 6) {
                ForEach(0..<3, id: \.self) { index in
                    Capsule()
                        .fill(Color.white.opacity(page == index ? 0.95 : 0.3))
                        .frame(width: page == index ? 20 : 7, height: 7)
                }
            }
            .animation(.premium(0.3), value: page)
            Spacer(minLength: 4)
            IconCircleButton(systemImage: "lock", accessibilityLabel: "Sperren") {
                controller.locked = true
                Feedback.play(.tick)
            }
        }
    }

    private var noticeRow: some View {
        HStack(spacing: 8) {
            if controller.heartRateLost {
                TrainingStatusPill(text: "Puls getrennt – verbinde neu …", color: AppPalette.gold, dot: AppPalette.gold) { showingHeartRate = true }
            }
            if controller.restoredNotice {
                TrainingStatusPill(text: "Training wiederhergestellt", icon: "arrow.counterclockwise", color: AppPalette.fillSuccess) {
                    controller.restoredNotice = false
                }
                .task {
                    try? await Task.sleep(for: .seconds(5))
                    withAnimation { controller.restoredNotice = false }
                }
            }
            Spacer(minLength: 0)
        }
    }

    // MARK: Steuerung

    private func controls(_ workout: ActiveWorkout) -> some View {
        HStack(spacing: 30) {
            if workout.type == .schwimmen {
                roundButton(icon: "plus", label: "Bahn") { controller.addPoolLap() }
            } else {
                roundButton(icon: "arrow.counterclockwise", label: "Runde") { controller.lap() }
            }
            Button {
                if workout.isPaused { controller.resume() } else { controller.pause() }
            } label: {
                // Pulse: Interaktion in Teal, Symbol schwarz.
                Image(systemName: workout.isPaused ? "play.fill" : "pause.fill")
                    .font(.system(size: 30, weight: .bold))
                    .foregroundStyle(AppPalette.onAccent)
                    .frame(width: 80, height: 80)
                    .background(AppPalette.fillSuccess, in: Circle())
            }
            .buttonStyle(PlayfulPressStyle(scale: 0.93))
            .accessibilityLabel(workout.isPaused ? "Fortsetzen" : "Pause")
            HoldToEndButton(size: 64) { endTapped(workout) }
        }
        .padding(.top, 10)
    }

    private func roundButton(icon: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 3) {
                Image(systemName: icon).font(.system(size: 17, weight: .semibold))
                Text(label)
                    .font(AppPalette.headline(9, .bold))
                    .pulseHeadline(9)
            }
            .foregroundStyle(AppPalette.textSecondary)
            .frame(width: 58, height: 58)
            .background(AppPalette.surface, in: Circle())
            .overlay(Circle().strokeBorder(AppPalette.border, lineWidth: 1))
        }
        .buttonStyle(PlayfulPressStyle())
    }

    private func endTapped(_ workout: ActiveWorkout) {
        controller.finish()
    }

    // MARK: Pause, Kilometer-Hinweis

    private func pausedOverlay(_ workout: ActiveWorkout) -> some View {
        ZStack {
            Color.black.opacity(0.72).ignoresSafeArea()
            VStack(spacing: 26) {
                Text(workout.isAutoPaused ? "Auto-Pause" : "Pausiert")
                    .font(AppPalette.headline(28, .bold))
                    .pulseHeadline(28)
                    .foregroundStyle(AppPalette.textPrimary)
                TimelineView(.periodic(from: workout.startedAt, by: 1)) { context in
                    Text(TrainingMath.clock(workout.activeTime(at: context.date)))
                        .font(AppPalette.number(32, .bold))
                        .monospacedDigit()
                        .foregroundStyle(AppPalette.textSecondary)
                }
                HStack(spacing: 28) {
                    Button { controller.resume() } label: {
                        VStack(spacing: 8) {
                            Image(systemName: "play.fill")
                                .font(.system(size: 28, weight: .bold))
                                .foregroundStyle(AppPalette.onAccent)
                                .frame(width: 80, height: 80)
                                .background(AppPalette.fillSuccess, in: Circle())
                            Text("Fortsetzen")
                                .font(AppPalette.headline(12, .bold))
                                .pulseHeadline(12)
                                .foregroundStyle(AppPalette.textPrimary)
                        }
                    }
                    .buttonStyle(PlayfulPressStyle())
                    VStack(spacing: 8) {
                        HoldToEndButton(size: 80) { controller.finish() }
                        Text("Beenden")
                            .font(AppPalette.headline(12, .bold))
                            .pulseHeadline(12)
                            .foregroundStyle(AppPalette.textPrimary)
                    }
                }
            }
        }
        .transition(.opacity)
    }

    private func splitToast(_ split: WorkoutSplit, workout: ActiveWorkout) -> some View {
        let km = Int((Double(split.index) * split.meters / 1000).rounded())
        let speed = workout.type.usesPace ? TrainingMath.pace(split.pace) : "\(TrainingMath.decimal(split.meters / split.seconds * 3.6, 1)) km/h"
        let text = ["Km \(km)", speed, split.avgBPM.map { "Ø \($0)" }].compactMap { $0 }.joined(separator: " · ")
        return HStack(spacing: 10) {
            Image(systemName: "flag.fill").foregroundStyle(workout.type.color)
            Text(text)
                .font(AppPalette.number(20, .bold))
                .monospacedDigit()
                .foregroundStyle(AppPalette.textPrimary)
        }
        .padding(.horizontal, 22)
        .frame(height: 58)
        .background(AppPalette.surfaceAlt, in: Capsule())
        .overlay(Capsule().strokeBorder(AppPalette.border, lineWidth: 1))
        .padding(.top, 8)
        .transition(.move(edge: .top).combined(with: .opacity))
    }
}

// MARK: - Sperre

/// Gesperrt: alle Berührungen abfangen, Entsperren durch Halten (1 s).
struct LockedOverlay: View {
    let unlock: () -> Void
    @State private var progress: CGFloat = 0

    var body: some View {
        ZStack {
            Color.black.opacity(0.35).ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture {}
            VStack {
                Spacer()
                ZStack {
                    Circle().fill(Color.white.opacity(0.08))
                    Circle()
                        .trim(from: 0, to: progress)
                        .stroke(AppPalette.textPrimary, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    Image(systemName: "lock.fill")
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundStyle(AppPalette.textPrimary)
                }
                .frame(width: 76, height: 76)
                .onLongPressGesture(minimumDuration: 1, maximumDistance: 40) {
                    progress = 0
                    Feedback.play(.tick)
                    unlock()
                } onPressingChanged: { pressing in
                    withAnimation(pressing ? .linear(duration: 1) : .easeOut(duration: 0.2)) { progress = pressing ? 1 : 0 }
                }
                Text("Gesperrt · zum Entsperren halten")
                    .font(AppPalette.headline(12, .bold))
                    .pulseHeadline(12)
                    .foregroundStyle(AppPalette.textSecondary)
                    .padding(.top, 10)
                    .padding(.bottom, 40)
            }
        }
        .transition(.opacity)
    }
}

// MARK: - ① Übersicht

private struct CardioBoardPage: View {
    @ObservedObject var controller: ActiveWorkoutController
    let workout: ActiveWorkout
    let now: Date

    private var type: WorkoutType { workout.type }
    private var color: Color { type.color }
    private var goal: CardioGoal? { workout.prefs?.goal }
    private var active: TimeInterval { workout.activeTime(at: now) }
    private var bpm: Int? { controller.heartRate.currentBPM(now: now) }
    private var calories: Double {
        TrainingMath.calories(workout.heartRate, weightKg: controller.weightKg ?? 75, age: Double(controller.profile.age ?? 30), sex: controller.profile.biologicalSex)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                hero
                tiles
                CardioHeartCard(workout: workout, bpm: bpm, maxHeartRate: controller.maxHeartRate, now: now)
                if let row = lastSplitRow { row }
            }
            .padding(.horizontal, 16)
            .padding(.top, 18)
            .padding(.bottom, 16)
        }
        .scrollIndicators(.hidden)
    }

    // MARK: Hauptwert

    private enum Hero { case distance, time, zone, intervals, laps, strides }

    /// Abschnitt der Steigerungen (erst nach der lockeren Strecke).
    private var stridePhase: PlanTerms.StridePhase? {
        guard let strides = workout.prefs?.strides, let from = workout.stridesFrom else { return nil }
        return PlanTerms.stridePhase(elapsed: active - from, plan: strides)
    }

    private var heroKind: Hero {
        if let stridePhase, stridePhase != .done { return .strides }
        switch goal?.kind {
        case .time: return .time
        case .zone: return .zone
        case .intervals: return .intervals
        case .laps: return .laps
        default:
            if type == .schwimmen { return .laps }
            return type.measuresDistance ? .distance : .time
        }
    }

    @ViewBuilder
    private var hero: some View {
        switch heroKind {
        case .distance:
            heroValue(label: "Distanz", value: TrainingMath.decimal(workout.distanceKm, 2), unit: "km",
                      target: goal?.kind == .distance ? "Ziel \(TrainingMath.decimal(goal?.distanceKm ?? 0, 1))" : nil,
                      progress: goal?.kind == .distance ? workout.distanceKm / max(goal?.distanceKm ?? 1, 0.1) : nil)
            if let strides = workout.prefs?.strides, goal?.kind == .distance {
                stridesNote(strides, done: stridePhase == .done)
            }
        case .strides:
            stridesHero
        case .time:
            let target = goal?.kind == .time ? Double((goal?.minutes ?? 0) * 60) : nil
            heroValue(label: "Zeit", value: TrainingMath.clock(active), unit: nil,
                      target: target.map { "Ziel \(Int($0 / 60)) Min." }, progress: target.map { active / max($0, 1) })
        case .zone:
            zoneHero
        case .intervals:
            intervalHero
        case .laps:
            lapsHero
        }
    }

    private func heroValue(label: String, value: String, unit: String?, target: String?, progress: Double?) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            PremiumLabel(text: label, color: AppPalette.textMuted, size: 12)
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(value)
                    .font(AppPalette.font(96, .ultraLight))
                    .monospacedDigit()
                    .foregroundStyle(AppPalette.textPrimary)
                    .rollingNumber(value)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                if let unit {
                    Text(unit)
                        .font(AppPalette.number(26, .semibold))
                        .foregroundStyle(Color.white.opacity(0.56))
                }
                Spacer(minLength: 0)
                if let target {
                    Text(target)
                        .font(AppPalette.font(15, .bold))
                        .foregroundStyle(AppPalette.textSecondary)
                }
            }
            if let progress {
                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.white.opacity(0.07))
                        Capsule()
                            .fill(color)
                            .frame(width: proxy.size.width * CGFloat(min(max(progress, 0), 1)))
                            .animation(.premium(0.8), value: progress)
                    }
                }
                .frame(height: 9)
            }
        }
    }

    private var zoneHero: some View {
        let zone = goal?.zone ?? 2
        let maxHR = controller.maxHeartRate
        let lower = TrainingMath.zoneLower(zone - 1, maxHeartRate: maxHR)
        let upper = zone == 5 ? Int(maxHR) : TrainingMath.zoneLower(zone, maxHeartRate: maxHR) - 1
        let inBand = bpm.map { $0 >= lower && $0 <= upper } ?? false
        return VStack(alignment: .leading, spacing: 10) {
            PremiumLabel(text: "Puls · Ziel Zone \(zone)", color: AppPalette.textMuted, size: 12)
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(bpm.map(String.init) ?? "–")
                    .font(AppPalette.font(96, .ultraLight))
                    .monospacedDigit()
                    .foregroundStyle(inBand ? TrainingStyle.zoneColors[zone - 1] : AppPalette.textPrimary)
                    .rollingNumber(bpm)
                Text("bpm").font(AppPalette.number(26, .semibold)).foregroundStyle(Color.white.opacity(0.56))
                Spacer(minLength: 0)
                Text("\(lower)–\(upper)")
                    .font(AppPalette.font(15, .bold))
                    .foregroundStyle(TrainingStyle.zoneColors[zone - 1])
            }
            Text(inBand ? "Im Zielband" : (bpm.map { $0 < lower ? "Etwas schneller" : "Etwas ruhiger" } ?? "Warte auf Puls …"))
                .font(AppPalette.font(15, .semibold))
                .foregroundStyle(AppPalette.textSecondary)
        }
    }

    private var intervalHero: some View {
        let goal = self.goal ?? CardioGoal()
        let state = TrainingMath.intervalState(activeSeconds: active, work: goal.workSeconds, rest: goal.restSeconds, rounds: goal.rounds)
        let phaseColor = state.isWork ? color : AppPalette.accentBlue
        // Teil 20: Ziel-Intervalle heißen "Schnell"/"Trab", dazu die Rückmeldung der letzten Wiederholung.
        let isGoal = workout.goal != nil
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                PremiumLabel(text: state.finished ? "Geschafft" : (state.isWork ? (isGoal ? "Schnell" : "Arbeit") : (isGoal ? "Trab" : "Pause")),
                             color: phaseColor, size: 14)
                Spacer()
                Text("Runde \(state.round)/\(state.rounds)")
                    .font(AppPalette.font(17, .bold))
                    .foregroundStyle(AppPalette.textSecondary)
            }
            Text(state.finished ? TrainingMath.clock(active) : TrainingMath.clock(Double(state.remaining)))
                .font(AppPalette.font(96, .ultraLight))
                .monospacedDigit()
                .foregroundStyle(state.finished ? AppPalette.textPrimary : phaseColor)
                .rollingNumber(state.remaining)
            HStack(spacing: 4) {
                ForEach(0..<state.rounds, id: \.self) { index in
                    Capsule()
                        .fill(index < state.round - (state.finished ? 0 : 1) ? color : (index == state.round - 1 && !state.finished ? phaseColor.opacity(0.6) : Color.white.opacity(0.08)))
                        .frame(height: 8)
                }
            }
            if let target = workout.prefs?.targetPace {
                repFeedbackLine(target: target)
            }
        }
    }

    /// Steigerungen live: "Steigerung 2/4 · 0:14", danach "Locker · 0:45"; davor der Vorlauf.
    private var stridesHero: some View {
        let strides = workout.prefs?.strides ?? CardioStrides()
        let phase = stridePhase ?? .leadIn(remaining: 0)
        let easyColor = AppPalette.accentBlue
        let label: String
        let hint: String
        let remaining: Int
        let phaseColor: Color
        // Fertige Steigerungen (für die Fortschrittsleiste) und die gerade laufende.
        let finished: Int
        var current: Int?
        switch phase {
        case .leadIn(let rest):
            label = "Gleich: Steigerung 1/\(strides.count)"
            hint = "Locker weiterlaufen – gleich zügig beschleunigen."
            remaining = rest
            phaseColor = easyColor
            finished = 0
        case .stride(let number, let rest):
            label = "Steigerung \(number)/\(strides.count)"
            hint = "Zügig, ca. 85–90 % – aufrecht, kurze schnelle Schritte, kein Sprint."
            remaining = rest
            phaseColor = color
            finished = number - 1
            current = number
        case .easy(let next, let rest):
            label = "Locker · dann \(next)/\(strides.count)"
            hint = "Ganz locker traben, Arme ausschütteln."
            remaining = rest
            phaseColor = easyColor
            finished = next - 1
        case .done:
            label = "Steigerungen geschafft"
            hint = "Locker auslaufen."
            remaining = 0
            phaseColor = color
            finished = strides.count
        }
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                PremiumLabel(text: label, color: phaseColor, size: 14)
                Spacer()
                Text("\(TrainingMath.decimal(workout.distanceKm, 2)) km")
                    .font(AppPalette.font(17, .bold))
                    .monospacedDigit()
                    .foregroundStyle(AppPalette.textSecondary)
            }
            Text(TrainingMath.clock(Double(remaining)))
                .font(AppPalette.font(96, .ultraLight))
                .monospacedDigit()
                .foregroundStyle(phaseColor)
                .rollingNumber(remaining)
            HStack(spacing: 4) {
                ForEach(0..<strides.count, id: \.self) { index in
                    Capsule()
                        .fill(index < finished ? color : (index + 1 == current ? phaseColor.opacity(0.6) : Color.white.opacity(0.08)))
                        .frame(height: 8)
                }
            }
            Text(hint)
                .font(AppPalette.font(15, .semibold))
                .foregroundStyle(AppPalette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// Unter der Distanz: "Danach 4 × 20 s Steigerungen" bzw. erledigt.
    private func stridesNote(_ strides: CardioStrides, done: Bool) -> some View {
        HStack(spacing: 8) {
            Image(systemName: done ? "checkmark.circle.fill" : "bolt.horizontal")
                .font(.system(size: 14, weight: .bold))
            Text(done ? "\(strides.text) geschafft" : "Danach \(strides.text)")
        }
        .font(AppPalette.font(15, .bold))
        .foregroundStyle(done ? AppPalette.fillSuccess : AppPalette.textSecondary)
    }

    /// "Runde 3 · 5:12 /km · passt" (Vorgabe 5:15).
    private func repFeedbackLine(target: Int) -> some View {
        let feedback = controller.repFeedback
        let color = feedback.map { $0.onTarget ? AppPalette.fillSuccess : AppPalette.gold } ?? AppPalette.textSecondary
        return HStack(spacing: 8) {
            Image(systemName: feedback == nil ? "speedometer" : (feedback?.onTarget == true ? "checkmark.circle.fill" : "exclamationmark.circle.fill"))
                .font(.system(size: 14, weight: .bold))
            if let feedback {
                Text("Runde \(feedback.round) · \(TrainingMath.pace(feedback.pace)) /km · \(feedback.verdict)")
            } else {
                Text("Vorgabe \(TrainingMath.pace(Double(target))) /km")
            }
        }
        .font(AppPalette.font(15, .bold))
        .monospacedDigit()
        .foregroundStyle(color)
        .padding(.top, 4)
        .animation(.premium(0.3), value: feedback)
    }

    private var lapsHero: some View {
        Button { controller.addPoolLap() } label: {
            VStack(spacing: 6) {
                PremiumLabel(text: "Bahnen · tippen für +1", color: AppPalette.textMuted, size: 12)
                Text("\(workout.poolLaps)")
                    .font(AppPalette.font(110, .ultraLight))
                    .monospacedDigit()
                    .foregroundStyle(AppPalette.textPrimary)
                    .rollingNumber(workout.poolLaps)
                Text(goal?.kind == .laps ? "Ziel \(goal?.laps ?? 0) · \(Int(workout.distanceKm * 1000)) m" : "\(Int(workout.distanceKm * 1000)) m")
                    .font(AppPalette.font(16, .bold))
                    .foregroundStyle(AppPalette.textSecondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 26)
            .background(color.opacity(0.08), in: RoundedRectangle(cornerRadius: AppPalette.radiusSheet, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusSheet, style: .continuous).strokeBorder(color.opacity(0.25), lineWidth: 1))
        }
        .buttonStyle(PlayfulPressStyle(scale: 0.98))
    }

    // MARK: Kacheln

    private struct Tile: Identifiable {
        let label: String
        let value: String
        let unit: String?
        var accent = false
        var id: String { label }
    }

    private var tileData: [Tile] {
        let time = Tile(label: "Zeit", value: TrainingMath.clock(active), unit: nil)
        let kcal = Tile(label: "Kalorien", value: "\(Int(calories.rounded()))", unit: "kcal")
        let avgPace = workout.distanceKm > 0.05 ? active / workout.distanceKm : nil
        var tiles: [Tile]
        switch type {
        case .laufen:
            tiles = [time, Tile(label: "Pace aktuell", value: TrainingMath.pace(controller.currentPace(now: now)), unit: "/km", accent: true),
                     Tile(label: "Ø Pace", value: TrainingMath.pace(avgPace), unit: "/km"), kcal]
            if workout.mode == .outdoor || workout.steps > 0 {
                tiles.append(Tile(label: "Höhe", value: "↑ \(Int(workout.elevationGain.rounded()))", unit: "m"))
                tiles.append(Tile(label: "Kadenz", value: workout.cadence.map(String.init) ?? "–", unit: "spm"))
            }
        case .rad:
            let speed = controller.currentSpeedMetersPerSecond(now: now).map { $0 * 3.6 }
            let avg = active > 0 ? workout.distanceKm / (active / 3600) : 0
            tiles = [time, Tile(label: "km/h aktuell", value: speed.map { TrainingMath.decimal($0, 1) } ?? "–", unit: "km/h", accent: true),
                     Tile(label: "Ø km/h", value: TrainingMath.decimal(avg, 1), unit: "km/h"), kcal]
            if workout.mode == .outdoor { tiles.append(Tile(label: "Höhe", value: "↑ \(Int(workout.elevationGain.rounded()))", unit: "m")) }
        case .gehen:
            tiles = [time, Tile(label: "Pace", value: TrainingMath.pace(controller.currentPace(now: now) ?? avgPace), unit: "/km", accent: true),
                     Tile(label: "Schritte", value: "\(workout.steps)", unit: nil), kcal]
        case .schwimmen:
            let per100 = workout.distanceKm > 0 ? active / (workout.distanceKm * 10) : nil
            tiles = [time, Tile(label: "Pace /100 m", value: TrainingMath.pace(per100.map { $0 * 10 }), unit: "/100 m")]
        case .hiit:
            let peak = roundPeak
            tiles = [time, Tile(label: "Spitze Runde", value: peak.map(String.init) ?? "–", unit: "bpm", accent: true), kcal,
                     Tile(label: "Ø Puls", value: averageBPM.map(String.init) ?? "–", unit: "bpm")]
        case .yoga:
            tiles = heroKind == .time ? [Tile(label: "Ø Puls", value: averageBPM.map(String.init) ?? "–", unit: "bpm")]
                : [time, Tile(label: "Ø Puls", value: averageBPM.map(String.init) ?? "–", unit: "bpm")]
        default:
            tiles = heroKind == .time ? [kcal, Tile(label: "Ø Puls", value: averageBPM.map(String.init) ?? "–", unit: "bpm")]
                : [time, kcal]
        }
        if heroKind == .time { tiles.removeAll { $0.label == "Zeit" } }
        return tiles
    }

    private var averageBPM: Int? {
        let beats = workout.heartRate.map(\.bpm)
        return beats.isEmpty ? nil : beats.reduce(0, +) / beats.count
    }

    /// HIIT: Pulsspitze der laufenden Runde.
    private var roundPeak: Int? {
        guard let goal, goal.kind == .intervals else { return nil }
        let cycle = Double(goal.workSeconds + goal.restSeconds)
        guard cycle > 0 else { return nil }
        let state = TrainingMath.intervalState(activeSeconds: active, work: goal.workSeconds, rest: goal.restSeconds, rounds: goal.rounds)
        let roundStart = now.addingTimeInterval(-(active - Double(state.round - 1) * cycle))
        return workout.heartRate.filter { $0.t >= roundStart }.map(\.bpm).max()
    }

    private var tiles: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible())], spacing: 12) {
            ForEach(tileData) { tile in
                TrainingStatTile(label: tile.label, value: tile.value, unit: tile.unit, color: tile.accent ? color : AppPalette.textPrimary)
            }
        }
    }

    // MARK: Letzter Kilometer

    private var lastSplitRow: AnyView? {
        guard type.measuresDistance, let split = workout.splits.last else { return nil }
        let km = Int((Double(split.index) * split.meters / 1000).rounded())
        let speed = type.usesPace ? TrainingMath.pace(split.pace) : "\(TrainingMath.decimal(split.meters / split.seconds * 3.6, 1)) km/h"
        let remaining = goal?.kind == .distance ? max(0, (goal?.distanceKm ?? 0) - workout.distanceKm) : nil
        return AnyView(
            HStack(spacing: 14) {
                Image(systemName: "flag").foregroundStyle(color)
                HStack(spacing: 0) {
                    Text("Km \(km) · \(speed)")
                        .font(AppPalette.font(17, .bold))
                        .foregroundStyle(AppPalette.textPrimary)
                    Text(split.avgBPM.map { " · Ø \($0) bpm" } ?? "")
                        .font(AppPalette.font(17))
                        .foregroundStyle(AppPalette.textSecondary)
                }
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                Spacer(minLength: 4)
                if let remaining, remaining > 0 {
                    Text("noch \(TrainingMath.decimal(remaining, 2)) km")
                        .font(AppPalette.font(14.5))
                        .foregroundStyle(AppPalette.textSecondary)
                }
            }
            .padding(.horizontal, 18)
            .frame(minHeight: 62)
            .background(Color.white.opacity(0.035), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(Color.white.opacity(0.07), lineWidth: 1))
        )
    }
}

/// Puls-Karte: schlagendes Herz, Zone, Ø/max, Zonenleiste, Pulslinie der letzten 5 Min.
private struct CardioHeartCard: View {
    let workout: ActiveWorkout
    let bpm: Int?
    let maxHeartRate: Double
    let now: Date

    var body: some View {
        let zone = bpm.flatMap { TrainingMath.zoneIndex(bpm: Double($0), maxHeartRate: maxHeartRate) }
        let beats = workout.heartRate.map(\.bpm)
        let average = beats.isEmpty ? nil : beats.reduce(0, +) / beats.count
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .center, spacing: 14) {
                HeartBeatIcon(bpm: bpm, size: 28)
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(bpm.map(String.init) ?? "–")
                        .font(AppPalette.font(58, .light))
                        .monospacedDigit()
                        .foregroundStyle(AppPalette.textPrimary)
                        .rollingNumber(bpm)
                    Text("bpm")
                        .font(AppPalette.font(17, .bold))
                        .foregroundStyle(AppPalette.textSecondary)
                }
                Spacer(minLength: 4)
                VStack(alignment: .trailing, spacing: 4) {
                    if let zone {
                        Text("Zone \(zone + 1) · \(TrainingStyle.zoneNames[zone])")
                            .font(AppPalette.font(17, .bold))
                            .foregroundStyle(TrainingStyle.zoneColors[zone])
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    }
                    if let average {
                        Text("Ø \(average) · max \(beats.max() ?? 0)")
                            .font(AppPalette.font(14.5))
                            .foregroundStyle(AppPalette.textSecondary)
                    }
                }
            }
            ZoneBar(bpm: bpm, maxHeartRate: maxHeartRate)
            HeartRateLine(points: workout.heartRate, window: 5 * 60, now: now)
                .frame(height: 70)
        }
        .padding(20)
        .background(AppPalette.accentRed.opacity(0.05), in: RoundedRectangle(cornerRadius: AppPalette.radiusSheet, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusSheet, style: .continuous).strokeBorder(AppPalette.accentRed.opacity(0.18), lineWidth: 1))
    }
}

// MARK: - ② Puls & Zonen

private struct CardioHeartPage: View {
    @ObservedObject var controller: ActiveWorkoutController
    let workout: ActiveWorkout
    let now: Date

    var body: some View {
        let bpm = controller.heartRate.currentBPM(now: now)
        let maxHR = controller.maxHeartRate
        let zone = bpm.flatMap { TrainingMath.zoneIndex(bpm: Double($0), maxHeartRate: maxHR) }
        let durations = TrainingMath.zoneDurations(workout.heartRate, maxHeartRate: maxHR)
        let longest = max(durations.max() ?? 1, 1)
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(spacing: 6) {
                    HeartBeatIcon(bpm: bpm, size: 34)
                    Text(bpm.map(String.init) ?? "–")
                        .font(AppPalette.font(130, .ultraLight))
                        .monospacedDigit()
                        .foregroundStyle(TrainingStyle.zoneColor(zone))
                        .rollingNumber(bpm)
                    Text(zone.map { "Zone \($0 + 1) · \(TrainingStyle.zoneNames[$0])" } ?? "bpm")
                        .font(AppPalette.font(18, .bold))
                        .foregroundStyle(AppPalette.textSecondary)
                }
                .frame(maxWidth: .infinity)
                ZoneBar(bpm: bpm, maxHeartRate: maxHR)
                VStack(alignment: .leading, spacing: 12) {
                    PremiumLabel(text: "Zeit je Zone", color: AppPalette.textMuted, size: 12)
                    ForEach(0..<5, id: \.self) { index in
                        HStack(spacing: 12) {
                            Text("Z\(index + 1)")
                                .font(AppPalette.font(14, .bold))
                                .foregroundStyle(TrainingStyle.zoneColors[index])
                                .frame(width: 30, alignment: .leading)
                            GeometryReader { proxy in
                                Capsule()
                                    .fill(TrainingStyle.zoneColors[index])
                                    .frame(width: max(6, proxy.size.width * CGFloat(durations[index] / longest)))
                                    .animation(.premium(0.8), value: durations[index])
                            }
                            .frame(height: 12)
                            Text(TrainingMath.clock(durations[index]))
                                .font(AppPalette.font(14, .semibold))
                                .monospacedDigit()
                                .foregroundStyle(AppPalette.textSecondary)
                                .frame(width: 56, alignment: .trailing)
                        }
                    }
                }
                .padding(18)
                .background(Color.white.opacity(0.035), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
                VStack(alignment: .leading, spacing: 12) {
                    PremiumLabel(text: "Pulsverlauf", color: AppPalette.textMuted, size: 12)
                    HeartRateLine(points: workout.heartRate, now: now)
                        .frame(height: 130)
                }
                .padding(18)
                .background(Color.white.opacity(0.035), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
            }
            .padding(.horizontal, 16)
            .padding(.top, 18)
            .padding(.bottom, 16)
        }
        .scrollIndicators(.hidden)
    }
}

// MARK: - ③ Karte

private struct CardioMapPage: View {
    @ObservedObject var controller: ActiveWorkoutController
    let workout: ActiveWorkout

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if workout.mode == .outdoor {
                    ZStack(alignment: .bottomLeading) {
                        RouteCanvas(route: workout.route, maxHeartRate: controller.maxHeartRate, showPosition: true)
                        if workout.route.count < 2 {
                            Text("Die Route erscheint, sobald du dich bewegst.")
                                .font(AppPalette.font(14))
                                .foregroundStyle(AppPalette.textMuted)
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                        }
                        TrainingStatusPill(text: controller.location.label, icon: "location.circle",
                                           color: controller.location.status == .ready ? AppPalette.fillSuccess : AppPalette.gold)
                            .padding(14)
                    }
                    .frame(height: 340)
                    .background(Color.white.opacity(0.03), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
                    .clipShape(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
                } else {
                    Text(workout.mode == .treadmill ? "Laufband – Distanz und Kadenz kommen als Schätzung aus dem Schrittzähler." : "Drinnen gibt es keine Route.")
                        .font(AppPalette.font(15))
                        .foregroundStyle(AppPalette.textMuted)
                        .padding(.vertical, 20)
                }
                splitsList
            }
            .padding(.horizontal, 16)
            .padding(.top, 18)
            .padding(.bottom, 16)
        }
        .scrollIndicators(.hidden)
    }

    @ViewBuilder
    private var splitsList: some View {
        if !workout.splits.isEmpty {
            let fastest = workout.splits.min { $0.pace < $1.pace }?.index
            VStack(alignment: .leading, spacing: 10) {
                PremiumLabel(text: workout.type == .rad ? "5-km-Splits" : "Splits", color: AppPalette.textMuted, size: 12)
                ForEach(workout.splits) { split in
                    HStack {
                        Text("\(Int((Double(split.index) * split.meters / 1000).rounded()))")
                            .font(AppPalette.font(15, .bold))
                            .foregroundStyle(AppPalette.textMuted)
                            .frame(width: 34, alignment: .leading)
                        Text(workout.type.usesPace ? TrainingMath.pace(split.pace) : "\(TrainingMath.decimal(split.meters / split.seconds * 3.6, 1)) km/h")
                            .font(AppPalette.font(17, .bold))
                            .monospacedDigit()
                            .foregroundStyle(split.index == fastest ? workout.type.color : AppPalette.textPrimary)
                        Spacer()
                        if let bpm = split.avgBPM {
                            Text("\(bpm) bpm").font(AppPalette.font(14.5)).foregroundStyle(AppPalette.accentRed.opacity(0.85))
                        }
                    }
                    .frame(minHeight: 40)
                }
            }
            .padding(18)
            .background(Color.white.opacity(0.035), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
        } else if workout.type.measuresDistance {
            Text("Splits erscheinen nach dem ersten \(workout.type == .rad ? "5-km-Abschnitt" : "Kilometer").")
                .font(AppPalette.font(14))
                .foregroundStyle(AppPalette.textMuted)
        }
    }
}
