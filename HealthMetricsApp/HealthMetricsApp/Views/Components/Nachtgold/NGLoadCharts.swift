import SwiftUI

// Belastungs-Grafiken (bundle.js `LoadDay`, `LoadZones`, `LoadSplit`, `LoadHistory`, `LoadCurve`). Der Zielbereich ist
// überall der Bezugspunkt (gestricheltes Band), weil die Skala 0–21 nicht linear ist.

/// Namen der Pulszonen wie im Training.
enum NGPulseZoneText {
    static let names = ["Regeneration", "Grundlage", "Aerob", "Schwelle", "Maximal"]
    static let percents: [(low: Int, high: Int)] = [(low: 50, high: 60), (low: 60, high: 70), (low: 70, high: 80),
                                                    (low: 80, high: 90), (low: 90, high: 100)]
    static let points: [Double] = [0.5, 1, 2, 3.5, 5]
}

// MARK: - Zielband

/// Gestricheltes Band in `copper` zwischen zwei Höhen.
struct NGTargetBand: View {
    var label: String?

    var body: some View {
        Rectangle()
            .fill(Color(ngRed: 224, 138, 90, 0.12))
            .overlay(alignment: .top) { NGDashLine(color: Color(ngRed: 224, 138, 90, 0.45)) }
            .overlay(alignment: .bottom) { NGDashLine(color: Color(ngRed: 224, 138, 90, 0.45)) }
            .overlay(alignment: .trailing) {
                if let label {
                    Text(label)
                        .font(NGFont.fixed(11, weight: 600, tabular: false))
                        .foregroundStyle(NGColor.copperLight)
                        .padding(.trailing, 4)
                }
            }
    }
}

// MARK: - LoadDay

/// Ein Training auf der Tageskurve.
struct NGLoadWorkout: Identifiable {
    let id: UUID
    var label: String
    var start: Date
    var end: Date
    /// Minuten je Zone 1–5.
    var zoneMinutes: [Double]
    /// Eigene Belastung 0–21.
    var strain: Double
}

/// Die Belastung über den Tag (0–24 Uhr): steigt mit jeder Minute erhöhten Pulses, Trainings hell und benannt, ein
/// Punkt bei jetzt, gepunktet der Rest des Tages, dahinter das Zielband. Abfahren zeigt „8:40 · 4,9“.
struct NGLoadDay: View {
    /// Belastung nach jedem Pulswert.
    let points: [(date: Date, strain: Double)]
    let day: Date
    let now: Date
    var target: ClosedRange<Double>
    var workouts: [NGLoadWorkout] = []
    var height: CGFloat = 240
    var delay: Double = 0.5

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var ready = false
    @State private var scrub: Double?
    @State private var resetTask: Task<Void, Never>?

    private let bottomAxis: CGFloat = 26
    private let topPad: CGFloat = 10

    private var isToday: Bool { Calendar.current.isDate(day, inSameDayAs: now) }
    private var endMinute: Double {
        isToday ? minute(now) : 1440
    }

    private func minute(_ date: Date) -> Double {
        min(1440, max(0, date.timeIntervalSince(Calendar.current.startOfDay(for: day)) / 60))
    }

    /// Belastung zu einer Minute (letzter Wert davor).
    private func strain(at value: Double) -> Double {
        var result = 0.0
        for point in points where minute(point.date) <= value { result = point.strain }
        return result
    }

