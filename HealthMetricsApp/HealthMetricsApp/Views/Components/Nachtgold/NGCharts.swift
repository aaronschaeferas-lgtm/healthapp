import SwiftUI

// Kleine Grafiken in Karten und der Verlaufsgraph (bundle.js `LoadBars`, `StageBar`, `HourBars`, `GoalCurve`,
// `TrendChart`). Ohne Achsen und Zahlen – der Wert steht groß in der Karte. Jede Grafik baut sich beim Erscheinen
// einmal auf (Balken wachsen, Linien zeichnen sich); bei „Bewegung reduzieren“ steht sie sofort.

// MARK: - Aufbau nach kurzer Verzögerung

/// Schaltet `ready` nach `delay` Sekunden ein (Eintritt einer Grafik). Bei „Bewegung reduzieren“ sofort.
struct NGReady: ViewModifier {
    @Binding var ready: Bool
    let delay: Double
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.task {
            guard !ready else { return }
            if reduceMotion {
                ready = true
                return
            }
            try? await Task.sleep(for: .milliseconds(Int(delay * 1000)))
            ready = true
        }
    }
}

extension View {
    func ngReady(_ ready: Binding<Bool>, delay: Double) -> some View {
        modifier(NGReady(ready: ready, delay: delay))
    }
}

// MARK: - LoadBars

/// Woche als Balken: alle Tage in `fill-strong`, der letzte (heute) im Ton, dahinter ein gestricheltes Zielband.
struct NGLoadBars: View {
    /// Älteste zuerst, heute zuletzt.
    var values: [Double]
    var target: ClosedRange<Double>?
    /// Feste Skala; ohne Angabe das 1,1-Fache des größten Werts bzw. des Ziels.
    var max: Double?
    var tone: NGTone = .copper
    var height: CGFloat = 50
    var delay: Double = 0.16
    var accessibilityText: String?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var ready = false

    private var top: Double {
        if let max, max > 0 { return max }
        let peak = (values + (target.map { [$0.upperBound] } ?? [])).max() ?? 1
        return Swift.max(peak * 1.1, 0.0001)
    }

    var body: some View {
        let scaleTop = top
        ZStack(alignment: .bottom) {
            if let target {
                band(target, top: scaleTop)
            }
            HStack(alignment: .bottom, spacing: 5) {
                ForEach(Array(values.enumerated()), id: \.offset) { index, value in
                    let last = index == values.count - 1
                    let share = Swift.max(0.03, Swift.min(1, value / scaleTop))
                    RoundedRectangle(cornerRadius: NGRadius.xs, style: .continuous)
                        .fill(last ? tone.color : NGColor.fillStrong)
                        .frame(height: height)
                        .scaleEffect(x: 1, y: ready ? share : 0.04, anchor: .bottom)
                        .animation(reduceMotion ? nil : NGMotion.luxe(0.9).delay(Double(index) * 0.06), value: ready)
                }
            }
        }
        .frame(height: height)
        .ngReady($ready, delay: delay)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText ?? "Verlauf der letzten Tage")
    }

    private func band(_ target: ClosedRange<Double>, top: Double) -> some View {
        let bottom = height * CGFloat(Swift.min(1, target.lowerBound / top))
        let bandHeight = height * CGFloat(Swift.min(1, (target.upperBound - target.lowerBound) / top))
        let copper = tone == .copper
        let fill = copper ? Color(ngRed: 224, 138, 90, 0.12) : Color(ngRed: 247, 243, 236, 0.06)
        let line = copper ? Color(ngRed: 224, 138, 90, 0.45) : Color(ngRed: 247, 243, 236, 0.3)
        return Rectangle()
            .fill(fill)
            .overlay(alignment: .top) { NGDashLine(color: line) }
            .overlay(alignment: .bottom) { NGDashLine(color: line) }
            .frame(height: Swift.max(1, bandHeight))
            .padding(.horizontal, -4)
            .offset(y: -bottom)
    }
}

/// Waagerechte gestrichelte Linie (1 pt, 3/3).
struct NGDashLine: View {
    var color: Color
    var dash: [CGFloat] = [3, 3]
    var lineWidth: CGFloat = 1

