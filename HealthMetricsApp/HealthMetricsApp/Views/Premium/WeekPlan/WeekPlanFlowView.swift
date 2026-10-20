import SwiftUI

/// Wochenplanung mit AyriAI (Teil 10) als Vollbild-Ebene: Kopf mit Schließen, Wortmarke
/// "AYRIAI · WOCHENPLANUNG" und 5 Fortschrittspunkten; die Schritte wechseln horizontal (380 ms).
/// Inhalte, die nicht passen, scrollen innerhalb des Schritts; die Haupttaste sitzt fest unten.
struct WeekPlanFlowView: View {
    @ObservedObject var model: WeekPlanFlowModel
    let onClose: () -> Void

    var body: some View {
        ZStack(alignment: .top) {
            background

            ZStack {
                switch model.step {
                case .analysis:
                    WeekPlanAnalysisStep(model: model).transition(Self.stepTransition)
                case .plan:
                    WeekPlanPlanStep(model: model).transition(Self.stepTransition)
                case .why:
                    WeekPlanWhyStep(model: model).transition(Self.stepTransition)
                case .adjust:
                    WeekPlanAdjustStep(model: model).transition(Self.stepTransition)
                case .done:
                    WeekPlanDoneStep(model: model, onClose: onClose).transition(Self.stepTransition)
                }
            }
            .padding(.top, 64)

            header
        }
        .onAppear { model.start() }
    }

    static let stepTransition = AnyTransition.asymmetric(
        insertion: .move(edge: .trailing).combined(with: .opacity),
        removal: .move(edge: .leading).combined(with: .opacity)
    )

    private var background: some View {
        ZStack {
            VelaColor.bgBase
        }
        .ignoresSafeArea()
    }

    private var header: some View {
        HStack(spacing: 12) {
            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.subheadline)
                    .foregroundStyle(VelaColor.textPrimary)
                    .frame(width: 40, height: 40)
                    .background(Color.white.opacity(0.07), in: Circle())
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(VelaPlainPressStyle())
            .accessibilityLabel("Schließen")

            VStack(spacing: 6) {
                AyriGradientLabel(text: "AyriAI · Wochenplanung", size: 10.5)
                HStack(spacing: 4) {
                    ForEach(WeekPlanFlowModel.Step.allCases, id: \.rawValue) { step in
                        let isActive = step == model.step
                        let isPast = step.rawValue < model.step.rawValue
                        Capsule()
                            .fill(isActive ? VelaColor.textPrimary : Color.white.opacity(isPast ? 0.45 : 0.18))
                            .frame(width: isActive ? 22 : 6, height: 6)
                    }
                }
                .animation(.timingCurve(0.22, 1, 0.36, 1, duration: 0.38), value: model.step)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Schritt \(model.step.rawValue + 1) von 5")
            }
            .frame(maxWidth: .infinity)

            Color.clear.frame(width: 44, height: 44)
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }
}

// MARK: - Gemeinsame Bausteine

/// Laufzeit eines Schritts in Sekunden (für die CSS-Keyframes der Vorlage). Läuft `runsFor` Sekunden
/// (`nil` = unbegrenzt) und hält danach an; mit "Bewegung reduzieren" sofort im Endzustand.
struct WeekPlanClock<Content: View>: View {
    let start: Date
    var runsFor: Double? = 6
    @ViewBuilder let content: (Double) -> Content

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var settled = false

    var body: some View {
        TimelineView(.animation(minimumInterval: nil, paused: settled || reduceMotion)) { context in
            content(reduceMotion ? 1000 : max(0, context.date.timeIntervalSince(start)))
        }
        .task(id: runsFor) {
            settled = false
            guard let runsFor else { return }
            let remaining = runsFor - Date().timeIntervalSince(start)
            if remaining > 0 { try? await Task.sleep(nanoseconds: UInt64(remaining * 1_000_000_000)) }
            guard !Task.isCancelled else { return }
            settled = true
        }
    }
}

/// Haupttaste unten (Vela-Primary, mit Ladezustand).
struct WeekPlanPrimaryButton: View {
    let title: String
    var icon: String? = "arrow.right"
    var busy = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .buttonStyle(VelaButtonStyle(.primary, isLoading: busy, fullWidth: true))
        .disabled(busy)
    }
}

/// Grundgerüst eines Schritts: scrollender Inhalt, Haupttaste fest unten.
struct WeekPlanStepScaffold<Content: View, Footer: View>: View {
    @ViewBuilder let content: () -> Content
    @ViewBuilder let footer: () -> Footer

    var body: some View {
        ScrollView {
            content()
                .padding(.horizontal, 20)
                .padding(.top, 24)
                .padding(.bottom, 24)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollIndicators(.hidden)
        .safeAreaInset(edge: .bottom) {
            footer()
                .padding(.horizontal, 20)
                .padding(.top, 10)
                .padding(.bottom, 12)
                .background(VelaColor.bgBase.ignoresSafeArea())
        }
    }
}

// MARK: - 1 · Analyse

struct WeekPlanAnalysisStep: View {
    @ObservedObject var model: WeekPlanFlowModel
    @State private var start = Date()

