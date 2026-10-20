import SwiftUI

// Lichtstrahl am Rand (DESIGN.md §3 `VelaBorderBeam`): SwiftUI-Port der Größe „md“ aus border-beam 1.4.1
// (MIT © Jakub Antalik, libraries.dev/beam). Wie im Original drei Ebenen über einem Kegel-Winkel, der in 1,96 s
// einmal umläuft: Strich (Farbflecken + weißes Glanzlicht im Rand), Innenschein (Farbflecken an den Kanten)
// und ein weicher Glanz. Farbflecken stehen fest, der umlaufende Kegel deckt sie auf; „colorful“ verschiebt den
// Farbton in 12 s um ±30°. 30 Bilder/s; steht bei „Bewegung reduzieren“, Stromsparmodus, im Hintergrund und
// unsichtbar auf einem festen Bild.

enum VelaBeamVariant {
    case colorful, mono, ocean, sunset

    /// Ein Farbfleck: Farbe (0…1), Mitte relativ zur Fläche, Radien in pt.
    fileprivate struct Blob {
        let r: Double, g: Double, b: Double
        let x: Double, y: Double
        let rx: Double, ry: Double
    }

    fileprivate var blobs: [Blob] {
        let spots: [(Double, Double, Double, Double)] = [
            (0.33, -0.074, 70, 40), (0.12, -0.05, 60, 35), (0.021, 0.683, 40, 70), (0.021, 0.683, 20, 35),
            (0.744, 1, 180, 32), (0.55, 1, 85, 26), (0.939, 0, 74, 32), (1, 0.271, 26, 42), (1, 0.271, 52, 48)
        ]
        let colors: [(Double, Double, Double)]
        switch self {
        case .colorful:
            colors = [(255, 50, 100), (40, 140, 255), (50, 200, 80), (30, 185, 170), (100, 70, 255),
                      (40, 140, 255), (255, 120, 40), (240, 50, 180), (180, 40, 240)]
        case .mono:
            colors = [(180, 180, 180), (140, 140, 140), (160, 160, 160), (130, 130, 130), (170, 170, 170),
                      (150, 150, 150), (190, 190, 190), (145, 145, 145), (165, 165, 165)]
        case .ocean:
            colors = [(100, 80, 220), (60, 120, 255), (80, 100, 200), (50, 140, 220), (120, 80, 255),
                      (70, 130, 255), (140, 100, 240), (90, 110, 230), (130, 70, 255)]
        case .sunset:
            colors = [(255, 80, 50), (255, 160, 40), (255, 120, 60), (255, 200, 50), (255, 100, 80),
                      (255, 180, 60), (240, 190, 60), (255, 210, 90), (225, 165, 40)]
        }
        return zip(spots, colors).map { spot, color in
            Blob(r: color.0 / 255, g: color.1 / 255, b: color.2 / 255, x: spot.0, y: spot.1, rx: spot.2, ry: spot.3)
        }
    }

    /// „mono“ halbiert alle Deckkräfte und verschiebt keinen Farbton.
    fileprivate var opacityFactor: Double { self == .mono ? 0.5 : 1 }
    fileprivate var shiftsHue: Bool { self != .mono }
}

/// Größen aus border-beam. Portiert ist der Umlauf („md“); die übrigen Größen nutzen ihn mit ihren Deckkräften.
enum VelaBeamSize {
    case md, sm, line

    /// Deckkräfte der dunklen Seite: Strich, Innenschein, Glanz.
    fileprivate var opacities: (stroke: Double, inner: Double, bloom: Double) {
        switch self {
        case .md: return (stroke: 0.26, inner: 0.42, bloom: 0.24)
        case .sm: return (stroke: 0.46, inner: 0.24, bloom: 0.38)
        case .line: return (stroke: 1.14, inner: 0.7, bloom: 0.8)
        }
    }

    fileprivate var duration: Double { self == .line ? 3.1 : 1.96 }
}

