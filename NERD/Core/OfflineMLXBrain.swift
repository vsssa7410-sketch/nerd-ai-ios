import Foundation
import Observation

enum MLXBrainError: LocalizedError {
    case notLoaded
    case unavailable

    var errorDescription: String? {
        switch self {
        case .notLoaded:
            "Модель ещё не загружена."
        case .unavailable:
            "Оффлайн-модель недоступна в этой сборке."
        }
    }
}

#if canImport(MLXLLM) && canImport(MLXLMCommon) && canImport(MLXHuggingFace) && canImport(HuggingFace) && canImport(Tokenizers)
import MLXLLM
import MLXLMCommon
import MLXHuggingFace
import HuggingFace
import Tokenizers

actor MLXEngine {
    private var container: ModelContainer?

    func load(modelId: String) async throws {
        if container != nil { return }
        let configuration = ModelConfiguration(id: modelId)
        container = try await #huggingFaceLoadModelContainer(configuration: configuration)
    }

    func complete(_ prompt: String, instructions: String) async throws -> String {
        guard let container else { throw MLXBrainError.notLoaded }
        let session = ChatSession(container, instructions: instructions)
        return try await session.respond(to: prompt)
    }
}
#endif

@MainActor
@Observable
final class OfflineMLXBrain {
    var isLoaded = false
    var isLoading = false
    var modelId = "mlx-community/Qwen3-1.7B-4bit"
    var status = "Модель не загружена"

    #if canImport(MLXLLM) && canImport(MLXLMCommon) && canImport(MLXHuggingFace) && canImport(HuggingFace) && canImport(Tokenizers)
    private var engine: MLXEngine?
    #endif

    init() {
        if let saved = UserDefaults.standard.string(forKey: "mlxModelId"), !saved.isEmpty {
            modelId = saved
        }
    }

    func load() async {
        guard !isLoaded, !isLoading else { return }
        #if targetEnvironment(simulator)
        status = "Симулятор без нужного Metal. Qwen3 включится на iPhone."
        return
        #elseif canImport(MLXLLM) && canImport(MLXLMCommon) && canImport(MLXHuggingFace) && canImport(HuggingFace) && canImport(Tokenizers)
        isLoading = true
        status = "Качаю и собираю Qwen3. Первая загрузка может занять пару минут."
        let engine = MLXEngine()
        let id = modelId
        do {
            try await engine.load(modelId: id)
            self.engine = engine
            isLoaded = true
            status = "Qwen3 на борту. Можно без сети."
            UserDefaults.standard.set(id, forKey: "mlxModelId")
        } catch {
            print("MLX load error:", error)
            status = "Не вышло загрузить: \(error.localizedDescription)"
        }
        isLoading = false
        #else
        status = "MLX не собран в этой конфигурации. Остаёмся на лёгком режиме."
        #endif
    }

    func answer(user: String, context: String?, history: [Turn]) async throws -> String {
        #if targetEnvironment(simulator)
        throw MLXBrainError.unavailable
        #elseif canImport(MLXLLM) && canImport(MLXLMCommon) && canImport(MLXHuggingFace) && canImport(HuggingFace) && canImport(Tokenizers)
        guard let engine else { throw MLXBrainError.notLoaded }
        return try await engine.complete(prompt(user: user, context: context, history: history), instructions: Persona.system)
        #else
        throw MLXBrainError.unavailable
        #endif
    }

    func completeIsolated(_ prompt: String, instructions: String) async throws -> String {
        #if targetEnvironment(simulator)
        throw MLXBrainError.unavailable
        #elseif canImport(MLXLLM) && canImport(MLXLMCommon) && canImport(MLXHuggingFace) && canImport(HuggingFace) && canImport(Tokenizers)
        guard let engine else { throw MLXBrainError.notLoaded }
        return try await engine.complete(prompt, instructions: instructions)
        #else
        throw MLXBrainError.unavailable
        #endif
    }

    private func prompt(user: String, context: String?, history: [Turn]) -> String {
        var lines: [String] = []
        if let context, !context.isEmpty {
            lines.append("Опирайся на фрагмент: \"\(context.prefix(1500))\".")
        }
        for turn in history.suffix(6) {
            let who = turn.role == .user ? "Пользователь" : "NERD"
            lines.append("\(who): \(turn.text)")
        }
        lines.append("Вопрос: \(user)")
        return lines.joined(separator: "\n")
    }
}
