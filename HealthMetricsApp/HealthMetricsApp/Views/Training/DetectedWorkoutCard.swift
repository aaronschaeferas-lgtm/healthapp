import SwiftUI

/// Teil 18 · Ein offenes "Training übernehmen" (Karte → Sheet).
struct DetectedSheetRequest: Identifiable {
    let candidate: DetectedWorkout
    let type: WorkoutType
    var id: String { candidate.id }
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
