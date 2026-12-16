import Foundation

struct FallbackBrain {
    func answer(user: String, chunks: [String]) -> String {
        let trimmed = user.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return "Скажи хоть слово. Я дерзкий, но не телепат."
        }
        if let best = rank(trimmed, chunks).first, best.score > 0 {
            let snippet = clip(best.text, 320)
            return "По документу так: \(snippet) Если коротко — я бы на это и опирался."
        }
        if chunks.isEmpty {
            return Self.noDocument.randomElement() ?? Self.noDocument[0]
        }
        return Self.notInDocument.randomElement() ?? Self.notInDocument[0]
    }

    func context(for user: String, chunks: [String], characterLimit: Int) -> String? {
        guard !chunks.isEmpty, characterLimit > 0 else { return nil }
        let ranked = rank(user, chunks)
        let ordered = (ranked.first?.score ?? 0) > 0 ? ranked.map(\.text) : chunks
        var result = ""
        for chunk in ordered {
            if result.count >= characterLimit { break }
            if !result.isEmpty { result += "\n\n" }
            let room = characterLimit - result.count
            if chunk.count <= room {
                result += chunk
            } else if result.isEmpty {
                result += String(chunk.prefix(room))
            }
        }
        let trimmed = result.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    func makeExam(from chunks: [String], count: Int) -> [ExamQuestion] {
        let pool = statementPool(from: chunks)
        guard !pool.isEmpty else { return [] }
        let limit = min(max(count, 1), 8)
        var questions: [ExamQuestion] = []
        for index in 0..<limit {
            let correct = pool[index % pool.count]
            var distractors: [String] = []
            for other in pool where other != correct {
                distractors.append(clip(other, 160))
                if distractors.count == 3 { break }
            }
            for extra in Self.stock where distractors.count < 3 && extra != correct && !distractors.contains(extra) {
                distractors.append(extra)
            }
            guard distractors.count == 3 else { continue }
            var options = [correct] + distractors
            options.shuffle()
            questions.append(ExamQuestion(
                question: Self.stems[index % Self.stems.count],
                options: options,
                correctIndex: options.firstIndex(of: correct) ?? 0,
                explanation: "Верное — то, что лежит в тексте. Остальное мимо."
            ))
        }
        return questions
    }

    private struct Hit {
        var score: Int
        var text: String
        var index: Int
    }

    private func rank(_ user: String, _ chunks: [String]) -> [Hit] {
        let query = tokens(user)
        return chunks.enumerated().map { index, chunk in
            Hit(score: score(chunk, query: query), text: chunk, index: index)
        }
        .sorted { lhs, rhs in
            if lhs.score == rhs.score { return lhs.index < rhs.index }
            return lhs.score > rhs.score
        }
    }

    private func score(_ chunk: String, query: [String]) -> Int {
        guard !query.isEmpty else { return 0 }
        let words = tokens(chunk)
        guard !words.isEmpty else { return 0 }
        return query.reduce(0) { partial, token in
            partial + (words.contains { matches(token, $0) } ? 1 : 0)
        }
    }

    private func tokens(_ text: String) -> [String] {
        text.lowercased()
            .split { !$0.isLetter }
            .map(String.init)
            .filter { $0.count >= 4 && !Self.stop.contains($0) }
    }

    private func matches(_ query: String, _ word: String) -> Bool {
        if query == word || word.hasPrefix(query) || query.hasPrefix(word) { return true }
        let length = min(5, query.count, word.count)
        guard length >= 4 else { return false }
        return query.prefix(length) == word.prefix(length)
    }

    private func statementPool(from chunks: [String]) -> [String] {
        var sentences: [String] = []
        let separators = CharacterSet(charactersIn: ".!?;\n")
        for chunk in chunks {
            for part in chunk.components(separatedBy: separators) {
                let trimmed = part.trimmingCharacters(in: .whitespacesAndNewlines)
                if trimmed.count >= 25 { sentences.append(clip(trimmed, 160)) }
            }
        }
        if sentences.isEmpty {
            for chunk in chunks {
                let trimmed = chunk.trimmingCharacters(in: .whitespacesAndNewlines)
                if trimmed.count >= 25 { sentences.append(clip(trimmed, 160)) }
            }
        }
        var seen = Set<String>()
        return sentences.filter { seen.insert($0).inserted }
    }

    private func clip(_ text: String, _ limit: Int) -> String {
        guard text.count > limit else { return text }
        let head = String(text.prefix(limit))
        guard let space = head.lastIndex(of: " ") else { return head }
        return String(head[..<space])
    }

    private static let stop: Set<String> = [
        "это", "что", "как", "для", "или", "про", "при", "над", "под", "все", "всё",
        "меня", "тебя", "него", "неё", "если", "только", "просто", "когда", "можно",
        "нужно", "есть", "был", "была", "были", "быть", "скажи", "расскажи", "объясни",
        "пожалуйста", "такое", "такой", "такая", "какие", "какой", "какая"
    ]

    private static let stems = [
        "Какая формулировка действительно есть в документе?",
        "Что NERD вычитал, а не выдумал?",
        "Какое утверждение следует из текста?",
        "Что в PDF сказано ближе всего к правде?"
    ]

    private static let stock = [
        "Этого в документе нет, я проверял.",
        "Красиво звучит, но автор такого не писал.",
        "Так бы сказал NERD, если бы фантазировал.",
        "Совершенно другая история, не из этого файла."
    ]

    private static let noDocument = [
        "Связи нет, модели нет, документа нет. Зато есть я — и честное «не знаю».",
        "Лёгкий режим: остроумие на месте, энциклопедия в отпуске. Загляни в настройки.",
        "Могу пошутить, что ответ где-то рядом. Но его нет. Подключи API или скачай Qwen3.",
        "Сейчас я карманный собеседник без библиотеки. Спроси проще или дай мне мозг в настройках."
    ]

    private static let notInDocument = [
        "В прикреплённом тексте этого нет. Я не стану выдумывать и делать вид, что читал между строк.",
        "Пролистал фрагменты — такой мысли там не лежит. Либо её нет, либо PDF умеет молчать.",
        "Документ на этот вопрос пожимает плечами. Я тоже. Честность сегодня в моде."
    ]
}