    var body: some View {
        let last = points.last?.strain ?? 0
        GeometryReader { proxy in
            let width = proxy.size.width
            let plotHeight = height - bottomAxis - topPad
            let x: (Double) -> CGFloat = { width * CGFloat($0 / 1440) }
            let y: (Double) -> CGFloat = { topPad + plotHeight * CGFloat(1 - min(21, max(0, $0)) / 21) }
            let line = Path { path in
                path.move(to: CGPoint(x: 0, y: y(0)))
                for point in points where minute(point.date) <= endMinute {
                    path.addLine(to: CGPoint(x: x(minute(point.date)), y: y(point.strain)))
                }
                path.addLine(to: CGPoint(x: x(endMinute), y: y(last)))
            }
            let area = Path { path in
                path.addPath(line)
                path.addLine(to: CGPoint(x: x(endMinute), y: y(0)))
                path.addLine(to: CGPoint(x: 0, y: y(0)))
                path.closeSubpath()
            }
            ZStack(alignment: .topLeading) {
                // Raster: 21 oben, Stundenlinien
                NGDashLine(color: Color(ngRed: 247, 243, 236, 0.12), dash: [1, 3])
                    .frame(width: width)
                    .offset(y: y(21))
                Text("21")
                    .font(NGFont.fixed(10, weight: 600))
                    .foregroundStyle(NGColor.inkMuted)
                    .offset(y: y(21) - 14)
                ForEach([6.0, 12.0, 18.0], id: \.self) { hour in
                    Rectangle()
                        .fill(Color(ngRed: 247, 243, 236, 0.05))
                        .frame(width: 0.5, height: plotHeight)
                        .offset(x: x(hour * 60), y: topPad)
                }
                NGTargetBand(label: "Ziel")
                    .frame(width: width, height: max(1, y(target.lowerBound) - y(target.upperBound)))
                    .offset(y: y(target.upperBound))

                area
                    .fill(LinearGradient(colors: [NGColor.copper.opacity(0.32), NGColor.copper.opacity(0)],
                                         startPoint: .top, endPoint: .bottom))
                    .opacity(ready ? 1 : 0)
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.8).delay(1.0), value: ready)
                line
                    .trim(from: 0, to: ready ? 1 : 0)
                    .stroke(NGColor.copper, style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))
                    .shadow(color: NGColor.copper.opacity(0.5), radius: 4)
                    .animation(reduceMotion ? nil : NGMotion.travel(1.8), value: ready)

                // Trainings hell, mit Namen
                ForEach(workouts) { workout in
                    let from = minute(workout.start)
                    let to = min(minute(workout.end), endMinute)
                    if to > from {
                        Path { path in
                            path.move(to: CGPoint(x: x(from), y: y(strain(at: from))))
                            for point in points {
                                let m = minute(point.date)
                                if m > from, m <= to { path.addLine(to: CGPoint(x: x(m), y: y(point.strain))) }
                            }
                        }
                        .stroke(NGColor.copperLight, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
                        .shadow(color: NGColor.copperLight.opacity(0.6), radius: 5)
                        .opacity(ready ? 1 : 0)
                        .animation(reduceMotion ? nil : .easeOut(duration: 0.5).delay(1.6), value: ready)
                        Text(workout.label)
                            .font(NGFont.fixed(11, weight: 600, tabular: false))
                            .foregroundStyle(NGColor.ink)
                            .padding(.horizontal, 8)
                            .frame(height: 20)
                            .background(Capsule().fill(Color(ngRed: 12, 10, 8, 0.7)))
                            .fixedSize()
                            .frame(width: 120)
                            .offset(x: min(width - 120, max(0, x((from + to) / 2) - 60)), y: y(strain(at: to)) - 30)
                            .opacity(ready ? 1 : 0)
                            .animation(reduceMotion ? nil : .easeOut(duration: 0.5).delay(1.7), value: ready)
                    }
                }

                // Rest des Tages gepunktet, Punkt bei jetzt
                if isToday {
                    Path { path in
                        path.move(to: CGPoint(x: x(endMinute), y: y(last)))
                        path.addLine(to: CGPoint(x: width, y: y(last)))
                    }
                    .stroke(NGColor.copper.opacity(0.6), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [1, 5]))
                    .opacity(ready ? 1 : 0)
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.5).delay(1.8), value: ready)
                    ZStack {
                        NGHalo(color: NGColor.copper, duration: 3)
                        Circle()
                            .fill(NGColor.copperLight)
                            .overlay(Circle().stroke(NGColor.ground, lineWidth: 2).padding(-1))
                    }
                    .frame(width: 10, height: 10)
                    .position(x: x(endMinute), y: y(last))
                    .opacity(ready ? 1 : 0)
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.5).delay(1.9), value: ready)
                }

                // Achse
                ForEach([0, 6, 12, 18, 24], id: \.self) { hour in
                    Text("\(hour)")
                        .font(NGFont.fixed(11, weight: 600))
                        .foregroundStyle(NGColor.inkMuted)
                        .fixedSize()
                        .frame(width: 24, alignment: hour == 0 ? .leading : (hour == 24 ? .trailing : .center))
                        .offset(x: hour == 0 ? 0 : (hour == 24 ? width - 24 : x(Double(hour) * 60) - 12), y: height - 16)
                }

                if let scrub {
                    Rectangle()
                        .fill(Color(ngRed: 247, 243, 236, 0.35))
                        .frame(width: 1, height: plotHeight)
                        .offset(x: x(scrub), y: topPad)
                    Text(clock(scrub) + " · " + VelaFormat.decimal(strain(at: scrub), 1))
                        .ngFont(.meta)
                        .foregroundStyle(NGColor.ink)
                        .padding(.horizontal, 11)
                        .frame(height: 26)
                        .background(Capsule().fill(NGColor.surface))
                        .overlay(Capsule().strokeBorder(NGColor.hairlineStrong, lineWidth: 0.5))
                        .fixedSize()
                        .frame(width: 110)
                        .offset(x: min(width - 110, max(0, x(scrub) - 55)), y: -30)
                }
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        resetTask?.cancel()
                        let m = min(endMinute, max(0, Double(value.location.x / max(width, 1)) * 1440))
                        let stepped = (m / 5).rounded() * 5
                        if stepped != scrub {
                            scrub = stepped
                            if Int(stepped) % 60 == 0 { Feedback.ng(.snap) }
                        }
                    }
                    .onEnded { _ in
                        resetTask = Task { @MainActor in
                            try? await Task.sleep(for: .milliseconds(1100))
                            guard !Task.isCancelled else { return }
                            scrub = nil
                        }
                    }
            )
        }
        .frame(height: height)
        .ngReady($ready, delay: delay)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Belastung über den Tag, jetzt \(VelaFormat.decimal(last, 1)), Ziel \(VelaFormat.range(target))")
        .onDisappear { resetTask?.cancel() }
    }

    private func clock(_ minutes: Double) -> String {
        let total = Int(minutes)
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}

