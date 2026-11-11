import SwiftUI

// Zifferblatt und Bereichsbalken (bundle.js `TabDial`, `RecoveryDial`, `RangeIndicator`).
// TabDial: 270°-Skala aus 60 Strichen (jeder fünfte Hauptstrich), Bezel, Marke mit Schein, dazu Punkte auf dem
// Ring und Beschriftungen. Beim Öffnen leuchten die Striche nacheinander auf (je 17 ms), danach Marke und
// Punkte; später reagiert alles sofort. Grundlage für Erholung (Heute), Woche (Training), Kalorien (Ernährung)
// und Tag (Tag).

// MARK: - Punkte und Beschriftungen

struct NGDialPoint {
    enum State { case upcoming, done, missed, today, past, next }

    /// Lage auf dem Ring 0–1.
    var at: Double
    var state: State = .upcoming
    /// Ton (copper = Training, leaf = Mahlzeit).
    var tone: NGTone?
    /// Schlüssel-Einheit: goldener Punkt darüber.
    var isKey = false
}

struct NGDialLabel {
    enum Style { case normal, past, today }

    var at: Double
    var text: String
    /// Radius im 280er-Raster (innen 97, außen 152).
    var radius: CGFloat = 97
    var style: Style = .normal
    var fontSize: CGFloat = 11
}

// MARK: - TabDial

struct NGTabDial<Overlay: View>: View {
    /// Wie weit die Striche leuchten (0–1); die Marke steht hier.
    var fill: Double
    var tone: NGTone = .gold
    /// Ton je Strich (Lage 0–1), z. B. Tageszeiten im Tagesring.
    var tickTone: ((Double) -> Color)?
    var markTone: NGTone?
    var showsMark = true
    var points: [NGDialPoint] = []
    var labels: [NGDialLabel] = []
    /// Eyebrow über der Zahl.
    var label: String?
    var labelTone: NGTone?
    var value: String
    var unit: String?
    /// Zahlgröße im 280er-Raster.
    var numberSize: CGFloat = 112
    var sub: String?
    var subTone: NGTone?
    var size: CGFloat = 280
    /// Gleich fertig, ohne Aufbau.
    var instant = false
    var accessibilityText: String?
    var onPress: (() -> Void)?
    @ViewBuilder var overlay: () -> Overlay

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var ready = false
    @State private var settled = false
    @State private var bezelTurn = false

    private var scale: CGFloat { size / 280 }
    private var lit: Int { Int((min(1, max(0, fill)) * Double(NGDialSpec.ticks)).rounded()) }
    private var showReady: Bool { instant || reduceMotion || ready }
    private var showSettled: Bool { instant || reduceMotion || settled }

