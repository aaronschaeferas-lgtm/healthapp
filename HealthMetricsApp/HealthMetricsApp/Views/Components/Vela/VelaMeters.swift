import SwiftUI

// MARK: - Meter

/// Linearer Meter (DESIGN.md §4): diskrete Teilstriche statt Balken. Übererfüllung hängt Striche in tide.300 an –
/// ohne zweite Runde, ohne Ring im Ring.
struct VelaMeter: View {
    /// Ist-Wert.
    let value: Double
    /// Zielwert (= volle Skala).
    let goal: Double
    /// Anzahl Striche für das Ziel (z. B. 30 bei Minuten/kcal, = Ziel bei Einheiten).
    var ticks: Int = 30
    var color: Color = VelaColor.accentRecovery
    var overflowColor: Color = VelaColor.stateHighText
    var height: CGFloat = 16
    var gap: CGFloat = 4
    /// Einheiten-Meter: breitere Segmente mit Radius 3 statt schmaler Striche.
    var segmented = false
    var accessibilityText: String

    private var filledCount: Int {
        guard goal > 0 else { return 0 }
        return Int((value / goal * Double(ticks)).rounded())
    }

    var body: some View {
        let filled = max(filledCount, 0)
        let overflow = max(filled - ticks, 0)
        let total = ticks + min(overflow, ticks)
        HStack(spacing: gap) {
            ForEach(0..<total, id: \.self) { index in
                RoundedRectangle(cornerRadius: segmented ? 3 : 1, style: .continuous)
                    .fill(fill(index: index, filled: filled))
            }
        }
        .frame(height: height)
        .accessibilityElement()
        .accessibilityLabel(accessibilityText)
    }

    private func fill(index: Int, filled: Int) -> Color {
        if index >= ticks { return overflowColor }
        return index < filled ? color : VelaColor.dataTickEmpty
    }
}

/// Meter-Zeile mit Titel links und „Ist / Ziel Einheit“ rechts (Tagesziele, Makros).
struct VelaMeterRow: View {
    let title: String
    let value: Double
    let goal: Double
    var valueText: String
    var goalText: String
    var ticks: Int = 30
    var color: Color = VelaColor.accentRecovery
    /// Über Ziel: Text in ember.300 (z. B. Ernährung) statt Übererfüllungs-Strichen.
    var overGoalIsWarning = false
    var note: String?

    var body: some View {
        VStack(alignment: .leading, spacing: VelaSpace.s2) {
            HStack(alignment: .firstTextBaseline) {
                Text(title).font(VelaFont.labelRegular).foregroundStyle(VelaColor.textSecondary)
                if let note {
                    Text(note).font(VelaFont.caption).foregroundStyle(VelaColor.textTertiary)
                }
                Spacer(minLength: VelaSpace.s2)
                HStack(spacing: 0) {
                    Text(valueText)
                        .font(VelaFont.label)
                        .foregroundStyle(overGoal && overGoalIsWarning ? VelaColor.stateLowText : VelaColor.textPrimary)
                    Text(" / " + goalText).font(VelaFont.labelRegular).foregroundStyle(VelaColor.textTertiary)
                }
                .monospacedDigit()
            }
            VelaMeter(value: overGoalIsWarning ? min(value, goal) : value, goal: goal, ticks: ticks, color: color,
                      accessibilityText: "\(title): \(valueText) von \(goalText)")
        }
        .accessibilityElement(children: .combine)
    }

    private var overGoal: Bool { value > goal }
}

// MARK: - Sparkline

/// Sparkline (DESIGN.md §4): 120×32 bzw. 56×16 in Listen, neutral (chalk.55); nur der Endpunkt trägt Bedeutung.
struct VelaSparkline: View {
    let values: [Double?]
    var endColor: Color = VelaColor.textPrimary
    var lineColor: Color = VelaColor.textTertiary
    var showsEndDot = true

