import Foundation
import Observation

@MainActor
@Observable
final class AppState {
    var turns: [Turn] = []
    var robotState: RobotState = .idle
    var pdfChunks: [String] = []
    var pdfName: String?
    var voiceEnabled = true
    var personality: PersonalityMode = .sarcastic
    var banner: String?
    var isBusy = false
    var conversation = false

    let router = BrainRouter()
    let stt = SpeechRecognizer()
    let tts = Speaker()

    init() {
        turns = HistoryStore.load()
        if UserDefaults.standard.object(forKey: "voiceEnabled") != nil {
            voiceEnabled = UserDefaults.standard.bool(forKey: "voiceEnabled")
        }
        if let raw = UserDefaults.standard.string(forKey: "personalityMode"),
           let mode = PersonalityMode(rawValue: raw) {
            personality = mode
        }
        router.start()
        Task { await router.loadStoredModel() }
        stt.onFinal = { [weak self] text in
            self?.send(text)
        }
        tts.onDone = { [weak self] in
            guard let self else { return }
            if self.robotState == .speaking {
                self.robotState = .idle
            }
            guard self.conversation, !self.isBusy else { return }
            Task { await self.listenAgain() }
        }
    }

    func send(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if stt.isListening { stt.stop(deliver: false) }
        guard !trimmed.isEmpty else {
            if robotState == .listening { robotState = .idle }
            return
        }
        guard !isBusy else { return }
        let fromConversation = conversation
        isBusy = true
        tts.stop()
        banner = nil
        turns.append(Turn(role: .user, text: trimmed))
        robotState = .thinking
        let history = Array(turns.dropLast())
        let chunks = pdfChunks
        Task {
            let reply = await router.answer(
                history: history,
                user: trimmed,
                chunks: chunks,
                system: personality.prompt
            )
            turns.append(Turn(role: .assistant, text: reply))
            HistoryStore.save(turns)
            banner = router.lastError
            isBusy = false
            if fromConversation && !conversation {
                robotState = .idle
                return
            }
            if voiceEnabled, tts.speak(reply) {
                robotState = .speaking
            } else if conversation {
                robotState = .idle
                Task { await listenAgain() }
            } else {
                robotState = .idle
            }
        }
    }

    func startVoice() {
        if conversation {
            conversation = false
            stt.stop(deliver: false)
            tts.stop()
            if robotState == .listening || robotState == .speaking {
                robotState = .idle
            }
            banner = nil
            return
        }
        guard !isBusy else {
            banner = "Подожди, я ещё думаю."
            return
        }
        conversation = true
        tts.stop()
        Task { await listenAgain() }
    }

    private func listenAgain() async {
        guard conversation, !isBusy, !stt.isListening else { return }
        try? await Task.sleep(nanoseconds: 400_000_000)
        guard conversation, !isBusy, !stt.isListening else { return }
        let ok = await stt.start()
        if ok {
            robotState = .listening
            banner = "Говори. Замолчь на пять секунд — отвечу и снова слушаю."
        } else {
            conversation = false
            if robotState != .thinking {
                robotState = .idle
            }
            banner = stt.lastError ?? "Голос не поднялся."
        }
    }

    func importPDF(_ url: URL) {
        let accessed = url.startAccessingSecurityScopedResource()
        defer { if accessed { url.stopAccessingSecurityScopedResource() } }
        let name = url.deletingPathExtension().lastPathComponent
        guard let data = try? Data(contentsOf: url),
              let chunks = PDFService.chunks(from: data, size: 900) else {
            banner = "Не прочитал PDF. Скан без текстового слоя я не осилю."
            return
        }
        if chunks.count > 80 {
            pdfChunks = Array(chunks.prefix(80))
            banner = "Взял начало «\(name)»: 80 \(Self.fragments(80)) из \(chunks.count)."
        } else {
            pdfChunks = chunks
            banner = "Взял «\(name)»: \(chunks.count) \(Self.fragments(chunks.count))."
        }
        pdfName = name
    }

    func makeExam(count: Int) async -> [ExamQuestion] {
        await router.makeExam(from: pdfChunks, count: count)
    }

    func saveOnline(apiKey: String, baseURL: String, model: String) {
        let key = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        let base = baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        let modelName = model.trimmingCharacters(in: .whitespacesAndNewlines)
        Keychain.set(key, for: "apiKey")
        Keychain.set(base, for: "baseURL")
        Keychain.set(modelName, for: "model")
        router.online.apiKey = key
        router.online.baseURL = base.isEmpty ? "https://api.openai.com/v1" : base
        router.online.model = modelName.isEmpty ? "gpt-4o-mini" : modelName
        router.refreshMode()
        banner = "Настройки онлайн сохранены в Keychain."
    }

    func loadOfflineModel(id: String) async {
        let trimmed = id.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            router.mlx.modelId = trimmed
            UserDefaults.standard.set(trimmed, forKey: "mlxModelId")
        }
        await router.loadModel()
        banner = router.mlx.status
    }

    func setPersonality(_ mode: PersonalityMode) {
        personality = mode
        UserDefaults.standard.set(mode.rawValue, forKey: "personalityMode")
    }

    func setVoiceEnabled(_ enabled: Bool) {
        voiceEnabled = enabled
        UserDefaults.standard.set(enabled, forKey: "voiceEnabled")
        if !enabled {
            tts.stop()
            if robotState == .speaking { robotState = .idle }
        }
    }

    func clearHistory() {
        tts.stop()
        turns = []
        HistoryStore.save([])
        if robotState == .speaking { robotState = .idle }
        banner = "История стёрта."
    }

    private static func fragments(_ count: Int) -> String {
        let tail = count % 100
        let digit = count % 10
        if tail >= 11 && tail <= 14 { return "фрагментов" }
        if digit == 1 { return "фрагмент" }
        if (2...4).contains(digit) { return "фрагмента" }
        return "фрагментов"
    }
}