    var body: some View {
        Group {
            if let onPress {
                Button(action: onPress) { dial }
                    .buttonStyle(.ngCard)
            } else {
                dial
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText ?? defaultAccessibilityText)
        .accessibilityAddTraits(onPress == nil ? .isImage : .isButton)
        .task {
            guard !instant, !reduceMotion, !ready else { return }
            try? await Task.sleep(for: .milliseconds(120))
            ready = true
            try? await Task.sleep(for: .milliseconds(1780))
            settled = true
        }
    }

    private var defaultAccessibilityText: String {
        [label, value + (unit ?? ""), sub].compactMap { $0 }.joined(separator: ", ")
    }

    private var dial: some View {
        ZStack {
            bezel
            ticks
            ForEach(Array(labels.enumerated()), id: \.offset) { item in labelView(item.element) }
            ForEach(Array(points.enumerated()), id: \.offset) { item in pointView(item.element) }
            if showsMark { mark }
            overlay()
            center
        }
        .frame(width: size, height: size)
        .contentShape(Circle())
    }

    // Gepunkteter Bezel, dreht sich sehr langsam (140 s).
    private var bezel: some View {
        Circle()
            .stroke(Color(ngRed: 201, 164, 90, 0.42),
                    style: StrokeStyle(lineWidth: 1.6 * scale, lineCap: .round, dash: [0.6 * scale, 6.4 * scale]))
            .frame(width: 266 * scale, height: 266 * scale)
            .rotationEffect(.degrees(bezelTurn ? 360 : 0))
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.linear(duration: 140).repeatForever(autoreverses: false)) { bezelTurn = true }
            }
    }

    private var ticks: some View {
        ZStack {
            ForEach(0...NGDialSpec.ticks, id: \.self) { index in
                tick(index)
            }
        }
    }

    private func tick(_ index: Int) -> some View {
        let major = index % NGDialSpec.majorEvery == 0
        let height = (major ? 15 : 9) * scale
        let width = (major ? 2.8 : 1.9) * scale
        let angle = -135 + 270 * Double(index) / Double(NGDialSpec.ticks)
        let on = showReady && index <= lit && fill > 0
        let position = Double(index) / Double(NGDialSpec.ticks)
        let litColor = tickTone?(position) ?? tone.color
        let offColor = major ? NGColor.tickMajorOff : NGColor.tickOff
        let opacity = on ? 0.42 + 0.58 * Double(index) / Double(max(1, lit)) : 1
        let delay = showSettled ? 0 : 0.42 + Double(index) * NGMotion.staggerTick
        return RoundedRectangle(cornerRadius: 2, style: .continuous)
            .fill(on ? litColor : offColor)
            .opacity(opacity)
            .frame(width: width, height: height)
            .offset(y: -(118 * scale - height / 2))
            .rotationEffect(.degrees(angle))
            .animation(reduceMotion ? nil : .easeOut(duration: 0.52).delay(delay), value: on)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.52), value: fill)
    }

    private var mark: some View {
        let markAngle = -135 + 270 * min(1, max(0, fill))
        let markColor = markTone ?? tone
        let delay = showSettled ? 0 : 0.42 + Double(lit) * NGMotion.staggerTick
        return ZStack {
            NGHalo(color: markColor.color)
            Circle()
                .fill(markColor.light)
                .shadow(color: markColor.color, radius: 6)
        }
        .frame(width: 8, height: 8)
        .offset(y: -129 * scale)
        .rotationEffect(.degrees(markAngle))
        .opacity(showReady ? 1 : 0)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.4).delay(delay), value: showReady)
        .animation(reduceMotion ? nil : NGMotion.luxe(NGMotion.fill), value: fill)
    }

    private func labelView(_ item: NGDialLabel) -> some View {
        let radians = (-135 + 270 * item.at) * .pi / 180
        let radius = item.radius * scale
        let color: Color
        switch item.style {
        case .normal: color = NGColor.inkMuted
        case .past: color = NGColor.inkSoft
        case .today: color = NGColor.goldLight
        }
        return Text(item.text)
            .font(NGFont.fixed(item.fontSize, weight: 600))
            .foregroundStyle(color)
            .lineLimit(1)
            .fixedSize()
            .offset(x: radius * CGFloat(sin(radians)), y: -radius * CGFloat(cos(radians)))
    }

    private func pointView(_ point: NGDialPoint) -> some View {
        let angle = -135 + 270 * min(1, max(0, point.at))
        let big = point.state == .today
        let dotSize: CGFloat = big ? 14 : 12
        let delay = showSettled ? 0 : 0.42 + point.at * Double(NGDialSpec.ticks) * NGMotion.staggerTick
        return NGDialPointView(point: point, size: dotSize)
            .offset(y: -133 * scale)
            .rotationEffect(.degrees(angle))
            .opacity(showReady ? 1 : 0)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.5).delay(delay), value: showReady)
    }

    private var center: some View {
        VStack(spacing: 2) {
            if let label {
                NGEyebrow(label, tone: labelTone ?? tone)
            }
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                Text(value)
                    .font(NGFont.fixed((numberSize * scale).rounded(), weight: 200))
                    .tracking(-0.055 * numberSize * scale)
                    .foregroundStyle(NGColor.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                if let unit {
                    Text(unit)
                        .font(NGFont.fixed((numberSize * scale * 0.34).rounded(), weight: 300))
                        .foregroundStyle(NGColor.inkSoft)
                        .padding(.leading, numberSize * scale * 0.06)
                }
            }
            if let sub {
                Text(sub)
                    .ngFont(.callout)
                    .foregroundStyle(subTone?.light ?? NGColor.inkSoft)
                    .lineLimit(1)
            }
        }
        .shadow(color: Color(ngRed: 0, 0, 0, 0.35), radius: 15, y: 2)
        .frame(maxWidth: size * 0.72)
    }
}

