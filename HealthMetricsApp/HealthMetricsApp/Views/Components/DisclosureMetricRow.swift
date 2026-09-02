import SwiftUI

/// Eine auf-/zuklappbare Zeile der `MetricSummaryCard`: Ring + Titel/Wert + Chevron als Tap-Ziel,
/// darunter ein animiert ein-/ausblendbarer Detailbereich – im Mockup per grid-template-rows 0fr→1fr
/// + Opacity/Translate-Fade gelöst, hier über `withAnimation` + `.transition` nachgebaut.
struct DisclosureMetricRow<Detail: View>: View {
    let title: String
    let valueText: String
    let progress: Double
    let ringValue: String
    let ringColor: Color
    /// Trennlinie unter der Zeile – bei der letzten Zeile der Karte (Belastung) `false`.
    let showDivider: Bool
    @Binding var isExpanded: Bool
    @ViewBuilder var detail: () -> Detail

    var body: some View {
        VStack(spacing: 0) {
            Button {
                withAnimation(.timingCurve(0.22, 1, 0.36, 1, duration: 0.4)) {
                    isExpanded.toggle()
                }
            } label: {
                HStack(spacing: 14) {
                    MetricProgressRing(progress: progress, displayValue: ringValue, color: ringColor)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(title)
                            .font(.system(size: 14))
                            .foregroundStyle(AppPalette.textSecondary)
                        Text(valueText)
                            .font(.system(size: 18, weight: .medium))
                            .foregroundStyle(AppPalette.textPrimary)
                    }

                    Spacer()

                    Image(systemName: "chevron.down")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(AppPalette.textMuted)
                        .rotationEffect(.degrees(isExpanded ? 180 : 0))
                }
                .padding(.vertical, 10)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if showDivider {
                Rectangle().fill(AppPalette.border).frame(height: 0.5)
            }

            if isExpanded {
                detail()
                    .padding(.top, 16)
                    .padding(.bottom, 6)
                    .transition(.asymmetric(
                        insertion: .opacity.combined(with: .move(edge: .top)),
                        removal: .opacity.combined(with: .move(edge: .top))
                    ))
            }
        }
    }
}
