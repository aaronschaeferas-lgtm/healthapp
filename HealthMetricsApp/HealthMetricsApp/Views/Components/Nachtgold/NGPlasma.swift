import SwiftUI
import MetalKit
import UIKit
import UIKit.UIGestureRecognizerSubclass

// Plasma (README „Ebenen“, Komponente `Plasma`): der lebendige Hintergrund ganz hinten, randlos auf `ground`.
// Genau ein Plasma je Bildschirm. Der Kontext steuert die Stimmung – Ton, Tempo, Deckkraft und Neigung wechseln
// selbst weich, man setzt einfach neue Werte:
//   Ruhe: .gold, speed 1 · Detail offen: Ton der Messgröße, speed 0,55, opacity 0,7
//   Training läuft: .copper, speed 2,3, pulse · Scrollen: opacity bis 0,5, tilt = scrollY × 0,00045
// Technik: Metal in zwei Durchgängen (NGPlasma.metal), Volumen in reduzierter Auflösung (`quality`, Standard
// 0,62), 60 Bilder/s, im Hintergrund angehalten. Unter dem Finger kippt es leicht und glüht auf (beobachtet
// Berührungen im Fenster, ohne sie abzufangen). „Bewegung reduzieren“: steht still, Farben wechseln sofort.
// Ohne Metal: ruhiger Ersatzverlauf (`fallback-glow`).

