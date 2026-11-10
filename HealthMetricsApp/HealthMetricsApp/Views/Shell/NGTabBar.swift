import SwiftUI

// Nachtgold-Funktionsebene unten (Komponenten `TabBar` und `LiveActivity` in bundle.js/bundle.css):
// • Tab-Leiste aus Liquid Glass, 64 pt hoch, 26 pt über dem unteren Rand. Eine Linse gleitet unter den aktiven Tab
//   (480 ms, ease-lens), dehnt sich dabei kurz (1,16 × 1,1) und hellt auf (`lens-lit`). Aktiver Tab `gold-light`,
//   sonst `ink`; goldener Punkt am Tab, wenn dort etwas Neues wartet (z. B. „Training erkannt“).
// • Live-Leiste aus Glas (62 pt) 98 pt über dem Rand, solange ein Training läuft und sein Fenster minimiert ist.

// MARK: - Tab-Leiste

struct NGTabBarItem: Identifiable {
    let tab: RootTab
    var hasDot = false
    var dotHint: String?

    var id: String { tab.rawValue }
}

struct NGTabBar: View {
    let items: [NGTabBarItem]
    let selection: RootTab
    let onSelect: (RootTab) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Linse kurz gedehnt und heller (220 ms nach dem Wechsel).
    @State private var squash = false
    @State private var squashToken = 0

    private let height: CGFloat = 64
    private let inset: CGFloat = NGSpace.xxs

    var body: some View {
        GeometryReader { proxy in
            let count = CGFloat(max(items.count, 1))
            let slot = (proxy.size.width - inset * 2) / count
            let index = CGFloat(items.firstIndex { $0.tab == selection } ?? 0)
            ZStack(alignment: .leading) {
                Capsule(style: .continuous)
                    .fill(squash ? NGColor.lensLit : NGColor.lens)
                    .frame(width: slot, height: height - inset * 2)
                    .scaleEffect(x: squash ? 1.16 : 1, y: squash ? 1.1 : 1)
                    .offset(x: inset + slot * index)
                    .animation(reduceMotion ? nil : NGMotion.lens(0.48), value: selection)
                    .animation(.easeOut(duration: 0.24), value: squash)
                    .accessibilityHidden(true)
                HStack(spacing: 0) {
                    ForEach(items) { item in
                        tabButton(item)
                            .frame(width: slot, height: height - inset * 2)
                    }
                }
                .padding(.horizontal, inset)
            }
            .frame(width: proxy.size.width, height: height)
        }
        .frame(height: height)
        .ngGlassCapsule()
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Hauptnavigation")
    }

    private func tabButton(_ item: NGTabBarItem) -> some View {
        let active = item.tab == selection
        return Button {
            if !active { pulseLens() }
            onSelect(item.tab)
        } label: {
            VStack(spacing: 3) {
                NGIcon(name: item.tab.ngIcon, size: 23, strokeWidth: 1.8)
                Text(item.tab.title)
                    .ngFont(.tabLabel)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .foregroundStyle(active ? NGColor.goldLight : NGColor.ink)
            .animation(.easeOut(duration: 0.22), value: active)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .overlay(alignment: .top) {
                if item.hasDot {
                    Circle()
                        .fill(NGColor.gold)
                        .frame(width: 7, height: 7)
                        .overlay(Circle().strokeBorder(NGColor.scrim, lineWidth: 2).padding(-2))
                        .offset(x: 12.5, y: 7)
                        .accessibilityHidden(true)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(NGTabPressStyle())
        .accessibilityLabel(item.tab.title)
        .accessibilityValue(item.hasDot ? (item.dotHint ?? "neu") : "")
        .accessibilityAddTraits(active ? .isSelected : [])
    }

    private func pulseLens() {
        guard !reduceMotion else { return }
        squashToken += 1
        let token = squashToken
        squash = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) {
            if token == squashToken { squash = false }
        }
    }
}

/// Icon sinkt beim Drücken auf 0,84 und federt zurück.
private struct NGTabPressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(reduceMotion ? 1 : (configuration.isPressed ? 0.9 : 1))
            .animation(reduceMotion ? nil : (configuration.isPressed ? NGMotion.pressDown : .timingCurve(0.32, 1.4, 0.5, 1, duration: 0.26)),
                       value: configuration.isPressed)
    }
}

// MARK: - Live-Leiste

/// Zeigt die Live-Leiste, solange ein Training läuft und sein Fenster minimiert ist. Wischt man sie weg, bleibt sie
/// für dieses Training ausgeblendet.
struct NGLiveBarHost: View {
    @ObservedObject var controller: ActiveWorkoutController
    @Binding var hiddenWorkoutID: UUID?

