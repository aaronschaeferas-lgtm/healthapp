import SwiftUI

/// Zeichnet den nächtlichen Schlafverlauf als Stufen-Linie – aus den echten HealthKit-Schlafphasen-
/// Samples (`SleepMetrics.stageSamples`), nicht aus Fake-Daten wie im Mockup. Annahme: die Samples
/// decken das Bettzeit-Fenster lückenlos ab (wie es Apple Watch üblicherweise liefert).
struct SleepHypnogramView: View {
    let metrics: SleepMetrics

    private var domain: (start: Date, end: Date)? {
        guard let start = metrics.bedTime, let end = metrics.wakeTime, end > start else { return nil }
        return (start, end)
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
        GeometryReader { geo in
            if let domain {
                let totalSeconds = domain.end.timeIntervalSince(domain.start)
                let relevant = metrics.stageSamples
                    .filter { $0.stage != .inBed }
                    .sorted { $0.startDate < $1.startDate }

                Path { path in
                    guard totalSeconds > 0, !relevant.isEmpty else { return }

                    func point(_ date: Date, _ stage: SleepStage) -> CGPoint {
                        let x = geo.size.width * CGFloat(date.timeIntervalSince(domain.start) / totalSeconds)
                        let y = geo.size.height * (level(for: stage) / 3)
                        return CGPoint(x: min(max(x, 0), geo.size.width), y: y)
                    }

                    var isFirst = true
                    for sample in relevant {
                        let start = point(sample.startDate, sample.stage)
                        let end = point(sample.endDate, sample.stage)
                        if isFirst {
                            path.move(to: start)
                            isFirst = false
                        } else {
                            path.addLine(to: start)
                        }
                        path.addLine(to: end)
                    }
                }
                .stroke(AppPalette.borderAccent, style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
            }
        }
    }
}
