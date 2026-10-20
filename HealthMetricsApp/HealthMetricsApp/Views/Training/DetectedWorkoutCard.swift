import SwiftUI

/// Teil 18 · Ein offenes "Training übernehmen" (Karte → Sheet).
struct DetectedSheetRequest: Identifiable {
    let candidate: DetectedWorkout
    let type: WorkoutType
    var id: String { candidate.id }
}

/// Teil 18 · Karte "Training erkannt" auf der Startseite (`3_karte.png`): Zeitraum und Dauer, Zusammenfassung,
/// Pulskurve mit Zeitachse (zeichnet sich), "Was war es?" mit Art-Chips (Vorschlag vorausgewählt),
/// "Übernehmen" / "Kein Training". Mehrere Einheiten stapeln sich ("+1 weitere").
struct DetectedWorkoutStack: View {
    let candidates: [DetectedWorkout]
    let onAccept: (DetectedWorkout, WorkoutType) -> Void
    let onReject: (DetectedWorkout) -> Void

    @State private var index = 0

    var body: some View {
        let safeIndex = min(index, max(0, candidates.count - 1))
        if let candidate = candidates.dropFirst(safeIndex).first {
            ZStack(alignment: .top) {
                if candidates.count > 1 {
                    // Angedeutete Karten dahinter.
                    RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous)
                        .fill(VelaColor.bgRaised)
                        .overlay(RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous).strokeBorder(VelaColor.actionPrimary.opacity(0.12), lineWidth: 1))
                        .padding(.horizontal, 14)
                        .offset(y: 10)
                }
                DetectedWorkoutCard(
                    candidate: candidate,
                    more: candidates.count - 1,
                    onNext: {
                        withAnimation(.premium(0.35)) { index = (safeIndex + 1) % candidates.count }
                        Feedback.play(.tick)
                    },
                    onAccept: { type in onAccept(candidate, type) },
                    onReject: {
                        withAnimation(.premium(0.4)) { onReject(candidate) }
                    }
                )
                .id(candidate.id)
                .transition(.asymmetric(insertion: .opacity.combined(with: .scale(scale: 0.97)), removal: .opacity.combined(with: .move(edge: .leading))))
            }
            .padding(.bottom, candidates.count > 1 ? 10 : 0)
        }
    }
}

struct DetectedWorkoutCard: View {
    let candidate: DetectedWorkout
    let more: Int
    let onNext: () -> Void
    let onAccept: (WorkoutType) -> Void
    let onReject: () -> Void

    @State private var selected: WorkoutType?
    @State private var drawn = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let green = VelaColor.actionPrimary