    var body: some View {
        GeometryReader { proxy in
            let points = VelaChartMath.points(values: values, in: proxy.size, domain: VelaChartMath.domain(values, padding: 0.15))
            ZStack {
                ForEach(Array(VelaChartMath.segments(points).enumerated()), id: \.offset) { _, segment in
                    VelaChartMath.smoothPath(segment)
                        .stroke(lineColor, style: StrokeStyle(lineWidth: 1.25, lineCap: .round, lineJoin: .round))
                }
                if showsEndDot, let last = points.last, let point = last {
                    Circle().fill(endColor).frame(width: 4, height: 4).position(point)
                }
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Herzfrequenzzonen

/// Zeit in einer Pulszone.
struct VelaZoneValue: Identifiable {
    /// 1–5
    let zone: Int
    let name: String
    let range: String
    let minutes: Double

    var id: Int { zone }
}

/// Zonen-Darstellung (DESIGN.md §4): Liste mit Zonennummer im Quadrat, Name, bpm-Bereich, Balken relativ zur längsten
/// Zone und Minuten – höchste Zone oben. Kompakt: gestapelter Balken 10 pt. Live: nur die aktuelle Zone farbig.
struct VelaZoneBar: View {
    enum Style {
        case list
        case compact
        /// Live: nur `current` (1–5) farbig, andere ink.4.
        case live(current: Int)
    }

    let zones: [VelaZoneValue]
    var style: Style = .list

    var body: some View {
        switch style {
        case .list:
            list
        case .compact:
            stacked(current: nil)
        case .live(let current):
            stacked(current: current)
        }
    }

    private var list: some View {
        let sorted = zones.sorted { $0.zone > $1.zone }
        let longest = max(sorted.map(\.minutes).max() ?? 0, 1)
        return VStack(spacing: VelaSpace.s3) {
            ForEach(sorted) { zone in
                HStack(spacing: VelaSpace.s3) {
                    Text("\(zone.zone)")
                        .font(Font.custom(VelaFontName.semiBold, size: 12, relativeTo: .caption))
                        .foregroundStyle(VelaColor.textInverse)
                        .frame(width: 24, height: 24)
                        .background(color(zone.zone), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                    Text(zone.name)
                        .font(VelaFont.labelRegular)
                        .foregroundStyle(VelaColor.textPrimary)
                        .frame(width: 84, alignment: .leading)
                    Text(zone.range)
                        .font(VelaFont.labelRegular)
                        .foregroundStyle(VelaColor.textTertiary)
                        .frame(width: 64, alignment: .leading)
                    GeometryReader { proxy in
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .fill(color(zone.zone))
                            .frame(width: max(proxy.size.width * zone.minutes / longest, zone.minutes > 0 ? 3 : 0), height: 10)
                            .frame(maxHeight: .infinity)
                    }
                    .frame(height: 24)
                    Text("\(Int(zone.minutes.rounded())) min")
                        .font(VelaFont.label)
                        .foregroundStyle(VelaColor.textPrimary)
                        .frame(width: 52, alignment: .trailing)
                }
                .monospacedDigit()
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Zone \(zone.zone), \(zone.name), \(zone.range), \(Int(zone.minutes.rounded())) Minuten")
            }
        }
    }

    private func stacked(current: Int?) -> some View {
        let total = max(zones.map(\.minutes).reduce(0, +), 1)
        return GeometryReader { proxy in
            HStack(spacing: 2) {
                ForEach(zones.sorted { $0.zone < $1.zone }) { zone in
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .fill(current == nil || current == zone.zone ? color(zone.zone) : VelaColor.dataTickEmpty)
                        .frame(width: max((proxy.size.width - 8) * zone.minutes / total, 0))
                }
            }
        }
        .frame(height: 10)
        .accessibilityElement()
        .accessibilityLabel(zones.sorted { $0.zone > $1.zone }
            .map { "Zone \($0.zone) \(Int($0.minutes.rounded())) Minuten" }.joined(separator: ", "))
    }

    private func color(_ zone: Int) -> Color {
        VelaColor.zones[min(max(zone - 1, 0), VelaColor.zones.count - 1)]
    }
}

// MARK: - Kalender-Heatmap

/// Ein Tag der Heatmap.
struct VelaHeatDay: Identifiable {
    let date: Date
    /// 0 = leer (Ruhe, kein Fehler), 1–4 = Intensität.
    let level: Int
    var missedPlanned = false
    var isToday = false
    var isFuture = false

    var id: Date { date }
}

/// Kalender-Heatmap (DESIGN.md §4): 7 Spalten, Zellen 36, Radius 8; 4 Stufen Tide + leer; verpasste geplante Einheit
/// = Ember-Rand; heute = Chalk-Ring. Tippen auf eine Zelle öffnet den Tag (`onSelect`).
struct VelaCalendarHeatmap: View {
    /// Wochen, je 7 Tage ab Montag.
    let weeks: [[VelaHeatDay]]
    var weekLabels: [String] = []
    var onSelect: ((Date) -> Void)?

    private let weekdays = ["Mo", "Di", "Mi", "Do", "Fr", "Sa", "So"]

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                if !weekLabels.isEmpty { Color.clear.frame(width: 36, height: 1) }
                ForEach(weekdays, id: \.self) { day in
                    Text(day).font(VelaFont.micro).foregroundStyle(VelaColor.textTertiary).frame(width: 36)
                }
            }
            ForEach(Array(weeks.enumerated()), id: \.offset) { index, week in
                HStack(spacing: 6) {
                    if !weekLabels.isEmpty {
                        Text(index < weekLabels.count ? weekLabels[index] : "")
                            .font(VelaFont.micro).foregroundStyle(VelaColor.textTertiary)
                            .frame(width: 36, alignment: .leading)
                    }
                    ForEach(week) { day in
                        cell(day)
                    }
                }
            }
        }
    }

    private func cell(_ day: VelaHeatDay) -> some View {
        let shape = RoundedRectangle(cornerRadius: VelaRadius.sm, style: .continuous)
        return Button {
            onSelect?(day.date)
        } label: {
            shape
                .fill(fill(day.level))
                .overlay(shape.strokeBorder(day.missedPlanned ? VelaColor.accentStrain : .clear, lineWidth: 1.5))
                .overlay(
                    RoundedRectangle(cornerRadius: VelaRadius.sm + 3, style: .continuous)
                        .strokeBorder(day.isToday ? VelaColor.textPrimary : .clear, lineWidth: 1.5)
                        .padding(-3)
                )
                .opacity(day.isFuture ? 0.35 : 1)
                .frame(width: 36, height: 36)
        }
        .buttonStyle(.plain)
        .disabled(onSelect == nil || day.isFuture)
        .accessibilityLabel(accessibility(day))
    }

    private func fill(_ level: Int) -> Color {
        guard level >= 1 else { return VelaColor.bgRaised }
        return VelaColor.heatLevels[min(level, 4) - 1]
    }

    private func accessibility(_ day: VelaHeatDay) -> String {
        let date = day.date.formatted(.dateTime.weekday(.wide).day().month(.wide))
        var parts = [date]
        parts.append(day.level == 0 ? "Ruhe" : "Stufe \(day.level) von 4")
        if day.missedPlanned { parts.append("geplant, verpasst") }
        if day.isToday { parts.append("heute") }
        return parts.joined(separator: ", ")
    }
}

// MARK: - Maßstab

/// Marke auf dem Maßstab.
struct VelaScaleMarker: Identifiable {
    let value: Double
    let label: String
    var color: Color = VelaColor.textPrimary
    /// Marke über dem Maßstab hervorheben (längerer Strich).
    var emphasized = true

    var id: String { label + "\(value)" }
}

/// Linearer Teilstrich-Maßstab mit Markern (DESIGN.md §4): z. B. AyriAge vs. Kalenderalter, Bestzeit alt vs. neu,
/// Prognose vs. Ziel. Die Strecke zwischen den ersten beiden Markern liegt in tide.600.
struct VelaScaleStrip: View {
    let range: ClosedRange<Double>
    let markers: [VelaScaleMarker]
    var tickCount: Int = 26
    var showsSpan = true
    var minLabel: String?
    var maxLabel: String?
    var accessibilityText: String

    var body: some View {
        VStack(spacing: VelaSpace.s2) {
            GeometryReader { proxy in
                let width = proxy.size.width
                ZStack(alignment: .leading) {
                    ForEach(0..<tickCount, id: \.self) { index in
                        let x = width * CGFloat(index) / CGFloat(max(tickCount - 1, 1))
                        let major = index % 5 == 0
                        Rectangle()
                            .fill(inSpan(fraction: Double(index) / Double(max(tickCount - 1, 1))) ? VelaColor.scaleSpan : VelaColor.dataNeutral)
                            .frame(width: 1.5, height: major ? 16 : 10)
                            .position(x: x, y: 20)
                    }
                    ForEach(markers) { marker in
                        Rectangle()
                            .fill(marker.color)
                            .frame(width: 3, height: marker.emphasized ? 26 : 20)
                            .position(x: width * fraction(marker.value), y: 20)
                    }
                }
            }
            .frame(height: 34)
            HStack {
                Text(minLabel ?? format(range.lowerBound))
                Spacer()
                if let middle = markers.dropFirst().first {
                    Text(middle.label)
                    Spacer()
                }
                Text(maxLabel ?? format(range.upperBound))
            }
            .font(VelaFont.labelRegular)
            .foregroundStyle(VelaColor.textSecondary)
            .monospacedDigit()
        }
        .accessibilityElement()
        .accessibilityLabel(accessibilityText)
    }

    private func fraction(_ value: Double) -> CGFloat {
        let span = range.upperBound - range.lowerBound
        guard span > 0 else { return 0 }
        return CGFloat(min(max((value - range.lowerBound) / span, 0), 1))
    }

    private func inSpan(fraction value: Double) -> Bool {
        guard showsSpan, markers.count >= 2 else { return false }
        let a = Double(fraction(markers[0].value))
        let b = Double(fraction(markers[1].value))
        return value >= min(a, b) && value <= max(a, b)
    }

    private func format(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0)))
    }
}

