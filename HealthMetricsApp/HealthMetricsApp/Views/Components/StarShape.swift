import SwiftUI

/// Der 5-zackige Stern aus dem Rang-Abzeichen-Mockup, als eigene `Shape` – die Originalkoordinaten
/// (Bounding Box x 59.5–80.5, y 21–40.9) werden auf 0...1 normalisiert und beim Zeichnen auf das
/// jeweils übergebene `rect` skaliert.
struct StarShape: Shape {
    private static let rawPoints: [(CGFloat, CGFloat)] = [
        (70.0, 21.0), (72.5, 28.5), (80.5, 28.6), (74.1, 33.3), (76.5, 40.9),
        (70.0, 36.3), (63.5, 40.9), (65.9, 33.3), (59.5, 28.6), (67.5, 28.5),
    ]

    func path(in rect: CGRect) -> Path {
        let xs = Self.rawPoints.map(\.0)
        let ys = Self.rawPoints.map(\.1)
        let minX = xs.min()!, maxX = xs.max()!
        let minY = ys.min()!, maxY = ys.max()!
        let width = maxX - minX
        let height = maxY - minY

        func point(_ raw: (CGFloat, CGFloat)) -> CGPoint {
            CGPoint(
                x: rect.minX + ((raw.0 - minX) / width) * rect.width,
                y: rect.minY + ((raw.1 - minY) / height) * rect.height
            )
        }

        var path = Path()
        path.move(to: point(Self.rawPoints[0]))
        for raw in Self.rawPoints.dropFirst() { path.addLine(to: point(raw)) }
        path.closeSubpath()
        return path
    }
}
