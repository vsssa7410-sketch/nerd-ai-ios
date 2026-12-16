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
    private var taskID = UUID()
    private var silenceGen = 0
    private var frozen = ""
    private var live = ""

    func start() async -> Bool {
        if active { return true }
        lastError = nil
        transcript = ""
        frozen = ""
        live = ""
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
        silenceGen += 1
        taskID = UUID()
        let text = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
        transcript = ""
        frozen = ""
        live = ""
        tearDownAudio()
        if deliver, !text.isEmpty {
            onFinal?(text)
        }
    }

    private func activateSession() throws {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playAndRecord, mode: .measurement, options: [.duckOthers, .defaultToSpeaker, .allowBluetoothHFP])
        try session.setActive(true, options: .notifyOthersOnDeactivation)
    }

    private func installTap(token: UUID, recognizer: SFSpeechRecognizer) throws {
        guard AVAudioSession.sharedInstance().inputNumberOfChannels > 0 else {
            throw SpeechStartError.invalidFormat
        }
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
        self.bridge = bridge
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
            bridge.request?.append(buffer)
        }
        tapOn = true
        audioEngine.prepare()
        try audioEngine.start()
        beginTask(token: token, recognizer: recognizer)
    }

    private func beginTask(token: UUID, recognizer: SFSpeechRecognizer) {
        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        request.requiresOnDeviceRecognition = true
        request.taskHint = .dictation
        request.addsPunctuation = true
        self.request = request
        bridge?.request = request

        let id = UUID()
        taskID = id
        let started = Date()
        task = recognizer.recognitionTask(with: request) { [weak self] result, error in
            let text = result?.bestTranscription.formattedString
            let isFinal = result?.isFinal ?? false
            let failed = error != nil
            Task { @MainActor in
                guard let self, self.listenToken == token, self.taskID == id, self.active else { return }
                if let text { self.absorb(text, isFinal: isFinal) }
                guard isFinal || failed else { return }
                let tooFast = Date().timeIntervalSince(started) < 0.4
                self.rearm(token: token, recognizer: recognizer, delay: tooFast ? 0.8 : 0.15)
            }
        }
    }

    private func absorb(_ text: String, isFinal: Bool) {
        let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }
        live = clean
        let full = Self.join(frozen, live)
        if full != transcript {
            transcript = full
            armSilence()
        }
        if isFinal {
            frozen = full
            live = ""
            transcript = frozen
        }
    }

    private func armSilence() {
        silenceGen += 1
        let gen = silenceGen
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 5_000_000_000)
            guard gen == self.silenceGen, self.active else { return }
            let text = self.transcript.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty else { return }
            self.finish(deliver: true)
        }
    }

    private func rearm(token: UUID, recognizer: SFSpeechRecognizer, delay: TimeInterval) {
        task?.cancel()
        task = nil
        request?.endAudio()
        request = nil
        bridge?.request = nil
        Task { @MainActor in
            if delay > 0 {
                try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            }
            guard self.listenToken == token, self.active else { return }
            if !self.audioEngine.isRunning {
                try? self.audioEngine.start()
            }
            self.beginTask(token: token, recognizer: recognizer)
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

    private static func join(_ left: String, _ right: String) -> String {
        if left.isEmpty { return right }
        if right.isEmpty { return left }
        if right.hasPrefix(left) { return right }
        return left + " " + right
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
