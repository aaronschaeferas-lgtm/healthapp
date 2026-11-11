import SwiftUI

// Nachtgold · Bausteine des Tabs „Tag“ (bundle.js `TgDayDial`, `TgSteps`, `TgCheck`, `TgStepList`, `TgDayDone`):
// Tagesring, Schritte auf einer Linie (offen ist nur einer), Haken-Zeilen, Ringe „Heute geschafft“.

// MARK: - Tagesring

/// 270° vom Aufstehen bis ins Bett: Striche bis jetzt im Ton ihrer Tageszeit, Termine als Punkte (vergangen gefüllt,
/// der nächste golden umrandet, Training kupfern), in der Mitte die eine Zeit. Nach dem Wecker voll in Mond mit Sternen.
struct NGDayDial: View {
    let flow: NGDayFlow

    private var night: Bool { flow.phase == .night }

    var body: some View {
        let hero = flow.hero
        let tone = flow.phase.tone
        let morningEdge = flow.ringPosition(flow.morningEnd)
        let eveningEdge = flow.ringPosition(flow.eveningFrom)
        let nextID = flow.timed.first { $0.end > flow.now }?.id
        let points = flow.timed.map { event -> NGDialPoint in
            var state = NGDialPoint.State.upcoming
            if event.end <= flow.now {
                state = .past
            } else if event.id == nextID {
                state = .next
            }
            var dot = NGDialPoint(at: flow.ringPosition(event.start), state: state)
            if event.kind == .training { dot.tone = .copper }
            return dot
        }
        let labels = [
            NGDialLabel(at: -0.075, text: PremiumFormat.time(flow.wake), radius: 112, style: .past),
            NGDialLabel(at: 1.075, text: PremiumFormat.time(flow.bed), radius: 112, style: .past)
        ]
        var tickTone: ((Double) -> Color)? = { position in
            if position < morningEdge { return NGColor.dawn }
            if position < eveningEdge { return NGColor.gold }
            return NGColor.moon
        }
        if night { tickTone = { _ in NGColor.moon } }
        var accessibility = "\(hero.label) \(hero.value)"
        if let sub = hero.sub { accessibility += ", \(sub)" }
        accessibility += ". \(flow.timed.count) Termine heute."
        return NGTabDial(
            fill: night ? 1 : flow.ringPosition(flow.now), tone: tone, tickTone: tickTone, markTone: tone, showsMark: !night,
            points: points, labels: labels, label: hero.label, labelTone: tone, value: hero.value, unit: nil,
            numberSize: hero.value.count >= 5 ? 76 : 96, sub: hero.sub, subTone: hero.subTone, size: 280, instant: false,
            accessibilityText: accessibility, onPress: nil
        )
        .overlay {
            if night { NGDayStars() }
        }
        .id(flow.phase.rawValue)
    }
}

/// Sterne über dem Ring nach dem Wecker; leuchten nacheinander auf.
private struct NGDayStars: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false

    private static let stars: [(x: CGFloat, y: CGFloat, r: CGFloat)] = [
        (x: 0.30, y: 0.22, r: 2), (x: 0.44, y: 0.14, r: 1.4), (x: 0.58, y: 0.20, r: 2.2),
        (x: 0.70, y: 0.30, r: 1.4), (x: 0.36, y: 0.34, r: 1.2), (x: 0.64, y: 0.12, r: 1.6)
    ]

    var body: some View {
        GeometryReader { proxy in
            ForEach(Array(Self.stars.enumerated()), id: \.offset) { item in
                Circle()
                    .fill(NGColor.moonLight)
                    .frame(width: item.element.r * 2, height: item.element.r * 2)
                    .shadow(color: NGColor.moonLight.opacity(0.8), radius: 3)
                    .position(x: proxy.size.width * item.element.x, y: proxy.size.height * item.element.y)
                    .opacity(shown ? 1 : 0)
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.6).delay(0.9 + Double(item.offset) * 0.18), value: shown)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear { shown = true }
    }
}

/// Kapsel unter dem Ring (Anlass, Wetter).
struct NGDayPill<Leading: View>: View {
    let text: String
    @ViewBuilder var leading: () -> Leading

    var body: some View {
        HStack(spacing: 6) {
            leading()
            Text(text)
                .ngFont(.callout)
                .lineLimit(1)
        }
        .foregroundStyle(NGColor.ink)
        .padding(.horizontal, 14)
        .frame(height: 34)
        .background(Capsule(style: .continuous).fill(NGColor.scrimPill))
    }
}

extension NGDayPill where Leading == EmptyView {
    init(text: String) {
        self.init(text: text) { EmptyView() }
    }
}

// MARK: - Schritte

struct NGDayStep: Identifiable {
    enum State { case open, done, skipped }

    let id: String
    var title: String
    var sub: String?
    var meta: String?
    var metaTone: NGTone?
    var tag: String?
    var icon: NGIconName?
    var state: State = .open
    /// Kupfern (Training).
    var tone: NGTone?
    var body: AnyView
}

