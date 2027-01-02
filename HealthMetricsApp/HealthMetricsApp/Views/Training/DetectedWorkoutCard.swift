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
                    RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous)
                        .fill(Color.white.opacity(0.03))
                        .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(AppPalette.fillSuccess.opacity(0.12), lineWidth: 1))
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

    private static let green = AppPalette.fillSuccess

    private var type: WorkoutType { selected ?? candidate.type }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Image(systemName: "scope").font(.system(size: 13, weight: .bold))
                PremiumLabel(text: "Training erkannt", color: Self.green, size: 11)
                Spacer()
                if more > 0 {
                    Button(action: onNext) {
                        Text("+\(more) weitere")
                            .font(AppPalette.font(12.5, .bold))
                            .foregroundStyle(Self.green)
                            .padding(.horizontal, 10)
                            .frame(height: 28)
                            .background(Self.green.opacity(0.12), in: Capsule())
                    }
                    .buttonStyle(.plain)
                } else {
                    Text("nicht aufgezeichnet")
                        .font(AppPalette.font(12.5))
                        .foregroundStyle(AppPalette.textMuted)
                }
            }
            .foregroundStyle(Self.green)

            VStack(alignment: .leading, spacing: 4) {
                Text("\(Self.dayText(candidate.start)) \(PremiumFormat.time(candidate.start)) – \(PremiumFormat.time(candidate.end)) · \(candidate.durationMinutes) Min.")
                    .font(AppPalette.font(20, .heavy))
                    .foregroundStyle(AppPalette.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                Text(candidate.summary)
                    .font(AppPalette.font(14))
                    .foregroundStyle(AppPalette.textSecondary)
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
                    .font(AppPalette.font(11.5))
                    .foregroundStyle(AppPalette.textMuted)
                    .monospacedDigit()
                }
            } else {
                HStack(spacing: 8) {
                    ForEach(candidate.signals.prefix(3), id: \.self) { signal in
                        Text(signal)
                            .font(AppPalette.font(12.5, .bold))
                            .foregroundStyle(AppPalette.textSecondary)
                            .padding(.horizontal, 10)
                            .frame(height: 28)
                            .background(Color.white.opacity(0.06), in: Capsule())
                    }
                }
            }

            VStack(alignment: .leading, spacing: 10) {
                Text("Was war es?")
                    .font(AppPalette.font(14.5, .bold))
                    .foregroundStyle(AppPalette.textSecondary)
                ScrollView(.horizontal) {
                    HStack(spacing: 8) {
                        ForEach(options, id: \.self) { option in
                            chip(option)
                        }
                        Button {
                            onAccept(.sonst)
                        } label: {
                            Label("Anderes", systemImage: "questionmark.circle")
                                .font(AppPalette.font(14, .bold))
                                .foregroundStyle(AppPalette.textSecondary)
                                .padding(.horizontal, 14)
                                .frame(height: 40)
                                .background(Color.white.opacity(0.05), in: Capsule())
                                .overlay(Capsule().strokeBorder(Color.white.opacity(0.08), lineWidth: 1))
                        }
                        .buttonStyle(PlayfulPressStyle())
                    }
                }
                .scrollIndicators(.hidden)
            }

            HStack(spacing: 10) {
                Button {
                    onAccept(type)
                } label: {
                    Label("Übernehmen", systemImage: "checkmark")
                        .font(AppPalette.font(16, .heavy))
                        .foregroundStyle(AppPalette.bgApp)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(Color.white.opacity(0.94), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
                }
                .buttonStyle(PlayfulPressStyle())
                Button(action: onReject) {
                    Text("Kein Training")
                        .font(AppPalette.font(15.5, .bold))
                        .foregroundStyle(AppPalette.textSecondary)
                        .padding(.horizontal, 18)
                        .frame(height: 52)
                        .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
                }
                .buttonStyle(PlayfulPressStyle())
            }
        }
        .padding(20)
        .background(
            AppPalette.surface,
            in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous)
        )
        .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(Self.green.opacity(0.28), lineWidth: 1))
        .onAppear {
            guard !drawn else { return }
            if reduceMotion { drawn = true } else { withAnimation(.timingCurve(0.16, 1, 0.3, 1, duration: 1.4).delay(0.2)) { drawn = true } }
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
                .font(AppPalette.font(14, .bold))
                .foregroundStyle(isSelected ? Self.green : AppPalette.textSecondary)
                .lineLimit(1)
                .padding(.horizontal, 14)
                .frame(height: 40)
                .background(isSelected ? Self.green.opacity(0.12) : Color.white.opacity(0.05), in: Capsule())
                .overlay(Capsule().strokeBorder(isSelected ? Self.green.opacity(0.6) : Color.white.opacity(0.08), lineWidth: 1))
        }
        .buttonStyle(PlayfulPressStyle())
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
    var color: Color = Color(hex: "#F59A8F")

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