/// Beispieldaten der Vorschau in einfachen Einzelschritten (schnelle Typprüfung).
private func previewHeatWeeks() -> [[VelaHeatDay]] {
    var weeks: [[VelaHeatDay]] = []
    for week in 0..<3 {
        var days: [VelaHeatDay] = []
        for day in 0..<7 {
            let offset = Double(week * 7 + day) * 86_400
            let level = (week + day) % 5
            let missed = week == 1 && day == 4
            let today = week == 2 && day == 3
            let future = week == 2 && day > 3
            days.append(VelaHeatDay(date: Date().addingTimeInterval(offset), level: level,
                                    missedPlanned: missed, isToday: today, isFuture: future))
        }
        weeks.append(days)
    }
    return weeks
}

#Preview("Meter & Co.") {
    ScrollView {
        VStack(alignment: .leading, spacing: VelaSpace.s6) {
            VelaMeterRow(title: "Aktive Minuten", value: 34, goal: 45, valueText: "34", goalText: "45 min")
            VelaMeterRow(title: "Einheiten diese Woche", value: 5, goal: 4, valueText: "5", goalText: "4 · Ziel erreicht", ticks: 4)
            VelaMeterRow(title: "Fett", value: 81, goal: 75, valueText: "81", goalText: "75 g", color: VelaColor.textPrimary,
                         overGoalIsWarning: true)
            HStack(spacing: VelaSpace.s4) {
                VelaSparkline(values: [52, 50, 49, 51, 48, nil, 47, 48]).frame(width: 120, height: 32)
                VelaSparkline(values: [61, 63, 66, 64, 68, 70, 71]).frame(width: 56, height: 16)
            }
            VelaZoneBar(zones: [
                VelaZoneValue(zone: 5, name: "Maximal", range: "175–191", minutes: 5),
                VelaZoneValue(zone: 4, name: "Schwelle", range: "162–174", minutes: 23),
                VelaZoneValue(zone: 3, name: "Tempo", range: "147–161", minutes: 12),
                VelaZoneValue(zone: 2, name: "Grundlage", range: "128–146", minutes: 9),
                VelaZoneValue(zone: 1, name: "Locker", range: "< 128", minutes: 3)
            ])
            VelaZoneBar(zones: [
                VelaZoneValue(zone: 1, name: "", range: "", minutes: 3),
                VelaZoneValue(zone: 2, name: "", range: "", minutes: 9),
                VelaZoneValue(zone: 3, name: "", range: "", minutes: 12),
                VelaZoneValue(zone: 4, name: "", range: "", minutes: 23),
                VelaZoneValue(zone: 5, name: "", range: "", minutes: 5)
            ], style: .compact)
            VelaScaleStrip(range: 20...45, markers: [
                VelaScaleMarker(value: 27.4, label: "AyriAge 27,4", color: VelaColor.accentRecovery),
                VelaScaleMarker(value: 32, label: "Kalenderalter 32", color: VelaColor.stateMid)
            ], accessibilityText: "AyriAge 27,4, Kalenderalter 32")
            VelaCalendarHeatmap(weeks: previewHeatWeeks(), weekLabels: ["7.9.", "14.9.", "21.9."])
        }
        .padding(VelaLayout.margin)
    }
    .background(VelaColor.bgBase)
}
