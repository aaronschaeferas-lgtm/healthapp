import SwiftUI

// Schlaf-Grafiken (bundle.js `NightCurve`, `SleepWindows`): die Nacht als eine Linie über vier Bahnen und die
// Schlafenszeiten der letzten 14 Nächte untereinander.

// MARK: - Phasen der Nacht

/// Eine Bahn der Nachtlinie (von oben nach unten).
enum NGSleepLane: Int, CaseIterable {
    case awake, rem, core, deep

    var label: String {
        switch self {
        case .awake: return "Wach"
        case .rem: return "REM"
        case .core: return "Kern"
        case .deep: return "Tief"
        }
    }

    var name: String {
        switch self {
        case .awake: return "Wach"
        case .rem: return "REM-Schlaf"
        case .core: return "Kernschlaf"
        case .deep: return "Tiefschlaf"
        }
    }

    init?(stage: SleepStage) {
        switch stage {
        case .awake: self = .awake
        case .rem: self = .rem
        case .core, .unspecified: self = .core
        case .deep: self = .deep
        case .inBed: return nil
        }
    }
}

/// Ein Abschnitt der Nacht: Bahn und Dauer in Minuten.
struct NGNightSegment: Equatable {
    var lane: NGSleepLane
    var minutes: Double
}

enum NGNight {
    /// Abschnitte in zeitlicher Reihenfolge aus den Schlafphasen; Lücken zwischen den Phasen zählen als wach,
    /// gleiche Bahnen hintereinander werden zusammengelegt.
    static func segments(_ samples: [SleepStageSample]) -> (start: Date?, segments: [NGNightSegment]) {
        let staged = samples
            .compactMap { sample in NGSleepLane(stage: sample.stage).map { (sample: sample, lane: $0) } }
            .sorted { $0.sample.startDate < $1.sample.startDate }
        guard let first = staged.first else { return (start: nil, segments: []) }
        var result: [NGNightSegment] = []
        var cursor = first.sample.startDate
        func append(_ lane: NGSleepLane, _ minutes: Double) {
            guard minutes > 0.1 else { return }
            if let last = result.last, last.lane == lane {
                result[result.count - 1].minutes += minutes
            } else {
                result.append(NGNightSegment(lane: lane, minutes: minutes))
            }
        }
        for item in staged {
            let start = max(item.sample.startDate, cursor)
            if start > cursor { append(.awake, start.timeIntervalSince(cursor) / 60) }
            let end = max(item.sample.endDate, start)
            append(item.lane, end.timeIntervalSince(start) / 60)
            cursor = max(cursor, end)
        }
        return (start: first.sample.startDate, segments: result)
    }
}

// MARK: - NightCurve

/// Die Nacht als eine Linie: oben wach, darunter REM, Kern und unten Tiefschlaf; je tiefer, desto dunkler das Blau
/// unter der Linie. Beschriftet sind nur Einschlafen und Aufstehen; Abfahren zeigt Uhrzeit und Phase.
struct NGNightCurve: View {
    let start: Date
    let segments: [NGNightSegment]
    var height: CGFloat = 250
    var delay: Double = 0.3

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var ready = false
    @State private var scrub: Double?
    @State private var resetTask: Task<Void, Never>?

    private let labelWidth: CGFloat = 38
    private let top: CGFloat = 14
    private let bottom: CGFloat = 30