    /// Zeilen haken lokal im Abstand von ≈ 450–500 ms ab, Zeile 3 erst mit den Kalenderdaten.
    private static let rowAppear: [Double] = [0.9, 1.4, 1.9, 2.4, 2.9]
    private static let rowCheck: [Double] = [1.35, 1.85, 2.35, 2.85, 3.35]

    var body: some View {
        WeekPlanClock(start: start, runsFor: runsFor) { t in
            WeekPlanStepScaffold {
                VStack(spacing: 0) {
                    VStack(spacing: 22) {
                        orb(t)
                        VStack(spacing: 6) {
                            Text("Ich plane deine Woche.")
                                .font(VelaFont.titleM)
                                .foregroundStyle(VelaColor.textPrimary)
                                .tourIn(t, 0.4)
                            Text("KW \(model.weekNumber) · \(model.rangeText)")
                                .font(VelaFont.labelRegular)
                                .foregroundStyle(VelaColor.textSecondary)
                                .monospacedDigit()
                                .tourIn(t, 0.55)
                        }
                        .multilineTextAlignment(.center)
                    }
                    .padding(.top, 10)
                    .frame(maxWidth: .infinity)

                    VStack(spacing: 0) {
                        ForEach(Array(model.facts.enumerated()), id: \.offset) { index, fact in
                            row(index: index, fact: fact, t: t)
                        }
                    }
                    .padding(.top, 24)
                }
            } footer: {
                let appear = buttonAppear
                WeekPlanPrimaryButton(title: "Plan ansehen") { model.go(to: .plan) }
                    .tourIn(t, appear ?? 1000)
                    .allowsHitTesting(appear.map { t >= $0 } ?? false)
            }
        }
    }

    /// Zeitleiste läuft, bis der Plan da ist und alles ausgeblendet/eingeblendet ist.
    private var runsFor: Double? {
        guard let ready = model.planReadyAt else { return nil }
        return max(4.8, ready.timeIntervalSince(start) + 1.6)
    }

    private var calendarCheck: Double? {
        guard let ready = model.calendarReadyAt else { return nil }
        return max(Self.rowCheck[2], ready.timeIntervalSince(start) + 0.1)
    }

    private var planReady: Double? { model.planReadyAt.map { $0.timeIntervalSince(start) } }

    private var buttonAppear: Double? { planReady.map { max(3.7, $0 + 0.2) } }

    private func orb(_ t: Double) -> some View {
        // Scan-Ring läuft, bis die Antwort da ist, dann 0,6 s ausblenden.
        let fade = planReady.map { min(1, max(0, (t - max($0, 0.2)) / 0.6)) } ?? 0
        return ZStack {
            AuroraOrb(size: 104)
            Circle()
                .stroke(
                    AngularGradient(stops: [
                        .init(color: .clear, location: 0),
                        .init(color: .clear, location: 0.6),
                        .init(color: VelaColor.accentRecovery, location: 0.75),
                        .init(color: VelaColor.accentRecovery, location: 0.85),
                        .init(color: VelaColor.accentRecovery, location: 0.95),
                        .init(color: .white, location: 0.99),
                        .init(color: .clear, location: 1),
                    ], center: .center),
                    lineWidth: 2
                )
                .frame(width: 132, height: 132)
                .rotationEffect(.degrees(t.truncatingRemainder(dividingBy: 1.4) / 1.4 * 360))
                .opacity(1 - fade)
        }
        .frame(width: 132, height: 132)
        .tourPop(t, 0.1)
    }

    private func row(index: Int, fact: WeekPlanner.Fact, t: Double) -> some View {
        let check: Double? = index == 2 ? calendarCheck : Optional(Self.rowCheck[index])
        let detail = (index == 2 && model.calendarReadyAt == nil) ? "Termine werden gelesen …" : fact.detail
        return HStack(spacing: 14) {
            ZStack {
                if check.map({ t < $0 }) ?? true {
                    WeekPlanSpinner(t: t)
                        .opacity(check.map { max(0, 1 - (t - $0) / 0.2) } ?? 1)
                }
                Circle()
                    .fill(VelaColor.accentRecovery)
                    .overlay(
                        Image(systemName: "checkmark")
                            .font(.caption2)
                            .foregroundStyle(VelaColor.bgBase)
                    )
                    .tourPop(t, check ?? 1000)
            }
            .frame(width: 26, height: 26)

            VStack(alignment: .leading, spacing: 2) {
                Text(fact.title)
                    .font(VelaFont.bodyM)
                    .foregroundStyle(VelaColor.textPrimary)
                Text(detail)
                    .font(VelaFont.labelRegular)
                    .foregroundStyle(VelaColor.textSecondary)
                    .monospacedDigit()
            }
            Spacer(minLength: 0)
        }
        .frame(minHeight: 58)
        .tourIn(t, Self.rowAppear[min(index, 4)])
    }
}

/// Mini-Spinner (`.spin-s`): 22 pt, Ring weiß 12 %, oberes Viertel lila, 0,8 s je Umdrehung.
private struct WeekPlanSpinner: View {
    let t: Double

