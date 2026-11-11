import SwiftUI

// Score-Bausteine der Bereichsseiten (bundle.js `ZoneScale`, `DeviationGauge`, `ScoreComposition`, `ScoreBreakdown`,
// `ScoreHistory`, `ScoreCurve`). Erholung zuerst, Schlaf und Belastung nutzen dieselben Teile. Die Zahlen kommen fertig
// aus der App (Rechner); die Bausteine rechnen nur Punkte und Umgewichtung für die Anzeige.

// MARK: - Zonen

/// Eine Zone eines 0–100-Scores.
struct NGScoreZone: Equatable {
    var from: Double
    var to: Double
    var label: String
    var range: String
    var color: Color

    /// Erholung: unter 34 Niedrig (copper), 34–66 Mittel (neutral), ab 67 Hoch (jade).
    static let recovery: [NGScoreZone] = [
        NGScoreZone(from: 0, to: 34, label: "Niedrig", range: "0–33", color: NGColor.zoneLow),
        NGScoreZone(from: 34, to: 67, label: "Mittel", range: "34–66", color: NGColor.zoneMid),
        NGScoreZone(from: 67, to: 100, label: "Hoch", range: "ab 67", color: NGColor.zoneHigh)
    ]

    static func zone(for value: Double, in zones: [NGScoreZone]) -> NGScoreZone {
        for zone in zones.reversed() where value >= zone.from { return zone }
        return zones[0]
    }
}

// MARK: - Schraffur

/// Schräge Streifen (135°) für Abzüge und Überschreitungen.
struct NGHatch: View {
    var color: Color = NGColor.alert
    var gap: Color = Color(ngRed: 238, 111, 106, 0.35)
    var stripe: CGFloat = 2
    var period: CGFloat = 4.5

