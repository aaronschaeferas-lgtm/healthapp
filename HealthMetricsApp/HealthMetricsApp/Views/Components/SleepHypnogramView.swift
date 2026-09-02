import SwiftUI

/// Zeichnet den nächtlichen Schlafverlauf als farbige Stufen-Linie – aus den echten HealthKit-
/// Schlafphasen-Samples (`SleepMetrics.stageSamples`), nicht aus Fake-Daten. Jede Phase bekommt
/// dieselbe Farbe wie ihr Balken in `SleepExpandedDetail` (Wach/Leicht/Tief/REM). Annahme: die
/// Samples decken das Bettzeit-Fenster lückenlos ab (wie es Apple Watch üblicherweise liefert).
struct SleepHypnogramView: View {
    let metrics: SleepMetrics

    private func color(for stage: SleepStage) -> Color {
        switch stage {
        case .awake: return AppPalette.textMuted
        case .rem: return AppPalette.purple
        case .core, .unspecified, .inBed: return AppPalette.blue
        case .deep: return AppPalette.teal
        }
    }

    private func level(for stage: SleepStage) -> CGFloat {
        switch stage {
        case .awake: return 0
        case .rem: return 1
        case .core, .unspecified, .inBed: return 2
        case .deep: return 3
        }
    }

    var body: some View {
        Canvas { context, size in
            guard let start = metrics.bedTime, let end = metrics.wakeTime, end > start else { return }
            let totalSeconds = end.timeIntervalSince(start)
            guard totalSeconds > 0 else { return }

            let relevant = metrics.stageSamples
                .filter { $0.stage != .inBed }
                .sorted { $0.startDate < $1.startDate }
            guard !relevant.isEmpty else { return }

            func point(_ date: Date, _ stage: SleepStage) -> CGPoint {
                let x = size.width * CGFloat(date.timeIntervalSince(start) / totalSeconds)
                let y = size.height * (level(for: stage) / 3)
                return CGPoint(x: min(max(x, 0), size.width), y: y)
            }

            var previousPoint: CGPoint?
            for sample in relevant {
                let startPoint = point(sample.startDate, sample.stage)
                let endPoint = point(sample.endDate, sample.stage)
                let strokeColor = color(for: sample.stage)
                let style = StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round)

                // Übergang von der vorherigen zu dieser Phase (vertikaler "Sprung"), eingefärbt in der neuen Phasenfarbe.
                if let previousPoint, previousPoint.x < startPoint.x {
                    var transition = Path()
                    transition.move(to: previousPoint)
                    transition.addLine(to: CGPoint(x: previousPoint.x, y: startPoint.y))
                    context.stroke(transition, with: .color(strokeColor), style: style)
                }

                var segment = Path()
                segment.move(to: startPoint)
                segment.addLine(to: endPoint)
                context.stroke(segment, with: .color(strokeColor), style: style)

                previousPoint = endPoint
            }
        }
    }
}
