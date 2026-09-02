import SwiftUI

/// Stickman-Illustration des Trainingsavatars – als echte SwiftUI-Vektorgrafik nachgebaut, mit
/// denselben Pfad-Koordinaten und Strichstärken wie die zwei SVGs im Mockup (`poseStanding`,
/// `poseRunning`), auf die jeweilige Ziel-Größe skaliert. MVP-Umfang: nur der Pose-Wechsel
/// Stehen ↔ Laufen ist dynamisch (gesteuert über `allDone`), keine Färbung einzelner
/// Muskelgruppen je nach Fortschritt – das Mockup selbst tut das ebenfalls nicht.
struct TrainingAvatarFigure: View {
    enum Pose {
        case standing
        case running
    }

    let pose: Pose

    var body: some View {
        Canvas { context, size in
            switch pose {
            case .standing:
                drawStanding(context: context, size: size)
            case .running:
                drawRunning(context: context, size: size)
            }
        }
    }

    // Original-viewBox: 0 0 160 240
    private func drawStanding(context: GraphicsContext, size: CGSize) {
        let scaleX = size.width / 160
        let scaleY = size.height / 240
        let lineScale = min(scaleX, scaleY)

        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * scaleX, y: y * scaleY) }
        func stroke(_ points: [CGPoint], width: CGFloat, color: Color) {
            var path = Path()
            path.move(to: points[0])
            for point in points.dropFirst() { path.addLine(to: point) }
            context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width * lineScale, lineCap: .round, lineJoin: .round))
        }

        // Arme (grau/untrainiert)
        stroke([p(52, 52), p(38, 82), p(36, 114)], width: 16, color: AppPalette.fillControl)
        stroke([p(108, 52), p(122, 82), p(124, 114)], width: 16, color: AppPalette.fillControl)
        // Beine (grün/trainiert)
        stroke([p(62, 128), p(58, 176), p(54, 220)], width: 18, color: AppPalette.fillSuccess)
        stroke([p(98, 128), p(102, 176), p(106, 220)], width: 18, color: AppPalette.fillSuccess)
        // Torso (grau)
        stroke([p(80, 44), p(80, 124)], width: 20, color: AppPalette.fillControl)
        // Bauch (grün)
        stroke([p(80, 98), p(80, 124)], width: 20, color: AppPalette.fillSuccess)
        // Kopf
        let headCenter = p(80, 26)
        let headRadius = 15 * lineScale
        let headRect = CGRect(x: headCenter.x - headRadius, y: headCenter.y - headRadius, width: headRadius * 2, height: headRadius * 2)
        context.fill(Path(ellipseIn: headRect), with: .color(AppPalette.fillControl))
    }

    // Original-viewBox: 0 0 180 240 – im Mockup vollständig in Erfolgsfarbe (Woche komplett).
    private func drawRunning(context: GraphicsContext, size: CGSize) {
        let scaleX = size.width / 180
        let scaleY = size.height / 240
        let lineScale = min(scaleX, scaleY)
        let color = AppPalette.fillSuccess

        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * scaleX, y: y * scaleY) }
        func stroke(_ points: [CGPoint], width: CGFloat) {
            var path = Path()
            path.move(to: points[0])
            for point in points.dropFirst() { path.addLine(to: point) }
            context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width * lineScale, lineCap: .round, lineJoin: .round))
        }

        stroke([p(96, 68), p(120, 84), p(114, 114)], width: 16)
        stroke([p(64, 66), p(44, 76), p(32, 100)], width: 16)
        stroke([p(70, 138), p(46, 164), p(62, 184)], width: 18)
        stroke([p(94, 138), p(118, 172), p(138, 200)], width: 18)
        stroke([p(92, 60), p(80, 140)], width: 20)

        let headCenter = p(98, 42)
        let headRadius = 15 * lineScale
        let headRect = CGRect(x: headCenter.x - headRadius, y: headCenter.y - headRadius, width: headRadius * 2, height: headRadius * 2)
        context.fill(Path(ellipseIn: headRect), with: .color(color))
    }
}

#Preview {
    HStack(spacing: 24) {
        TrainingAvatarFigure(pose: .standing).frame(width: 100, height: 178)
        TrainingAvatarFigure(pose: .running).frame(width: 100, height: 178)
    }
    .padding()
    .background(AppPalette.bgApp)
}
