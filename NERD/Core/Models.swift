import Foundation

struct Turn: Identifiable, Codable, Equatable {
    var id = UUID()
    var ts = Date()
    enum Role: String, Codable { case user, assistant }
    var role: Role
    var text: String
}

enum RobotState: Equatable {
    case idle, listening, thinking, speaking
}

enum BrainMode: String {
    case online = "Онлайн"
    case model = "Оффлайн Qwen3"
    case fallback = "Оффлайн (лайт)"
}

enum ReplyCleaner {
    static func clean(_ raw: String) -> String {
        var text = raw.replacingOccurrences(
            of: "<think>[\\s\\S]*?</think>",
            with: "",
            options: .regularExpression
        )
        if let start = text.range(of: "<think>", options: .caseInsensitive) {
            let tail = text[start.upperBound...]
            if let end = tail.range(of: "</think>", options: .caseInsensitive) {
                text = String(tail[end.upperBound...])
            } else {
                text = String(text[..<start.lowerBound])
            }
        }
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
