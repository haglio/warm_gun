import AVFoundation
import Foundation
import Speech

@MainActor
final class VoiceListener {
    enum GivingUp {
        case recognizerSilent, microphoneGone, dictationOff
    }

    private static let quickFailuresBeforeGivingUp = 5

    private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-US"))
    private let engine = AVAudioEngine()
    private let feed = RequestFeed()
    private var task: SFSpeechRecognitionTask?
    private var phrases: [String] = []
    private var onWords: (String, Bool) -> Void = { _, _ in }
    private var onGivingUp: (GivingUp) -> Void = { _ in }
    private var onTrouble: (String) -> Void = { _ in }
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
               onGivingUp: @escaping (GivingUp) -> Void, onTrouble: @escaping (String) -> Void) -> Bool {
        if running { return true }
        self.onTrouble = onTrouble
        guard let recognizer, recognizer.isAvailable else {
            onTrouble("the speech recognizer is unavailable")
            return false
        }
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
            let trouble = (error as NSError?).map { "the recognizer ended: \($0.domain) \($0.code)" }
            let dictationOff = (error as NSError?).map { $0.domain == "kLSRErrorDomain" && $0.code == 201 } ?? false
            Task { @MainActor in
                guard let self, self.feed.isFeeding(request) else { return }
                if let trouble { self.onTrouble(trouble) }
                if dictationOff { return self.onGivingUp(.dictationOff) }
                if words != nil || ended { self.onWords(words ?? "", ended) }
                if ended { self.onTrouble("words ended, \((words ?? "").split(separator: " ").count) words") }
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
        guard format.sampleRate > 0, format.channelCount > 0 else {
            onTrouble("the microphone has no format: \(format)")
            return false
        }
        onTrouble("listening at \(format)")
        let feed = feed
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in feed.append(buffer) }
        engine.prepare()
        do {
            try engine.start()
            return true
        } catch {
            onTrouble("the microphone would not start: \(error)")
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
        let voice = Self.firstChannel(of: buffer)
        lock.withLock { request?.append(voice) }
    }

    private static func firstChannel(of buffer: AVAudioPCMBuffer) -> AVAudioPCMBuffer {
        guard buffer.format.channelCount > 1, let samples = buffer.floatChannelData,
              let mono = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: buffer.format.sampleRate,
                                       channels: 1, interleaved: false),
              let voice = AVAudioPCMBuffer(pcmFormat: mono, frameCapacity: buffer.frameLength),
              let into = voice.floatChannelData else { return buffer }
        voice.frameLength = buffer.frameLength
        into[0].update(from: samples[0], count: Int(buffer.frameLength))
        return voice
    }
}
