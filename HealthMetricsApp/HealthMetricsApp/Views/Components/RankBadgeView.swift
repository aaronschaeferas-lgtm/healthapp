import SwiftUI

/// Rang-Abzeichen (Scheibe + Stern + Banner mit Rangnamen) – ersetzt die vorherige
/// Strichmännchen-Illustration. Farbe der Scheibe und Rangname wechseln mit der Anzahl erledigter
/// Trainingskategorien (0–4 von 4), exakt nach `BADGE_STAGES` aus dem Mockup. Alle Positionen
/// nutzen die Original-SVG-Koordinaten (viewBox 0 0 140 132), einmalig per `.scaleEffect` auf die
/// Zielgröße skaliert statt jede Koordinate einzeln umzurechnen.
struct RankBadgeView: View {
    let doneCount: Int  // 0...4

    private struct Stage {
        let diskColor: Color
        let line1: String
        let line2: String
        let line1FontSize: CGFloat
    }

    private var stage: Stage {
        switch doneCount {
        case 0, 1:
            return Stage(diskColor: AppPalette.fillControl, line1: "BETA", line2: "", line1FontSize: 15)
        case 2:
            return Stage(diskColor: AppPalette.accentBlue, line1: "TWINK", line2: "", line1FontSize: 15)
        case 3:
            return Stage(diskColor: AppPalette.fillSuccess, line1: "SIGMA", line2: "", line1FontSize: 15)
        default:
            return Stage(diskColor: AppPalette.gold, line1: "TRUE ALPHA", line2: "SIGMA", line1FontSize: 11.5)
        }
    }

    private let nativeSize = CGSize(width: 140, height: 132)

    var body: some View {
        GeometryReader { geo in
            let scale = min(geo.size.width / nativeSize.width, geo.size.height / nativeSize.height)
            badgeContent
                .frame(width: nativeSize.width, height: nativeSize.height)
                .scaleEffect(scale)
                .frame(width: geo.size.width, height: geo.size.height)
        }
    }

    private var badgeContent: some View {
        ZStack {
            Circle()
                .fill(AppPalette.border)
                .frame(width: 84, height: 84)
                .position(x: 70, y: 52)

            Circle()
                .fill(stage.diskColor)
                .frame(width: 78, height: 78)
                .position(x: 70, y: 52)
                .animation(.easeInOut(duration: 0.4), value: doneCount)

            StarShape()
                .fill(AppPalette.textPrimary)
                .frame(width: 21, height: 19.9)
                .position(x: 70, y: 30.95)

            RoundedRectangle(cornerRadius: 6)
                .fill(AppPalette.surfaceAlt)
                .frame(width: 132, height: 34)
                .position(x: 70, y: 79)

            VStack(spacing: 2) {
                Text(stage.line1)
                    .font(.system(size: stage.line1FontSize, weight: .bold))
                    .tracking(0.5)
                if !stage.line2.isEmpty {
                    Text(stage.line2)
                        .font(.system(size: 11.5, weight: .bold))
                        .tracking(0.5)
                }
            }
            .foregroundStyle(AppPalette.textPrimary)
            .position(x: 70, y: 79)
        }
    }
}

#Preview {
    HStack(spacing: 16) {
        ForEach(0...4, id: \.self) { count in
            RankBadgeView(doneCount: count)
                .frame(width: 100, height: 94)
        }
    }
    .padding()
    .background(AppPalette.bgApp)
}
