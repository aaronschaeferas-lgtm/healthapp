import SwiftUI

// Flüssiges Metall (DESIGN.md §3 `VelaMetal`): Rahmen aus dem Shader `velaLiquidMetal` (VelaMetal.metal, Port von
// Paper Shaders „liquidMetal“, Apache-2.0). Presets und Ausschnitt nach metal-fx 2.0.11 (MIT © Jakub Antalik),
// ohne Halo und ohne Reflexion. Der Shader läuft nur auf den Pixeln des Rahmens (ShapeStyle eines Strichs).

/// Abstimmungen der drei Presets (dunkle Seite aus metal-fx).
enum VelaMetalPreset {
    /// Kühles Metall nah an Chalk – Standard.
    case silver
    /// Warmes Gold – nur Bestleistungen.
    case gold
    /// Kühles Blau mit Farbsaum – AyriAI.
    case chromatic

    fileprivate struct Tuning {
        let tint: SIMD4<Float>
        let shiftRed: Float
        let shiftBlue: Float
        let repetition: Float
        let softness: Float
        let opacity: Double
        let speed: Double
    }

    fileprivate var tuning: Tuning {
        switch self {
        case .chromatic:
            // #88ccff2e
            return Tuning(tint: SIMD4(0x88 / 255, 0xCC / 255, 1, 0x2E / 255), shiftRed: 0.75, shiftBlue: 0.75,
                          repetition: 2, softness: 0.09, opacity: 1, speed: 1)
        case .silver:
            // #ffffff66
            return Tuning(tint: SIMD4(1, 1, 1, 0x66 / 255), shiftRed: 0.3, shiftBlue: 0.3,
                          repetition: 1.5, softness: 0.05, opacity: 0.88, speed: 1)
        case .gold:
            // #ffcc55cc
            return Tuning(tint: SIMD4(1, 0xCC / 255, 0x55 / 255, 0xCC / 255), shiftRed: 0.3, shiftBlue: 0.3,
                          repetition: 1.5, softness: 0.05, opacity: 0.92, speed: 0.85)
        }
    }
}

/// Metall-Rahmen als Overlay über einer Karte oder einem Knopf. `animated` lässt das Metall fließen (15 Bilder/s);
/// sonst – und bei „Bewegung reduzieren“, Stromsparmodus, App im Hintergrund oder unsichtbarer Karte – steht es
/// still auf dem zuletzt gezeigten Bild.
struct VelaMetalBorder: View {
    var preset: VelaMetalPreset = .chromatic
    var cornerRadius: CGFloat = VelaRadius.xl
    var lineWidth: CGFloat = 1.5
    var animated = true
    /// 0…1, multipliziert die Deckkraft (Vela: 0,7).
    var strength: Double = 0.7
    /// Ausschnitt-Skala aus metal-fx (Button 1,6, Circle 1,3).
    var cropScale: CGFloat = 1.6

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    /// Zeitpunkt des stehenden Bilds; wird beim Anhalten auf den aktuellen Stand gesetzt (kein Sprung).
    @State private var frozenTime: Double = 2
    @State private var visible = true

    private var running: Bool {
        animated && visible && !reduceMotion && scenePhase == .active && !ProcessInfo.processInfo.isLowPowerModeEnabled
    }

    var body: some View {
        let isRunning = running
        let speed = preset.tuning.speed
        GeometryReader { proxy in
            TimelineView(.animation(minimumInterval: 1.0 / 15, paused: !isRunning)) { context in
                let time = isRunning ? Self.clock(context.date) * speed : frozenTime
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(shader(size: proxy.size, time: time), lineWidth: lineWidth)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear { visible = true }
        .onDisappear { visible = false }
        .onChange(of: isRunning) { _, nowRunning in
            if !nowRunning { frozenTime = Self.clock(Date()) * speed }
        }
    }

    /// Sekunden, auf eine Stunde gekürzt, damit das Rauschen im Shader genau bleibt.
    private static func clock(_ date: Date) -> Double {
        date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 3600)
    }

    private func shader(size: CGSize, time: Double) -> Shader {
        let tuning = preset.tuning
        // metal-fx: Breite/140 und Höhe/40, geteilt durch die Ausschnitt-Skala, höchstens das ganze Bild.
        let cropX = min(1, size.width / 140 / cropScale)
        let cropY = min(1, size.height / 40 / cropScale)
        return ShaderLibrary.velaLiquidMetal(
            .float2(size.width, size.height),
            .float2(cropX, cropY),
            .float(time),
            .float4(tuning.tint.x, tuning.tint.y, tuning.tint.z, tuning.tint.w),
            .float(tuning.shiftRed),
            .float(tuning.shiftBlue),
            .float(tuning.repetition),
            .float(tuning.softness),
            .float(strength * tuning.opacity)
        )
    }
}
