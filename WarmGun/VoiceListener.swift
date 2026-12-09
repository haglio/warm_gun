import AVFoundation
import Foundation
import Speech

@MainActor
final class VoiceListener {
    enum GivingUp {
        case recognizerSilent, microphoneGone
    }

    private static let quickFailuresBeforeGivingUp = 5

    private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-US"))
    private let engine = AVAudioEngine()
    private let feed = RequestFeed()
    private var task: SFSpeechRecognitionTask?
    private var phrases: [String] = []
    private var onWords: (String, Bool) -> Void = { _, _ in }
    private var onGivingUp: (GivingUp) -> Void = { _ in }
    private var running = false
    private var quickFailures = 0
    private var audioWatchers: [NSObjectProtocol] = []

    static func allowed() async -> Bool {
        let speech = await withCheckedContinuation { done in
            SFSpeechRecognizer.requestAuthorization { done.resume(returning: $0 == .authorized) }
        }
        return speech ? await AVAudioApplication.requestRecordPermission() : false
    }

    func start(phrases: [String], onWords: @escaping (_ words: String, _ finished: Bool) -> Void,
               onGivingUp: @escaping (GivingUp) -> Void) -> Bool {
        if running { return true }
        guard let recognizer, recognizer.isAvailable else { return false }
        self.phrases = phrases
        self.onWords = onWords
        self.onGivingUp = onGivingUp
        Platform.listenThroughTheMicrophone(true)
        guard startTheMicrophone() else {
            Platform.listenThroughTheMicrophone(false)
            return false
        }
        running = true
        quickFailures = 0
        watchTheAudio()
        beginAfresh()
        return true
    }

    func stop() {
        guard running else { return }
        running = false
        audioWatchers.forEach(NotificationCenter.default.removeObserver)
        audioWatchers = []
        task?.cancel()
        task = nil
        feed.replace(with: nil)
        stopTheMicrophone()
        Platform.listenThroughTheMicrophone(false)
    }

    func beginAfresh() {
        guard running, let recognizer else { return }
        task?.cancel()
        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        request.requiresOnDeviceRecognition = recognizer.supportsOnDeviceRecognition
        request.contextualStrings = phrases
        feed.replace(with: request)
        let began = Date()
        task = recognizer.recognitionTask(with: request) { [weak self] result, error in
            let words = result?.bestTranscription.formattedString
            let ended = error != nil || result?.isFinal == true
            let failedAtOnce = error != nil && (words ?? "").isEmpty && Date().timeIntervalSince(began) < 1
            Task { @MainActor in
                guard let self, self.feed.isFeeding(request) else { return }
                if words != nil || ended { self.onWords(words ?? "", ended) }
                if ended { await self.beginAgain(after: request, failedAtOnce: failedAtOnce) }
            }
        }
    }

    private func beginAgain(after ended: SFSpeechAudioBufferRecognitionRequest, failedAtOnce: Bool) async {
        quickFailures = failedAtOnce ? quickFailures + 1 : 0
        guard quickFailures < Self.quickFailuresBeforeGivingUp else { return onGivingUp(.recognizerSilent) }
        try? await Task.sleep(for: failedAtOnce ? .seconds(2) : .milliseconds(300))
        guard feed.isFeeding(ended) else { return }
        beginAfresh()
    }

    private func startTheMicrophone() -> Bool {
        let input = engine.inputNode
        cancelTheVideosOwnSound(on: input)
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else { return false }
        let feed = feed
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in feed.append(buffer) }
        engine.prepare()
        do {
            try engine.start()
            return true
        } catch {
            input.removeTap(onBus: 0)
            return false
        }
    }

    private func cancelTheVideosOwnSound(on input: AVAudioInputNode) {
        guard !input.isVoiceProcessingEnabled else { return }
        try? input.setVoiceProcessingEnabled(true)
        input.voiceProcessingOtherAudioDuckingConfiguration = .init(enableAdvancedDucking: false, duckingLevel: .min)
    }

    private func stopTheMicrophone() {
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
    }

    private func watchTheAudio() {
        let again: @Sendable (Notification) -> Void = { [weak self] _ in
            Task { @MainActor in self?.startTheMicrophoneAgain() }
        }
        audioWatchers = [NotificationCenter.default.addObserver(forName: .AVAudioEngineConfigurationChange,
                                                                object: engine, queue: .main, using: again)]
            + Platform.observeAudioComingBack(again)
    }

    private func startTheMicrophoneAgain() {
        guard running, !engine.isRunning else { return }
        stopTheMicrophone()
        Platform.listenThroughTheMicrophone(true)
        if !startTheMicrophone() { onGivingUp(.microphoneGone) }
    }
}

private final class RequestFeed: @unchecked Sendable {
    private let lock = NSLock()
    private var request: SFSpeechAudioBufferRecognitionRequest?

    func replace(with next: SFSpeechAudioBufferRecognitionRequest?) {
        lock.withLock {
            request?.endAudio()
            request = next
        }
    }

    func isFeeding(_ candidate: SFSpeechAudioBufferRecognitionRequest) -> Bool {
        lock.withLock { request === candidate }
    }

    func append(_ buffer: AVAudioPCMBuffer) {
        lock.withLock { request?.append(buffer) }
    }
}