    private var total: Double { max(segments.reduce(0) { $0 + $1.minutes }, 1) }

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let plotWidth = max(120, width - labelWidth)
            let step = (height - top - bottom) / 3
            let x: (Double) -> CGFloat = { labelWidth + CGFloat($0 / total) * plotWidth }
            let y: (NGSleepLane) -> CGFloat = { top + CGFloat($0.rawValue) * step }
            let line = linePath(x: x, y: y, plotWidth: plotWidth)
            let area = Path { path in
                path.addPath(line)
                path.addLine(to: CGPoint(x: x(total), y: top - 14))
                path.addLine(to: CGPoint(x: x(0), y: top - 14))
                path.closeSubpath()
            }
            let hot = scrub.flatMap(lane(at:))
            ZStack(alignment: .topLeading) {
                ForEach(NGSleepLane.allCases, id: \.rawValue) { lane in
                    Rectangle()
                        .fill(Color(ngRed: 247, 243, 236, 0.07))
                        .frame(width: width - labelWidth, height: 0.5)
                        .offset(x: labelWidth, y: y(lane))
                    Text(lane.label)
                        .font(NGFont.fixed(11, weight: 600, tabular: false))
                        .foregroundStyle(hot == lane ? NGColor.ink : NGColor.inkMuted)
                        .offset(y: y(lane) - 7)
                }
                area
                    .fill(LinearGradient(stops: [
                        .init(color: NGColor.moon.opacity(0), location: 0),
                        .init(color: NGColor.stageRem.opacity(0.05), location: 0.34),
                        .init(color: NGColor.stageCore.opacity(0.16), location: 0.67),
                        .init(color: NGColor.stageDeep.opacity(0.55), location: 1)
                    ], startPoint: UnitPoint(x: 0, y: top / height), endPoint: UnitPoint(x: 0, y: (height - bottom) / height)))
                    .opacity(ready ? 1 : 0)
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.9).delay(0.9), value: ready)
                line
                    .trim(from: 0, to: ready ? 1 : 0)
                    .stroke(LinearGradient(stops: [
                        .init(color: NGColor.stageAwake, location: 0),
                        .init(color: NGColor.stageRem, location: 0.3),
                        .init(color: NGColor.stageCore, location: 0.67),
                        .init(color: Color(ngHex: 0x7D9BF0), location: 1)
                    ], startPoint: UnitPoint(x: 0, y: top / height), endPoint: UnitPoint(x: 0, y: (height - bottom) / height)),
                            style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))
                    .shadow(color: NGColor.moon.opacity(0.35), radius: 4)
                    .animation(reduceMotion ? nil : NGMotion.travel(1.8), value: ready)

                Text(PremiumFormat.time(start))
                    .font(NGFont.fixed(12, weight: 600))
                    .foregroundStyle(NGColor.inkSoft)
                    .offset(x: labelWidth, y: height - 20)
                Text(PremiumFormat.time(start.addingTimeInterval(total * 60)))
                    .font(NGFont.fixed(12, weight: 600))
                    .foregroundStyle(NGColor.inkSoft)
                    .frame(width: width, alignment: .trailing)
                    .offset(y: height - 20)

                if let scrub, let hot {
                    Rectangle()
                        .fill(Color(ngRed: 247, 243, 236, 0.35))
                        .frame(width: 1, height: height - bottom + 6)
                        .offset(x: x(scrub))
                    Text(PremiumFormat.time(start.addingTimeInterval(scrub * 60)) + " · " + hot.name)
                        .ngFont(.meta)
                        .foregroundStyle(NGColor.ink)
                        .padding(.horizontal, 11)
                        .frame(height: 26)
                        .background(Capsule().fill(NGColor.surface))
                        .overlay(Capsule().strokeBorder(NGColor.hairlineStrong, lineWidth: 0.5))
                        .fixedSize()
                        .frame(width: 150)
                        .offset(x: min(max(0, x(scrub) - 75), width - 150), y: -34)
                }
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        resetTask?.cancel()
                        let minutes = Double((value.location.x - labelWidth) / plotWidth) * total
                        let clamped = min(total - 1, max(0, minutes))
                        let previous = scrub.flatMap(lane(at:))
                        scrub = clamped
                        if lane(at: clamped) != previous { Feedback.ng(.snap) }
                    }
                    .onEnded { _ in
                        resetTask = Task { @MainActor in
                            try? await Task.sleep(for: .milliseconds(1200))
                            guard !Task.isCancelled else { return }
                            scrub = nil
                        }
                    }
            )
        }
        .frame(height: height)
        .ngReady($ready, delay: delay)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Schlafverlauf von \(PremiumFormat.time(start)) bis \(PremiumFormat.time(start.addingTimeInterval(total * 60)))")
        .onDisappear { resetTask?.cancel() }
    }

    private func lane(at minutes: Double) -> NGSleepLane? {
        var elapsed = 0.0
        for segment in segments {
            if minutes < elapsed + segment.minutes { return segment.lane }
            elapsed += segment.minutes
        }
        return segments.last?.lane
    }

    /// Linie mit runden Ecken zwischen den Bahnen.
    private func linePath(x: (Double) -> CGFloat, y: (NGSleepLane) -> CGFloat, plotWidth: CGFloat) -> Path {
        var path = Path()
        var elapsed = 0.0
        for (index, segment) in segments.enumerated() {
            let laneY = y(segment.lane)
            if index == 0 { path.move(to: CGPoint(x: x(0), y: laneY)) }
            let endX = x(elapsed + segment.minutes)
            if index + 1 < segments.count {
                let next = segments[index + 1]
                let nextY = y(next.lane)
                let direction: CGFloat = nextY > laneY ? 1 : -1
                let radius = min(8, CGFloat(segment.minutes / total) * plotWidth / 2,
                                 CGFloat(next.minutes / total) * plotWidth / 2, abs(nextY - laneY) / 2)
                path.addLine(to: CGPoint(x: endX - radius, y: laneY))
                path.addQuadCurve(to: CGPoint(x: endX, y: laneY + direction * radius), control: CGPoint(x: endX, y: laneY))
                path.addLine(to: CGPoint(x: endX, y: nextY - direction * radius))
                path.addQuadCurve(to: CGPoint(x: endX + radius, y: nextY), control: CGPoint(x: endX, y: nextY))
            } else {
                path.addLine(to: CGPoint(x: endX, y: laneY))
            }
            elapsed += segment.minutes
        }
        return path
    }
}