// MARK: - LoadZones

/// Zeit in den Pulszonen: fünf Zeilen mit Minuten und Balken (von Zone 1 bis 5 kräftiger); aufgeklappt Puls, Anteil am
/// Maximalpuls und Punkte. Unten der Maximalpuls und „Maximalpuls anpassen“.
struct NGLoadZones: View {
    /// Minuten je Zone 1–5.
    let minutes: [Double]
    let maxHeartRate: Double
    var estimated = true
    var onAdjust: (() -> Void)?

    @State private var openZone: Int?
    @State private var ready = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var load: Double {
        zip(minutes, NGPulseZoneText.points).reduce(0) { $0 + $1.0 * $1.1 }
    }

    private var lead: String {
        let low = (minutes.first ?? 0) + (minutes.count > 1 ? minutes[1] : 0)
        let total = minutes.reduce(0, +)
        let zone4 = Int((minutes.count > 3 ? minutes[3] : 0).rounded())
        let zone5 = Int((minutes.count > 4 ? minutes[4] : 0).rounded())
        guard total > 0 else { return "Heute noch keine Zeit mit erhöhtem Puls." }
        var text = low / total >= 0.8 ? "Fast alles in Zone 1 und 2." : "Ein guter Teil lag über Zone 2."
        text += " In Zone 4 warst du \(zone4 == 1 ? "1 Minute" : "\(zone4) Minuten"), "
        text += zone5 == 0 ? "in Zone 5 gar nicht." : "in Zone 5 \(zone5 == 1 ? "1 Minute" : "\(zone5) Minuten")."
        return text
    }

    var body: some View {
        let peak = max(minutes.max() ?? 0, 1)
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Zeit in den Pulszonen")
                    .ngFont(.sectionTitle)
                    .foregroundStyle(NGColor.ink)
                    .accessibilityAddTraits(.isHeader)
                Text(lead)
                    .ngFont(.body)
                    .foregroundStyle(NGColor.inkBody)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 14)
            .padding(.top, 12)
            .padding(.bottom, 8)