    var body: some View {
        GeometryReader { proxy in
            Path { path in
                path.move(to: CGPoint(x: 0, y: lineWidth / 2))
                path.addLine(to: CGPoint(x: proxy.size.width, y: lineWidth / 2))
            }
            .stroke(color, style: StrokeStyle(lineWidth: lineWidth, dash: dash))
        }
        .frame(height: lineWidth)
    }
}

// MARK: - StageBar

/// Ein Anteil der Phasenleiste.
struct NGStage: Identifiable {
    let id: String
    var label: String
    /// Anteil in beliebiger Einheit (z. B. Minuten).
    var value: Double
    var color: Color
    /// Fertig formatierte Dauer für Legende und VoiceOver („1:24 h“).
    var duration: String?
}

/// Anteile als segmentierte Leiste (Schlafphasen). Segmente wischen nacheinander von links ein.
struct NGStageBar: View {
    var stages: [NGStage]
    var height: CGFloat = 8
    var legend = false
    var instant = false
    var delay: Double = 0.2

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var ready = false

    var body: some View {
        let shown = instant || ready
        let total = Swift.max(stages.reduce(0) { $0 + Swift.max(0, $1.value) }, 0.0001)
        VStack(alignment: .leading, spacing: NGSpace.s) {
            GeometryReader { proxy in
                let gaps = CGFloat(Swift.max(0, stages.count - 1)) * 3
                let usable = Swift.max(0, proxy.size.width - gaps)
                HStack(spacing: 3) {
                    ForEach(Array(stages.enumerated()), id: \.element.id) { index, stage in
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(stage.color)
                            .frame(width: usable * CGFloat(Swift.max(0, stage.value) / total))
                            .scaleEffect(x: shown ? 1 : 0, y: 1, anchor: .leading)
                            .animation(instant || reduceMotion ? nil : NGMotion.luxe(NGMotion.fill).delay(Double(index) * 0.13),
                                       value: shown)
                    }
                }
            }
            .frame(height: height)
            if legend {
                NGFlowLayout(spacing: 14) {
                    ForEach(stages) { stage in
                        HStack(spacing: 6) {
                            NGDot(color: stage.color, size: 8)
                            Text(stage.label + (stage.duration.map { " " + $0 } ?? ""))
                                .ngFont(.meta)
                                .foregroundStyle(NGColor.inkBody)
                        }
                    }
                }
            }
        }
        .ngReady($ready, delay: delay)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(stages.map { $0.label + ($0.duration.map { " " + $0 } ?? "") }.joined(separator: ", "))
    }
}

// MARK: - HourBars

/// Der heutige Tag in Stunden, bis jetzt: vergangene Stunden in `fill-strong`, die laufende im Ton, kommende als
/// kurze Striche auf der Grundlinie.
struct NGHourBars: View {
    /// Ab 0 Uhr; der letzte Wert ist die laufende Stunde.
    var values: [Double]
    var tone: NGTone = .copper
    var max: Double?
    var height: CGFloat = 50
    var delay: Double = 0.16
    var accessibilityText: String?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var ready = false

    var body: some View {
        let top = max ?? Swift.max((values.max() ?? 0) * 1.08, 1)
        let current = values.count - 1
        HStack(alignment: .bottom, spacing: 2) {
            ForEach(0..<24, id: \.self) { hour in
                if hour < values.count {
                    let share = Swift.max(0.04, Swift.min(1, values[hour] / top))
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(hour == current ? tone.color : NGColor.fillStrong)
                        .frame(height: height)
                        .scaleEffect(x: 1, y: ready ? share : 0.04, anchor: .bottom)
                        .animation(reduceMotion ? nil : NGMotion.luxe(0.9).delay(Double(hour) * 0.022), value: ready)
                } else {
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(NGColor.fillSoft)
                        .frame(height: 3)
                }
            }
        }
        .frame(height: height, alignment: .bottom)
        .ngReady($ready, delay: delay)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText ?? "Verlauf je Stunde bis jetzt")
    }
}

// MARK: - GoalCurve

/// Wie sich eine Tagessumme bis jetzt aufgebaut hat, gegen eine gestrichelte Ziellinie. Die Linie endet bei „jetzt“
/// mit einem Punkt; rechts davon bleibt der Rest des Tages frei.
struct NGGoalCurve: View {
    /// Je Stunde ab 0 Uhr.
    var values: [Double]
    var goal: Double?
    /// Uhrzeit als Stunde mit Bruchteil (17,9 = 17:54).
    var nowHour: Double?
    var tone: NGTone = .copper
    var height: CGFloat = 50
    var delay: Double = 0.16
    var accessibilityText: String?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var ready = false

