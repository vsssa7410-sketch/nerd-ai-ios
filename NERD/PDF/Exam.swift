import Foundation

struct ExamQuestion: Identifiable, Equatable {
    var id = UUID()
    var question: String
    var options: [String]
    var correctIndex: Int
    var explanation: String
}

enum ExamGen {
    static func parse(_ raw: String) -> [ExamQuestion]? {
        let stripped = stripFences(raw)
        guard let start = stripped.firstIndex(of: "["),
              let end = stripped.lastIndex(of: "]"),
              start <= end else { return nil }
        let slice = String(stripped[start...end])
        let json = removeTrailingCommas(slice)
        guard let data = json.data(using: .utf8),
              let rows = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else {
            return nil
        }
        let questions = rows.compactMap(question(from:))
        return questions.isEmpty ? nil : questions
    }

    static func prompt(chunks: [String], count: Int) -> String {
        let material = chunks.prefix(8).joined(separator: "\n---\n")
        let clipped = String(material.prefix(6000))
        return """
        Составь \(count) вопросов по фрагменту. Только JSON-массив.
        Элемент: {"question":"...","options":["...","...","...","..."],"correctIndex":0,"explanation":"коротко и с юмором"}
        correctIndex с нуля. Ровно 4 варианта. Язык русский. Не выдумывай факты вне текста.

        Фрагмент:
        \(clipped)
        """
    }

    private static func question(from row: [String: Any]) -> ExamQuestion? {
        guard let question = row["question"] as? String else { return nil }
        let title = question.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty,
              let options = row["options"] as? [String],
              options.count == 4,
              let correctIndex = intValue(row["correctIndex"]),
              options.indices.contains(correctIndex) else { return nil }
        let explanation = (row["explanation"] as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return ExamQuestion(
            question: title,
            options: options,
            correctIndex: correctIndex,
            explanation: explanation
        )
    }

    private static func intValue(_ value: Any?) -> Int? {
        if let number = value as? Int { return number }
        if let number = value as? NSNumber { return number.intValue }
        return nil
    }

    private static func stripFences(_ raw: String) -> String {
        raw.replacingOccurrences(of: "```json", with: "")
            .replacingOccurrences(of: "```JSON", with: "")
            .replacingOccurrences(of: "```", with: "")
    }

    private static func removeTrailingCommas(_ json: String) -> String {
        guard let regex = try? NSRegularExpression(pattern: ",(\\s*[\\]}])") else { return json }
        let range = NSRange(json.startIndex..., in: json)
        return regex.stringByReplacingMatches(in: json, range: range, withTemplate: "$1")
    }
}