            ForEach(0..<5, id: \.self) { zone in
                let value = zone < minutes.count ? minutes[zone] : 0
                let open = openZone == zone
                VStack(alignment: .leading, spacing: 10) {
                    Button {
                        Feedback.ng(.veryLight)
                        withAnimation(reduceMotion ? nil : NGMotion.luxe(NGMotion.expand)) { openZone = open ? nil : zone }
                    } label: {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                Text("Zone \(zone + 1)")
                                    .font(Font(NGFont.uiFont(size: NGFont.size(.body), weight: 600, tabular: false)))
                                    .foregroundStyle(NGColor.ink)
                                Text(NGPulseZoneText.names[zone])
                                    .ngFont(.meta)
                                    .foregroundStyle(NGColor.inkMuted)
                                Spacer(minLength: 0)
                                Text(VelaFormat.integer(value))
                                    .ngFont(.vitalValue)
                                    .foregroundStyle(value > 0 ? NGColor.ink : NGColor.inkMuted)
                                Text("min")
                                    .ngFont(.meta)
                                    .foregroundStyle(NGColor.inkMuted)
                            }
                            GeometryReader { proxy in
                                ZStack(alignment: .leading) {
                                    Capsule(style: .continuous).fill(NGColor.rangeGroove)
                                    Capsule(style: .continuous)
                                        .fill(NGColor.pulseZones[zone])
                                        .shadow(color: zone == 4 ? NGColor.copperLight.opacity(0.6) : .clear, radius: 5)
                                        .frame(width: proxy.size.width * CGFloat(value / peak))
                                        .scaleEffect(x: ready ? 1 : 0, y: 1, anchor: .leading)
                                        .animation(reduceMotion ? nil : NGMotion.luxe(0.9).delay(Double(zone) * 0.08), value: ready)
                                }
                            }
                            .frame(height: 6)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 13)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.ngRow)
                    .accessibilityLabel("Zone \(zone + 1), \(NGPulseZoneText.names[zone]), \(VelaFormat.integer(value)) Minuten")

                    if open {
                        Text(zoneDetail(zone, minutes: value))
                            .font(Font(NGFont.uiFont(size: 14, weight: 400, tabular: false)))
                            .foregroundStyle(NGColor.inkBody)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, 14)
                            .padding(.bottom, 14)
                            .transition(.opacity)
                    }
                }
                .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(open ? NGColor.rowOpen : .clear))
                .overlay(alignment: .top) {
                    Rectangle().fill(NGColor.hairlineStrong).frame(height: 0.5).padding(.horizontal, 14)
                        .opacity(zone > 0 && !open && openZone != zone - 1 ? 1 : 0)
                }
            }

            VStack(alignment: .leading, spacing: 2) {
                Text("Die Zonen kommen aus deinem Maximalpuls von \(VelaFormat.integer(maxHeartRate))" + (estimated ? ", geschätzt aus deinem Alter." : ", von dir eingetragen."))
                    .ngFont(.meta)
                    .foregroundStyle(NGColor.inkMuted)
                    .fixedSize(horizontal: false, vertical: true)
                if let onAdjust {
                    NGTextButton("Maximalpuls anpassen", icon: .chevron, action: onAdjust)
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 12)
            .overlay(alignment: .top) {
                Rectangle().fill(NGColor.hairlineStrong).frame(height: 0.5).padding(.horizontal, 14)
            }
        }
        .padding(6)
        .ngMaterial()
        .ngReady($ready, delay: 0.3)
    }

    private func zoneDetail(_ zone: Int, minutes: Double) -> String {
        let range = NGPulseZoneText.percents[zone]
        let low = Int((maxHeartRate * Double(range.low) / 100).rounded())
        let high = Int((maxHeartRate * Double(range.high) / 100).rounded())
        let pulse = zone == 4 ? "ab \(low) bpm" : "\(low)–\(high) bpm"
        let percent = zone == 4 ? "ab 90 %" : "\(range.low)–\(range.high) %"
        let points = NGPulseZoneText.points[zone]
        let earned = minutes * points
        let pointsText = VelaFormat.decimal(points, points.truncatingRemainder(dividingBy: 1) == 0 ? 0 : 1)
        return "\(pulse), \(percent) deines Maximalpulses. Jede Minute zählt \(pointsText) Punkte, heute \(VelaFormat.integer(earned)) von \(VelaFormat.integer(load))."
    }
}

// MARK: - LoadSplit

