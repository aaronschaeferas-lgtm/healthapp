import SwiftUI

/// Wiederverwendbarer Fortschritts-Ring (à la WHOOP) mit Lade-Animation.
struct MetricRingView: View {
    let title: String
    /// 0...1 – der Aufrufer normalisiert die jeweilige Skala (z.B. Strain 0-21 → /21).
    let progress: Double
    let displayValue: String
    let color: Color
    let systemImage: String
    var lineWidth: CGFloat = 10
    var diameter: CGFloat = 92

    @State private var animatedProgress: Double = 0

    private var clampedProgress: Double { Statistics.clamp(progress, 0, 1) }

    var body: some View {
        VStack(spacing: 8) {
            ZStack {
                Circle()
                    .stroke(color.opacity(0.15), lineWidth: lineWidth)
                Circle()
                    .trim(from: 0, to: animatedProgress)
                    .stroke(color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                VStack(spacing: 2) {
                    Image(systemName: systemImage)
                        .font(.caption)
                        .foregroundStyle(color)
                    Text(displayValue)
                        .font(.headline.monospacedDigit())
                        .minimumScaleFactor(0.7)
                }
            }
            .frame(width: diameter, height: diameter)

            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .onAppear {
            withAnimation(.easeOut(duration: 1.2)) {
                animatedProgress = clampedProgress
            }
        }
        .onChange(of: progress) { _, newValue in
            withAnimation(.easeOut(duration: 1.0)) {
                animatedProgress = Statistics.clamp(newValue, 0, 1)
            }
        }
    }
}

#Preview {
    HStack(spacing: 24) {
        MetricRingView(title: "Schlaf", progress: 0.82, displayValue: "82%", color: .blue, systemImage: "bed.double.fill")
        MetricRingView(title: "Erholung", progress: 0.64, displayValue: "64%", color: .green, systemImage: "bolt.heart.fill")
        MetricRingView(title: "Belastung", progress: 0.62, displayValue: "13.1", color: .red, systemImage: "flame.fill")
    }
    .padding()
}
