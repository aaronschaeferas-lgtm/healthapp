import SwiftUI

/// Ring im Mockup-Stil: dünner heller Track + farbiger Fortschritts-Bogen, Zahl in Textfarbe zentriert
/// (kein gefüllter Kreis mehr – anders als die vorherige Version).
struct MetricProgressRing: View {
    let progress: Double     // 0...1
    let displayValue: String
    let color: Color
    var diameter: CGFloat = 48
    var rimWidth: CGFloat = 4

    @State private var animatedProgress: Double = 0

    private var clampedProgress: Double { Statistics.clamp(progress, 0, 1) }

    var body: some View {
        ZStack {
            Circle()
                .stroke(AppPalette.border, lineWidth: rimWidth)
            Circle()
                .trim(from: 0, to: animatedProgress)
                .stroke(color, style: StrokeStyle(lineWidth: rimWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text(displayValue)
                .font(AppPalette.body(13, weight: .medium))
                .foregroundStyle(AppPalette.textPrimary)
                .minimumScaleFactor(0.6)
        }
        .frame(width: diameter, height: diameter)
        .onAppear {
            withAnimation(.easeOut(duration: 1.0)) {
                animatedProgress = clampedProgress
            }
        }
        .onChange(of: progress) { _, newValue in
            withAnimation(.easeOut(duration: 0.8)) {
                animatedProgress = Statistics.clamp(newValue, 0, 1)
            }
        }
    }
}

#Preview {
    HStack(spacing: 16) {
        MetricProgressRing(progress: 0.62, displayValue: "62", color: AppPalette.blue)
        MetricProgressRing(progress: 0.65, displayValue: "65", color: AppPalette.teal)
        MetricProgressRing(progress: 1.0, displayValue: "21", color: AppPalette.coral)
    }
    .padding()
    .background(AppPalette.surface)
}