/// Wie viel der Tageslast aus dem Training kam und wie viel aus dem Alltag; darunter jedes Workout mit Zeit,
/// Zonenmischung und eigener Belastung.
struct NGLoadSplit: View {
    /// Tageslast gesamt.
    let load: Double
    let workouts: [NGLoadWorkout]

    @State private var ready = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private func workoutLoad(_ workout: NGLoadWorkout) -> Double {
        zip(workout.zoneMinutes, NGPulseZoneText.points).reduce(0) { $0 + $1.0 * $1.1 }
    }

    var body: some View {
        let training = min(load, workouts.reduce(0) { $0 + workoutLoad($1) })
        let share = load > 0 ? training / load : 0
        let percent = Int((share * 100).rounded())
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Training und Alltag")
                    .ngFont(.sectionTitle)
                    .foregroundStyle(NGColor.ink)
                    .accessibilityAddTraits(.isHeader)
                Text(lead(share: share))
                    .ngFont(.body)
                    .foregroundStyle(NGColor.inkBody)
                    .fixedSize(horizontal: false, vertical: true)
            }
            VStack(spacing: 8) {
                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        Capsule(style: .continuous).fill(NGColor.fillStrong)
                        Capsule(style: .continuous)
                            .fill(NGColor.copper)
                            .frame(width: proxy.size.width * CGFloat(share))
                            .scaleEffect(x: ready ? 1 : 0, y: 1, anchor: .leading)
                            .animation(reduceMotion ? nil : NGMotion.luxe(0.9), value: ready)
                    }
                }
                .frame(height: 12)
                HStack {
                    legend("Training", percent: percent, color: NGColor.copper)
                    Spacer()
                    legend("Alltag", percent: 100 - percent, color: NGColor.fillStrong)
                }
            }
            ForEach(workouts) { workout in
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .center) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(workout.label)
                                .font(Font(NGFont.uiFont(size: NGFont.size(.body), weight: 600, tabular: false)))
                                .foregroundStyle(NGColor.ink)
                            Text("\(PremiumFormat.time(workout.start)) · \(Int((workout.end.timeIntervalSince(workout.start) / 60).rounded())) min")
                                .ngFont(.meta)
                                .foregroundStyle(NGColor.inkMuted)
                        }
                        Spacer()
                        Text(VelaFormat.decimal(workout.strain, 1))
                            .ngFont(.vitalValue)
                            .foregroundStyle(NGColor.copperLight)
                    }
                    zoneMix(workout.zoneMinutes)
                        .frame(width: 132, height: 4)
                }
                .padding(.top, 12)
                .overlay(alignment: .top) { Rectangle().fill(NGColor.hairlineStrong).frame(height: 0.5) }
                .accessibilityElement(children: .combine)
            }
        }
        .padding(18)
        .ngMaterial()
        .ngReady($ready, delay: 0.3)
    }

    private func legend(_ title: String, percent: Int, color: Color) -> some View {
        HStack(spacing: 6) {
            NGDot(color: color)
            Text(title)
                .ngFont(.callout)
                .foregroundStyle(NGColor.inkBody)
            Text("\(percent) %")
                .ngFont(.callout)
                .monospacedDigit()
                .foregroundStyle(NGColor.ink)
        }
    }

    private func zoneMix(_ minutes: [Double]) -> some View {
        let total = max(minutes.reduce(0, +), 0.0001)
        return GeometryReader { proxy in
            HStack(spacing: 2) {
                ForEach(0..<min(5, minutes.count), id: \.self) { zone in
                    if minutes[zone] > 0 {
                        Capsule(style: .continuous)
                            .fill(NGColor.pulseZones[zone])
                            .frame(width: max(2, (proxy.size.width - 8) * CGFloat(minutes[zone] / total)))
                    }
                }
            }
        }
    }

    private func lead(share: Double) -> String {
        guard let biggest = workouts.max(by: { workoutLoad($0) < workoutLoad($1) }) else { return "" }
        let name = biggest.label
        if share >= 0.75 { return "Fast alles kam vom Training (\(name))." }
        if share >= 0.5 { return "Gut die Hälfte kam vom Training (\(name))." }
        if share >= 0.25 { return "Ein Teil kam vom Training (\(name)), der Rest aus dem Alltag." }
        return "Das meiste kam aus dem Alltag, das Training (\(name)) war ruhig."
    }
}

