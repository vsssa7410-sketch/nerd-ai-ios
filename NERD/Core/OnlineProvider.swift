import Foundation

struct OnlineProvider: Sendable {
    var baseURL = "https://api.openai.com/v1"
    var model = "gpt-4o-mini"
    var apiKey = ""

    func answer(
        history: [Turn],
        user: String,
        context: String?,
        system: String?,
        maxTokens: Int
    ) async throws -> String {
        let key = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { throw OnlineError.missingKey }
        guard let url = completionsURL else { throw OnlineError.badURL }

        var messages: [[String: String]] = [[
            "role": "system",
            "content": system ?? Persona.system
        ]]
        if let context, !context.isEmpty {
            messages.append([
                "role": "system",
                "content": "Фрагмент документа, на него и опирайся:\n\(context)"
            ])
        }
        for turn in history.suffix(12) where !turn.text.isEmpty {
            messages.append([
                "role": turn.role == .user ? "user" : "assistant",
                "content": turn.text
            ])
        }
        messages.append(["role": "user", "content": user])

        let payload: [String: Any] = [
            "model": model,
            "temperature": 0.6,
            "max_tokens": maxTokens,
            "messages": messages
        ]
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = maxTokens > 800 ? 90 : 45
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        request.httpBody = try JSONSerialization.data(withJSONObject: payload)

        let (data, response) = try await URLSession.shared.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        if !(200...299).contains(status) {
            throw OnlineError.status(status, Self.serverMessage(from: data) ?? "сервер не принял запрос")
        }
        guard let text = Self.messageText(from: data) else { throw OnlineError.empty }
        return text
    }

    private var completionsURL: URL? {
        var base = baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        while base.hasSuffix("/") { base.removeLast() }
        guard !base.isEmpty else { return nil }
        let path = base.hasSuffix("chat/completions") ? base : base + "/chat/completions"
        return URL(string: path)
    }

    private static func messageText(from data: Data) -> String? {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let choices = json["choices"] as? [[String: Any]],
              let message = choices.first?["message"] as? [String: Any] else { return nil }
        if let text = message["content"] as? String {
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty { return trimmed }
        }
        if let parts = message["content"] as? [[String: Any]] {
            let text = parts.compactMap { $0["text"] as? String }.joined()
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty { return trimmed }
        }
        return nil
    }

    private static func serverMessage(from data: Data) -> String? {
        if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let error = json["error"] as? [String: Any],
           let message = error["message"] as? String,
           !message.isEmpty {
            return message
        }
        let text = String(data: data, encoding: .utf8)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard let text, !text.isEmpty else { return nil }
        return text.count > 180 ? String(text.prefix(180)) + "…" : text
    }
}

enum OnlineError: LocalizedError {
    case missingKey
    case badURL
    case status(Int, String)
    case empty

    var errorDescription: String? {
        switch self {
        case .missingKey:
            "Нет API-ключа."
        case .badURL:
            "Кривой базовый URL."
        case .status(let code, let message):
            "HTTP \(code): \(message.count > 160 ? String(message.prefix(160)) + "…" : message)"
        case .empty:
            "Пустой ответ сервера."
        }
    }
}
