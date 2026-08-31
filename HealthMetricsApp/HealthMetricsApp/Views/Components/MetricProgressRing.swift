import SwiftUI

/// Kleiner gefüllter Ring mit farbigem Fortschritts-Rand und zentrierter Zahl – für die Zeilen der
/// `MetricSummaryCard` (Ring + Zahl innen, statt Ring + Icon wie im ursprünglichen Header-Layout).
struct MetricProgressRing: View {
    let progress: Double     // 0...1
    let displayValue: String
    let color: Color
    var diameter: CGFloat = 56
    var rimWidth: CGFloat = 4

    @State private var animatedProgress: Double = 0

    private var clampedProgress: Double { Statistics.clamp(progress, 0, 1) }

    var body: some View {
        ZStack {
            Circle()
                .fill(color.opacity(0.35))
            Circle()
                .trim(from: 0, to: animatedProgress)
                .stroke(color, style: StrokeStyle(lineWidth: rimWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .padding(rimWidth / 2)
            Text(displayValue)
                .font(.headline.monospacedDigit())
                .foregroundStyle(.white)
                .minimumScaleFactor(0.6)
                .padding(4)
        }
        .frame(width: diameter, height: diameter)
        .onAppear {
            withAnimation(.easeOut(duration: 1.1)) {
                animatedProgress = clampedProgress
            }
        }
        .onChange(of: progress) { _, newValue in
            withAnimation(.easeOut(duration: 0.9)) {
                animatedProgress = Statistics.clamp(newValue, 0, 1)
            }
        }
    }
}

#Preview {
    HStack(spacing: 16) {
        MetricProgressRing(progress: 0.62, displayValue: "62", color: .blue)
        MetricProgressRing(progress: 0.65, displayValue: "65", color: .green)
        MetricProgressRing(progress: 1.0, displayValue: "21", color: .red)
    }
    .padding()
    .background(Color.black)
}
