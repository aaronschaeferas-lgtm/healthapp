import AVFoundation
import QuartzCore
import SwiftUI
import UIKit

/// Klang- & Haptik-Signatur (Teil 12): wenige, leise Momente statt Dauergeräusch. Töne werden ohne
/// Audiodateien als weiche Sinus-Klänge erzeugt und laufen über die Audio-Kategorie "ambient" – sie
/// respektieren damit den Lautlos-Schalter und unterbrechen keine Musik. Beides ist in den Einstellungen
/// (Mitteilungen → Töne / Haptik) abschaltbar.
enum Feedback {
    enum Moment {
        /// Check-in fertig, Abendroutine erledigt: zwei weiche Töne aufwärts.
        case success
        /// Neuer Bestwert: drei Töne aufwärts + Schimmer.
        case pr
        /// Woche übernommen, Tour-Ende: weicher Akkord.
        case plan
        /// Fokus-Wechsel, Pull-to-Refresh-Schwelle, Leisten-Scrubbing: nur Haptik.
        case tick
        /// Fehler: nur Haptik (Warnung), kein Ton.
        case error
        /// Phasenwechsel im Planer (Teil 13): sanfter Impuls.
        case soft
        /// Tastendruck (Weiter, Öffnen …): laut DESIGN.md §2.7 ohne Haptik – bleibt als Aufruf erhalten.
        case press
        /// Teil 15: Platzwechsel beim Sortieren.
        case select
    }

    static let soundsKey = "hm.settings.sounds"
    static let hapticsKey = "hm.settings.haptics"

    static var soundsEnabled: Bool { UserDefaults.standard.object(forKey: soundsKey) as? Bool ?? true }
    static var hapticsEnabled: Bool { UserDefaults.standard.object(forKey: hapticsKey) as? Bool ?? true }

    @MainActor
    static func play(_ moment: Moment) {
        if hapticsEnabled { haptic(moment) }
        if soundsEnabled, let sound = ToneSynth.Sound(moment) { ToneSynth.shared.play(sound) }
    }

    /// Vela-Haptik (DESIGN.md §2.7) – respektiert `hm.settings.haptics` und die gemeinsame Drosselung.
    @MainActor
    static func vela(_ haptic: VelaHaptic) {
        guard hapticsEnabled else { return }
        switch haptic {
        case .scrubTick:
            // Scrubbing: eigene Drosselung auf 40 ms, zählt nicht zur 300-ms-Regel.
            let now = CACurrentMediaTime()
            guard now - lastScrub >= 0.04 else { return }
            lastScrub = now
            UISelectionFeedbackGenerator().selectionChanged()
            return
        default:
            break
        }
        guard allowHaptic() else { return }
        switch haptic {
        case .toggle:
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        case .selection, .scrubTick:
            UISelectionFeedbackGenerator().selectionChanged()
        case .confirm:
            UIImpactFeedbackGenerator(style: .rigid).impactOccurred()
        case .phaseChange:
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            }
        case .holdProgress:
            UIImpactFeedbackGenerator(style: .soft).impactOccurred(intensity: 0.4)
        case .milestone:
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        case .error:
            UINotificationFeedbackGenerator().notificationOccurred(.error)
        }
    }

    /// Nachtgold-Haptik (Bewegung.md, Training.md, Ernaehrung.md, Tag.md) – bewusste Einzelereignisse, nicht
    /// gedrosselt; respektiert `hm.settings.haptics`.
    @MainActor
    static func ng(_ haptic: NGHaptic) {
        guard hapticsEnabled else { return }
        switch haptic {
        case .latch:
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        case .success:
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        case .light:
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        case .veryLight:
            UIImpactFeedbackGenerator(style: .soft).impactOccurred(intensity: 0.45)
        case .doubleShort:
            let generator = UIImpactFeedbackGenerator(style: .light)
            generator.impactOccurred()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.09) { generator.impactOccurred() }
        case .snap:
            UISelectionFeedbackGenerator().selectionChanged()
        }
    }

    /// Halten-zum-Beenden: weicher, ansteigender Impuls über 800 ms. Ende mit `vela(.confirm)` (rigid).
    /// Läuft außerhalb der 300-ms-Regel, endet von selbst, sobald `isActive` false liefert.
    @MainActor
    static func holdRamp(isActive: @escaping @MainActor () -> Bool) {
        guard hapticsEnabled else { return }
        let generator = UIImpactFeedbackGenerator(style: .soft)
        generator.prepare()
        for step in 0..<5 {
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(step) * 0.16) {
                guard isActive() else { return }
                generator.impactOccurred(intensity: 0.25 + 0.15 * CGFloat(step))
            }
        }
    }

    /// Höchstens ein Haptik-Ereignis je 300 ms (Ausnahme: Scrubbing).
    @MainActor private static var lastHaptic: CFTimeInterval = 0
    @MainActor private static var lastScrub: CFTimeInterval = 0

    @MainActor
    private static func allowHaptic() -> Bool {
        let now = CACurrentMediaTime()
        guard now - lastHaptic >= 0.3 else { return false }
        lastHaptic = now
        return true
    }

    @MainActor
    private static func haptic(_ moment: Moment) {
        // Ausnahme Auswahl: Segment-/Sortierwechsel dürfen schnell aufeinander folgen.
        if moment != .select {
            guard moment != .press else { return }
            guard allowHaptic() else { return }
        }
        switch moment {
        case .success, .plan, .pr:
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        case .tick:
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        case .error:
            UINotificationFeedbackGenerator().notificationOccurred(.error)
        case .soft:
            UIImpactFeedbackGenerator(style: .soft).impactOccurred()
        case .press:
            break
        case .select:
            UISelectionFeedbackGenerator().selectionChanged()
        }
    }
}