    var body: some View {
        ZStack {
            Circle().stroke(Color.white.opacity(0.12), lineWidth: 2)
            Circle()
                .trim(from: 0, to: 0.25)
                .stroke(VelaColor.accentRecovery, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                .rotationEffect(.degrees(-135 + t.truncatingRemainder(dividingBy: 0.8) / 0.8 * 360))
        }
        .frame(width: 22, height: 22)
    }
}

// MARK: - 5 · Fertig

struct WeekPlanDoneStep: View {
    @ObservedObject var model: WeekPlanFlowModel
    let onClose: () -> Void
    @State private var start = Date()

    private static let radius: CGFloat = 128

    var body: some View {
        WeekPlanClock(start: start, runsFor: nil) { t in
            WeekPlanStepScaffold {
                VStack(spacing: 18) {
                    ring(t)
                        .frame(height: 340)
                        .frame(maxWidth: .infinity)
                    VStack(spacing: 8) {
                        Text("Deine Woche steht.")
                            .font(VelaFont.titleM)
                            .foregroundStyle(VelaColor.textPrimary)
                            .tourIn(t, 2.7)
                        Text(summary)
                            .font(VelaFont.labelRegular)
                            .foregroundStyle(VelaColor.textSecondary)
                            .monospacedDigit()
                            .tourIn(t, 2.85)
                        if let next = model.plan?.nextSession() {
                            HStack(spacing: 8) {
                                Image(systemName: next.icon).font(.footnote)
                                Text("Nächste Einheit: \(WeekPlan.weekdayShort(next.date)) \(next.startText) · \(next.template)")
                                    .font(VelaFont.label)
                            }
                            .foregroundStyle(VelaColor.accentRecovery)
                            .padding(.horizontal, 14)
                            .frame(height: 36)
                            .background(VelaColor.accentRecovery.opacity(0.1), in: Capsule())
                            .overlay(Capsule().strokeBorder(VelaColor.accentRecovery.opacity(0.3), lineWidth: 1))
                            .padding(.top, 6)
                            .tourIn(t, 3.0)
                        }
                    }
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                }
            } footer: {
                WeekPlanPrimaryButton(title: "Zum Dashboard", icon: nil, action: onClose)
                    .tourIn(t, 3.2)
            }
        }
    }

    private var summary: String {
        guard let plan = model.plan else { return "" }
        var parts = ["\(plan.activeSessions.count) Einheiten", "\(PremiumFormat.duration(Double(plan.totalMinutes) * 60)) h"]
        if model.calendarEntryCount > 0 { parts.append("\(model.calendarEntryCount) Kalendereinträge") }
        return parts.joined(separator: " · ")
    }

    private func ring(_ t: Double) -> some View {
        let draw = TourMotion.ease(t, delay: 0.4, duration: 2.2)
        let days = model.plan?.days ?? []
        return ZStack {
            // Ripple: pulsiert ab 3,4 s alle 2,4 s nach außen.
            if t > 3.4 {
                let cycle = ((t - 3.4).truncatingRemainder(dividingBy: 2.4)) / 2.4
                let e = TourMotion.expoOut.solve(cycle)
                Circle()
                    .strokeBorder(VelaColor.accentRecovery.opacity(0.5), lineWidth: 1.5)
                    .frame(width: 150, height: 150)
                    .scaleEffect(1 + 1.2 * e)
                    .opacity(0.8 * (1 - e))
            }
            Circle()
                .trim(from: 0, to: draw)
                .stroke(
                    AngularGradient(colors: [VelaColor.accentRecovery, VelaColor.accentRecovery, VelaColor.accentRecovery, VelaColor.accentRecovery], center: .center),
                    style: StrokeStyle(lineWidth: 1.5, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .frame(width: Self.radius * 2, height: Self.radius * 2)

            AuroraOrb(size: 120)
                .tourPop(t, 0.2)

            ForEach(Array(days.enumerated()), id: \.offset) { index, day in
                let angle = (-90 + Double(index) * 360 / 7) * .pi / 180
                dayMarker(day)
                    .tourPop(t, 1.0 + Double(index) * 0.22)
                    .offset(x: Self.radius * CGFloat(cos(angle)), y: Self.radius * CGFloat(sin(angle)) + 7)
            }
        }
    }

    private func dayMarker(_ day: Date) -> some View {
        let session = model.plan?.sessions(on: day).first
        return VStack(spacing: 4) {
            ZStack {
                if let session {
                    Circle()
                        .fill(session.type.color)
                    Image(systemName: session.icon)
                        .font(.footnote)
                        .foregroundStyle(VelaColor.bgBase)
                } else {
                    Circle().fill(Color.white.opacity(0.18))
                }
            }
            .frame(width: 30, height: 30)
            Text(WeekPlan.weekdayShort(day))
                .font(VelaFont.micro)
                .foregroundStyle(VelaColor.textSecondary)
        }
        .frame(width: 44, height: 48)
    }
}