extension NGTabDial where Overlay == EmptyView {
    init(fill: Double, tone: NGTone = .gold, tickTone: ((Double) -> Color)? = nil, markTone: NGTone? = nil,
         showsMark: Bool = true, points: [NGDialPoint] = [], labels: [NGDialLabel] = [], label: String? = nil,
         labelTone: NGTone? = nil, value: String, unit: String? = nil, numberSize: CGFloat = 112, sub: String? = nil,
         subTone: NGTone? = nil, size: CGFloat = 280, instant: Bool = false, accessibilityText: String? = nil,
         onPress: (() -> Void)? = nil) {
        self.init(fill: fill, tone: tone, tickTone: tickTone, markTone: markTone, showsMark: showsMark, points: points,
                  labels: labels, label: label, labelTone: labelTone, value: value, unit: unit, numberSize: numberSize,
                  sub: sub, subTone: subTone, size: size, instant: instant, accessibilityText: accessibilityText,
                  onPress: onPress, overlay: { EmptyView() })
    }
}

/// Ein Punkt auf dem Ring (12 pt, heute 14 pt).
private struct NGDialPointView: View {
    let point: NGDialPoint
    let size: CGFloat

    var body: some View {
        ZStack {
            Circle().fill(fillColor)
            if point.state == .missed {
                Circle().strokeBorder(NGColor.inkMuted, style: StrokeStyle(lineWidth: 2, dash: [2, 2]))
            } else {
                Circle().strokeBorder(borderColor, lineWidth: 2)
            }
            if point.isKey {
                Circle()
                    .fill(NGColor.goldLight)
                    .frame(width: 4, height: 4)
                    .offset(y: -size / 2 - 5)
            }
        }
        .frame(width: size, height: size)
        .background {
            if ringGlow {
                Circle().fill(NGColor.gold.opacity(0.22)).padding(-3)
            }
        }
        .shadow(color: glowColor, radius: 5)
    }

    private var ringGlow: Bool { point.state == .today || point.state == .next }

    private var fillColor: Color {
        if point.tone == .leaf { return NGColor.leafLight }
        switch point.state {
        case .done: return NGColor.copper
        case .missed: return .clear
        case .past: return point.tone == .copper ? NGColor.copper : NGColor.inkSoft
        case .upcoming, .today, .next: return NGColor.ground
        }
    }

    private var borderColor: Color {
        if point.tone == .leaf { return NGColor.leafLight }
        switch point.state {
        case .done: return NGColor.copperLight
        case .today, .next: return NGColor.goldLight
        case .past: return point.tone == .copper ? NGColor.copper : NGColor.inkSoft
        case .missed: return NGColor.inkMuted
        case .upcoming: return point.tone == .copper ? NGColor.copperLight : NGColor.ink.opacity(0.55)
        }
    }

    private var glowColor: Color {
        if point.tone == .leaf { return NGColor.leaf.opacity(0.55) }
        return point.state == .done ? NGColor.copper.opacity(0.6) : .clear
    }
}

// MARK: - Bereichsbalken

/// Wo ein Wert im persönlichen Normalbereich liegt: dunkle Rille als Skala, helle Spur als Normalbereich, Punkt
/// als Wert. Außerhalb wird der Punkt `alert` und pulsiert; das Wort steht immer daneben (Aufrufer).
struct NGRangeIndicator: View {
    enum Size { case small, large }