extension View {
    /// Wie `.sensoryFeedback`, aber nur bei eingeschalteter Haptik (Einstellungen → Mitteilungen).
    func appHaptic<T: Equatable>(_ feedback: SensoryFeedback, trigger: T) -> some View {
        sensoryFeedback(feedback, trigger: trigger) { _, _ in Feedback.hapticsEnabled }
    }
}

// MARK: - Töne

/// Erzeugt die Klänge einmal als Audio-Puffer (Sinus mit 15 ms Einschwingen und exponentiellem Ausklang)
/// und spielt sie über eine kleine Audio-Engine ab, die erst beim ersten Ton startet.
@MainActor
private final class ToneSynth {
    static let shared = ToneSynth()

    enum Sound: CaseIterable {
        case success, pr, plan

        init?(_ moment: Feedback.Moment) {
            switch moment {
            case .success: self = .success
            case .pr: self = .pr
            case .plan: self = .plan
            case .tick, .error, .soft, .press, .select: return nil
            }
        }

        /// (Frequenz, Start, Dauer, Lautstärke) – leise gehalten.
        var tones: [(Double, Double, Double, Double)] {
            switch self {
            case .success: return [(1046.5, 0, 0.35, 0.05), (1568, 0.09, 0.45, 0.05)]
            case .pr: return [(784, 0, 0.3, 0.05), (988, 0.08, 0.3, 0.05), (1318.5, 0.16, 0.6, 0.05), (2637, 0.2, 0.5, 0.015)]
            case .plan: return [523.3, 659.3, 784, 1046.5].enumerated().map { index, frequency in (frequency, Double(index) * 0.03, 1.1, 0.03) }
            }
        }
    }

    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)
    private var buffers: [Sound: AVAudioPCMBuffer] = [:]
    private var isSetUp = false

    func play(_ sound: Sound) {
        guard prepare(), let buffer = buffer(for: sound) else { return }
        player.scheduleBuffer(buffer, at: nil, options: .interrupts)
        if !player.isPlaying { player.play() }
    }

    private func prepare() -> Bool {
        guard let format else { return false }
        do {
            if !isSetUp {
                try AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
                engine.attach(player)
                engine.connect(player, to: engine.mainMixerNode, format: format)
                isSetUp = true
            }
            if !engine.isRunning {
                try AVAudioSession.sharedInstance().setActive(true)
                try engine.start()
            }
            return true
        } catch {
            return false
        }
    }

    private func buffer(for sound: Sound) -> AVAudioPCMBuffer? {
        if let cached = buffers[sound] { return cached }
        guard let format else { return nil }
        let rate = format.sampleRate
        let length = (sound.tones.map { $0.1 + $0.2 }.max() ?? 0) + 0.05
        let frames = AVAudioFrameCount(length * rate)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames),
              let samples = buffer.floatChannelData?[0] else { return nil }
        buffer.frameLength = frames
        for index in 0..<Int(frames) { samples[index] = 0 }
        for (frequency, start, duration, gain) in sound.tones {
            let first = Int(start * rate)
            let count = Int(duration * rate)
            let attack = 0.015
            for offset in 0..<count where first + offset < Int(frames) {
                let t = Double(offset) / rate
                let envelope: Double
                if t < attack {
                    envelope = gain * t / attack
                } else {
                    // Exponentiell von `gain` auf 0,0001 bis zum Ende der Dauer.
                    let progress = (t - attack) / max(duration - attack, 0.001)
                    envelope = gain * pow(0.0001 / gain, progress)
                }
                samples[first + offset] += Float(envelope * sin(2 * .pi * frequency * t))
            }
        }
        buffers[sound] = buffer
        return buffer
    }
}

/// Nachtgold-Haptik:
/// .latch → mittel (Schieber rastet ein, Auslöser) · .success → Erfolg (bestätigt, Bestwert) · .light → leicht
/// (Hinzufügen, Glas trinken) · .veryLight → sehr leicht (Stepper-Schritt) · .doubleShort → 2 × kurz (Split,
/// Barcode erkannt, Schritt fertig, Termin abgesetzt) · .snap → Raster (Termin rastet in 15 min).
enum NGHaptic {
    case latch, success, light, veryLight, doubleShort, snap
}
