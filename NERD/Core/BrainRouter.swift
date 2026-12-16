import Foundation
import Network
import Observation

@MainActor
@Observable
final class BrainRouter {
    var mode: BrainMode = .fallback
    var isOnline = false
    var lastError: String?
    var online = OnlineProvider()
    let mlx = OfflineMLXBrain()
    let fallback = FallbackBrain()
    private var networkTask: Task<Void, Never>?

    init() {
        if let key = Keychain.get("apiKey") { online.apiKey = key }
        if let base = Keychain.get("baseURL"), !base.isEmpty { online.baseURL = base }
        if let model = Keychain.get("model"), !model.isEmpty { online.model = model }
        refreshMode()
    }

    func start() {
        guard networkTask == nil else { return }
        networkTask = Task { @MainActor [weak self] in
            for await online in NetworkPath.updates() {
                self?.setOnline(online)
            }
        }
    }

    func refreshMode() {
        let key = online.apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        if isOnline, !key.isEmpty {
            mode = .online
        } else if mlx.isLoaded {
            mode = .model
        } else {
            mode = .fallback
        }
    }

    func loadStoredModel() async {
        await mlx.load(allowDownload: false)
        refreshMode()
    }

    func loadModel() async {
        await mlx.load(allowDownload: true)
        refreshMode()
    }

    func answer(history: [Turn], user: String, chunks: [String], system: String? = nil) async -> String {
        lastError = nil
        let cleanedUser = user.trimmingCharacters(in: .whitespacesAndNewlines)
        let instructions = system ?? Persona.system
        if mode == .online {
            let context = fallback.context(for: cleanedUser, chunks: chunks, characterLimit: 6000)
            do {
                let raw = try await online.answer(
                    history: history,
                    user: cleanedUser,
                    context: context,
                    system: instructions,
                    maxTokens: 500
                )
                return present(raw)
            } catch {
                lastError = "Онлайн молчит (\(error.localizedDescription)). Отвечаю тем, что есть."
            }
        }
        if mlx.isLoaded {
            let context = fallback.context(for: cleanedUser, chunks: chunks, characterLimit: 1500)
            do {
                let raw = try await mlx.answer(user: cleanedUser, context: context, history: history, instructions: instructions)
                return present(raw)
            } catch {
                lastError = "Qwen3 споткнулся. Включаю лёгкий режим."
            }
        }
        return present(fallback.answer(user: cleanedUser, chunks: chunks))
    }

    func makeExam(from chunks: [String], count: Int) async -> [ExamQuestion] {
        let count = min(max(count, 1), 8)
        guard !chunks.isEmpty else { return [] }
        let prompt = ExamGen.prompt(chunks: chunks, count: count)
        if mode == .online {
            if let raw = try? await online.answer(
                history: [],
                user: prompt,
                context: nil,
                system: Persona.exam,
                maxTokens: 1400
            ), let parsed = ExamGen.parse(raw), !parsed.isEmpty {
                return Array(parsed.prefix(count))
            }
        }
        if mlx.isLoaded,
           let raw = try? await mlx.completeIsolated(prompt, instructions: Persona.exam),
           let parsed = ExamGen.parse(raw), !parsed.isEmpty {
            return Array(parsed.prefix(count))
        }
        return fallback.makeExam(from: chunks, count: count)
    }

    private func setOnline(_ online: Bool) {
        isOnline = online
        refreshMode()
    }

    private func present(_ raw: String) -> String {
        let clean = ReplyCleaner.clean(raw)
        if clean.isEmpty {
            return "Пустой ответ. Даже мне нечего сказать — а это редкость."
        }
        return clean
    }
}

private enum NetworkPath {
    static func updates() -> AsyncStream<Bool> {
        AsyncStream { continuation in
            let source = PathSource()
            source.start { online in
                continuation.yield(online)
            }
            continuation.onTermination = { _ in
                source.cancel()
            }
        }
    }
}

private final class PathSource: @unchecked Sendable {
    private let monitor = NWPathMonitor()

    func start(_ yield: @escaping @Sendable (Bool) -> Void) {
        monitor.pathUpdateHandler = { path in
            yield(path.status == .satisfied)
        }
        monitor.start(queue: DispatchQueue(label: "nerd.network"))
    }

    func cancel() {
        monitor.cancel()
    }
}