/// Lichtstrahl als Overlay über einem Feld oder einer Karte. `cornerRadius` = nil zeichnet eine Kapsel.
struct VelaBorderBeam: View {
    var size: VelaBeamSize = .md
    var variant: VelaBeamVariant = .colorful
    /// 0…1, multipliziert alle Ebenen.
    var strength: Double = 0.7
    var active = true
    var cornerRadius: CGFloat?
    var lineWidth: CGFloat = 1

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var visible = true
    /// Ein- und Ausblenden (0,6 s / 0,5 s wie im Original).
    @State private var presence: Double = 0
    @State private var frozenTime: Double = 0.7

    private var running: Bool {
        active && visible && !reduceMotion && scenePhase == .active && !ProcessInfo.processInfo.isLowPowerModeEnabled
    }

    var body: some View {
        let isRunning = running
        GeometryReader { proxy in
            TimelineView(.animation(minimumInterval: 1.0 / 30, paused: !isRunning)) { context in
                let time = isRunning ? Self.clock(context.date) : frozenTime
                layers(size: proxy.size, time: time)
            }
        }
        .opacity(presence)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear {
            visible = true
            if active { withAnimation(.easeOut(duration: 0.6)) { presence = 1 } }
        }
        .onDisappear { visible = false }
        .onChange(of: active) { _, isActive in
            withAnimation(.easeOut(duration: isActive ? 0.6 : 0.5)) { presence = isActive ? 1 : 0 }
        }
        .onChange(of: isRunning) { _, nowRunning in
            if !nowRunning { frozenTime = Self.clock(Date()) }
        }
    }

