import AVFoundation
import CallKit
import Foundation

/// Sprachansagen während Cardio (Teil 14), z. B. "Kilometer 3. Pace 5 Minuten 44. Puls 151." – deutsch,
/// andere Audioquellen werden währenddessen nur leiser gestellt und danach wieder lauter. Während eines
/// Anrufs wird nichts angesagt.
@MainActor
final class WorkoutAnnouncer: NSObject {
    private let synthesizer = AVSpeechSynthesizer()
    private let callObserver = CXCallObserver()
    private var speaking = 0

    override init() {
        super.init()
        synthesizer.delegate = self
    }

    private var callActive: Bool {
        callObserver.calls.contains { !$0.hasEnded }
    }

    func speak(_ text: String) {
        guard !callActive, !text.isEmpty else { return }
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .voicePrompt, options: [.duckOthers, .interruptSpokenAudioAndMixWithOthers])
        try? session.setActive(true)
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: "de-DE")
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * 1.02
        speaking += 1
        synthesizer.speak(utterance)
    }

    func stop() {
        synthesizer.stopSpeaking(at: .immediate)
    }

    /// Nach der Ansage die anderen Audioquellen wieder auf normale Lautstärke.
    private func finished() {
        speaking = max(0, speaking - 1)
        guard speaking == 0 else { return }
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        // Zurück zur Kategorie der App-Töne (Teil 12), damit Musik ungestört weiterläuft.
        try? AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
    }
}

extension WorkoutAnnouncer: AVSpeechSynthesizerDelegate {
    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in self.finished() }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor in self.finished() }
    }
}