    var body: some View {
        if let workout = controller.workout, !controller.isPresented, hiddenWorkoutID != workout.id {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                NGLiveBar(
                    title: workout.title,
                    subtitle: subtitle(workout, now: context.date),
                    badge: badge(workout),
                    progress: progress(workout),
                    isPaused: workout.isPaused,
                    onOpen: { controller.open() },
                    onTogglePause: {
                        Feedback.ng(.light)
                        if workout.isPaused { controller.resume() } else { controller.pause() }
                    },
                    onDismiss: {
                        withAnimation(NGMotion.luxe(0.42)) { hiddenWorkoutID = workout.id }
                    }
                )
            }
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }

    private func subtitle(_ workout: ActiveWorkout, now: Date) -> String {
        let clock = TrainingMath.clock(workout.activeTime(at: now))
        if workout.isPaused { return "Pausiert · " + clock }
        if let last = workout.heartRate.last, now.timeIntervalSince(last.t) <= 15 {
            return clock + " · \(last.bpm) bpm"
        }
        return clock
    }

    /// Kraft: Übung von gesamt; Cardio: Kilometer.
    private func badge(_ workout: ActiveWorkout) -> String {
        if workout.isStrength {
            guard !workout.exercises.isEmpty else { return "" }
            return "\(min(workout.currentExercise + 1, workout.exercises.count))/\(workout.exercises.count)"
        }
        guard workout.distanceKm >= 0.1 else { return "" }
        return VelaFormat.decimal(workout.distanceKm, 1)
    }

    /// Kraft: Anteil der Übungen; Cardio: der laufende Kilometer.
    private func progress(_ workout: ActiveWorkout) -> Double {
        if workout.isStrength {
            guard !workout.exercises.isEmpty else { return 0 }
            return Double(workout.currentExercise) / Double(workout.exercises.count)
        }
        return workout.distanceKm - workout.distanceKm.rounded(.down)
    }
}

struct NGLiveBar: View {
    let title: String
    let subtitle: String
    var badge: String = ""
    var progress: Double = 0
    var isPaused = false
    let onOpen: () -> Void
    let onTogglePause: () -> Void
    var onDismiss: (() -> Void)?

    @State private var drag: CGFloat = 0