    private static func clock(_ date: Date) -> Double {
        date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 3600)
    }

    // MARK: Ebenen

    @ViewBuilder
    private func layers(size area: CGSize, time: Double) -> some View {
        let radius = min(cornerRadius ?? area.height / 2, min(area.width, area.height) / 2)
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        // CSS-Kegel beginnt oben (12 Uhr), SwiftUI rechts (3 Uhr).
        let angle = Angle.degrees((time / size.duration).truncatingRemainder(dividingBy: 1) * 360 - 90)
        let amount = max(0, min(1, strength)) * variant.opacityFactor
        let opacities = size.opacities
        let hue = hueShift(time)

        ZStack {
            // Innenschein: Farbflecken (45 %, 90 % groß) und innerer Schimmer an den Kanten.
            ZStack {
                blobCanvas(alpha: 0.45, scale: 0.9)
                shape
                    .strokeBorder(Self.innerShadow, lineWidth: 2)
                    .blur(radius: 4.5)
            }
            .hueRotation(hue)
            .saturation(1.2)
            .mask { conic(Self.beamMask, angle: angle) }
            .mask { edgeBands(area) }
            .opacity(opacities.inner * amount)

            // Strich: weißes Glanzlicht über den Farbflecken, nur im Rand.
            ZStack {
                blobCanvas(alpha: 1, scale: 1)
                conic(Self.strokeHighlight, angle: angle)
            }
            .hueRotation(hue)
            .saturation(1.2)
            .mask { conic(Self.beamMask, angle: angle) }
            .mask { shape.strokeBorder(Color.black, lineWidth: lineWidth) }
            .opacity(opacities.stroke * amount)

            // Glanz: schmales Licht im Rand, weich gezeichnet.
            conic(Self.bloomHighlight, angle: angle)
                .mask { shape.strokeBorder(Color.black, lineWidth: lineWidth) }
                .blur(radius: 4)
                .opacity(opacities.bloom * amount)
        }
        .clipShape(shape)
    }

    /// Farbton ±30° in 12 s (ease-in-out hin und zurück).
    private func hueShift(_ time: Double) -> Angle {
        guard variant.shiftsHue else { return .zero }
        let phase = time.truncatingRemainder(dividingBy: 12) / 12
        let half = phase < 0.5 ? phase * 2 : (1 - phase) * 2
        let eased = half * half * (3 - 2 * half)
        return .degrees(-30 + 60 * eased)
    }

    private func conic(_ stops: [Gradient.Stop], angle: Angle) -> some View {
        AngularGradient(gradient: Gradient(stops: stops), center: .center,
                        startAngle: angle, endAngle: angle + .degrees(360))
    }

    /// Kanten-Bänder des Innenscheins: je 28 pt von oben/unten und links/rechts (CSS-Stopps, bei kleinen Flächen
    /// wie im Browser geklemmt).
    private func edgeBands(_ area: CGSize) -> some View {
        ZStack {
            LinearGradient(stops: Self.bandStops(length: area.height), startPoint: .top, endPoint: .bottom)
            LinearGradient(stops: Self.bandStops(length: area.width), startPoint: .leading, endPoint: .trailing)
        }
    }

    private static func bandStops(length: CGFloat) -> [Gradient.Stop] {
        let first = length > 0 ? min(1, 28 / length) : 1
        let second = max(first, 1 - first)
        return [
            .init(color: .black, location: 0),
            .init(color: .clear, location: first),
            .init(color: .clear, location: second),
            .init(color: .black, location: 1)
        ]
    }

    /// Feste Farbflecken (radiale Ellipsen, Farbe → durchsichtig); Helligkeit 1,3 wie im Original eingerechnet.
    private func blobCanvas(alpha: Double, scale: Double) -> some View {
        let blobs = variant.blobs
        return Canvas { graphics, canvasSize in
            for blob in blobs.reversed() {
                let rx = blob.rx * scale
                let ry = blob.ry * scale
                guard rx > 0, ry > 0 else { continue }
                let color = Color(red: min(1, blob.r * 1.3), green: min(1, blob.g * 1.3), blue: min(1, blob.b * 1.3))
                var layer = graphics
                layer.translateBy(x: blob.x * canvasSize.width, y: blob.y * canvasSize.height)
                layer.scaleBy(x: 1, y: ry / rx)
                let circle = Path(ellipseIn: CGRect(x: -rx, y: -rx, width: rx * 2, height: rx * 2))
                layer.fill(circle, with: .radialGradient(
                    Gradient(colors: [color.opacity(alpha), color.opacity(0)]),
                    center: .zero, startRadius: 0, endRadius: rx))
            }
        }
    }

    // MARK: Verläufe aus border-beam (dunkle Seite)

    private static let innerShadow = Color(red: 1, green: 1, blue: 1).opacity(0.27)

    private static func white(_ alpha: Double, _ location: Double) -> Gradient.Stop {
        .init(color: Color(red: 1, green: 1, blue: 1).opacity(alpha), location: location)
    }

    /// Maske des Umlaufs: 0–30 % aus, Anstieg bis 52 %, voll bis 80 %, aus bei 95 %.
    private static let beamMask: [Gradient.Stop] = [
        white(0, 0), white(0, 0.30), white(0.1, 0.36), white(0.35, 0.44), white(1, 0.52),
        white(1, 0.80), white(0.35, 0.86), white(0.1, 0.92), white(0, 0.95), white(0, 1)
    ]

    private static let strokeHighlight: [Gradient.Stop] = [
        white(0, 0), white(0, 0.54), white(0.1, 0.57), white(0.3, 0.60), white(0.6, 0.63), white(0.75, 0.66),
        white(0.6, 0.69), white(0.3, 0.72), white(0.1, 0.75), white(0, 0.78), white(0, 1)
    ]

    private static let bloomHighlight: [Gradient.Stop] = [
        white(0, 0), white(0, 0.58), white(0.03, 0.62), white(0.08, 0.65), white(0.2, 0.67), white(0.45, 0.69),
        white(0.85, 0.70), white(0.85, 0.705), white(0.45, 0.715), white(0.2, 0.73), white(0.08, 0.75),
        white(0.03, 0.78), white(0, 0.82), white(0, 1)
    ]
}
