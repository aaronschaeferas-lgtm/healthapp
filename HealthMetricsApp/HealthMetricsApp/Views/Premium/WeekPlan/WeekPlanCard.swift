import SwiftUI

/// Großbuchstaben-Label im AyriAI-Verlauf (grün → blau → lila), z.B. "AYRIAI · KW 41".
struct AyriGradientLabel: View {
    let text: String
    var size: CGFloat = 10.5

    var body: some View {
        Text(text)
            .font(VelaFont.label)
            .foregroundStyle(VelaColor.accentRecovery)
            .lineLimit(1)
    }
}
