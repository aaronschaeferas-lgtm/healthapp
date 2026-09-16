import SwiftUI

/// Rang-Abzeichen: farbiger Kreis mit Emoji + Tinten-Umrandung, 1:1 aus dem Mockup (`BADGES`-Array)
/// übernommen. Farbe/Emoji/Rangname wechseln mit der Anzahl erledigter Trainingskategorien (0–4 von 4).
struct RankBadgeView: View {
    let doneCount: Int  // 0...4
    var size: CGFloat = 52

    /// Kurzer "Level-up"-Hüpfer bei Rangwechsel – eigener State statt direkt an `doneCount` gehängt,
    /// damit die Feder spürbar überschwingt statt nur einmal sanft auf die neue Größe zu gleiten.
    @State private var bounce = false

    private struct Stage {
        let color: Color
        let emoji: String
        let line1: String
        let line2: String
    }

    private var stage: Stage {
        switch doneCount {
        case 0, 1:
            return Stage(color: AppPalette.border, emoji: "🥚", line1: "Beta", line2: "")
        case 2:
            return Stage(color: AppPalette.tintBlue, emoji: "🌱", line1: "Twink", line2: "")
        case 3:
            return Stage(color: AppPalette.tintGreen, emoji: "⭐", line1: "Sigma", line2: "")
        default:
            return Stage(color: AppPalette.tintCoral, emoji: "🏆", line1: "True Alpha", line2: "Sigma")
        }
    }

    /// Rangname für den Titel neben dem Abzeichen (z.B. "True Alpha Sigma").
    var rankName: String {
        stage.line2.isEmpty ? stage.line1 : "\(stage.line1) \(stage.line2)"
    }

    var body: some View {
        Circle()
            .fill(stage.color)
            .overlay(Circle().stroke(AppPalette.ink, lineWidth: AppPalette.borderWidthCard))
            .frame(width: size, height: size)
            .overlay(
                Text(stage.emoji)
                    .font(.system(size: size * 0.42))
            )
            .scaleEffect(bounce ? 1.18 : 1.0)
            .animation(.spring(response: 0.32, dampingFraction: 0.38), value: bounce)
            .animation(.playful, value: doneCount)
            .onChange(of: doneCount) { _, _ in
                bounce = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) { bounce = false }
            }
    }
}

#Preview {
    HStack(spacing: 16) {
        ForEach(0...4, id: \.self) { count in
            VStack {
                RankBadgeView(doneCount: count)
                Text(RankBadgeView(doneCount: count).rankName)
                    .font(AppPalette.body(10))
            }
        }
    }
    .padding()
    .background(AppPalette.bgApp)
}