struct NGPlasma: View {
    var tone: NGTone = .gold
    /// Eigene Grundfarbe (#rrggbb); Vorrang vor `tone`.
    var colorHex: UInt32?
    /// Fließgeschwindigkeit: 1 Ruhe, 2,3 laufendes Training, 0,55 Blatt offen.
    var speed: Double = 1
    /// Helligkeit, 1 = Standard.
    var intensity: Double = 1
    /// Deckkraft 0–1.
    var opacity: Double = 1
    /// Herzschlag-Puls (laufendes Training); `bpm` setzt den Takt, sonst 78/min.
    var pulse = false
    var bpm: Double?
    /// Zusätzliche Neigung in Radiant, z. B. scrollY × 0,00045.
    var tilt: Double = 0
    /// Kippt und glüht unter dem Finger.
    var interactive = true
    /// Render-Auflösung des Volumens 0,3–1.
    var quality: Double = 0.62

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Group {
            if NGPlasmaRenderer.isSupported {
                NGPlasmaRepresentable(settings: settings)
            } else {
                NGPlasmaFallback()
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var settings: NGPlasmaSettings {
        NGPlasmaSettings(
            colorHex: colorHex ?? tone.plasmaHex,
            speed: speed,
            intensity: intensity,
            opacity: opacity,
            pulse: pulse,
            pulseRate: max(0.5, (bpm ?? 78) / 60),
            tilt: tilt,
            interactive: interactive,
            quality: min(1, max(0.3, quality)),
            reduceMotion: reduceMotion
        )
    }
}

/// Ersatz ohne Metal: Gold- und Kupferschein über dem Grund.
struct NGPlasmaFallback: View {
    var body: some View {
        ZStack {
            NGColor.ground
            RadialGradient(colors: [NGColor.fallbackGlow, .clear], center: UnitPoint(x: 0.3, y: 0.25), startRadius: 0, endRadius: 420)
            RadialGradient(colors: [NGColor.fallbackEmber, .clear], center: UnitPoint(x: 0.8, y: 0.7), startRadius: 0, endRadius: 380)
        }
    }
}

// MARK: - Einstellungen

struct NGPlasmaSettings: Equatable {
    var colorHex: UInt32
    var speed: Double
    var intensity: Double
    var opacity: Double
    var pulse: Bool
    var pulseRate: Double
    var tilt: Double
    var interactive: Bool
    var quality: Double
    var reduceMotion: Bool
}

// MARK: - UIKit-Brücke

private struct NGPlasmaRepresentable: UIViewRepresentable {
    let settings: NGPlasmaSettings

    func makeUIView(context: Context) -> NGPlasmaMTKView {
        let view = NGPlasmaMTKView(frame: .zero, device: NGPlasmaRenderer.sharedDevice)
        view.configure(settings: settings)
        return view
    }

    func updateUIView(_ view: NGPlasmaMTKView, context: Context) {
        view.configure(settings: settings)
    }

    static func dismantleUIView(_ view: NGPlasmaMTKView, coordinator: ()) {
        view.tearDown()
    }
}

/// MTKView mit eigenem Renderer; beobachtet Berührungen im Fenster für Neigung und Glühen.
final class NGPlasmaMTKView: MTKView {
    private var renderer: NGPlasmaRenderer?
    private var touchObserver: NGTouchObserver?

    override init(frame frameRect: CGRect, device: MTLDevice?) {
        super.init(frame: frameRect, device: device)
        isOpaque = false
        layer.isOpaque = false
        backgroundColor = .clear
        isUserInteractionEnabled = false
        colorPixelFormat = .bgra8Unorm
        framebufferOnly = true
        clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
        preferredFramesPerSecond = 60
        renderer = NGPlasmaRenderer(view: self)
        delegate = renderer

        let center = NotificationCenter.default
        center.addObserver(self, selector: #selector(didEnterBackground), name: UIApplication.didEnterBackgroundNotification, object: nil)
        center.addObserver(self, selector: #selector(willEnterForeground), name: UIApplication.didBecomeActiveNotification, object: nil)
    }

    required init(coder: NSCoder) {
        fatalError("init(coder:) wird nicht unterstützt")
    }

    @objc private func didEnterBackground() {
        isPaused = true
    }

    @objc private func willEnterForeground() {
        // applicationState ist hier noch .background – deshalb direkt weiterlaufen lassen.
        let still = renderer?.settings.reduceMotion ?? false
        enableSetNeedsDisplay = still
        isPaused = still
        if still { setNeedsDisplay() }
    }

    func configure(settings: NGPlasmaSettings) {
        renderer?.settings = settings
        applyRunState()
    }

    /// Bewegung reduzieren: angehalten und nur auf Anforderung gezeichnet (neuer Ton, neue Größe).
    private func applyRunState() {
        let still = renderer?.settings.reduceMotion ?? false
        enableSetNeedsDisplay = still
        isPaused = still || UIApplication.shared.applicationState == .background
        if still { setNeedsDisplay() }
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if let observer = touchObserver {
            observer.view?.removeGestureRecognizer(observer)
            touchObserver = nil
        }
        guard let window else { return }
        // Das Plasma ist weich – höchstens doppelte Auflösung.
        contentScaleFactor = min(window.traitCollection.displayScale, 2)
        let observer = NGTouchObserver { [weak self, weak window] point, active in
            guard let self, let window else { return }
            let local = window.convert(point, to: self)
            self.renderer?.pointer(at: local, active: active)
        }
        window.addGestureRecognizer(observer)
        touchObserver = observer
        applyRunState()
    }

    func tearDown() {
        isPaused = true
        if let observer = touchObserver {
            observer.view?.removeGestureRecognizer(observer)
            touchObserver = nil
        }
    }
}

/// Beobachtet Berührungen, ohne sie abzufangen oder andere Gesten zu stören.
private final class NGTouchObserver: UIGestureRecognizer, UIGestureRecognizerDelegate {
    private let onTouch: (CGPoint, Bool) -> Void

    init(onTouch: @escaping (CGPoint, Bool) -> Void) {
        self.onTouch = onTouch
        super.init(target: nil, action: nil)
        cancelsTouchesInView = false
        delaysTouchesBegan = false
        delaysTouchesEnded = false
        delegate = self
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        if let touch = touches.first, let window = view { onTouch(touch.location(in: window), true) }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
        if let touch = touches.first, let window = view { onTouch(touch.location(in: window), true) }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
        if let touch = touches.first, let window = view { onTouch(touch.location(in: window), false) }
        state = .failed
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
        if let touch = touches.first, let window = view { onTouch(touch.location(in: window), false) }
        state = .failed
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                           shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
        true
    }
}

// MARK: - Renderer

private struct NGPlasmaVolumeUniforms {
    var view: SIMD2<Float>
    var scale: SIMD2<Float>
    var orbit: SIMD2<Float>
    var target: SIMD2<Float>
    var time: Float
    var twist: Float
    var wave: Float
    var sharpness: Float
    var zoom: Float
    var dither: Float
    var pad0: Float = 0
    var pad1: Float = 0
}

private struct NGPlasmaCompositeUniforms {
    var color: SIMD4<Float>
    var highlight: SIMD4<Float>
    var heat: SIMD4<Float>
    var resolution: SIMD2<Float>
    var gain: Float
    var shine: Float
    var presence: Float
    var grain: Float
    var opacity: Float
    var time: Float
}

final class NGPlasmaRenderer: NSObject, MTKViewDelegate {
    static let sharedDevice: MTLDevice? = MTLCreateSystemDefaultDevice()

    /// Metal und alle drei Shader-Funktionen vorhanden.
    static let isSupported: Bool = {
        guard let device = sharedDevice, let library = device.makeDefaultLibrary() else { return false }
        return library.makeFunction(name: "ngPlasmaVertex") != nil
            && library.makeFunction(name: "ngPlasmaVolume") != nil
            && library.makeFunction(name: "ngPlasmaComposite") != nil
    }()

    var settings = NGPlasmaSettings(colorHex: NGTone.gold.plasmaHex, speed: 1, intensity: 1, opacity: 1, pulse: false,
                                    pulseRate: 1.3, tilt: 0, interactive: true, quality: 0.62, reduceMotion: false) {
        didSet {
            if settings.reduceMotion {
                // Steht sofort im Zielzustand.
                base = Self.linear(settings.colorHex)
                opacityNow = settings.opacity
                speedNow = settings.speed
                intro = 1
            }
        }
    }

    private let queue: MTLCommandQueue
    private let volumePipeline: MTLRenderPipelineState
    private let compositePipeline: MTLRenderPipelineState
    private var volumeTexture: MTLTexture?

    // Weicher Zustand (wie im Original)
    private var clock: Double = 0
    private var intro: Double = 0
    private var yaw: Double = 0
    private var pitch: Double = 0
    private var yawVelocity: Double = 0
    private var pitchVelocity: Double = 0
    private var heat: Double = 0
    private var heatX: Double = 0
    private var heatY: Double = 0
    private var speedNow: Double = 1
    private var opacityNow: Double = 1
    private var base: SIMD3<Double> = NGPlasmaRenderer.linear(NGTone.gold.plasmaHex)
    private var pointer = CGPoint.zero
    private var pointerInside = false
    private var lastTime: CFTimeInterval = 0
    private var startTime: CFTimeInterval = CACurrentMediaTime()

    init?(view: MTKView) {
        guard let device = view.device ?? NGPlasmaRenderer.sharedDevice,
              let queue = device.makeCommandQueue(),
              let library = device.makeDefaultLibrary(),
              let vertexFunction = library.makeFunction(name: "ngPlasmaVertex"),
              let volumeFunction = library.makeFunction(name: "ngPlasmaVolume"),
              let compositeFunction = library.makeFunction(name: "ngPlasmaComposite") else { return nil }

        let volumeDescriptor = MTLRenderPipelineDescriptor()
        volumeDescriptor.vertexFunction = vertexFunction
        volumeDescriptor.fragmentFunction = volumeFunction
        volumeDescriptor.colorAttachments[0].pixelFormat = .rgba16Float

        let compositeDescriptor = MTLRenderPipelineDescriptor()
        compositeDescriptor.vertexFunction = vertexFunction
        compositeDescriptor.fragmentFunction = compositeFunction
        compositeDescriptor.colorAttachments[0].pixelFormat = view.colorPixelFormat

        guard let volume = try? device.makeRenderPipelineState(descriptor: volumeDescriptor),
              let composite = try? device.makeRenderPipelineState(descriptor: compositeDescriptor) else { return nil }
        self.queue = queue
        self.volumePipeline = volume
        self.compositePipeline = composite
        super.init()
    }

    /// Berührung in Ansichtskoordinaten; `active` = Finger liegt auf.
    func pointer(at point: CGPoint, active: Bool) {
        pointer = point
        pointerInside = active
    }

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {
        if settings.reduceMotion { view.setNeedsDisplay() }
    }

    func draw(in view: MTKView) {
        let bounds = view.bounds.size
        guard bounds.width > 1, bounds.height > 1,
              let drawable = view.currentDrawable,
              let pass = view.currentRenderPassDescriptor,
              let buffer = queue.makeCommandBuffer() else { return }

        let now = CACurrentMediaTime()
        let dt = lastTime == 0 ? 1.0 / 60 : min(0.05, now - lastTime)
        lastTime = now
        step(dt: dt, size: bounds)

        // Volumen in reduzierter Auflösung (höchstens 1,6 Mio. Pixel)
        var q = settings.quality
        if Double(bounds.width * bounds.height) * q * q > 1_600_000 {
            q = (1_600_000 / Double(bounds.width * bounds.height)).squareRoot()
        }
        let targetWidth = max(1, Int((Double(bounds.width) * q).rounded()))
        let targetHeight = max(1, Int((Double(bounds.height) * q).rounded()))
        guard let texture = volumeTarget(device: view.device, width: targetWidth, height: targetHeight) else { return }

        let presence = intro * intro * (3 - 2 * intro)
        var volumeUniforms = NGPlasmaVolumeUniforms(
            view: SIMD2(Float(bounds.width), Float(bounds.height)),
            scale: SIMD2(Float(bounds.width) / Float(targetWidth), Float(bounds.height) / Float(targetHeight)),
            orbit: SIMD2(Float(yaw), Float(pitch)),
            target: SIMD2(Float(targetWidth), Float(targetHeight)),
            time: Float(clock * 0.4 + (1 - presence) * 1.4),
            twist: 1,
            wave: 0.4,
            sharpness: 55,
            zoom: 1,
            dither: 0
        )
        let volumePass = MTLRenderPassDescriptor()
        volumePass.colorAttachments[0].texture = texture
        volumePass.colorAttachments[0].loadAction = .dontCare
        volumePass.colorAttachments[0].storeAction = .store
        if let encoder = buffer.makeRenderCommandEncoder(descriptor: volumePass) {
            encoder.setRenderPipelineState(volumePipeline)
            encoder.setFragmentBytes(&volumeUniforms, length: MemoryLayout<NGPlasmaVolumeUniforms>.stride, index: 0)
            encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
            encoder.endEncoding()
        }

        // Einfärben in voller Auflösung
        let drawableSize = view.drawableSize
        let pixelsPerPoint = drawableSize.width / bounds.width
        let beat: Double
        if settings.pulse && !settings.reduceMotion {
            let phase = ((now - startTime) * settings.pulseRate).truncatingRemainder(dividingBy: 1)
            beat = exp(-phase * 5)
        } else {
            beat = 0
        }
        let highlight = base + (SIMD3<Double>(repeating: 1) - base) * 0.85
        var compositeUniforms = NGPlasmaCompositeUniforms(
            color: SIMD4(Float(base.x), Float(base.y), Float(base.z), 1),
            highlight: SIMD4(Float(highlight.x), Float(highlight.y), Float(highlight.z), 1),
            heat: SIMD4(Float(heatX * Double(pixelsPerPoint)), Float(heatY * Double(pixelsPerPoint)), Float(heat), 0),
            resolution: SIMD2(Float(drawableSize.width), Float(drawableSize.height)),
            gain: Float(4.6 * settings.intensity * (1 + beat * 0.28)),
            shine: 0.03,
            presence: Float(presence),
            grain: 0.035,
            opacity: Float(opacityNow),
            time: Float(clock.truncatingRemainder(dividingBy: 1000))
        )
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
        if let encoder = buffer.makeRenderCommandEncoder(descriptor: pass) {
            encoder.setRenderPipelineState(compositePipeline)
            encoder.setFragmentBytes(&compositeUniforms, length: MemoryLayout<NGPlasmaCompositeUniforms>.stride, index: 0)
            encoder.setFragmentTexture(texture, index: 0)
            encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
            encoder.endEncoding()
        }
        buffer.present(drawable)
        buffer.commit()
    }

    /// Weiche Übergänge je Bild (Raten wie im Original).
    private func step(dt: Double, size: CGSize) {
        func k(_ rate: Double) -> Double { 1 - exp(-dt * rate) }
        let reduce = settings.reduceMotion
        speedNow += (settings.speed - speedNow) * k(1.8)
        if !reduce { clock += dt * speedNow }
        if intro < 1 { intro = reduce ? 1 : min(1, intro + dt / 1.8) }

        let engaged = settings.interactive && pointerInside && !reduce
        let goalYaw = engaged ? (Double(pointer.x / size.width) - 0.5) * 0.9 : 0
        let goalPitch = (engaged ? (Double(pointer.y / size.height) - 0.5) * 0.18 : 0) + settings.tilt
        yawVelocity += (40 * (goalYaw - yaw) - 11 * yawVelocity) * dt
        pitchVelocity += (40 * (goalPitch - pitch) - 11 * pitchVelocity) * dt
        yaw += yawVelocity * dt
        pitch += pitchVelocity * dt
        heat += ((engaged ? 1 : 0) - heat) * k(engaged ? 4 : 2)
        heatX += (Double(pointer.x) - heatX) * k(8)
        heatY += (Double(pointer.y) - heatY) * k(8)
        opacityNow += (settings.opacity - opacityNow) * k(4)
        let target = Self.linear(settings.colorHex)
        base += (target - base) * k(2.6)
    }

    private func volumeTarget(device: MTLDevice?, width: Int, height: Int) -> MTLTexture? {
        if let texture = volumeTexture, texture.width == width, texture.height == height { return texture }
        guard let device else { return nil }
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba16Float, width: width, height: height, mipmapped: false)
        descriptor.usage = [.renderTarget, .shaderRead]
        descriptor.storageMode = .private
        volumeTexture = device.makeTexture(descriptor: descriptor)
        return volumeTexture
    }

    /// #rrggbb → linear (Gamma 2,2 wie im Original).
    static func linear(_ hex: UInt32) -> SIMD3<Double> {
        let r = Double((hex >> 16) & 0xFF) / 255
        let g = Double((hex >> 8) & 0xFF) / 255
        let b = Double(hex & 0xFF) / 255
        return SIMD3(pow(r, 2.2), pow(g, 2.2), pow(b, 2.2))
    }
}