// MARK: - SleepWindows

/// Eine Nacht der Schlafenszeiten.
struct NGSleepWindow: Identifiable {
    let id: Int
    var label: String
    var bed: Date
    var wake: Date
}

/// Regelmäßigkeit: je Nacht eine Zeile von „ins Bett“ bis „aufgestanden“, gestrichelt der Schnitt. Heute in `moon`,
/// die anderen gedämpft; Antippen oder Abfahren zeigt Tag und Zeiten oben rechts.
struct NGSleepWindows: View {
    var title = "Schlafenszeit"
    let nights: [NGSleepWindow]
    /// Beginn der Skala (Minuten ab Mitternacht, Standard 22:00) und Spanne in Stunden.
    var fromMinutes: Double = 22 * 60
    var hours: Double = 11
    var delay: Double = 0.3

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var ready = false
    @State private var scrub: Int?
    @State private var resetTask: Task<Void, Never>?

    private let labelWidth: CGFloat = 36
    private let rowHeight: CGFloat = 12
    private let axisHeight: CGFloat = 20

    private func offset(_ date: Date) -> Double {
        let calendar = Calendar.current
        let minutes = Double(calendar.component(.hour, from: date) * 60 + calendar.component(.minute, from: date))
        return (minutes - fromMinutes + 1440).truncatingRemainder(dividingBy: 1440)
    }

    private var averages: (bed: Double, wake: Double)? {
        let previous = nights.dropLast()
        guard !previous.isEmpty else { return nil }
        let bed = previous.reduce(0) { $0 + offset($1.bed) } / Double(previous.count)
        let wake = previous.reduce(0) { $0 + offset($1.wake) } / Double(previous.count)
        return (bed: bed, wake: wake)
    }

    private var sentence: String {
        guard let averages, let last = nights.last else { return "Ab der zweiten Nacht siehst du hier deinen Rhythmus." }
        let clock = (fromMinutes + averages.bed).truncatingRemainder(dividingBy: 1440)
        let text = String(format: "%d:%02d", Int(clock) / 60, Int(clock) % 60)
        let diff = Int((offset(last.bed) - averages.bed).rounded())
        let tail: String
        if diff >= 10 { tail = " Heute \(diff) Minuten später." }
        else if diff <= -10 { tail = " Heute \(-diff) Minuten früher." }
        else { tail = " Heute pünktlich." }
        return "Meist gehst du um \(text) ins Bett." + tail
    }

