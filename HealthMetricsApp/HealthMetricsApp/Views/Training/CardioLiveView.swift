import SwiftUI

/// Vela · Cardio-Live (OLED-Schwarz): Kopf mit Titel und Status (GPS, Puls), drei seitlich wischbare Seiten –
/// Übersicht (Hauptwert sehr groß, Puls mit Zonenleiste, Werte), Puls & Zonen, Karte – mit Runde, Pause und
/// "Beenden nur per Halten" unten, Sperre gegen versehentliche Berührungen und dem Kilometer-Hinweis von oben.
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
        ZStack(alignment: .top) {
            VelaColor.bgLive.ignoresSafeArea()
            VStack(spacing: 0) {
                topBar(workout)
                    .padding(.horizontal, VelaLayout.margin)
                    .padding(.top, VelaSpace.s2)
                if controller.heartRateLost || controller.restoredNotice {
                    noticeRow
                        .padding(.horizontal, VelaLayout.margin)
                        .padding(.top, VelaSpace.s2)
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
                    .padding(.bottom, VelaSpace.s2)
            }
            if workout.isPaused { pausedOverlay(workout) }
            if let split = controller.splitToast { splitToast(split, workout: workout) }
            if controller.locked { LockedOverlay { controller.locked = false } }
        }
        .sheet(isPresented: $showingHeartRate) { HeartRateConnectSheet(monitor: heartRate) }
        .animation(VelaMotion.standard, value: workout.isPaused)
        .animation(VelaMotion.standard, value: controller.locked)
    }

    // MARK: Kopf

    private func topBar(_ workout: ActiveWorkout) -> some View {
        HStack(alignment: .center, spacing: VelaSpace.s3) {
            VelaIconButton(icon: .chevronLeft, label: "Minimieren") { controller.minimize() }
                .rotationEffect(.degrees(-90))
            VStack(alignment: .leading, spacing: 2) {
                Text([workout.title, workout.modeLabel].compactMap { $0 }.joined(separator: " · "))
                    .font(VelaFont.titleS)
                    .foregroundStyle(VelaColor.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                TimelineView(.periodic(from: .now, by: 2)) { context in
                    statusLine(workout, now: context.date)
                }
            }
            Spacer(minLength: VelaSpace.s1)
            HStack(spacing: 5) {
                ForEach(0..<3, id: \.self) { index in
                    Capsule()
                        .fill(page == index ? VelaColor.textPrimary : VelaColor.dataNeutral)
                        .frame(width: page == index ? 16 : 6, height: 6)
                }
            }
            .animation(VelaMotion.standard, value: page)
            .accessibilityHidden(true)
            VelaIconButton(icon: .lock, label: "Sperren") {
                controller.locked = true
                Feedback.play(.tick)
            }
        }
    }

    /// "● GPS · ±4 m · Puls 142": Punkt in Tide, wenn alles da ist, sonst Ember.
    private func statusLine(_ workout: ActiveWorkout, now: Date) -> some View {
        let bpm = heartRate.currentBPM(now: now)
        var parts: [String] = []
        if workout.mode == .outdoor { parts.append(controller.location.label) }
        parts.append(bpm != nil ? "Puls verbunden" : (controller.heartRateLost ? "Puls getrennt" : "ohne Puls"))
        let good = bpm != nil && (workout.mode != .outdoor || controller.location.status == .ready)
        return HStack(spacing: VelaSpace.s2) {
            Circle()
                .fill(good ? VelaColor.accentRecovery : VelaColor.accentStrain)
                .frame(width: 6, height: 6)
            Text(parts.joined(separator: " · "))
                .font(VelaFont.labelRegular)
                .foregroundStyle(VelaColor.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
    }

    private var noticeRow: some View {
        HStack(spacing: 8) {
            if controller.heartRateLost {
                TrainingStatusPill(text: "Puls getrennt – verbinde neu …", color: VelaColor.stateLowText, dot: VelaColor.stateLowText) { showingHeartRate = true }
            }
            if controller.restoredNotice {
                TrainingStatusPill(text: "Training wiederhergestellt", icon: "arrow.counterclockwise", color: VelaColor.stateHighText) {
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

    /// Runde (bzw. Bahn) · Pause (Chalk, groß) · Halten zum Beenden – jeweils mit Beschriftung darunter.
    private func controls(_ workout: ActiveWorkout) -> some View {
        HStack(alignment: .top, spacing: 0) {
            Group {
                if workout.type == .schwimmen {
                    roundButton(icon: "plus", label: "Bahn") { controller.addPoolLap() }
                } else {
                    roundButton(icon: "flag", label: "Runde") { controller.lap() }
                }
            }
            .frame(maxWidth: .infinity)
            VStack(spacing: VelaSpace.s2) {
                VelaIconButton(icon: workout.isPaused ? .play : .pause, label: workout.isPaused ? "Fortsetzen" : "Pause",
                               kind: .primary, size: .hero) {
                    if workout.isPaused { controller.resume() } else { controller.pause() }
                }
                Text(workout.isPaused ? "Weiter" : "Pause")
                    .font(VelaFont.labelRegular)
                    .foregroundStyle(VelaColor.textSecondary)
                    .accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity)
            VStack(spacing: VelaSpace.s2) {
                HoldToEndButton(size: 64) { endTapped(workout) }
                Text("Halten")
                    .font(VelaFont.labelRegular)
                    .foregroundStyle(VelaColor.textSecondary)
                    .accessibilityHidden(true)
            }
            .padding(.top, 8)
            .frame(maxWidth: .infinity)
        }
        .padding(.top, VelaSpace.s3)
    }

    private func roundButton(icon: String, label: String, action: @escaping () -> Void) -> some View {
        VStack(spacing: VelaSpace.s2) {
            Button(action: action) {
                Image(systemName: icon)
                    .font(.title3)
                    .foregroundStyle(VelaColor.textPrimary)
                    .frame(width: 64, height: 64)
                    .background(VelaColor.bgSurface, in: Circle())
                    .overlay(Circle().strokeBorder(VelaColor.borderDefault, lineWidth: 1))
                    .contentShape(Circle())
            }
            .buttonStyle(VelaPlainPressStyle())
            .accessibilityLabel(label)
            Text(label)
                .font(VelaFont.labelRegular)
                .foregroundStyle(VelaColor.textSecondary)
                .accessibilityHidden(true)
        }
        .padding(.top, 8)
    }

    private func endTapped(_ workout: ActiveWorkout) {
        controller.finish()
    }

    // MARK: Pause, Kilometer-Hinweis

    private func pausedOverlay(_ workout: ActiveWorkout) -> some View {
        ZStack {
            VelaColor.bgLive.opacity(0.88).ignoresSafeArea()
            VStack(spacing: VelaSpace.s6) {
                Text(workout.isAutoPaused ? "Auto-Pause" : "Pausiert")
                    .font(VelaFont.titleL)
                    .foregroundStyle(VelaColor.textPrimary)
                TimelineView(.periodic(from: workout.startedAt, by: 1)) { context in
                    Text(TrainingMath.clock(workout.activeTime(at: context.date)))
                        .font(VelaFont.displayM)
                        .monospacedDigit()
                        .foregroundStyle(VelaColor.textSecondary)
                }
                HStack(alignment: .top, spacing: VelaSpace.s8) {
                    VStack(spacing: VelaSpace.s2) {
                        VelaIconButton(icon: .play, label: "Fortsetzen", kind: .primary, size: .hero) { controller.resume() }
                        Text("Fortsetzen")
                            .font(VelaFont.labelRegular)
                            .foregroundStyle(VelaColor.textSecondary)
                            .accessibilityHidden(true)
                    }
                    VStack(spacing: VelaSpace.s2) {
                        HoldToEndButton(size: 80) { controller.finish() }
                        Text("Halten zum Beenden")
                            .font(VelaFont.labelRegular)
                            .foregroundStyle(VelaColor.textSecondary)
                            .accessibilityHidden(true)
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
        return HStack(spacing: VelaSpace.s3) {
            Image(systemName: "flag").foregroundStyle(VelaColor.textSecondary)
            Text(text)
                .font(VelaFont.titleM)
                .monospacedDigit()
                .foregroundStyle(VelaColor.textPrimary)
        }
        .padding(.horizontal, VelaSpace.s5)
        .frame(height: 56)
        .background(VelaColor.bgOverlay, in: Capsule())
        .overlay(Capsule().strokeBorder(VelaColor.borderDefault, lineWidth: 1))
        .padding(.top, VelaSpace.s2)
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
            VelaColor.bgLive.opacity(0.4).ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture {}
            VStack {
                Spacer()
                ZStack {
                    Circle().fill(VelaColor.bgRaised)
                    Circle()
                        .trim(from: 0, to: progress)
                        .stroke(VelaColor.textPrimary, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    VelaIcon(name: .lock, size: 24)
                        .foregroundStyle(VelaColor.textPrimary)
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
                    .font(VelaFont.label)
                    .foregroundStyle(VelaColor.textSecondary)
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
    private var goal: CardioGoal? { workout.prefs?.goal }
    private var active: TimeInterval { workout.activeTime(at: now) }
    private var bpm: Int? { controller.heartRate.currentBPM(now: now) }
    private var calories: Double {
        TrainingMath.calories(workout.heartRate, weightKg: controller.weightKg ?? 75, age: Double(controller.profile.age ?? 30), sex: controller.profile.biologicalSex)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: VelaSpace.s6) {
                hero
                Rectangle().fill(VelaColor.borderSubtle).frame(height: 1)
                CardioHeartBlock(workout: workout, bpm: bpm, maxHeartRate: controller.maxHeartRate, now: now)
                tiles
                if let row = lastSplitRow { row }
            }
            .padding(.horizontal, VelaLayout.margin)
            .padding(.top, VelaSpace.s5)
            .padding(.bottom, VelaSpace.s4)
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
                      target: goal?.kind == .distance ? "Ziel \(TrainingMath.decimal(goal?.distanceKm ?? 0, 1)) km" : nil,
                      progress: goal?.kind == .distance ? workout.distanceKm / max(goal?.distanceKm ?? 1, 0.1) : nil)
            if let strides = workout.prefs?.strides, goal?.kind == .distance {
                stridesNote(strides, done: stridePhase == .done)
            }
        case .strides:
            stridesHero
        case .time:
            let target = goal?.kind == .time ? Double((goal?.minutes ?? 0) * 60) : nil
            heroValue(label: "Zeit", value: TrainingMath.clock(active), unit: nil,
                      target: target.map { "Ziel \(Int($0 / 60)) min" }, progress: target.map { active / max($0, 1) })
        case .zone:
            zoneHero
        case .intervals:
            intervalHero
        case .laps:
            lapsHero
        }
    }

    /// Großer Live-Wert (112 pt, ultraleicht).
    private func bigValue(_ value: String, unit: String?, color: Color = VelaColor.textPrimary) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: VelaSpace.s2) {
            Text(value)
                .font(VelaFont.displayLive)
                .monospacedDigit()
                .foregroundStyle(color)
                .rollingNumber(value)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
            if let unit {
                Text(unit)
                    .font(VelaFont.titleM)
                    .foregroundStyle(VelaColor.textSecondary)
            }
        }
    }

    /// Schmale Fortschrittsleiste (Chalk auf leer).
    private func progressBar(_ progress: Double) -> some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(VelaColor.bgPressed)
                Capsule()
                    .fill(VelaColor.textPrimary)
                    .frame(width: proxy.size.width * CGFloat(min(max(progress, 0), 1)))
                    .animation(VelaMotion.standard(VelaMotion.slow), value: progress)
            }
        }
        .frame(height: 4)
        .accessibilityHidden(true)
    }

    /// Segmente (Runden, Steigerungen): erledigt Chalk, aktuelles Ember bzw. Tide, Rest leer.
    private func segments(count: Int, finished: Int, current: Int?, currentColor: Color) -> some View {
        HStack(spacing: VelaSpace.s1) {
            ForEach(0..<max(count, 1), id: \.self) { index in
                Capsule()
                    .fill(index < finished ? VelaColor.textPrimary : (index + 1 == current ? currentColor : VelaColor.bgPressed))
                    .frame(height: 4)
            }
        }
        .accessibilityHidden(true)
    }

    private func heroValue(label: String, value: String, unit: String?, target: String?, progress: Double?) -> some View {
        VStack(alignment: .leading, spacing: VelaSpace.s2) {
            HStack {
                Text(label)
                    .font(VelaFont.bodyL)
                    .foregroundStyle(VelaColor.textSecondary)
                Spacer()
                if let target {
                    Text(target)
                        .font(VelaFont.bodyM)
                        .monospacedDigit()
                        .foregroundStyle(VelaColor.textSecondary)
                }
            }
            bigValue(value, unit: unit)
            if let progress { progressBar(progress) }
        }
    }

    private var zoneHero: some View {
        let zone = goal?.zone ?? 2
        let maxHR = controller.maxHeartRate
        let lower = TrainingMath.zoneLower(zone - 1, maxHeartRate: maxHR)
        let upper = zone == 5 ? Int(maxHR) : TrainingMath.zoneLower(zone, maxHeartRate: maxHR) - 1
        let inBand = bpm.map { $0 >= lower && $0 <= upper } ?? false
        let hint: String
        if inBand {
            hint = "✓ Im Zielbereich"
        } else if let bpm {
            hint = bpm < lower ? "↑ Etwas schneller" : "↓ Etwas ruhiger"
        } else {
            hint = "Warte auf Puls …"
        }
        return VStack(alignment: .leading, spacing: VelaSpace.s2) {
            Text("Puls · Ziel Zone \(zone)")
                .font(VelaFont.bodyL)
                .foregroundStyle(VelaColor.textSecondary)
            bigValue(bpm.map(String.init) ?? "– –", unit: "bpm")
            HStack(spacing: VelaSpace.s2) {
                Text(hint)
                    .font(VelaFont.titleS)
                    .foregroundStyle(inBand ? VelaColor.stateHighText : (bpm == nil ? VelaColor.textTertiary : VelaColor.stateLowText))
                Text("\(lower)–\(upper)")
                    .font(VelaFont.bodyL)
                    .monospacedDigit()
                    .foregroundStyle(VelaColor.textSecondary)
            }
        }
    }

    private var intervalHero: some View {
        let goal = self.goal ?? CardioGoal()
        let state = TrainingMath.intervalState(activeSeconds: active, work: goal.workSeconds, rest: goal.restSeconds, rounds: goal.rounds)
        // Teil 20: Ziel-Intervalle heißen "Schnell"/"Trab", dazu die Rückmeldung der letzten Wiederholung.
        let isGoal = workout.goal != nil
        let phaseColor = state.isWork ? VelaColor.accentStrain : VelaColor.accentRecovery
        let phaseName = state.isWork ? (isGoal ? "Schnell" : "Belastung") : (isGoal ? "Trab" : "Pause")
        let headline = state.finished ? "Geschafft" : (state.isWork ? "▲ " : "▼ ") + "Runde \(state.round) von \(state.rounds) · " + phaseName
        return VStack(alignment: .leading, spacing: VelaSpace.s3) {
            HStack(alignment: .firstTextBaseline) {
                Text(headline)
                    .font(VelaFont.titleS)
                    .foregroundStyle(state.finished ? VelaColor.textPrimary : phaseColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: VelaSpace.s2)
                if !state.finished {
                    Text(state.isWork ? "danach \(TrainingMath.clock(Double(goal.restSeconds))) \(isGoal ? "Trab" : "Pause")" : "dann schnell")
                        .font(VelaFont.labelRegular)
                        .monospacedDigit()
                        .foregroundStyle(VelaColor.textSecondary)
                        .lineLimit(1)
                }
            }
            segments(count: state.rounds, finished: state.round - (state.finished ? 0 : 1),
                     current: state.finished ? nil : state.round, currentColor: phaseColor)
            bigValue(state.finished ? TrainingMath.clock(active) : TrainingMath.clock(Double(state.remaining)), unit: nil)
                .padding(.top, VelaSpace.s3)
            if let target = workout.prefs?.targetPace {
                repFeedbackLine(target: target)
            }
        }
    }

    /// Steigerungen live: "Steigerung 2/4 · 0:14", danach "Locker · 0:45"; davor der Vorlauf.
    private var stridesHero: some View {
        let strides = workout.prefs?.strides ?? CardioStrides()
        let phase = stridePhase ?? .leadIn(remaining: 0)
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
            phaseColor = VelaColor.accentRecovery
            finished = 0
        case .stride(let number, let rest):
            label = "▲ Steigerung \(number)/\(strides.count)"
            hint = "Zügig, ca. 85–90 % – aufrecht, kurze schnelle Schritte, kein Sprint."
            remaining = rest
            phaseColor = VelaColor.accentStrain
            finished = number - 1
            current = number
        case .easy(let next, let rest):
            label = "▼ Locker · dann \(next)/\(strides.count)"
            hint = "Ganz locker traben, Arme ausschütteln."
            remaining = rest
            phaseColor = VelaColor.accentRecovery
            finished = next - 1
        case .done:
            label = "Steigerungen geschafft"
            hint = "Locker auslaufen."
            remaining = 0
            phaseColor = VelaColor.textPrimary
            finished = strides.count
        }
        return VStack(alignment: .leading, spacing: VelaSpace.s3) {
            HStack(alignment: .firstTextBaseline) {
                Text(label)
                    .font(VelaFont.titleS)
                    .foregroundStyle(phaseColor)
                Spacer()
                Text("\(TrainingMath.decimal(workout.distanceKm, 2)) km")
                    .font(VelaFont.bodyM)
                    .monospacedDigit()
                    .foregroundStyle(VelaColor.textSecondary)
            }
            segments(count: strides.count, finished: finished, current: current, currentColor: phaseColor)
            bigValue(TrainingMath.clock(Double(remaining)), unit: nil)
                .padding(.top, VelaSpace.s3)
            Text(hint)
                .font(VelaFont.bodyL)
                .foregroundStyle(VelaColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// Unter der Distanz: "Danach 4 × 20 s Steigerungen" bzw. erledigt.
    private func stridesNote(_ strides: CardioStrides, done: Bool) -> some View {
        Text(done ? "✓ \(strides.text) geschafft" : "Danach \(strides.text)")
            .font(VelaFont.bodyM)
            .foregroundStyle(done ? VelaColor.stateHighText : VelaColor.textSecondary)
    }

    /// "Runde 3 · 5:12 /km · passt" (Vorgabe 5:15): ✓ Tide, sonst Ember.
    private func repFeedbackLine(target: Int) -> some View {
        let feedback = controller.repFeedback
        let color = feedback.map { $0.onTarget ? VelaColor.stateHighText : VelaColor.stateLowText } ?? VelaColor.textSecondary
        let text: String
        if let feedback {
            text = (feedback.onTarget ? "✓ " : "! ") + "Runde \(feedback.round) · \(TrainingMath.pace(feedback.pace)) /km · \(feedback.verdict)"
        } else {
            text = "Vorgabe \(TrainingMath.pace(Double(target))) /km"
        }
        return Text(text)
            .font(VelaFont.bodyL)
            .monospacedDigit()
            .foregroundStyle(color)
            .animation(VelaMotion.standard, value: feedback)
    }

    private var lapsHero: some View {
        Button { controller.addPoolLap() } label: {
            VStack(spacing: VelaSpace.s2) {
                Text("Bahnen · tippen für +1")
                    .font(VelaFont.bodyM)
                    .foregroundStyle(VelaColor.textSecondary)
                Text("\(workout.poolLaps)")
                    .font(VelaFont.displayLive)
                    .monospacedDigit()
                    .foregroundStyle(VelaColor.textPrimary)
                    .rollingNumber(workout.poolLaps)
                Text(goal?.kind == .laps ? "Ziel \(goal?.laps ?? 0) · \(Int(workout.distanceKm * 1000)) m" : "\(Int(workout.distanceKm * 1000)) m")
                    .font(VelaFont.bodyL)
                    .monospacedDigit()
                    .foregroundStyle(VelaColor.textSecondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, VelaSpace.s6)
            .background(VelaColor.bgSurface, in: RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous).strokeBorder(VelaColor.borderDefault, lineWidth: 1))
        }
        .buttonStyle(VelaPlainPressStyle())
    }

    // MARK: Werte

    private struct Tile: Identifiable {
        let label: String
        let value: String
        let unit: String?
        var id: String { label }
    }

    private var tileData: [Tile] {
        let time = Tile(label: "Gesamtzeit", value: TrainingMath.clock(active), unit: nil)
        let kcal = Tile(label: "Kalorien", value: "\(Int(calories.rounded()))", unit: "kcal")
        let distance = Tile(label: "Distanz", value: TrainingMath.decimal(workout.distanceKm, 2), unit: "km")
        let avgPace = workout.distanceKm > 0.05 ? active / workout.distanceKm : nil
        var tiles: [Tile]
        switch type {
        case .laufen:
            tiles = [time, Tile(label: "Pace aktuell", value: TrainingMath.pace(controller.currentPace(now: now)), unit: "/km"),
                     Tile(label: "Ø Pace", value: TrainingMath.pace(avgPace), unit: "/km"), kcal]
            if workout.mode == .outdoor || workout.steps > 0 {
                tiles.append(Tile(label: "Höhe", value: "↑ \(Int(workout.elevationGain.rounded()))", unit: "m"))
                tiles.append(Tile(label: "Kadenz", value: workout.cadence.map(String.init) ?? "–", unit: "spm"))
            }
        case .rad:
            let speed = controller.currentSpeedMetersPerSecond(now: now).map { $0 * 3.6 }
            let avg = active > 0 ? workout.distanceKm / (active / 3600) : 0
            tiles = [time, Tile(label: "km/h aktuell", value: speed.map { TrainingMath.decimal($0, 1) } ?? "–", unit: "km/h"),
                     Tile(label: "Ø km/h", value: TrainingMath.decimal(avg, 1), unit: "km/h"), kcal]
            if workout.mode == .outdoor { tiles.append(Tile(label: "Höhe", value: "↑ \(Int(workout.elevationGain.rounded()))", unit: "m")) }
        case .gehen:
            tiles = [time, Tile(label: "Pace", value: TrainingMath.pace(controller.currentPace(now: now) ?? avgPace), unit: "/km"),
                     Tile(label: "Schritte", value: "\(workout.steps)", unit: nil), kcal]
        case .schwimmen:
            let per100 = workout.distanceKm > 0 ? active / (workout.distanceKm * 10) : nil
            tiles = [time, Tile(label: "Pace /100 m", value: TrainingMath.pace(per100.map { $0 * 10 }), unit: "/100 m")]
        case .hiit:
            let peak = roundPeak
            tiles = [time, Tile(label: "Spitze Runde", value: peak.map(String.init) ?? "–", unit: "bpm"), kcal,
                     Tile(label: "Ø Puls", value: averageBPM.map(String.init) ?? "–", unit: "bpm")]
        case .yoga:
            tiles = heroKind == .time ? [Tile(label: "Ø Puls", value: averageBPM.map(String.init) ?? "–", unit: "bpm")]
                : [time, Tile(label: "Ø Puls", value: averageBPM.map(String.init) ?? "–", unit: "bpm")]
        default:
            tiles = heroKind == .time ? [kcal, Tile(label: "Ø Puls", value: averageBPM.map(String.init) ?? "–", unit: "bpm")]
                : [time, kcal]
        }
        if heroKind == .time { tiles.removeAll { $0.label == "Gesamtzeit" } }
        // Bei Zeit-, Zonen- und Intervall-Hauptwert gehört die Distanz in die Werte.
        if type.measuresDistance && heroKind != .distance && heroKind != .laps {
            tiles.insert(distance, at: min(1, tiles.count))
        }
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
        LazyVGrid(columns: [GridItem(.flexible(), spacing: VelaSpace.s4), GridItem(.flexible())], alignment: .leading, spacing: VelaSpace.s4) {
            ForEach(tileData) { tile in
                TrainingStatTile(label: tile.label, value: tile.value, unit: tile.unit)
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
            HStack(spacing: VelaSpace.s3) {
                Text("Km \(km) · \(speed)" + (split.avgBPM.map { " · Ø \($0) bpm" } ?? ""))
                    .font(VelaFont.bodyL)
                    .monospacedDigit()
                    .foregroundStyle(VelaColor.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: VelaSpace.s1)
                if let remaining, remaining > 0 {
                    Text("noch \(TrainingMath.decimal(remaining, 2)) km")
                        .font(VelaFont.bodyM)
                        .monospacedDigit()
                        .foregroundStyle(VelaColor.textSecondary)
                }
            }
            .padding(.horizontal, VelaSpace.s4)
            .frame(minHeight: 56)
            .velaSurface()
        )
    }
}

/// Puls: schlagendes Herz, Wert groß, Zone rechts in Zonenfarbe, Zonenleiste mit Bereich, Ø/max und Pulslinie (5 min).
private struct CardioHeartBlock: View {
    let workout: ActiveWorkout
    let bpm: Int?
    let maxHeartRate: Double
    let now: Date

    var body: some View {
        let zone = bpm.flatMap { TrainingMath.zoneIndex(bpm: Double($0), maxHeartRate: maxHeartRate) }
        let beats = workout.heartRate.map(\.bpm)
        let average = beats.isEmpty ? nil : beats.reduce(0, +) / beats.count
        VStack(alignment: .leading, spacing: VelaSpace.s4) {
            HStack(alignment: .firstTextBaseline, spacing: VelaSpace.s3) {
                HeartBeatIcon(bpm: bpm, size: 22)
                HStack(alignment: .firstTextBaseline, spacing: VelaSpace.s2) {
                    Text(bpm.map(String.init) ?? "– –")
                        .font(VelaFont.displayL)
                        .monospacedDigit()
                        .foregroundStyle(VelaColor.textPrimary)
                        .rollingNumber(bpm)
                    Text("bpm")
                        .font(VelaFont.titleM)
                        .foregroundStyle(VelaColor.textSecondary)
                }
                Spacer(minLength: VelaSpace.s1)
                if let zone {
                    Text("Zone \(zone + 1) · \(TrainingStyle.zoneNames[zone])")
                        .font(VelaFont.titleS)
                        .foregroundStyle(TrainingStyle.zoneColors[zone])
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
            }
            .accessibilityElement(children: .combine)
            ZoneBar(bpm: bpm, maxHeartRate: maxHeartRate, showsLabels: true)
            if let average {
                Text("Ø \(average) · max \(beats.max() ?? 0) bpm")
                    .font(VelaFont.labelRegular)
                    .monospacedDigit()
                    .foregroundStyle(VelaColor.textSecondary)
            }
            HeartRateLine(points: workout.heartRate, window: 5 * 60, now: now)
                .frame(height: 56)
        }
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
            VStack(alignment: .leading, spacing: VelaSpace.s6) {
                VStack(alignment: .leading, spacing: VelaSpace.s2) {
                    HStack(spacing: VelaSpace.s2) {
                        HeartBeatIcon(bpm: bpm, size: 22)
                        Text("Puls")
                            .font(VelaFont.bodyL)
                            .foregroundStyle(VelaColor.textSecondary)
                    }
                    HStack(alignment: .firstTextBaseline, spacing: VelaSpace.s2) {
                        Text(bpm.map(String.init) ?? "– –")
                            .font(VelaFont.displayLive)
                            .monospacedDigit()
                            .foregroundStyle(VelaColor.textPrimary)
                            .rollingNumber(bpm)
                        Text("bpm")
                            .font(VelaFont.titleM)
                            .foregroundStyle(VelaColor.textSecondary)
                    }
                    Text(zone.map { "Zone \($0 + 1) · \(TrainingStyle.zoneNames[$0])" } ?? "Keine Zone")
                        .font(VelaFont.titleS)
                        .foregroundStyle(TrainingStyle.zoneColor(zone))
                }
                ZoneBar(bpm: bpm, maxHeartRate: maxHR, showsLabels: true)
                VStack(alignment: .leading, spacing: VelaSpace.s2) {
                    VelaSectionTitle(title: "Zeit je Zone")
                    VStack(spacing: VelaSpace.s3) {
                        ForEach(0..<5, id: \.self) { index in
                            HStack(spacing: VelaSpace.s3) {
                                Text("Z\(index + 1)")
                                    .font(VelaFont.label)
                                    .foregroundStyle(VelaColor.textSecondary)
                                    .frame(width: 28, alignment: .leading)
                                GeometryReader { proxy in
                                    Capsule()
                                        .fill(TrainingStyle.zoneColors[index])
                                        .frame(width: max(6, proxy.size.width * CGFloat(durations[index] / longest)))
                                        .animation(VelaMotion.standard(VelaMotion.slow), value: durations[index])
                                }
                                .frame(height: 8)
                                Text(TrainingMath.clock(durations[index]))
                                    .font(VelaFont.labelRegular)
                                    .monospacedDigit()
                                    .foregroundStyle(VelaColor.textSecondary)
                                    .frame(width: 56, alignment: .trailing)
                            }
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel("Zone \(index + 1), \(TrainingMath.clock(durations[index]))")
                        }
                    }
                    .padding(VelaSpace.s4)
                    .velaSurface()
                }
                VStack(alignment: .leading, spacing: VelaSpace.s2) {
                    VelaSectionTitle(title: "Pulsverlauf")
                    HeartRateLine(points: workout.heartRate, now: now)
                        .frame(height: 130)
                        .padding(VelaSpace.s4)
                        .velaSurface()
                }
            }
            .padding(.horizontal, VelaLayout.margin)
            .padding(.top, VelaSpace.s5)
            .padding(.bottom, VelaSpace.s4)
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
            VStack(alignment: .leading, spacing: VelaSpace.s5) {
                if workout.mode == .outdoor {
                    ZStack(alignment: .bottomLeading) {
                        RouteCanvas(route: workout.route, maxHeartRate: controller.maxHeartRate, showPosition: true)
                        if workout.route.count < 2 {
                            Text("Die Route erscheint, sobald du dich bewegst.")
                                .font(VelaFont.bodyM)
                                .foregroundStyle(VelaColor.textTertiary)
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                        }
                        TrainingStatusPill(text: controller.location.label, icon: "location",
                                           color: controller.location.status == .ready ? VelaColor.stateHighText : VelaColor.stateLowText)
                            .padding(VelaSpace.s3)
                    }
                    .frame(height: 340)
                    .background(VelaColor.bgSurface, in: RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous))
                    .clipShape(RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous))
                } else {
                    Text(workout.mode == .treadmill ? "Laufband – Distanz und Kadenz kommen als Schätzung aus dem Schrittzähler." : "Drinnen gibt es keine Route.")
                        .font(VelaFont.bodyM)
                        .foregroundStyle(VelaColor.textTertiary)
                        .padding(.vertical, VelaSpace.s5)
                }
                splitsList
            }
            .padding(.horizontal, VelaLayout.margin)
            .padding(.top, VelaSpace.s5)
            .padding(.bottom, VelaSpace.s4)
        }
        .scrollIndicators(.hidden)
    }

    @ViewBuilder
    private var splitsList: some View {
        if !workout.splits.isEmpty {
            let fastest = workout.splits.min { $0.pace < $1.pace }?.index
            VStack(alignment: .leading, spacing: VelaSpace.s2) {
                VelaSectionTitle(title: workout.type == .rad ? "5-km-Splits" : "Splits")
                VStack(spacing: 0) {
                    ForEach(Array(workout.splits.enumerated()), id: \.element.id) { index, split in
                        if index > 0 { VelaListDivider() }
                        HStack {
                            Text("\(Int((Double(split.index) * split.meters / 1000).rounded()))")
                                .font(VelaFont.labelRegular)
                                .foregroundStyle(VelaColor.textTertiary)
                                .frame(width: 34, alignment: .leading)
                            Text(workout.type.usesPace ? TrainingMath.pace(split.pace) : "\(TrainingMath.decimal(split.meters / split.seconds * 3.6, 1)) km/h")
                                .font(VelaFont.bodyL)
                                .monospacedDigit()
                                .foregroundStyle(VelaColor.textPrimary)
                            if split.index == fastest {
                                VelaBadge(.highlight("Schnellster"))
                            }
                            Spacer()
                            if let bpm = split.avgBPM {
                                Text("\(bpm) bpm")
                                    .font(VelaFont.labelRegular)
                                    .monospacedDigit()
                                    .foregroundStyle(VelaColor.textSecondary)
                            }
                        }
                        .padding(.horizontal, VelaSpace.s4)
                        .frame(minHeight: 48)
                    }
                }
                .velaSurface()
            }
        } else if workout.type.measuresDistance {
            Text("Splits erscheinen nach dem ersten \(workout.type == .rad ? "5-km-Abschnitt" : "Kilometer").")
                .font(VelaFont.bodyM)
                .foregroundStyle(VelaColor.textTertiary)
        }
    }
}