    private let pad: CGFloat = 4

    /// Stützpunkte (Stunde, Summe bis dahin).
    private var points: [(hour: Double, sum: Double)] {
        var result: [(hour: Double, sum: Double)] = [(hour: 0, sum: 0)]
        var sum = 0.0
        for (index, value) in values.enumerated() {
            sum += Swift.max(0, value)
            result.append((hour: Double(index + 1), sum: sum))
        }
        if let nowHour, result.count > 1 {
            result[result.count - 1].hour = Swift.min(24, Swift.max(result[result.count - 2].hour, nowHour))
        }
        return result
    }

    var body: some View {
        let pts = points
        let total = pts.last?.sum ?? 0
        let top = Swift.max(Swift.max(goal ?? 0, total) * 1.08, 1)
        let reached = goal.map { $0 > 0 && total >= $0 } ?? false
        GeometryReader { proxy in
            let width = proxy.size.width
            let x: (Double) -> CGFloat = { width * CGFloat($0 / 24) }
            let y: (Double) -> CGFloat = { height - pad - CGFloat($0 / top) * (height - pad * 2) }
            let line = Path { path in
                for (index, point) in pts.enumerated() {
                    let position = CGPoint(x: x(point.hour), y: y(point.sum))
                    if index == 0 { path.move(to: position) } else { path.addLine(to: position) }
                }
            }
            let lastX = x(pts.last?.hour ?? 0)
            let lastY = y(total)
            let area = Path { path in
                path.addPath(line)
                path.addLine(to: CGPoint(x: lastX, y: height - pad))
                path.addLine(to: CGPoint(x: 0, y: height - pad))
                path.closeSubpath()
            }
            ZStack(alignment: .topLeading) {
                if let goal, goal > 0 {
                    NGDashLine(color: reached ? tone.color : NGColor.inkMuted)
                        .offset(y: y(goal) - 0.5)
                }
                area
                    .fill(LinearGradient(colors: [tone.plasma.opacity(0.32), tone.plasma.opacity(0)],
                                         startPoint: .top, endPoint: .bottom))
                    .opacity(ready ? 1 : 0)
                    .animation(reduceMotion ? nil : .easeInOut(duration: 0.6).delay(0.5), value: ready)
                line
                    .trim(from: 0, to: ready ? 1 : 0)
                    .stroke(tone.color, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                    .animation(reduceMotion ? nil : NGMotion.travel(1.1), value: ready)
                Circle()
                    .fill(tone.color)
                    .frame(width: 7, height: 7)
                    .shadow(color: tone.plasma, radius: 5)
                    .scaleEffect(ready ? 1 : 0.4)
                    .opacity(ready ? 1 : 0)
                    .position(x: lastX, y: lastY)
                    .animation(reduceMotion ? nil : NGMotion.spring(0.42).delay(1.0), value: ready)
            }
        }
        .frame(height: height)
        .ngReady($ready, delay: delay)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText ?? "Verlauf über den Tag")
    }
}

// MARK: - TrendChart

/// Verlauf einer Messgröße: geglättete Linie im Ton, darunter eine auslaufende Fläche, optional das Band des
/// Normalbereichs und die Ø-Linie. Teile außerhalb des Bands werden `alert-light`. Waagerechtes Abfahren meldet den
/// Punkt unter dem Finger (`onScrub`), 1,1 s nach dem Loslassen springt der Graph auf den letzten Wert zurück.
struct NGTrendChart: View {
    var values: [Double]
    var tone: NGTone = .gold
    /// Normalbereich (von, bis).
    var band: ClosedRange<Double>?
    var average: Double?
    /// Beschriftung der Ø-Linie („Ø 62“).
    var averageLabel: String?
    var height: CGFloat = 96
    /// Feste Skala (sonst aus Werten und Band).
    var minValue: Double?
    var maxValue: Double?
    var instant = false
    var delay: Double = 0.2
    var drawDuration: Double = NGMotion.draw
    var accessibilityText: String?
    var onScrub: ((Int?) -> Void)?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var ready = false
    @State private var settled = false
    @State private var scrub: Int?
    @State private var tracking = false
    @State private var resetTask: Task<Void, Never>?

