import AVFoundation
import Speech

/// Diktieren für Frag AyriAI (Teil 12): Spracherkennung auf Deutsch, Zwischenergebnisse landen sofort im
/// Eingabefeld. Der Mikrofon-Knopf erscheint nur, wenn die Erkennung auf dem Gerät verfügbar ist. Nach dem
/// Diktieren geht die Audio-Sitzung zurück auf "ambient" (Töne der App, Musik läuft weiter).
@MainActor
final class SpeechDictation: ObservableObject {
    @Published private(set) var isRecording = false
    @Published private(set) var transcript = ""

    let isAvailable: Bool
    private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "de-DE"))
    private let engine = AVAudioEngine()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?

    init() {
        isAvailable = recognizer?.isAvailable ?? false
    }

    func toggle() {
        if isRecording {
            stop()
        } else {
            Task { await start() }
        }
    }

    private func start() async {
        guard let recognizer, recognizer.isAvailable, await Self.authorize() else { return }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.record, mode: .measurement, options: .duckOthers)
            try session.setActive(true, options: .notifyOthersOnDeactivation)

            let request = SFSpeechAudioBufferRecognitionRequest()
            request.shouldReportPartialResults = true
            let input = engine.inputNode
            input.installTap(onBus: 0, bufferSize: 1024, format: input.outputFormat(forBus: 0), block: Self.tapBlock(for: request))
            engine.prepare()
            try engine.start()

            self.request = request
            transcript = ""
            task = recognizer.recognitionTask(with: request, resultHandler: Self.resultHandler(for: self))
            isRecording = true
        } catch {
            stop()
        }
    }

    func stop() {
        if engine.isRunning { engine.stop() }
        engine.inputNode.removeTap(onBus: 0)
        request?.endAudio()
        task?.cancel()
        request = nil
        task = nil
        isRecording = false
        let session = AVAudioSession.sharedInstance()
        try? session.setActive(false, options: .notifyOthersOnDeactivation)
        try? session.setCategory(.ambient, options: [.mixWithOthers])
    }

    fileprivate func receive(text: String?, finished: Bool) {
        if let text { transcript = text }
        if finished { stop() }
    }

    // Die Rückrufe kommen von Audio- bzw. Erkennungs-Threads – daher außerhalb des Main Actors gebaut.

    private nonisolated static func tapBlock(for request: SFSpeechAudioBufferRecognitionRequest) -> AVAudioNodeTapBlock {
        { buffer, _ in request.append(buffer) }
    }

    private nonisolated static func resultHandler(for owner: SpeechDictation) -> @Sendable (SFSpeechRecognitionResult?, Error?) -> Void {
        { [weak owner] result, error in
            let text = result?.bestTranscription.formattedString
            let finished = error != nil || (result?.isFinal ?? false)
            Task { @MainActor in owner?.receive(text: text, finished: finished) }
        }
    }

    private static func authorize() async -> Bool {
        let speech = await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in continuation.resume(returning: status == .authorized) }
        }
        guard speech else { return false }
        return await AVAudioApplication.requestRecordPermission()
    }
}