/// Schritte auf einer Linie: offen ist der Schritt, der dran ist (`current`), außer man öffnet selbst einen anderen.
struct NGDaySteps: View {
    let steps: [NGDayStep]
    let current: String?
    let phaseTone: NGTone

    @State private var picked: String?
    @State private var lastCurrent: String?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var focus: String? {
        guard let picked else { return current }
        return picked == "-" ? nil : picked
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(steps.enumerated()), id: \.element.id) { index, step in
                row(step, index: index, isLast: index == steps.count - 1)
            }
        }
        .onChange(of: current) { _, value in
            if value != lastCurrent {
                lastCurrent = value
                withAnimation(reduceMotion ? nil : NGMotion.luxe(0.52)) { picked = nil }
            }
        }
        .onAppear { lastCurrent = current }
    }

    private func row(_ step: NGDayStep, index: Int, isLast: Bool) -> some View {
        let open = step.id == focus
        let isCurrent = step.id == current
        return HStack(alignment: .top, spacing: 12) {
            VStack(spacing: 0) {
                node(step, index: index, isCurrent: isCurrent)
                if !isLast {
                    Rectangle()
                        .fill(step.state == .done ? NGColor.jade : NGColor.hairlineStrong)
                        .frame(width: 2)
                        .frame(maxHeight: .infinity)
                        .animation(reduceMotion ? nil : NGMotion.luxe(0.7), value: step.state == .done)
                }
            }
            .frame(width: 28)
            VStack(alignment: .leading, spacing: 10) {
                Button {
                    Feedback.ng(.veryLight)
                    withAnimation(reduceMotion ? nil : NGMotion.luxe(0.52)) {
                        if open {
                            picked = "-"
                        } else {
                            picked = step.id == current ? nil : step.id
                        }
                    }
                } label: {
                    head(step)
                }
                .buttonStyle(.ngRow)
                .accessibilityAddTraits(isCurrent ? [.isSelected] : [])
                .accessibilityHint(open ? "Zuklappen" : "Aufklappen")
                if open {
                    step.body
                        .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
            .padding(.bottom, isLast ? 0 : 14)
        }
    }

    private func head(_ step: NGDayStep) -> some View {
        HStack(alignment: .center, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(step.title)
                    .font(Font(NGFont.uiFont(size: 16, weight: 600, tabular: false)))
                    .foregroundStyle(step.state == .done ? NGColor.inkSoft : NGColor.ink)
                    .lineLimit(2)
                if let sub = step.sub {
                    Text(sub)
                        .ngFont(.meta)
                        .foregroundStyle(NGColor.inkMuted)
                        .lineLimit(2)
                }
            }
            Spacer(minLength: 6)
            if let tag = step.tag {
                Text(tag)
                    .ngFont(.callout)
                    .foregroundStyle(NGColor.jadeLight)
                    .padding(.horizontal, 10)
                    .frame(height: 26)
                    .background(Capsule(style: .continuous).fill(NGColor.jade.opacity(0.16)))
            }
            if let meta = step.meta {
                Text(meta)
                    .ngFont(.meta)
                    .monospacedDigit()
                    .foregroundStyle(step.metaTone?.light ?? NGColor.inkMuted)
            }
        }
        .frame(minHeight: 28)
        .contentShape(Rectangle())
    }

    @ViewBuilder
    private func node(_ step: NGDayStep, index: Int, isCurrent: Bool) -> some View {
        let tone = step.tone ?? phaseTone
        ZStack {
            switch step.state {
            case .done:
                Circle().fill(NGColor.jade)
                NGIcon(name: .check, size: 13, strokeWidth: 2.8)
                    .foregroundStyle(NGColor.onGold)
            case .skipped:
                Circle().strokeBorder(NGColor.copper, style: StrokeStyle(lineWidth: 1.6, dash: [3, 2.5]))
                markContent(step, index: index)
                    .foregroundStyle(NGColor.copperLight)
            case .open:
                Circle().fill(isCurrent ? tone.color.opacity(0.18) : NGColor.fillSoft)
                Circle().strokeBorder(isCurrent ? tone.light : NGColor.hairlineStrong, lineWidth: 1.6)
                markContent(step, index: index)
                    .foregroundStyle(isCurrent ? tone.light : NGColor.inkSoft)
            }
        }
        .frame(width: 26, height: 26)
        .padding(.top, 1)
        .animation(NGMotion.luxe(0.42), value: step.state == .done)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func markContent(_ step: NGDayStep, index: Int) -> some View {
        if let icon = step.icon {
            NGIcon(name: icon, size: 13, strokeWidth: 2.2)
        } else {
            Text("\(index + 1)")
                .font(NGFont.fixed(12, weight: 600))
        }
    }
}

// MARK: - Haken

/// Haken-Zeile: Kreis (erledigt in Jade mit Haken), Text, Begründung (ergänzt mit Blitz).
struct NGDayCheckRow: View {
    let item: NGDayCheck
    let done: Bool
    var soon = false
    var right: AnyView?
    let onToggle: (Bool) -> Void

    var body: some View {
        HStack(spacing: 12) {
            Button {
                Feedback.ng(done ? .veryLight : .snap)
                onToggle(!done)
            } label: {
                HStack(spacing: 12) {
                    ZStack {
                        Circle()
                            .strokeBorder(done ? NGColor.jade : (soon ? NGColor.copperLight : NGColor.hairlineStrong), lineWidth: 1.6)
                        if done {
                            Circle().fill(NGColor.jade)
                            NGIcon(name: .check, size: 12, strokeWidth: 2.8)
                                .foregroundStyle(NGColor.onGold)
                                .transition(.scale(scale: 0.5).combined(with: .opacity))
                        }
                    }
                    .frame(width: 22, height: 22)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.text)
                            .ngFont(.body)
                            .foregroundStyle(done ? NGColor.inkMuted : NGColor.ink)
                            .strikethrough(done, color: NGColor.inkMuted)
                            .lineLimit(2)
                        if let why = item.why {
                            HStack(spacing: 4) {
                                if item.auto {
                                    NGIcon(name: .bolt, size: 11, strokeWidth: 2.2)
                                }
                                Text(why)
                                    .lineLimit(1)
                            }
                            .ngFont(.meta)
                            .foregroundStyle(soon ? NGColor.copperLight : (item.auto ? NGColor.goldLight.opacity(0.85) : NGColor.inkMuted))
                        }
                    }
                    Spacer(minLength: 4)
                }
                .padding(.vertical, 8)
                .frame(minHeight: NGLayout.hitTarget)
                .contentShape(Rectangle())
                .animation(NGMotion.luxe(0.38), value: done)
            }
            .buttonStyle(.ngRow)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(done ? [.isSelected] : [])
            .accessibilityHint(done ? "Als offen markieren" : "Abhaken")
            if let right { right }
        }
    }
}

