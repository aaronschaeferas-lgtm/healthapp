import SwiftUI

/// Vier weich verlaufende Farbflächen in den Bildschirmecken, exakt nach den `.lg-blob`-Elementen aus
/// der hochgeladenen Vorlage (`App Liquid Glass.dc.html`: vier `position:absolute`-Kreise mit
/// `filter:blur(70px)` in Grün/Orange/Blau/Lila). Nur für das Liquid-Glass-Theme sichtbar – der
/// eigentliche Zweck ist nicht nur Deko: `.ultraThinMaterial` (siehe `PlayfulCardStyle`) blurt genau
/// das, was dahinter liegt, und bekommt erst durch diese farbigen Flächen den typischen, leicht
/// getönten Glas-Schimmer statt flach grau zu wirken. Bewusst ohne `GeometryReader` (siehe
/// Begründung in `BudgetGaugeView`/`RankBadgeView`): jeder Blob bekommt stattdessen sein eigenes
/// `.frame(maxWidth: .infinity, maxHeight: .infinity, alignment:)` auf eine Bildschirmecke plus Offset.
struct LiquidGlassBackdrop: View {
    var body: some View {
        ZStack {
            blob(color: AppPalette.fillSuccess, diameter: 340, opacity: 0.35, alignment: .topLeading, offset: CGSize(width: -120, height: -110))
            blob(color: AppPalette.accentCoral, diameter: 300, opacity: 0.30, alignment: .topTrailing, offset: CGSize(width: 110, height: -30))
            blob(color: AppPalette.accentBlue, diameter: 280, opacity: 0.26, alignment: .bottomLeading, offset: CGSize(width: -90, height: 90))
            blob(color: AppPalette.purple, diameter: 260, opacity: 0.20, alignment: .bottomTrailing, offset: CGSize(width: 90, height: 110))
        }
        .allowsHitTesting(false)
    }

    private func blob(color: Color, diameter: CGFloat, opacity: Double, alignment: Alignment, offset: CGSize) -> some View {
        Circle()
            .fill(color)
            .frame(width: diameter, height: diameter)
            .blur(radius: 70)
            .opacity(opacity)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: alignment)
            .offset(offset)
    }
}

#Preview {
    ZStack {
        Color.black.ignoresSafeArea()
        LiquidGlassBackdrop()
    }
}