    var body: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(gap))
            var x: CGFloat = -size.height
            while x < size.width + size.height {
                var path = Path()
                path.move(to: CGPoint(x: x, y: size.height))
                path.addLine(to: CGPoint(x: x + size.height, y: 0))
                context.stroke(path, with: .color(color), lineWidth: stripe)
                x += period * 1.414
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - ZoneScale

/// Ordnet einen Score in seine Zone ein: drei Abschnitte, ein Punkt auf dem Wert und die Pflicht-Marke „Normal 70“.
struct NGZoneScale: View {
    var value: Double
    var zones: [NGScoreZone] = NGScoreZone.recovery
    var normal: Double = 70
    var normalLabel = "Normal"
    var maxValue: Double = 100
    var delay: Double = 0.3
    var instant = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var ready = false

    var body: some View {
        let shown = instant || ready
        let active = NGScoreZone.zone(for: value, in: zones)
        VStack(alignment: .leading, spacing: 10) {
            GeometryReader { proxy in
                let width = proxy.size.width
                let x: (Double) -> CGFloat = { width * CGFloat(min(1, max(0, $0 / maxValue))) }
                ZStack(alignment: .leading) {
                    ForEach(Array(zones.enumerated()), id: \.offset) { index, zone in
                        let gap: CGFloat = index > 0 ? 2 : 0
                        Capsule(style: .continuous)
                            .fill(zone.color)
                            .opacity(zone == active ? 1 : 0.32)
                            .frame(width: max(0, x(zone.to) - x(zone.from) - gap), height: 8)
                            .scaleEffect(x: shown ? 1 : 0, y: 1, anchor: .leading)
                            .offset(x: x(zone.from) + gap)
                            .animation(instant || reduceMotion ? nil : NGMotion.luxe(0.64).delay(Double(index) * 0.09), value: shown)
                    }
                    // Normal-Marke
                    RoundedRectangle(cornerRadius: 1)
                        .fill(NGColor.inkSoft)
                        .frame(width: 1.5, height: 18)
                        .overlay(alignment: .top) {
                            Text(normalLabel + " " + VelaFormat.integer(normal))
                                .font(NGFont.fixed(10, weight: 600, tabular: true))
                                .foregroundStyle(NGColor.inkSoft)
                                .fixedSize()
                                .offset(y: -15)
                        }
                        .offset(x: x(normal) - 0.75)
                        .opacity(shown ? 1 : 0)
                        .animation(instant || reduceMotion ? nil : .easeOut(duration: 0.5).delay(0.5), value: shown)
                    // Punkt gleitet von 0 auf den Wert
                    Circle()
                        .fill(NGColor.ink)
                        .overlay(Circle().stroke(NGColor.ground, lineWidth: 2.5).padding(-1.25))
                        .shadow(color: active.color.opacity(0.75), radius: 8)
                        .frame(width: 16, height: 16)
                        .scaleEffect(shown ? 1 : 0)
                        .offset(x: (shown ? x(value) : 0) - 8)
                        .animation(instant || reduceMotion ? nil : NGMotion.luxe(1.2).delay(0.25), value: shown)
                }
                .frame(height: 16)
            }
            .frame(height: 16)
            .padding(.top, 14)

            GeometryReader { proxy in
                let width = proxy.size.width
                ZStack(alignment: .topLeading) {
                    ForEach(Array(zones.enumerated()), id: \.offset) { _, zone in
                        VStack(alignment: .leading, spacing: 1) {
                            Text(zone.label)
                                .ngFont(.meta)
                                .foregroundStyle(zone == active ? NGColor.ink : NGColor.inkMuted)
                            Text(zone.range)
                                .font(NGFont.fixed(11, weight: 600))
                                .foregroundStyle(NGColor.inkMuted)
                        }
                        .fixedSize()
                        .offset(x: width * CGFloat(zone.from / maxValue))
                    }
                }
            }
            .frame(height: 32)
        }
        .ngReady($ready, delay: delay)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Einordnung: \(VelaFormat.integer(value)), \(active.label). Normal ist \(VelaFormat.integer(normal)).")
    }
}

// MARK: - DeviationGauge

/// Kleine Skala einer Zeile: Abweichung von der Basis (`z`), Lage eines Scores (`score`) oder Überschreitung einer
/// Schwelle (`threshold`).
struct NGDeviationGauge: View {
    enum Mode: Equatable {
        /// Abweichung in üblichen Schwankungen, rechts ist immer besser; Mitte = Basis, Skala ±`span`.
        case z(Double, span: Double = 2.5)
        /// 0–100 mit Marke bei `normal`.
        case score(Double, normal: Double = 70)
        /// Bis zur Schwelle neutral, darüber schraffiert in `alert`.
        case threshold(Double, threshold: Double, max: Double)
    }

    let mode: Mode
    var color: Color = NGColor.gold
    var delay: Double = 0.24
    var accessibilityText: String

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var ready = false

    private var geometry: (pos: Double, from: Double, notch: Double) {
        switch mode {
        case .z(let value, let span):
            return (pos: min(1, max(0, (value + span) / (2 * span))), from: 0.5, notch: 0.5)
        case .score(let value, let normal):
            return (pos: min(1, max(0, value / 100)), from: 0, notch: normal / 100)
        case .threshold(let value, let threshold, let maxValue):
            let top = max(maxValue, 0.0001)
            return (pos: min(1, max(0, value / top)), from: 0, notch: min(1, max(0, threshold / top)))
        }
    }

    private var isThreshold: Bool {
        if case .threshold = mode { return true }
        return false
    }

    var body: some View {
        let geo = geometry
        let shown = ready
        GeometryReader { proxy in
            let width = proxy.size.width
            let lo = min(geo.from, geo.pos)
            let hi = max(geo.from, geo.pos)
            ZStack(alignment: .leading) {
                ZStack(alignment: .leading) {
                    Capsule(style: .continuous).fill(NGColor.rangeGroove)
                    if isThreshold {
                        let cut = min(geo.pos, geo.notch)
                        Rectangle()
                            .fill(NGColor.fillStrong)
                            .frame(width: width * CGFloat(cut))
                            .scaleEffect(x: shown ? 1 : 0, y: 1, anchor: .leading)
                            .animation(reduceMotion ? nil : NGMotion.luxe(0.9), value: shown)
                        if geo.pos > geo.notch {
                            NGHatch()
                                .frame(width: width * CGFloat(geo.pos - geo.notch))
                                .scaleEffect(x: shown ? 1 : 0, y: 1, anchor: .leading)
                                .offset(x: width * CGFloat(geo.notch))
                                .animation(reduceMotion ? nil : NGMotion.luxe(0.9).delay(0.26), value: shown)
                        }
                    } else {
                        Rectangle()
                            .fill(color)
                            .frame(width: width * CGFloat(hi - lo))
                            .scaleEffect(x: shown ? 1 : 0, y: 1, anchor: geo.pos >= geo.from ? .leading : .trailing)
                            .offset(x: width * CGFloat(lo))
                            .animation(reduceMotion ? nil : NGMotion.luxe(0.9), value: shown)
                    }
                }
                .frame(height: 6)
                .clipShape(Capsule(style: .continuous))

                RoundedRectangle(cornerRadius: 1)
                    .fill(isThreshold ? NGColor.alertLight : NGColor.inkMuted)
                    .frame(width: 1.5, height: 8)
                    .offset(x: width * CGFloat(geo.notch) - 0.75)

                Circle()
                    .fill(isThreshold && geo.pos > geo.notch ? NGColor.alert : NGColor.ink)
                    .overlay(Circle().stroke(NGColor.ground, lineWidth: 2).padding(-1))
                    .shadow(color: Color(ngRed: 0, 0, 0, 0.5), radius: 3, y: 1)
                    .frame(width: 10, height: 10)
                    .offset(x: width * CGFloat(shown ? geo.pos : geo.from) - 5)
                    .animation(reduceMotion ? nil : NGMotion.luxe(NGMotion.fill), value: shown)
            }
            .frame(height: 12)
        }
        .frame(height: 12)
        .ngReady($ready, delay: delay)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }
}

// MARK: - ScoreComposition

/// Ein Abschnitt der Zusammensetzung.
struct NGScoreSegment: Identifiable {
    let id: String
    var label: String
    var color: Color
    var points: Double
}

/// Woraus ein Score besteht: Punkte je Baustein gestapelt in ihrer Farbe, Abzüge beißen schraffiert vom Ende ab, eine
/// helle Marke steht auf dem Ergebnis. Erst wachsen die Bausteine, dann erscheint die Marke auf der Summe, dann beißt
/// der Abzug zu und die Marke federt auf das Ergebnis.
struct NGScoreComposition: View {
    var parts: [NGScoreSegment]
    /// Abzüge mit negativen Punkten.
    var deductions: [NGScoreSegment] = []
    var total: Double
    var normal: Double = 70
    var normalLabel = "Normal"
    var maxValue: Double = 100
    var quiet = true
    /// Hervorgehobener Baustein; die anderen gehen auf 28 %.
    var focus: String?
    var delay: Double = 0.3

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var grow = false
    @State private var mark = false
    @State private var bite = false

    var body: some View {
        let base = parts.reduce(0) { $0 + $1.points }
        let cut = deductions.reduce(0) { $0 + $1.points }
        let biting = bite && !deductions.isEmpty
        let markAt = biting ? base + cut : base
        let dedFocus = deductions.contains { $0.id == focus }
        GeometryReader { proxy in
            let width = proxy.size.width
            let x: (Double) -> CGFloat = { width * CGFloat(min(1, max(0, $0 / maxValue))) }
            ZStack(alignment: .topLeading) {
                // Spur
                ZStack(alignment: .leading) {
                    Capsule(style: .continuous).fill(NGColor.rangeGroove)
                    ForEach(Array(segmentOffsets(parts).enumerated()), id: \.offset) { index, item in
                        let gap: CGFloat = index > 0 ? 1.5 : 0
                        Rectangle()
                            .fill(item.segment.color)
                            .opacity(focus != nil && focus != item.segment.id ? 0.28 : 1)
                            .frame(width: max(0, x(item.segment.points) - gap))
                            .scaleEffect(x: grow ? 1 : 0, y: 1, anchor: .leading)
                            .offset(x: x(item.start) + gap)
                            .animation(reduceMotion ? nil : NGMotion.luxe(0.64).delay(mark ? 0 : Double(index) * 0.17), value: grow)
                            .animation(.easeOut(duration: 0.32), value: focus)
                    }
                    if !deductions.isEmpty {
                        NGHatch(gap: Color(ngRed: 12, 10, 8, 0.55), stripe: 2.5, period: 5)
                            .frame(width: x(-cut))
                            .opacity(biting ? (focus != nil && !dedFocus ? 0.35 : 1) : 0)
                            .scaleEffect(x: biting ? 1 : 0, y: 1, anchor: .trailing)
                            .offset(x: x(base + cut))
                            .animation(reduceMotion ? nil : NGMotion.luxe(0.52), value: biting)
                    }
                    RoundedRectangle(cornerRadius: 1)
                        .fill(Color(ngRed: 247, 243, 236, 0.55))
                        .frame(width: 1.5, height: 22)
                        .offset(x: x(normal) - 0.75)
                }
                .frame(height: 14)
                .clipShape(Capsule(style: .continuous))
                .padding(.top, 26)

                // Marke mit Ergebnis
                VStack(spacing: 6) {
                    Text(VelaFormat.integer(biting || deductions.isEmpty ? total : base))
                        .font(NGFont.fixed(15, weight: 700))
                        .foregroundStyle(NGColor.ink)
                        .fixedSize()
                    RoundedRectangle(cornerRadius: 2)
                        .fill(NGColor.ink)
                        .frame(width: 3, height: 26)
                        .overlay(RoundedRectangle(cornerRadius: 2).stroke(NGColor.ground, lineWidth: 2).padding(-1))
                        .shadow(color: Color(ngRed: 247, 243, 236, 0.45), radius: 6)
                }
                .frame(width: 40)
                .offset(x: x(markAt) - 20)
                .opacity(mark ? 1 : 0)
                .animation(reduceMotion ? nil : NGMotion.spring(0.64), value: markAt)
                .animation(reduceMotion ? nil : .easeOut(duration: 0.4), value: mark)

                // Skala darunter
                ZStack(alignment: .topLeading) {
                    if !quiet {
                        Text("0").offset(x: 0)
                        Text(VelaFormat.integer(maxValue)).frame(width: width, alignment: .trailing)
                    }
                    Text(normalLabel + " " + VelaFormat.integer(normal))
                        .fixedSize()
                        .frame(width: 80)
                        .offset(x: x(normal) - 40)
                }
                .font(NGFont.fixed(10, weight: 600))
                .foregroundStyle(NGColor.inkMuted)
                .padding(.top, 48)
            }
        }
        .frame(height: 62)
        .task {
            if reduceMotion {
                grow = true
                mark = true
                bite = true
                return
            }
            try? await Task.sleep(for: .milliseconds(Int(delay * 1000)))
            grow = true
            try? await Task.sleep(for: .milliseconds(parts.count * 170 + 260))
            mark = true
            try? await Task.sleep(for: .milliseconds(500))
            bite = true
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(parts.map { "\($0.label) \(VelaFormat.decimal($0.points, 1))" }.joined(separator: ", ")
                            + (deductions.isEmpty ? "" : ", Abzüge \(VelaFormat.decimal(cut, 1))")
                            + ", ergibt \(VelaFormat.integer(total))")
    }

    private func segmentOffsets(_ segments: [NGScoreSegment]) -> [(segment: NGScoreSegment, start: Double)] {
        var start = 0.0
        var result: [(segment: NGScoreSegment, start: Double)] = []
        for segment in segments {
            result.append((segment: segment, start: start))
            start += segment.points
        }
        return result
    }
}

// MARK: - ScoreBreakdown

/// Ein Baustein (oder Abzug) der Aufschlüsselung.
struct NGBreakdownPart: Identifiable {
    let id: String
    var label: String
    var color: Color
    /// Gewicht 0–1 (bei Abzügen ohne Bedeutung).
    var weight: Double = 0
    /// Teilwert 0–100.
    var score: Double = 0
    /// Punkte = Teilwert × wirksames Gewicht; bei Abzügen negativ.
    var points: Double = 0
    /// Urteil in Worten („etwas besser als üblich“).
    var verdict: String?
    var verdictColor: Color?
    var gauge: NGDeviationGauge.Mode?
    /// Ein Satz beim Aufklappen.
    var detail: String?
    /// Zeile unter dem Satz (bei Abzügen: „+1,9 /min über deinem Schnitt · zählt ab +1,5“).
    var sub: String?
    var series: [Double] = []
    var labels: [String] = []
    var band: ClosedRange<Double>?
    var bandLabel: String?
    var average: Double?
    var decimals = 0
    var period = "Letzte 30 Nächte"
    var tone: NGTone = .gold
    /// Heute keine Daten: Gewicht verteilt.
    var missing = false
    var isDeduction = false

    func formatted(_ value: Double) -> String { VelaFormat.decimal(value, decimals) }
}

/// Was einen Wert heute ausmacht: AyriAI-Satz, Zusammensetzung als Balken, darunter jeder Baustein als aufklappbare
/// Zeile mit Urteil in Worten, dann Abzüge und „Ohne Abzug: …“. Teilwert, Gewicht und Punkte erst aufgeklappt.
struct NGScoreBreakdown: View {
    var title = "Was den Wert ausmacht"
    var summary: String?
    /// Bausteine mit Gewicht und Teilwert; fehlende werden heraus- und die übrigen hochgewichtet.
    let parts: [NGBreakdownPart]
    var deductions: [NGBreakdownPart] = []
    /// Namen der Prüfungen ohne Abzug.
    var checks: [String] = []
    var total: Double
    var normal: Double = 70
    var normalLabel = "Normal"
    var delay: Double = 0.3

    @State private var openKey: String?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Bausteine mit wirksamem Gewicht und Punkten.
    private var rows: [NGBreakdownPart] {
        let present = parts.filter { !$0.missing }
        let sum = present.reduce(0) { $0 + $1.weight }
        let weightSum = sum > 0 ? sum : 1
        return parts.map { part in
            var row = part
            if part.missing {
                row.points = 0
            } else {
                row.weight = part.weight / weightSum
                row.points = (part.score * row.weight * 10).rounded() / 10
            }
            return row
        }
    }

    var body: some View {
        let all = rows
        VStack(alignment: .leading, spacing: 0) {
            Text(title)
                .ngFont(.sectionTitle)
                .foregroundStyle(NGColor.ink)
                .accessibilityAddTraits(.isHeader)
                .padding(.horizontal, 14)
                .padding(.top, 12)
                .padding(.bottom, 8)
            if let summary {
                HStack(alignment: .top, spacing: NGSpace.s) {
                    NGAiOrb(size: 20)
                        .padding(.top, 2)
                    Text(summary)
                        .ngFont(.body)
                        .foregroundStyle(NGColor.inkBody)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 14)
                .padding(.bottom, 4)
            }
            NGScoreComposition(
                parts: all.filter { !$0.missing }.map { NGScoreSegment(id: $0.id, label: $0.label, color: $0.color, points: $0.points) },
                deductions: deductions.map { NGScoreSegment(id: $0.id, label: $0.label, color: NGColor.alert, points: $0.points) },
                total: total, normal: normal, normalLabel: normalLabel, focus: openKey, delay: delay
            )
            .padding(.horizontal, 14)
            .padding(.top, 6)
            .padding(.bottom, 16)

            ForEach(Array((all + deductions).enumerated()), id: \.element.id) { index, part in
                let open = openKey == part.id
                let previous = index > 0 ? (all + deductions)[index - 1].id : nil
                NGBreakdownRow(
                    part: part,
                    open: open,
                    showsDivider: index > 0 && !open && openKey != previous,
                    delay: delay + (part.isDeduction ? 0.5 : 0.2 + Double(index) * 0.09),
                    onToggle: { toggle(part) }
                )
            }

            if !checks.isEmpty {
                HStack(alignment: .top, spacing: 8) {
                    NGIcon(name: .check, size: 16, strokeWidth: 2.2)
                        .foregroundStyle(NGColor.jadeLight)
                    Text("Ohne Abzug: " + checks.joined(separator: ", "))
                        .ngFont(.meta)
                        .foregroundStyle(NGColor.inkMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 14)
                .padding(.top, 12)
                .padding(.bottom, 4)
            }
        }
        .padding(6)
        .ngMaterial()
    }

    private func toggle(_ part: NGBreakdownPart) {
        guard !part.missing else { return }
        Feedback.ng(.veryLight)
        withAnimation(reduceMotion ? nil : NGMotion.luxe(NGMotion.expand)) {
            openKey = openKey == part.id ? nil : part.id
        }
    }
}

private struct NGBreakdownRow: View {
    let part: NGBreakdownPart
    let open: Bool
    let showsDivider: Bool
    let delay: Double
    let onToggle: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var rightText: String {
        if part.isDeduction {
            let value = abs(part.points)
            return "−" + VelaFormat.decimal(value, value.truncatingRemainder(dividingBy: 1) == 0 ? 0 : 1)
        }
        if part.missing { return "keine Daten" }
        return part.verdict ?? ""
    }

    private var rightColor: Color {
        if part.isDeduction { return NGColor.alertLight }
        if part.missing { return NGColor.inkMuted }
        return part.verdictColor ?? NGColor.inkSoft
    }

    private var facts: String? {
        if part.isDeduction { return part.sub }
        if part.missing { return nil }
        return "Teilwert \(Int(part.score.rounded())) · zählt \(Int((part.weight * 100).rounded())) % · \(VelaFormat.decimal(part.points, 1)) Punkte"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button(action: onToggle) { head }
                .buttonStyle(.ngRow)
                .disabled(part.missing)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(part.label + ", " + rightText)
                .accessibilityValue(open ? "geöffnet" : "")
            if open {
                panel
                    .transition(.opacity.animation(.easeOut(duration: 0.36)))
            }
        }
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(open ? NGColor.rowOpen : .clear))
        .overlay(alignment: .top) {
            Rectangle()
                .fill(NGColor.hairlineStrong)
                .frame(height: 0.5)
                .padding(.horizontal, 14)
                .opacity(showsDivider ? 1 : 0)
        }
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private var head: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: NGSpace.s) {
                HStack(spacing: 8) {
                    ZStack {
                        if part.isDeduction {
                            NGHalo(color: NGColor.alert)
                        }
                        Circle().fill(part.isDeduction ? NGColor.alert : part.color)
                    }
                    .frame(width: 8, height: 8)
                    Text(part.label)
                        .font(Font(NGFont.uiFont(size: NGFont.size(.body), weight: 600, tabular: false)))
                        .foregroundStyle(part.missing ? NGColor.inkMuted : NGColor.ink)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                Text(rightText)
                    .font(part.isDeduction ? NGFont.font(.vitalValue)
                          : Font(NGFont.uiFont(size: NGFont.size(.body), weight: 500, tabular: false)))
                    .foregroundStyle(rightColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(minHeight: 26)
            if let gauge = part.gauge, !part.missing {
                NGDeviationGauge(mode: gauge, color: part.color, delay: delay,
                                 accessibilityText: part.label + ", " + rightText)
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, 13)
        .padding(.bottom, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }

    private var panel: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let detail = part.detail {
                Text(detail)
                    .font(Font(NGFont.uiFont(size: 14, weight: 400, tabular: false)))
                    .foregroundStyle(NGColor.inkBody)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let facts {
                Text(facts)
                    .ngFont(.meta)
                    .foregroundStyle(NGColor.inkMuted)
            }
            if part.series.count > 1 {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text(part.period)
                            .ngFont(.meta)
                            .foregroundStyle(NGColor.inkSoft)
                        Spacer(minLength: 0)
                        if let bandLabel = part.bandLabel {
                            Text(bandLabel)
                                .ngFont(.meta)
                                .foregroundStyle(NGColor.inkMuted)
                        }
                    }
                    GeometryReader { proxy in
                        NGTrendChart(
                            values: part.series,
                            tone: part.isDeduction ? .alert : part.tone,
                            band: part.band,
                            average: part.average,
                            averageLabel: part.average.map { "Ø " + part.formatted($0) },
                            height: (proxy.size.width * 0.3).rounded(),
                            delay: 0.14,
                            drawDuration: 1.15,
                            accessibilityText: "Verlauf " + part.label + ", " + part.period
                        )
                    }
                    .aspectRatio(1 / 0.3, contentMode: .fit)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.bottom, 14)
    }
}

// MARK: - ScoreHistory

/// Verlauf eines Scores über 30 Tage als schmale Balken in Zonenfarben, gestrichelte Linie bei „Normal 70“. Ruhig:
/// Kopf nur mit einem Satz aus der obersten Zone; Datum und Wert erst beim Abfahren.
struct NGScoreHistory: View {
    var title = "Letzte 30 Tage"
    let values: [Double]
    let labels: [String]
    var zones: [NGScoreZone] = NGScoreZone.recovery
    var normal: Double = 70
    var normalLabel = "Normal"
    var unitLabel = "Tagen"
    var averageLabel = "Ø 30 Tage"
    var quiet = true
    var height: CGFloat = 128
    var delay: Double = 0.3

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var ready = false
    @State private var scrub: Int?
    @State private var tracking = false
    @State private var resetTask: Task<Void, Never>?

    private var caption: String {
        let counts = zones.map { zone in values.filter { NGScoreZone.zone(for: $0, in: zones) == zone }.count }
        if quiet, let top = zones.last {
            return "\(counts.last ?? 0) von \(values.count) \(unitLabel) \(top.label.lowercased())"
        }
        return zip(zones, counts).reversed().compactMap { $0.1 > 0 ? "\($0.1) \($0.0.label.lowercased())" : nil }
            .joined(separator: " · ")
    }

    var body: some View {
        let count = values.count
        let average = count > 0 ? values.reduce(0, +) / Double(count) : 0
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: NGSpace.s) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .ngFont(.sectionTitle)
                        .foregroundStyle(NGColor.ink)
                        .accessibilityAddTraits(.isHeader)
                    Text(caption)
                        .ngFont(.meta)
                        .foregroundStyle(NGColor.inkMuted)
                }
                Spacer(minLength: 0)
                VStack(alignment: .trailing, spacing: 0) {
                    Text(scrub.flatMap { labels.indices.contains($0) ? labels[$0] : nil } ?? averageLabel)
                        .ngFont(.meta)
                        .foregroundStyle(NGColor.inkSoft)
                    Text(VelaFormat.integer(scrub.flatMap { values.indices.contains($0) ? values[$0] : nil } ?? average))
                        .ngFont(.vitalValue)
                        .foregroundStyle(NGColor.ink)
                }
                .opacity(quiet && scrub == nil ? 0 : 1)
                .animation(.easeOut(duration: 0.2), value: scrub)
            }

            GeometryReader { proxy in
                let width = proxy.size.width
                let y: (Double) -> CGFloat = { height - height * CGFloat(min(1, max(0, $0 / 100))) }
                ZStack(alignment: .topLeading) {
                    HStack(alignment: .bottom, spacing: 3) {
                        ForEach(Array(values.enumerated()), id: \.offset) { index, value in
                            let zone = NGScoreZone.zone(for: value, in: zones)
                            let on = index == (scrub ?? count - 1)
                            UnevenRoundedRectangle(topLeadingRadius: 3, bottomLeadingRadius: 1.5,
                                                   bottomTrailingRadius: 1.5, topTrailingRadius: 3, style: .continuous)
                                .fill(zone.color)
                                .frame(height: max(2, height * CGFloat(min(1, max(0, value / 100)))))
                                .opacity(scrub != nil ? (on ? 1 : 0.32) : (index == count - 1 ? 1 : 0.62))
                                .shadow(color: on && scrub != nil ? zone.color.opacity(0.45) : .clear, radius: 7)
                                .scaleEffect(x: 1, y: ready ? 1 : 0, anchor: .bottom)
                                .animation(reduceMotion ? nil : NGMotion.luxe(0.7).delay(Double(index) * 0.014), value: ready)
                                .animation(.easeOut(duration: 0.22), value: scrub)
                        }
                    }
                    .frame(width: width, height: height, alignment: .bottom)

                    NGDashLine(color: Color(ngRed: 247, 243, 236, 0.3))
                        .frame(width: width)
                        .offset(y: y(normal))
                    Text(normalLabel + " " + VelaFormat.integer(normal))
                        .font(NGFont.fixed(10, weight: 600))
                        .foregroundStyle(NGColor.inkSoft)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1)
                        .background(Capsule().fill(Color(ngRed: 12, 10, 8, 0.6)))
                        .frame(width: width, alignment: .trailing)
                        .offset(y: y(normal) - 18)
                }
                .contentShape(Rectangle())
                .gesture(scrubGesture(width: width))
            }
            .frame(height: height)

            HStack {
                Text(labels.first ?? "")
                Spacer()
                Text(count > 1 ? labels[(count - 1) / 2] : "")
                Spacer()
                Text(labels.last ?? "")
            }
            .font(NGFont.fixed(11, weight: 600))
            .foregroundStyle(NGColor.inkMuted)
            .padding(.top, -6)
        }
        .padding(18)
        .ngMaterial()
        .ngReady($ready, delay: delay)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title + ", " + caption + ", Durchschnitt " + VelaFormat.integer(average))
        .onDisappear { resetTask?.cancel() }
    }

    private func scrubGesture(width: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                if !tracking {
                    tracking = true
                    resetTask?.cancel()
                }
                let count = values.count
                guard count > 0 else { return }
                let index = min(count - 1, max(0, Int(value.location.x / max(width, 1) * CGFloat(count))))
                if index != scrub {
                    scrub = index
                    Feedback.ng(.snap)
                }
            }
            .onEnded { _ in
                tracking = false
                resetTask?.cancel()
                resetTask = Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(1100))
                    guard !Task.isCancelled else { return }
                    scrub = nil
                }
            }
    }
}

