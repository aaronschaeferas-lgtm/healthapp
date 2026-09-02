import SwiftUI

/// Eine auf-/zuklappbare Zeile der `MetricSummaryCard`: Ring + Titel/Wert + Chevron als Tap-Ziel,
/// darunter der Detailbereich. Nutzt bewusst die native SwiftUI-Insertion/Removal statt manueller
/// Höhenmessung (eine frühere Version mit `GeometryReader`+`.fixedSize` zur Höhenmessung brach bei
/// Detailinhalten mit eigenem `GeometryReader` – Erholung/Belastung – die Höhenberechnung, wodurch
/// sich diese Zeilen gar nicht mehr öffnen ließen). Für den "Box zuerst, Text folgt versetzt"-Effekt
/// bekommt die Text-Transition eine eigene, verzögerte `.animation(...)`, unabhängig vom Timing des
/// äußeren `withAnimation`, das Höhe/Layout der Zeile steuert.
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

    private var insertionTransition: AnyTransition {
        AnyTransition.opacity
            .combined(with: .offset(CGSize(width: 0, height: -8)))
            .animation(.easeOut(duration: 0.28).delay(0.12))
    }

    private var removalTransition: AnyTransition {
        AnyTransition.opacity
            .combined(with: .offset(CGSize(width: 0, height: -4)))
            .animation(.easeOut(duration: 0.15))
    }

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
                    .transition(.asymmetric(insertion: insertionTransition, removal: removalTransition))
            }
        }
    }
}