    var body: some View {
        let count = max(nights.count, 1)
        let span = hours * 60
        let shown = scrub.flatMap { nights.indices.contains($0) ? nights[$0] : nil }
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: NGSpace.s) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .ngFont(.sectionTitle)
                        .foregroundStyle(NGColor.ink)
                        .accessibilityAddTraits(.isHeader)
                    Text(sentence)
                        .ngFont(.body)
                        .foregroundStyle(NGColor.inkBody)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                VStack(alignment: .trailing, spacing: 0) {
                    Text(shown?.label ?? "")
                        .ngFont(.meta)
                        .foregroundStyle(NGColor.inkSoft)
                    Text(shown.map { PremiumFormat.time($0.bed) + "–" + PremiumFormat.time($0.wake) } ?? "")
                        .ngFont(.callout)
                        .monospacedDigit()
                        .foregroundStyle(NGColor.ink)
                }
                .opacity(shown == nil ? 0 : 1)
            }

            GeometryReader { proxy in
                let plotWidth = max(100, proxy.size.width - labelWidth)
                let x: (Double) -> CGFloat = { labelWidth + CGFloat(min(1, max(0, $0 / span))) * plotWidth }
                let plotHeight = CGFloat(count) * rowHeight
                ZStack(alignment: .topLeading) {
                    ForEach(Array(stride(from: 0.0, through: span, by: 120).enumerated()), id: \.offset) { _, minutes in
                        Rectangle()
                            .fill(Color(ngRed: 247, 243, 236, 0.06))
                            .frame(width: 0.5, height: plotHeight)
                            .offset(x: x(minutes))
                        Text("\(Int((fromMinutes + minutes) / 60) % 24)")
                            .font(NGFont.fixed(11, weight: 600))
                            .foregroundStyle(NGColor.inkMuted)
                            .fixedSize()
                            .frame(width: 30)
                            .offset(x: x(minutes) - 15, y: plotHeight + 4)
                    }
                    if let averages {
                        ForEach([averages.bed, averages.wake], id: \.self) { value in
                            NGVerticalDash()
                                .frame(width: 1, height: plotHeight)
                                .offset(x: x(value))
                        }
                    }
                    ForEach(Array(nights.enumerated()), id: \.element.id) { index, night in
                        let isLast = index == nights.count - 1
                        let on = scrub.map { $0 == index } ?? isLast
                        let start = offset(night.bed)
                        let rawEnd = offset(night.wake)
                        let end = rawEnd < start ? rawEnd + 1440 : rawEnd
                        if on {
                            Text(night.label)
                                .font(NGFont.fixed(10, weight: 600, tabular: false))
                                .foregroundStyle(on ? NGColor.ink : NGColor.inkMuted)
                                .frame(width: labelWidth - 4, alignment: .leading)
                                .offset(y: CGFloat(index) * rowHeight - 1)
                        }
                        Capsule(style: .continuous)
                            .fill(on ? NGColor.moon : Color(ngRed: 157, 180, 232, 0.3))
                            .shadow(color: on ? NGColor.moon.opacity(0.5) : .clear, radius: 5)
                            .frame(width: max(4, x(end) - x(start)), height: 6)
                            .scaleEffect(x: ready ? 1 : 0, y: 1, anchor: .leading)
                            .offset(x: x(start), y: CGFloat(index) * rowHeight + (rowHeight - 6) / 2)
                            .animation(reduceMotion ? nil : NGMotion.luxe(0.7).delay(Double(index) * 0.035), value: ready)
                    }
                }
                .frame(height: plotHeight + axisHeight, alignment: .topLeading)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            resetTask?.cancel()
                            let index = min(count - 1, max(0, Int(value.location.y / rowHeight)))
                            if index != scrub {
                                scrub = index
                                Feedback.ng(.snap)
                            }
                        }
                        .onEnded { _ in
                            resetTask = Task { @MainActor in
                                try? await Task.sleep(for: .milliseconds(1200))
                                guard !Task.isCancelled else { return }
                                scrub = nil
                            }
                        }
                )
            }
            .frame(height: CGFloat(count) * rowHeight + axisHeight)
        }
        .padding(18)
        .ngMaterial()
        .ngReady($ready, delay: delay)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title + ". " + sentence)
        .onDisappear { resetTask?.cancel() }
    }
}

/// Senkrechte gestrichelte Linie.
private struct NGVerticalDash: View {
    var body: some View {
        GeometryReader { proxy in
            Path { path in
                path.move(to: CGPoint(x: 0.5, y: 0))
                path.addLine(to: CGPoint(x: 0.5, y: proxy.size.height))
            }
            .stroke(Color(ngRed: 247, 243, 236, 0.3), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
        }
    }
}