    var body: some View {
        HStack(spacing: NGSpace.s) {
            Button(action: onOpen) {
                HStack(spacing: NGSpace.s) {
                    ring
                    VStack(alignment: .leading, spacing: 1) {
                        Text(title)
                            .font(NGFont.fixed(15, weight: 600, tabular: false))
                            .foregroundStyle(NGColor.ink)
                            .lineLimit(1)
                        Text(subtitle)
                            .font(NGFont.fixed(NGFont.size(.meta), weight: 500))
                            .foregroundStyle(NGColor.inkSoft)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityLabel("\(title), \(subtitle)")
            .accessibilityHint("Öffnet das laufende Training")

            NGRoundButton(label: isPaused ? "Fortsetzen" : "Pausieren", icon: isPaused ? .play : .pause,
                          size: 44, iconSize: 16, action: onTogglePause)
        }
        .padding(.leading, 10)
        .padding(.trailing, NGSpace.xs)
        .frame(height: NGLayout.liveBarHeight)
        .ngGlassCapsule(interactive: true)
        .offset(y: max(drag, 0))
        .simultaneousGesture(
            DragGesture(minimumDistance: 14)
                .onChanged { drag = $0.translation.height }
                .onEnded { value in
                    if value.translation.height > 40, let onDismiss { onDismiss() }
                    withAnimation(NGMotion.spring()) { drag = 0 }
                }
        )
        .accessibilityElement(children: .contain)
        .accessibilityAction(named: "Ausblenden") { onDismiss?() }
    }

    private var ring: some View {
        ZStack {
            Circle()
                .stroke(NGColor.fillStrong, lineWidth: 3)
            Circle()
                .trim(from: 0, to: min(1, max(0, progress)))
                .stroke(NGColor.gold, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.linear(duration: 1), value: progress)
            Text(badge)
                .font(NGFont.fixed(11, weight: 700))
                .foregroundStyle(NGColor.ink)
                .minimumScaleFactor(0.7)
                .lineLimit(1)
                .padding(.horizontal, 5)
        }
        .padding(4)
        .frame(width: 42, height: 42)
        .accessibilityHidden(true)
    }
}

// MARK: - Im Studio angekommen

/// Hinweis über der Tab-Leiste, wenn die App am Studio-Ort ein Training vermutet: Vorlage laut Wochenplan starten
/// (die eine goldene Aktion) oder ein anderes Training wählen; nach unten wischen bzw. ✕ schließt.
struct NGStudioPromptBar: View {
    let prompt: LiveTrainingDetection.StudioPrompt
    let onStart: () -> Void
    let onOther: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: NGSpace.s) {
            HStack(alignment: .top, spacing: NGSpace.s) {
                NGIcon(name: .training, size: 18)
                    .foregroundStyle(NGColor.copperLight)
                    .frame(width: 36, height: 36)
                    .background(Circle().fill(NGColor.copper.opacity(0.26)))
                VStack(alignment: .leading, spacing: 2) {
                    Text("Im Studio angekommen")
                        .ngFont(.headline)
                        .foregroundStyle(NGColor.ink)
                    Text(subtitle)
                        .ngFont(.meta)
                        .foregroundStyle(NGColor.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Button(action: onDismiss) {
                    NGIcon(name: .close, size: 16, strokeWidth: 2.2)
                        .foregroundStyle(NGColor.inkSoft)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Schließen")
            }
            HStack(spacing: NGSpace.xs) {
                Button(action: onStart) {
                    Text(prompt.templateName.map { "\($0) starten" } ?? "Training starten")
                        .font(NGFont.fixed(16, weight: 600, tabular: false))
                        .foregroundStyle(NGColor.onGold)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, minHeight: 46)
                        .background(Capsule(style: .continuous).fill(NGColor.gold))
                }
                .buttonStyle(.ngPlay)
                Button(action: onOther) {
                    Text("Andere")
                        .font(NGFont.fixed(16, weight: 600, tabular: false))
                        .foregroundStyle(NGColor.ink)
                        .padding(.horizontal, NGSpace.xl)
                        .frame(minHeight: 46)
                        .background(Capsule(style: .continuous).fill(NGColor.fill))
                }
                .buttonStyle(.ngGlass)
            }
        }
        .padding(NGSpace.l)
        .ngGlass(in: RoundedRectangle(cornerRadius: 30, style: .continuous))
        .gesture(
            DragGesture(minimumDistance: 20).onEnded { value in
                if value.translation.height > 40 { onDismiss() }
            }
        )
        .accessibilityElement(children: .contain)
    }

    private var subtitle: String {
        if let name = prompt.templateName {
            return "Laut Wochenplan heute: \(name)" + (prompt.exerciseCount > 0 ? " · \(prompt.exerciseCount) Übungen" : "")
        }
        return "Training aufzeichnen? Puls und Sätze landen direkt im Verlauf."
    }
}