    private let topPad: CGFloat = 12
    private let bottomPad: CGFloat = 8

    private var range: (low: Double, high: Double) {
        let bandValues = band.map { [$0.lowerBound, $0.upperBound] } ?? []
        let all = values + bandValues
        let lowest = all.min() ?? 0
        let highest = all.max() ?? 1
        let pad = (highest - lowest) * 0.16
        let padding = pad > 0 ? pad : 1
        let low = minValue ?? (band != nil ? lowest - padding : lowest - 4)
        let high = maxValue ?? (band != nil ? highest + padding : highest + 3)
        return (low: low, high: high > low ? high : low + 1)
    }

    var body: some View {
        let shown = instant || ready
        let isSettled = instant || settled
        GeometryReader { proxy in
            let width = proxy.size.width
            let scale = range
            let y: (Double) -> CGFloat = { value in
                topPad + CGFloat(1 - (value - scale.low) / (scale.high - scale.low)) * (height - topPad - bottomPad)
            }
            let pts: [CGPoint] = values.enumerated().map { index, value in
                CGPoint(x: values.count > 1 ? CGFloat(index) * width / CGFloat(values.count - 1) : width / 2, y: y(value))
            }
            let line = Self.smoothPath(pts)
            let area = Path { path in
                path.addPath(line)
                path.addLine(to: CGPoint(x: width, y: height))
                path.addLine(to: CGPoint(x: 0, y: height))
                path.closeSubpath()
            }
            let index = Swift.min(Swift.max(0, scrub ?? values.count - 1), Swift.max(0, values.count - 1))
            let point = pts.indices.contains(index) ? pts[index] : .zero
            let value = values.indices.contains(index) ? values[index] : 0
            let dotOut = band.map { value < $0.lowerBound || value > $0.upperBound } ?? false
            let hasOut = band.map { limits in values.contains { $0 < limits.lowerBound || $0 > limits.upperBound } } ?? false

            ZStack(alignment: .topLeading) {
                if let band {
                    let bandTop = y(band.upperBound)
                    let bandBottom = y(band.lowerBound)
                    Rectangle()
                        .fill(Color(ngRed: 247, 243, 236, 0.04))
                        .overlay(alignment: .top) { Rectangle().fill(Color(ngRed: 247, 243, 236, 0.13)).frame(height: 0.75) }
                        .overlay(alignment: .bottom) { Rectangle().fill(Color(ngRed: 247, 243, 236, 0.13)).frame(height: 0.75) }
                        .frame(height: Swift.max(0, bandBottom - bandTop))
                        .offset(y: bandTop)
                        .opacity(shown ? 1 : 0)
                        .animation(instant || reduceMotion ? nil : .easeInOut(duration: 0.7), value: shown)
                }
                if let average {
                    NGDashLine(color: Color(ngRed: 247, 243, 236, 0.22), dash: [3, 5])
                        .offset(y: y(average) - 0.5)
                    if let averageLabel {
                        Text(averageLabel)
                            .font(NGFont.fixed(10, weight: 600))
                            .foregroundStyle(NGColor.inkMuted)
                            .offset(y: y(average) - 15)
                    }
                }
                area
                    .fill(LinearGradient(colors: [tone.color.opacity(0.32), tone.color.opacity(0)],
                                         startPoint: .top, endPoint: .bottom))
                    .opacity(shown ? 1 : 0)
                    .animation(instant || reduceMotion ? nil : .easeInOut(duration: 0.9).delay(0.9), value: shown)
                line
                    .trim(from: 0, to: shown ? 1 : 0)
                    .stroke(tone.light, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                    .animation(instant || reduceMotion ? nil : NGMotion.travel(drawDuration), value: shown)
                if hasOut, let band {
                    line
                        .trim(from: 0, to: shown ? 1 : 0)
                        .stroke(NGColor.alertLight, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                        .mask {
                            NGOutsideBand(top: y(band.upperBound), bottom: y(band.lowerBound))
                        }
                        .animation(instant || reduceMotion ? nil : NGMotion.travel(drawDuration), value: shown)
                }
                // Senkrechte Haarlinie unter dem Finger
                Rectangle()
                    .fill(Color(ngRed: 247, 243, 236, 0.35))
                    .frame(width: 1, height: height)
                    .offset(x: point.x)
                    .opacity(scrub != nil ? 1 : 0)
                // Leuchtpunkt am Ende bzw. unter dem Finger
                ZStack {
                    NGHalo(color: dotOut ? NGColor.alertLight : tone.light)
                    Circle()
                        .fill(dotOut ? Color(ngHex: 0xFFE6E2) : NGColor.goldGlow)
                        .overlay(Circle().stroke(NGColor.ground, lineWidth: 2).padding(-1))
                        .shadow(color: dotOut ? Color(ngRed: 238, 111, 106, 0.9) : NGShadow.glowGold.color, radius: 7)
                }
                .frame(width: 10, height: 10)
                .position(x: point.x, y: point.y)
                .opacity(isSettled || scrub != nil ? 1 : 0)
                .animation(reduceMotion ? nil : NGMotion.luxe(0.22), value: scrub)
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.4), value: isSettled)
            }
            .frame(width: width, height: height, alignment: .topLeading)
            .contentShape(Rectangle())
            .simultaneousGesture(scrubGesture(width: width))
        }
        .frame(height: height)
        .task {
            guard !instant, !ready else { return }
            if reduceMotion {
                ready = true
                settled = true
                return
            }
            try? await Task.sleep(for: .milliseconds(Int(delay * 1000)))
            ready = true
            try? await Task.sleep(for: .milliseconds(Int(Swift.max(0, drawDuration - 0.1) * 1000)))
            settled = true
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText ?? "Verlauf")
        .onDisappear { resetTask?.cancel() }
    }