// MARK: - LoadHistory

/// Belastung der letzten 30 Tage; dahinter je Tag der Zielkorridor aus der Erholung dieses Tages. Im Ziel `copper`,
/// darunter `fill-strong`, darüber `copper-light`. Heute blendet oben aus, solange der Tag läuft.
struct NGLoadHistory: View {
    let values: [Double]
    let targets: [ClosedRange<Double>]
    let labels: [String]
    var partialToday = true
    var height: CGFloat = 128

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var ready = false
    @State private var scrub: Int?
    @State private var resetTask: Task<Void, Never>?

    private var hits: Int {
        zip(values, targets).filter { $0.1.contains($0.0) }.count
    }

    var body: some View {
        let count = values.count
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Letzte 30 Tage")
                        .ngFont(.sectionTitle)
                        .foregroundStyle(NGColor.ink)
                        .accessibilityAddTraits(.isHeader)
                    Text("An \(hits) von \(count) Tagen im Ziel")
                        .ngFont(.meta)
                        .foregroundStyle(NGColor.inkMuted)
                }
                Spacer()
                if let scrub, values.indices.contains(scrub) {
                    VStack(alignment: .trailing, spacing: 0) {
                        Text(labels.indices.contains(scrub) ? labels[scrub] : "")
                            .ngFont(.meta)
                            .foregroundStyle(NGColor.inkSoft)
                        Text(VelaFormat.decimal(values[scrub], 1) + (targets.indices.contains(scrub) ? " · Ziel " + VelaFormat.range(targets[scrub]) : ""))
                            .ngFont(.callout)
                            .monospacedDigit()
                            .foregroundStyle(NGColor.ink)
                    }
                }
            }
            GeometryReader { proxy in
                let width = proxy.size.width
                let gap: CGFloat = 3
                let barWidth = count > 0 ? (width - gap * CGFloat(count - 1)) / CGFloat(count) : 0
                let y: (Double) -> CGFloat = { height * CGFloat(min(1, max(0, $0 / 21))) }
                ZStack(alignment: .bottomLeading) {
                    ForEach(Array(values.enumerated()), id: \.offset) { index, value in
                        let target = targets.indices.contains(index) ? targets[index] : 8...12
                        let left = CGFloat(index) * (barWidth + gap)
                        let on = index == (scrub ?? count - 1)
                        let color: Color = value > target.upperBound ? NGColor.copperLight
                            : (value >= target.lowerBound ? NGColor.copper : NGColor.fillStrong)
                        let partial = partialToday && index == count - 1
                        let topFade: Double = partial ? 0.3 : 1
                        let fadeStop: Double = partial ? 0.45 : 0
                        let barOpacity: Double = scrub == nil || on ? 1 : 0.32
                        // Zielkorridor des Tages
                        NGTargetBand()
                            .frame(width: barWidth + gap, height: max(1, y(target.upperBound) - y(target.lowerBound)))
                            .offset(x: left - gap / 2, y: -y(target.lowerBound))
                            .opacity(0.8)
                        UnevenRoundedRectangle(topLeadingRadius: 3, bottomLeadingRadius: 1.5,
                                               bottomTrailingRadius: 1.5, topTrailingRadius: 3, style: .continuous)
                            .fill(color)
                            .mask(
                                LinearGradient(stops: [
                                    .init(color: .black.opacity(topFade), location: 0),
                                    .init(color: .black, location: fadeStop)
                                ], startPoint: .top, endPoint: .bottom)
                            )
                            .frame(width: barWidth, height: max(2, y(value)))
                            .opacity(barOpacity)
                            .scaleEffect(x: 1, y: ready ? 1 : 0, anchor: .bottom)
                            .offset(x: left)
                            .animation(reduceMotion ? nil : NGMotion.luxe(0.7).delay(Double(index) * 0.014), value: ready)
                            .animation(.easeOut(duration: 0.22), value: scrub)
                    }
                }
                .frame(width: width, height: height, alignment: .bottomLeading)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            resetTask?.cancel()
                            guard count > 0 else { return }
                            let index = min(count - 1, max(0, Int(value.location.x / max(width, 1) * CGFloat(count))))
                            if index != scrub {
                                scrub = index
                                Feedback.ng(.snap)
                            }
                        }
                        .onEnded { _ in
                            resetTask = Task { @MainActor in
                                try? await Task.sleep(for: .milliseconds(1100))
                                guard !Task.isCancelled else { return }
                                scrub = nil
                            }
                        }
                )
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
        .ngReady($ready, delay: 0.3)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Letzte 30 Tage, an \(hits) von \(count) Tagen im Ziel")
        .onDisappear { resetTask?.cancel() }
    }
}

