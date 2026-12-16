import Foundation
@preconcurrency import AVFoundation

@MainActor
final class Speaker: NSObject, AVSpeechSynthesizerDelegate {
    var onDone: (() -> Void)?
    var onProgress: ((Double) -> Void)?

    private let synth = AVSpeechSynthesizer()
    /// Touched from the synthesizer callback, which is not the main actor.
    nonisolated(unsafe) private var liveUtterance: AVSpeechUtterance?
    nonisolated(unsafe) private var ticket = 0
    private var mainTicket = 0

    override init() {
        super.init()
        synth.delegate = self
    }

    @discardableResult
    func speak(_ text: String, maxCharacters: Int = 700) -> Bool {
        let clean = Self.spoken(text, limit: maxCharacters)
        guard !clean.isEmpty else { return false }
        stop()
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
        try? session.setActive(true)

        let utterance = AVSpeechUtterance(string: clean)
        utterance.voice = Self.livelyVoice()
        utterance.rate = 0.48
        utterance.pitchMultiplier = 1.03
        utterance.preUtteranceDelay = 0.05
        ticket += 1
        let ticket = ticket
        mainTicket = ticket
        liveUtterance = utterance
        synth.speak(utterance)
        scheduleWatchdog(ticket: ticket, length: clean.count)
        return true
    }

    func stop() {
        ticket += 1
        mainTicket = 0
        liveUtterance = nil
        if synth.isSpeaking {
            synth.stopSpeaking(at: .immediate)
        }
    }

    nonisolated func speechSynthesizer(
        _ synthesizer: AVSpeechSynthesizer,
        willSpeakRangeOfSpeechString characterRange: NSRange,
        utterance: AVSpeechUtterance
    ) {
        let total = max(utterance.speechString.utf16.count, 1)
        let end = characterRange.location + characterRange.length
        let progress = min(1, max(0, Double(end) / Double(total)))
        Task { @MainActor in
            self.onProgress?(progress)
        }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        finishIfLive(utterance)
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        finishIfLive(utterance)
    }

    private nonisolated func finishIfLive(_ utterance: AVSpeechUtterance) {
        let ticket = ticket
        guard liveUtterance === utterance else { return }
        Task { @MainActor in
            guard self.mainTicket == ticket else { return }
            self.mainTicket = 0
            self.liveUtterance = nil
            self.onDone?()
        }
    }

    private func scheduleWatchdog(ticket: Int, length: Int) {
        let seconds = max(8, Double(length) * 0.12 + 2)
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            guard self.mainTicket == ticket, !self.synth.isSpeaking else { return }
            self.mainTicket = 0
            self.liveUtterance = nil
            self.onDone?()
        }
    }

    private static func livelyVoice() -> AVSpeechSynthesisVoice? {
        let russian = AVSpeechSynthesisVoice.speechVoices().filter { $0.language.hasPrefix("ru") }
        let best = russian.max { rank($0.quality) < rank($1.quality) }
        return best ?? AVSpeechSynthesisVoice(language: "ru-RU")
    }

    private static func rank(_ quality: AVSpeechSynthesisVoiceQuality) -> Int {
        switch quality {
        case .premium: return 3
        case .enhanced: return 2
        default: return 1
        }
    }

    private static func spoken(_ text: String, limit: Int) -> String {
        var spoken = text
        for mark in ["**", "*", "#", "`", "_"] {
            spoken = spoken.replacingOccurrences(of: mark, with: "")
        }
        spoken = spoken.replacingOccurrences(of: "\n", with: " ")
        spoken = spoken.trimmingCharacters(in: .whitespacesAndNewlines)
        guard spoken.count > limit else { return spoken }
        let head = String(spoken.prefix(limit))
        if let dot = head.lastIndex(of: ".") {
            return String(head[...dot])
        }
        return head + "."
    }
}
