import SwiftUI

/// ⓘ neben einer Plan-Einheit: erklärt die Begriffe im Text (Steigerungen, Zone 2, Tempolauf, Trabpause,
/// Testlauf …) in einem kleinen Popover. Ohne erklärbaren Begriff erscheint nichts.
struct PlanTermInfoButton: View {
    let text: String
    var size: CGFloat = 15
    @State private var showing = false

    var body: some View {
        let terms = PlanTerms.terms(in: text)
        if !terms.isEmpty {
            Button {
                Feedback.play(.select)
                showing = true
            } label: {
                Image(systemName: "info.circle")
                    .font(.system(size: size, weight: .semibold))
                    .foregroundStyle(AppPalette.textSecondary)
                    .frame(width: 32, height: 32)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Begriffe erklären")
            .popover(isPresented: $showing) {
                PlanTermList(terms: terms)
                    .presentationCompactAdaptation(.popover)
                    .presentationBackground(.ultraThinMaterial)
            }
        }
    }
}

private struct PlanTermList: View {
    let terms: [PlanTerms.Term]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                ForEach(terms) { term in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(term.title)
                            .font(AppPalette.font(15, .bold))
                            .foregroundStyle(AppPalette.textPrimary)
                        Text(term.text)
                            .font(AppPalette.font(13.5))
                            .foregroundStyle(AppPalette.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .padding(18)
        }
        .frame(width: 300)
        .frame(maxHeight: 420)
    }
}
