import SwiftUI

/// Herzfrequenz-über-Zeit-Linie für ein einzelnes Workout, eingefärbt nach HF-Zone – gleiche Technik
/// wie `SleepHypnogramView` (Canvas, kein GeometryReader), nur nach %HRmax-Zone statt Schlafphase
/// eingefärbt.
struct WorkoutHeartRateZoneChart: View {
    let samples: [HeartRateSample]
    let maxHeartRate: Double

    private func zoneColor(_ zone: HeartRateZone?) -> Color {
        switch zone {
        case .zone1: return AppPalette.accentBlue
        case .zone2: return AppPalette.fillSuccess
        case .zone3: return AppPalette.gold
        case .zone4: return AppPalette.accentCoral
        case .zone5: return Color(hex: "#B33F3F")
        case nil: return AppPalette.textMuted
        }
    }

    var body: some View {
        Canvas { context, size in
            let sorted = samples.sorted { $0.date < $1.date }
            guard sorted.count >= 2, let start = sorted.first?.date, let end = sorted.last?.date, end > start,
                  maxHeartRate > 0 else { return }
            let totalSeconds = end.timeIntervalSince(start)
            let minBpm = sorted.map(\.bpm).min() ?? 0
            let maxBpm = sorted.map(\.bpm).max() ?? 1
            let span = max(maxBpm - minBpm, 1)

            func point(_ sample: HeartRateSample) -> CGPoint {
                let x = size.width * CGFloat(sample.date.timeIntervalSince(start) / totalSeconds)
                let y = size.height * (1 - CGFloat((sample.bpm - minBpm) / span))
                return CGPoint(x: x, y: y)
            }

            let style = StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round)
            for i in 0..<(sorted.count - 1) {
                let a = sorted[i]
                let b = sorted[i + 1]
                let zone = HeartRateZoneCalculator.zone(forPercentOfMax: a.bpm / maxHeartRate)
                var path = Path()
                path.move(to: point(a))
                path.addLine(to: point(b))
                context.stroke(path, with: .color(zoneColor(zone)), style: style)
            }
        }
    }
}