// MARK: - LoadCurve

/// Die Sättigungskurve: wie aus der Tageslast die Belastung 0–21 wird; heute als Punkt, Abfahren wandert über die
/// Kurve („Tageslast 150 → 13,1“).
struct NGLoadCurve: View {
    var load: Double
    var target: ClosedRange<Double>
    var maxLoad: Double = 450
    var height: CGFloat = 190

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var ready = false
    @State private var scrub: Double?

    private let left: CGFloat = 22
    private let bottom: CGFloat = 22

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let plotWidth = width - left
            let plotHeight = height - bottom - 8
            let x: (Double) -> CGFloat = { left + plotWidth * CGFloat(min(1, max(0, $0 / maxLoad))) }
            let y: (Double) -> CGFloat = { 8 + plotHeight * CGFloat(1 - min(21, max(0, $0)) / 21) }
            let curve = Path { path in
                for step in 0...90 {
                    let value = maxLoad * Double(step) / 90
                    let point = CGPoint(x: x(value), y: y(StrainScoreCalculator.strain(forLoad: value)))
                    if step == 0 { path.move(to: point) } else { path.addLine(to: point) }
                }
            }
            let shown = scrub ?? load
            let shownStrain = StrainScoreCalculator.strain(forLoad: shown)
            ZStack(alignment: .topLeading) {
                NGTargetBand()
                    .frame(width: plotWidth, height: max(1, y(target.lowerBound) - y(target.upperBound)))
                    .offset(x: left, y: y(target.upperBound))
                curve
                    .trim(from: 0, to: ready ? 1 : 0)
                    .stroke(NGColor.copper, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                    .animation(reduceMotion ? nil : NGMotion.travel(), value: ready)
                Text("21").offset(y: y(21) - 7)
                Text("0").offset(y: y(0) - 7)
                ForEach([0.0, 150.0, 300.0], id: \.self) { value in
                    Text(VelaFormat.integer(value))
                        .fixedSize()
                        .offset(x: x(value) - (value == 0 ? 0 : 10), y: height - 14)
                }
                Text("450 Tageslast")
                    .fixedSize()
                    .frame(width: width, alignment: .trailing)
                    .offset(y: height - 14)
                ZStack {
                    NGHalo(color: NGColor.copperLight)
                    Circle()
                        .fill(NGColor.copperLight)
                        .overlay(Circle().stroke(NGColor.ground, lineWidth: 2).padding(-1))
                }
                .frame(width: 10, height: 10)
                .position(x: x(shown), y: y(shownStrain))
                .opacity(ready ? 1 : 0)
                Text(scrub == nil ? "Heute " + VelaFormat.decimal(shownStrain, 1)
                     : "Tageslast \(VelaFormat.integer(shown)) → \(VelaFormat.decimal(shownStrain, 1))")
                    .font(NGFont.fixed(12, weight: 700, tabular: true))
                    .foregroundStyle(NGColor.copperLight)
                    .fixedSize()
                    .frame(width: 180, alignment: .leading)
                    .offset(x: min(width - 180, x(shown) + 10), y: y(shownStrain) + 8)
                    .opacity(ready ? 1 : 0)
            }
            .font(NGFont.fixed(10, weight: 600))
            .foregroundStyle(NGColor.inkMuted)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        scrub = min(maxLoad, max(0, Double((value.location.x - left) / max(plotWidth, 1)) * maxLoad))
                    }
                    .onEnded { _ in scrub = nil }
            )
        }
        .frame(height: height)
        .ngReady($ready, delay: 0.1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Sättigungskurve: Tageslast \(VelaFormat.integer(load)) ergibt Belastung \(VelaFormat.decimal(StrainScoreCalculator.strain(forLoad: load), 1)).")
    }
}