    private func scrubGesture(width: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 6)
            .onChanged { value in
                if !tracking {
                    // Nur waagerechtes Abfahren zählt, damit die Seite weiter scrollt.
                    guard abs(value.translation.width) > abs(value.translation.height) else { return }
                    tracking = true
                    resetTask?.cancel()
                }
                let count = values.count
                guard count > 0 else { return }
                let step = count > 1 ? width / CGFloat(count - 1) : width
                let index = Swift.min(count - 1, Swift.max(0, Int((value.location.x / Swift.max(step, 1)).rounded())))
                if index != scrub {
                    scrub = index
                    onScrub?(index)
                    Feedback.ng(.snap)
                }
            }
            .onEnded { _ in
                guard tracking else { return }
                tracking = false
                resetTask?.cancel()
                resetTask = Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(1100))
                    guard !Task.isCancelled else { return }
                    scrub = nil
                    onScrub?(nil)
                }
            }
    }

    /// Geglättete Linie durch alle Punkte (Catmull-Rom als Bézier, Spannung 1/6 wie in der Vorlage).
    static func smoothPath(_ pts: [CGPoint]) -> Path {
        var path = Path()
        guard let first = pts.first else { return path }
        path.move(to: first)
        guard pts.count > 1 else { return path }
        for index in 0..<(pts.count - 1) {
            let p0 = index > 0 ? pts[index - 1] : pts[index]
            let p1 = pts[index]
            let p2 = pts[index + 1]
            let p3 = index + 2 < pts.count ? pts[index + 2] : p2
            let c1 = CGPoint(x: p1.x + (p2.x - p0.x) / 6, y: p1.y + (p2.y - p0.y) / 6)
            let c2 = CGPoint(x: p2.x - (p3.x - p1.x) / 6, y: p2.y - (p3.y - p1.y) / 6)
            path.addCurve(to: p2, control1: c1, control2: c2)
        }
        return path
    }
}

/// Maske für die Linienteile über bzw. unter dem Normalbereich.
private struct NGOutsideBand: View {
    let top: CGFloat
    let bottom: CGFloat

    var body: some View {
        GeometryReader { proxy in
            Path { path in
                path.addRect(CGRect(x: -12, y: -40, width: proxy.size.width + 24, height: top + 40))
                path.addRect(CGRect(x: -12, y: bottom, width: proxy.size.width + 24,
                                    height: Swift.max(0, proxy.size.height - bottom) + 40))
            }
            .fill(Color.black)
        }
    }
}