    var value: Double
    var low: Double
    var high: Double
    var scaleMin: Double
    var scaleMax: Double
    var size: Size = .small
    /// Grenzwerte unter dem Balken (nur `.large`).
    var lowLabel: String?
    var highLabel: String?
    /// Versatz beim Eintritt (in Listen 70 ms je Zeile).
    var delay: Double = 0
    /// Außerhalb des Bereichs als auffällig zeigen (`alert`). Aus für Abweichungen in die gute Richtung.
    var alerts = true
    var accessibilityText: String?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false

    private var isOut: Bool { alerts && (value < low || value > high) }

    var body: some View {
        let groove: CGFloat = size == .large ? 8 : 6
        let dot: CGFloat = size == .large ? 14 : 10
        let visible = shown || reduceMotion
        VStack(spacing: 7) {
            GeometryReader { proxy in
                let width = proxy.size.width
                let span = Swift.max(0.0001, scaleMax - scaleMin)
                let lowX = width * CGFloat((low - scaleMin) / span)
                let highX = width * CGFloat((high - scaleMin) / span)
                let clamped = Swift.min(scaleMax, Swift.max(scaleMin, value))
                let valueX = width * CGFloat((clamped - scaleMin) / span)
                let midX = (lowX + highX) / 2
                ZStack(alignment: .leading) {
                    Capsule(style: .continuous)
                        .fill(NGColor.rangeGroove)
                        .overlay(Capsule(style: .continuous).stroke(Color(ngRed: 0, 0, 0, 0.38), lineWidth: 0.5))
                        .frame(height: groove)
                    Capsule(style: .continuous)
                        .fill(NGColor.rangeNormal)
                        .frame(width: Swift.max(0, highX - lowX), height: groove)
                        .scaleEffect(x: visible ? 1 : 0, y: 1, anchor: .center)
                        .offset(x: lowX)
                        .animation(reduceMotion ? nil : NGMotion.luxe(0.9).delay(delay), value: visible)
                    ZStack {
                        if isOut {
                            NGHalo(color: NGColor.alert)
                        }
                        Circle()
                            .fill(isOut ? NGColor.alert : NGColor.ink)
                            .overlay(Circle().stroke(NGColor.ground, lineWidth: 2).padding(-1))
                            .shadow(color: isOut ? Color(ngRed: 238, 111, 106, 0.9) : Color(ngRed: 0, 0, 0, 0.5),
                                    radius: isOut ? 7 : 3, y: isOut ? 0 : 1)
                    }
                    .frame(width: dot, height: dot)
                    .offset(x: (visible ? valueX : midX) - dot / 2)
                    .scaleEffect(visible ? 1 : 0.4)
                    .animation(reduceMotion ? nil : NGMotion.luxe(NGMotion.fill).delay(delay), value: visible)
                }
                .frame(height: dot)
                .frame(maxHeight: .infinity, alignment: .center)
            }
            .frame(height: dot)

            if size == .large, lowLabel != nil || highLabel != nil {
                GeometryReader { proxy in
                    let width = proxy.size.width
                    let span = Swift.max(0.0001, scaleMax - scaleMin)
                    ZStack(alignment: .topLeading) {
                        if let lowLabel {
                            Text(lowLabel)
                                .font(NGFont.fixed(11, weight: 600))
                                .foregroundStyle(NGColor.inkMuted)
                                .fixedSize()
                                .position(x: width * CGFloat((low - scaleMin) / span), y: 6.5)
                        }
                        if let highLabel {
                            Text(highLabel)
                                .font(NGFont.fixed(11, weight: 600))
                                .foregroundStyle(NGColor.inkMuted)
                                .fixedSize()
                                .position(x: width * CGFloat((high - scaleMin) / span), y: 6.5)
                        }
                    }
                }
                .frame(height: 13)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText ?? "")
        .onAppear {
            guard !shown else { return }
            shown = true
        }
    }
}