/// Liste eines Schritts: offene oben, erledigte rutschen nach unten; „Weiter, Rest später“.
struct NGDayStepList: View {
    let items: [NGDayCheck]
    let isDone: (String) -> Bool
    let onToggle: (String, Bool) -> Void
    var skipLabel = "Weiter, Rest später"
    var onSkip: (() -> Void)?

    var body: some View {
        let open = items.filter { !isDone($0.id) }
        let done = items.filter { isDone($0.id) }
        VStack(alignment: .leading, spacing: 0) {
            ForEach(open + done) { item in
                NGDayCheckRow(item: item, done: isDone(item.id)) { value in
                    withAnimation(NGMotion.luxe(0.42)) { onToggle(item.id, value) }
                }
            }
            if items.isEmpty {
                Text("Nichts auf der Liste. In den Routinen legst du sie an.")
                    .ngFont(.meta)
                    .foregroundStyle(NGColor.inkMuted)
                    .padding(.vertical, 6)
            }
            if let onSkip, !open.isEmpty {
                NGTextButton(skipLabel, role: .quiet, action: onSkip)
                    .padding(.top, 4)
            }
        }
    }
}

// MARK: - Heute geschafft

/// Drei Ringe: Termine, Training, Aufgaben; jeder füllt sich in Jade, wenn es etwas gab.
struct NGDayDoneRings: View {
    let items: [(count: Int, label: String)]

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var ready = false

    var body: some View {
        HStack(spacing: 10) {
            ForEach(Array(items.enumerated()), id: \.offset) { item in
                VStack(spacing: 6) {
                    ZStack {
                        Circle().stroke(NGColor.fillStrong, lineWidth: 3)
                        Circle()
                            .trim(from: 0, to: ready && item.element.count > 0 ? 1 : 0)
                            .stroke(NGColor.jade, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                            .animation(reduceMotion ? nil : NGMotion.luxe(1.1).delay(Double(item.offset) * 0.12), value: ready)
                        Text("\(item.element.count)")
                            .font(NGFont.fixed(17, weight: 600))
                            .foregroundStyle(item.element.count > 0 ? NGColor.ink : NGColor.inkMuted)
                    }
                    .frame(width: 48, height: 48)
                    Text(item.element.label)
                        .ngFont(.meta)
                        .foregroundStyle(NGColor.inkSoft)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .combine)
            }
        }
        .onAppear { ready = true }
    }
}

/// Weicher Knopf im Schritt („Erledigt“, „Auf Sa“, „Tag abschließen“).
struct NGDaySoftButton: View {
    let title: String
    var icon: NGIconName?
    var wide = false
    let action: () -> Void

    var body: some View {
        Button {
            Feedback.ng(.snap)
            action()
        } label: {
            HStack(spacing: 6) {
                if let icon { NGIcon(name: icon, size: 15, strokeWidth: 2.4) }
                Text(title)
                    .ngFont(.callout)
                    .lineLimit(1)
            }
            .foregroundStyle(NGColor.ink)
            .padding(.horizontal, 14)
            .frame(maxWidth: wide ? .infinity : nil)
            .frame(height: 36)
            .background(Capsule(style: .continuous).fill(NGColor.fill))
            .frame(minHeight: NGLayout.hitTarget)
            .contentShape(Capsule())
        }
        .buttonStyle(.ngCard)
    }
}
