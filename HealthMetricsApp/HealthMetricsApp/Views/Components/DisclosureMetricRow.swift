import SwiftUI

private struct DisclosureHeightKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}

/// Eine auf-/zuklappbare Zeile der `MetricSummaryCard`: Ring + Titel/Wert + Chevron als Tap-Ziel,
/// darunter der Detailbereich. Höhe und Text-Opacity/Offset laufen bewusst über zwei getrennte
/// `.animation(value:)`-Aufrufe mit eigenem Timing (Höhe reagiert sofort, der Text folgt leicht
/// versetzt) statt eines einzelnen Cross-Fades der gesamten Content-Insertion – das wirkte vorher
/// wie ein abruptes Ein-/Ausblenden statt eines "Aufklappens".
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

    @State private var detailHeight: CGFloat = 0

    var body: some View {
        VStack(spacing: 0) {
            Button {
                isExpanded.toggle()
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
                        .animation(.easeOut(duration: 0.3), value: isExpanded)
                }
                .padding(.vertical, 10)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if showDivider {
                Rectangle().fill(AppPalette.border).frame(height: 0.5)
            }

            detail()
                .padding(.top, 16)
                .padding(.bottom, 6)
                .fixedSize(horizontal: false, vertical: true)
                .background(
                    GeometryReader { geo in
                        Color.clear.preference(key: DisclosureHeightKey.self, value: geo.size.height)
                    }
                )
                .onPreferenceChange(DisclosureHeightKey.self) { detailHeight = $0 }
                .offset(y: isExpanded ? 0 : -8)
                .opacity(isExpanded ? 1 : 0)
                .animation(.easeOut(duration: 0.3).delay(isExpanded ? 0.12 : 0), value: isExpanded)
                .frame(height: isExpanded ? detailHeight : 0, alignment: .top)
                .clipped()
                .animation(.timingCurve(0.22, 1, 0.36, 1, duration: 0.42), value: isExpanded)
        }
    }
}
