import SwiftUI

/// Halbkreis-Gauge für den Budget-Verbrauch: feste Grün/Gelb/Koralle-Zonen (0–60/60–85/85–100 % vom
/// Wochenbudget, exakt aus dem Mockup übernommen) mit beweglicher Nadel. Canvas statt GeometryReader –
/// GeometryReader innerhalb von ScrollView-Content bricht dessen Höhenberechnung (siehe RankBadgeView).
struct BudgetGaugeView: View {
    /// Ausgegeben / Wochenbudget – kann > 1 sein (Budget überschritten), die Nadel bleibt dann am
    /// Anschlag stehen, färbt sich aber rot statt Koralle.
    let fraction: Double

    private var clamped: Double { min(1, max(0, fraction)) }

    private var needleColor: Color {
        switch fraction {
        case ..<0.6: return VelaColor.actionPrimary
        case 0.6..<0.85: return VelaColor.stateMid
        case 0.85...1: return VelaColor.accentStrain
        default: return VelaColor.accentStrain
        }
    }

    var body: some View {
        VStack(spacing: 4) {
            Canvas { context, size in
                let center = CGPoint(x: size.width / 2, y: size.height * 0.92)
                let radius = min(size.width / 2, size.height * 0.92) - 12
                let bandWidth: CGFloat = 14

                func point(angleDeg: Double, radius: CGFloat) -> CGPoint {
                    let rad = angleDeg * .pi / 180
                    return CGPoint(x: center.x + radius * cos(rad), y: center.y - radius * sin(rad))
                }

                func arcPath(fromDeg: Double, toDeg: Double) -> Path {
                    var path = Path()
                    let steps = 24
                    for i in 0...steps {
                        let t = Double(i) / Double(steps)
                        let p = point(angleDeg: fromDeg + (toDeg - fromDeg) * t, radius: radius)
                        if i == 0 { path.move(to: p) } else { path.addLine(to: p) }
                    }
                    return path
                }

                // Grenzen bei 72°/27° entsprechen exakt 60 %/85 % über needleAngle = 180 - 180*fraction.
                let bands: [(from: Double, to: Double, color: Color)] = [
                    (180, 72, VelaColor.actionPrimary),
                    (72, 27, VelaColor.stateMid),
                    (27, 0, VelaColor.accentStrain),
                ]
                for band in bands {
                    context.stroke(arcPath(fromDeg: band.from, toDeg: band.to), with: .color(band.color), style: StrokeStyle(lineWidth: bandWidth, lineCap: .round))
                }

                let needleAngle = 180 - 180 * clamped
                let needleEnd = point(angleDeg: needleAngle, radius: radius - bandWidth / 2 - 6)
                var needlePath = Path()
                needlePath.move(to: center)
                needlePath.addLine(to: needleEnd)
                context.stroke(needlePath, with: .color(needleColor), style: StrokeStyle(lineWidth: 4, lineCap: .round))

                context.fill(Path(ellipseIn: CGRect(x: center.x - 7, y: center.y - 7, width: 14, height: 14)), with: .color(VelaColor.textPrimary))
            }

            Text("\(Int((fraction * 100).rounded())) % ausgegeben")
                .font(VelaFont.caption)
                .foregroundStyle(VelaColor.textTertiary)
        }
    }
}

#Preview {
    BudgetGaugeView(fraction: 0.62)
        .frame(width: 260, height: 130)
        .padding()
        .background(VelaColor.bgBase)
}
