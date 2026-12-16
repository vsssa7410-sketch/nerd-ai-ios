import Foundation
import Observation
@preconcurrency import AVFoundation
@preconcurrency import Speech

@MainActor
@Observable
final class SpeechRecognizer {
    var transcript = ""
    var isListening = false
    var lastError: String?
    var onFinal: ((String) -> Void)?

    private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "ru-RU"))
    private let audioEngine = AVAudioEngine()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var bridge: TapBridge?
    private var tapOn = false
    private var active = false
    private var listenToken = UUID()

    func start() async -> Bool {
        if active { return true }
        lastError = nil
        transcript = ""
        guard await Self.authorizeSpeech() else {
            lastError = "Разреши распознавание речи, иначе я не услышу русский."
            return false
        }
        guard await Self.authorizeMic() else {
            lastError = "Разреши микрофон, иначе я глуховат."
            return false
        }
        guard let recognizer else {
            lastError = "Русский распознаватель на этом устройстве не нашёлся."
            return false
        }
        guard recognizer.isAvailable else {
            lastError = "Распознавание сейчас занято или выключено."
            return false
        }
        guard recognizer.supportsOnDeviceRecognition else {
            lastError = "Нет офлайн-пакета русского. На симуляторе его обычно нет, на iPhone он в диктовке."
            return false
        }

        let token = UUID()
        listenToken = token
        active = true
        isListening = true
        do {
            try activateSession()
            try installTap(token: token, recognizer: recognizer)
            return true
        } catch {
            active = false
            isListening = false
            listenToken = UUID()
            tearDownAudio()
            lastError = "Микрофон не включился. На симуляторе его часто нет."
            return false
        }
    }

    func stop(deliver: Bool = true) {
        finish(deliver: deliver)
    }

    func toggle() {
        if isListening {
            stop()
        } else {
            Task { _ = await start() }
        }
    }

    private func finish(deliver: Bool) {
        guard active else { return }
        active = false
        isListening = false
        listenToken = UUID()
        let text = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
        transcript = ""
        tearDownAudio()
        if deliver, !text.isEmpty {
            onFinal?(text)
        }
    }

    private func activateSession() throws {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playAndRecord, mode: .measurement, options: [.duckOthers, .defaultToSpeaker])
        try session.setActive(true, options: .notifyOthersOnDeactivation)
    }

    private func installTap(token: UUID, recognizer: SFSpeechRecognizer) throws {
        guard AVAudioSession.sharedInstance().inputNumberOfChannels > 0 else {
            throw SpeechStartError.invalidFormat
        }
        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        request.requiresOnDeviceRecognition = true
        request.taskHint = .dictation
        request.addsPunctuation = true
        self.request = request

        let input = audioEngine.inputNode
        let format = input.outputFormat(forBus: 0)
        guard format.channelCount > 0, format.sampleRate > 0 else {
            throw SpeechStartError.invalidFormat
        }
        if tapOn {
            input.removeTap(onBus: 0)
            tapOn = false
        }
        let bridge = TapBridge()
        bridge.request = request
        self.bridge = bridge
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
            bridge.request?.append(buffer)
        }
        tapOn = true
        audioEngine.prepare()
        try audioEngine.start()

        task = recognizer.recognitionTask(with: request) { [weak self] result, error in
            _ = error
            let text = result?.bestTranscription.formattedString
            let isFinal = result?.isFinal ?? false
            Task { @MainActor in
                guard let self, self.listenToken == token, self.active else { return }
                if let text { self.transcript = text }
                if isFinal { self.finish(deliver: true) }
            }
        }
    }

    private func tearDownAudio() {
        task?.cancel()
        task = nil
        request?.endAudio()
        request = nil
        bridge = nil
        if tapOn {
            audioEngine.inputNode.removeTap(onBus: 0)
            tapOn = false
        }
        if audioEngine.isRunning {
            audioEngine.stop()
        }
    }

    private static func authorizeSpeech() async -> Bool {
        switch SFSpeechRecognizer.authorizationStatus() {
        case .authorized:
            return true
        case .denied, .restricted:
            return false
        case .notDetermined:
            return await withCheckedContinuation { continuation in
                SFSpeechRecognizer.requestAuthorization { status in
                    continuation.resume(returning: status == .authorized)
                }
            }
        @unknown default:
            return false
        }
    }

    private static func authorizeMic() async -> Bool {
        await AVAudioApplication.requestRecordPermission()
    }
}

private enum SpeechStartError: Error {
    case invalidFormat
}

private final class TapBridge: @unchecked Sendable {
    var request: SFSpeechAudioBufferRecognitionRequest?
}