// MARK: - ScoreCurve

/// Ein Tageswert auf der S-Kurve.
struct NGCurveMarker: Identifiable {
    let id = UUID()
    var label: String
    var z: Double
    var score: Double
    var tone: NGTone
    /// Label oben links (`true`) oder unten rechts.
    var labelAbove = true
}

/// Wie aus einer Abweichung Punkte werden: S-Kurve von „schlechter“ über „wie üblich“ (70) zu „besser“, mit den
/// Werten des Tages als Punkte darauf. Die Kurve folgt `RecoveryScoreCalculator.score(forZ:)`.
struct NGScoreCurve: View {
    var markers: [NGCurveMarker] = []
    var normal: Double = 70
    var span: Double = 2.5
    var height: CGFloat = 172
    var delay: Double = 0.3
    var curve: (Double) -> Double = { RecoveryScoreCalculator.score(forZ: $0) }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var ready = false

    private let padTop: CGFloat = 18
    private let padBottom: CGFloat = 26

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let x: (Double) -> CGFloat = { CGFloat(($0 + span) / (2 * span)) * width }
            let y: (Double) -> CGFloat = { padTop + CGFloat(1 - $0 / 100) * (height - padTop - padBottom) }
            let path = Path { path in
                for step in 0...80 {
                    let z = -span + 2 * span * Double(step) / 80
                    let point = CGPoint(x: x(z), y: y(curve(z)))
                    if step == 0 { path.move(to: point) } else { path.addLine(to: point) }
                }
            }
            ZStack(alignment: .topLeading) {
                NGDashLine(color: Color(ngRed: 247, 243, 236, 0.22), dash: [3, 5])
                    .frame(width: width)
                    .offset(y: y(normal))
                Rectangle()
                    .fill(Color(ngRed: 247, 243, 236, 0.14))
                    .frame(width: 1, height: height - padTop - padBottom + 6)
                    .offset(x: x(0), y: padTop - 6)
                path
                    .trim(from: 0, to: ready ? 1 : 0)
                    .stroke(LinearGradient(colors: [NGColor.zoneLow.opacity(0.9), NGColor.inkSoft, NGColor.zoneHigh],
                                           startPoint: .leading, endPoint: .trailing),
                            style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                    .animation(reduceMotion ? nil : NGMotion.travel(), value: ready)
                ForEach([-2.0, -1.0, 0.0, 1.0, 2.0], id: \.self) { anchor in
                    let value = curve(anchor)
                    let taken = markers.contains { abs($0.z - anchor) < 0.2 }
                    let below = anchor <= 0
                    ZStack(alignment: .topLeading) {
                        Circle()
                            .fill(NGColor.inkMuted)
                            .frame(width: 5.2, height: 5.2)
                            .offset(x: x(anchor) - 2.6, y: y(value) - 2.6)
                        if !taken {
                            Text(VelaFormat.integer(value))
                                .font(NGFont.fixed(10, weight: 700))
                                .foregroundStyle(NGColor.inkMuted)
                                .fixedSize()
                                .frame(width: 30, alignment: below ? .leading : .trailing)
                                .offset(x: below ? x(anchor) + 7 : x(anchor) - 37, y: below ? y(value) + 4 : y(value) - 18)
                        }
                    }
                    .opacity(ready ? 1 : 0)
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.5).delay(0.9), value: ready)
                }
                ForEach(markers) { marker in
                    let px = x(min(span, max(-span, marker.z)))
                    let py = y(marker.score)
                    ZStack {
                        NGHalo(color: marker.tone.light)
                        Circle()
                            .fill(marker.tone.color)
                            .overlay(Circle().stroke(NGColor.ground, lineWidth: 2).padding(-1))
                    }
                    .frame(width: 12, height: 12)
                    .overlay(alignment: marker.labelAbove ? .bottomTrailing : .topLeading) {
                        Text(marker.label)
                            .ngFont(.meta)
                            .fontWeight(.bold)
                            .foregroundStyle(marker.tone.light)
                            .fixedSize()
                            .offset(x: marker.labelAbove ? -14 : 14, y: marker.labelAbove ? -10 : 10)
                    }
                    .position(x: px, y: py)
                    .opacity(ready ? 1 : 0)
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.5).delay(1.3), value: ready)
                }
                HStack {
                    Text("schlechter")
                    Spacer()
                    Text("wie üblich")
                    Spacer()
                    Text("besser")
                }
                .font(NGFont.fixed(11, weight: 600))
                .foregroundStyle(NGColor.inkMuted)
                .frame(width: width)
                .offset(y: height - 14)
            }
        }
        .frame(height: height)
        .ngReady($ready, delay: delay)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Kurve: üblich ergibt 70, eine Streuung besser 86, eine schlechter 46, zwei schlechter 24.")
    }
}
