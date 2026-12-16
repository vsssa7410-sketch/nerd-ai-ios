import Foundation
import PDFKit

enum PDFService {
    static func chunks(from url: URL, size: Int = 900) -> [String]? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return chunks(from: data, size: size)
    }

    static func chunks(from data: Data, size: Int = 900) -> [String]? {
        guard let document = PDFDocument(data: data), document.pageCount > 0 else { return nil }
        var pages: [String] = []
        for index in 0..<document.pageCount {
            guard let page = document.page(at: index)?.string else { continue }
            let normalized = normalize(page)
            if !normalized.isEmpty { pages.append(normalized) }
        }
        let text = pages.joined(separator: "\n\n")
        let pieces = split(text, size: size)
        return pieces.isEmpty ? nil : pieces
    }

    static func split(_ text: String, size: Int) -> [String] {
        let limit = max(40, size)
        let words = text.split { $0.isWhitespace }.map(String.init)
        guard !words.isEmpty else { return [] }
        var chunks: [String] = []
        var current = ""
        for word in words {
            if current.isEmpty {
                current = word
                continue
            }
            if current.count + 1 + word.count > limit {
                chunks.append(current)
                current = word
            } else {
                current += " " + word
            }
        }
        if !current.isEmpty { chunks.append(current) }
        return chunks
    }

    private static func normalize(_ text: String) -> String {
        text.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }
}