    private var type: WorkoutType { selected ?? candidate.type }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Image(systemName: "scope").font(.footnote.weight(.bold))
                PremiumLabel(text: "Training erkannt", color: Self.green, size: 11)
                Spacer()
                if more > 0 {
                    Button(action: onNext) {
                        Text("+\(more) weitere")
                            .font(VelaFont.label)
                            .foregroundStyle(Self.green)
                            .padding(.horizontal, 10)
                            .frame(height: 28)
                            .background(Self.green.opacity(0.12), in: Capsule())
                    }
                    .buttonStyle(.plain)
                } else {
                    Text("nicht aufgezeichnet")
                        .font(VelaFont.labelRegular)
                        .foregroundStyle(VelaColor.textTertiary)
                }
            }
            .foregroundStyle(Self.green)

            VStack(alignment: .leading, spacing: 4) {
                Text("\(Self.dayText(candidate.start)) \(PremiumFormat.time(candidate.start)) – \(PremiumFormat.time(candidate.end)) · \(candidate.durationMinutes) Min.")
                    .font(VelaFont.titleM)
                    .foregroundStyle(VelaColor.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                Text(candidate.summary)
                    .font(VelaFont.labelRegular)
                    .foregroundStyle(VelaColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if candidate.heartRate.count >= 3 {
                VStack(spacing: 6) {
                    DetectedPulseCurve(points: candidate.heartRate, start: candidate.start, end: candidate.end, progress: drawn ? 1 : 0)
                        .frame(height: 86)
                    HStack {
                        Text(PremiumFormat.time(candidate.start))
                        Spacer()
                        Text(PremiumFormat.time(candidate.start.addingTimeInterval(candidate.end.timeIntervalSince(candidate.start) / 2)))
                        Spacer()
                        Text(PremiumFormat.time(candidate.end))
                    }
                    .font(VelaFont.caption)
                    .foregroundStyle(VelaColor.textTertiary)
                    .monospacedDigit()
                }
            } else {
                HStack(spacing: 8) {
                    ForEach(candidate.signals.prefix(3), id: \.self) { signal in
                        Text(signal)
                            .font(VelaFont.label)
                            .foregroundStyle(VelaColor.textSecondary)
                            .padding(.horizontal, 10)
                            .frame(height: 28)
                            .background(VelaColor.bgOverlay, in: Capsule())
                    }
                }
            }

            VStack(alignment: .leading, spacing: 10) {
                Text("Was war es?")
                    .font(VelaFont.bodyM)
                    .foregroundStyle(VelaColor.textSecondary)
                ScrollView(.horizontal) {
                    HStack(spacing: 8) {
                        ForEach(options, id: \.self) { option in
                            chip(option)
                        }
                        Button {
                            onAccept(.sonst)
                        } label: {
                            Label("Anderes", systemImage: "questionmark.circle")
                                .font(VelaFont.label)
                                .foregroundStyle(VelaColor.textSecondary)
                                .padding(.horizontal, 14)
                                .frame(height: 40)
                                .background(VelaColor.bgRaised, in: Capsule())
                                .overlay(Capsule().strokeBorder(VelaColor.borderDefault, lineWidth: 1))
                        }
                        .buttonStyle(VelaPlainPressStyle())
                    }
                }
                .scrollIndicators(.hidden)
            }

            HStack(spacing: 10) {
                Button {
                    onAccept(type)
                } label: {
                    Label("Übernehmen", systemImage: "checkmark")
                        .font(VelaFont.bodyM)
                        .foregroundStyle(VelaColor.bgBase)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(VelaColor.textPrimary, in: RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous))
                }
                .buttonStyle(VelaPlainPressStyle())
                Button(action: onReject) {
                    Text("Kein Training")
                        .font(VelaFont.bodyM)
                        .foregroundStyle(VelaColor.textSecondary)
                        .padding(.horizontal, 18)
                        .frame(height: 52)
                        .background(VelaColor.bgOverlay, in: RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous))
                }
                .buttonStyle(VelaPlainPressStyle())
            }
        }
        .padding(20)
        .background(
            VelaColor.bgSurface,
            in: RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous)
        )
        .overlay(RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous).strokeBorder(Self.green.opacity(0.28), lineWidth: 1))
        .onAppear {
            guard !drawn else { return }
            if reduceMotion { drawn = true } else { withAnimation(VelaMotion.standard(VelaMotion.reveal).delay(0.2)) { drawn = true } }
        }
    }

    /// Vorschlag zuerst, dann eine naheliegende Alternative.
    private var options: [WorkoutType] {
        let alternative: WorkoutType
        switch candidate.type {
        case .kraft: alternative = .hiit
        case .hiit: alternative = .kraft
        case .laufen: alternative = .gehen
        case .gehen: alternative = .laufen
        case .rad: alternative = .sonst
        default: alternative = .kraft
        }
        return [candidate.type, alternative]
    }

    private func chip(_ option: WorkoutType) -> some View {
        let isSelected = option == type
        let title = option == candidate.type && option == .kraft && candidate.templateName != nil
            ? "Kraft · \(candidate.templateName!)"
            : option.shortLabel
        return Button {
            withAnimation(.premium(0.25)) { selected = option }
            Feedback.play(.select)
        } label: {
            Label(title, systemImage: option.systemImage)
                .font(VelaFont.label)
                .foregroundStyle(isSelected ? Self.green : VelaColor.textSecondary)
                .lineLimit(1)
                .padding(.horizontal, 14)
                .frame(height: 40)
                .background(isSelected ? Self.green.opacity(0.12) : VelaColor.bgRaised, in: Capsule())
                .overlay(Capsule().strokeBorder(isSelected ? Self.green.opacity(0.6) : VelaColor.bgOverlay, lineWidth: 1))
        }
        .buttonStyle(VelaPlainPressStyle())
    }

    /// "Heute", "Gestern" oder Wochentag.
    static func dayText(_ date: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) { return "Heute" }
        if calendar.isDateInYesterday(date) { return "Gestern" }
        return PremiumFormat.weekdayLong(date)
    }
}

/// Pulskurve mit Fläche (zeichnet sich über `progress`).
struct DetectedPulseCurve: View {
    let points: [HRPoint]
    let start: Date
    let end: Date
    var progress: Double = 1
    var color: Color = VelaColor.stateLowText

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let values = points.map(\.bpm)
            let low = Double((values.min() ?? 60) - 6)
            let high = Double((values.max() ?? 160) + 6)
            let span = max(high - low, 10)
            let total = max(end.timeIntervalSince(start), 1)
            let mapped = points.map { point in
                CGPoint(
                    x: CGFloat(min(1, max(0, point.t.timeIntervalSince(start) / total))) * size.width,
                    y: size.height * CGFloat(1 - (Double(point.bpm) - low) / span)
                )
            }
            ZStack {
                Path { path in
                    guard let first = mapped.first else { return }
                    path.move(to: CGPoint(x: first.x, y: size.height))
                    for point in mapped { path.addLine(to: point) }
                    path.addLine(to: CGPoint(x: mapped.last?.x ?? 0, y: size.height))
                    path.closeSubpath()
                }
                .fill(LinearGradient(colors: [color.opacity(0.22), color.opacity(0.02)], startPoint: .top, endPoint: .bottom))
                .mask(alignment: .leading) {
                    Rectangle().frame(width: size.width * CGFloat(progress))
                }
                Path { path in
                    guard let first = mapped.first else { return }
                    path.move(to: first)
                    for point in mapped.dropFirst() { path.addLine(to: point) }
                }
                .trim(from: 0, to: progress)
                .stroke(color, style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))
            }
        }
        .accessibilityLabel("Pulskurve")
    }
}
