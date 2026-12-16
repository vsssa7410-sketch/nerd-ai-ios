import UIKit
import XCTest
@testable import NERD

final class BrainTests: XCTestCase {
    func testPDFChunking() throws {
        let source = String(repeating: "альфа ", count: 80)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let parts = PDFService.split(source, size: 50)
        XCTAssertGreaterThan(parts.count, 1)
        XCTAssertEqual(parts.joined(separator: " "), source)
        XCTAssertTrue(parts.allSatisfy { !$0.isEmpty && ($0.count <= 50 || !$0.contains(" ")) })

        let sentence = "Квантовая физика изучает кванты энергии и фотоны."
        let data = pdfData(String(repeating: sentence + " ", count: 30))
        let chunks = try XCTUnwrap(PDFService.chunks(from: data, size: 80))
        XCTAssertGreaterThan(chunks.count, 1)
        XCTAssertTrue(chunks.joined(separator: " ").lowercased().contains("квант"))
    }

    func testFallbackRetrieval() {
        let brain = FallbackBrain()
        let chunks = [
            "Квантовая физика изучает дискретные кванты энергии и фотоны.",
            "Борщ варят из свёклы, капусты и говядины на медленном огне."
        ]
        let answer = brain.answer(user: "Объясни квантовую физику", chunks: chunks)
        XCTAssertTrue(answer.lowercased().contains("квант"))
        XCTAssertFalse(answer.lowercased().contains("борщ"))
    }

    func testExamParsing() {
        let raw = """
        Вот вопросы:
        ```json
        [
          {"question":"Сколько будет два плюс два?","options":["3","4","5","22"],"correctIndex":1,"explanation":"Классика."},
          {"question":"Сломанный","options":["только один"],"correctIndex":0}
        ]
        ```
        """
        let parsed = ExamGen.parse(raw)
        XCTAssertEqual(parsed?.count, 1)
        XCTAssertEqual(parsed?.first?.correctIndex, 1)
        XCTAssertEqual(parsed?.first?.options[1], "4")
        XCTAssertEqual(parsed?.first?.explanation, "Классика.")

        let messy = #"[{"question":"Q","options":["a","b","c","d"],"correctIndex":2,}]"#
        let recovered = ExamGen.parse(messy)
        XCTAssertEqual(recovered?.first?.correctIndex, 2)
        XCTAssertNil(ExamGen.parse("никакого json"))
        XCTAssertTrue(ExamGen.prompt(chunks: ["текст документа"], count: 3).contains("3"))
    }

    func testPulpitisLessonFacts() {
        XCTAssertEqual(PulpitisLesson.scenes.count, 5)
        XCTAssertEqual(PulpitisLesson.checks.count, 2)
        XCTAssertEqual(PulpitisLesson.checks[0].correctIndex, 1)
        XCTAssertEqual(PulpitisLesson.checks[1].correctIndex, 1)
        let joined = PulpitisLesson.scenes.map(\.narration).joined(separator: " ").lowercased()
        XCTAssertTrue(joined.contains("пульп"))
        XCTAssertTrue(joined.contains("очаговый"))
        XCTAssertTrue(joined.contains("диффузный"))
        XCTAssertFalse(joined.contains("инсулин"))
        let periodont = PulpitisLesson.groundedAnswer(for: "Это воспаление периодонта?")
        XCTAssertTrue(periodont?.contains("периодонтит") == true)
        let distress = PulpitisLesson.groundedAnswer(for: "мне плохо, останови")
        XCTAssertTrue(distress?.contains("Без шуток") == true)
        XCTAssertEqual(PersonalityMode.sarcastic.rawValue, "sarcastic")
        XCTAssertTrue(PersonalityMode.unfiltered.prompt.contains("не по адресу человека") || PersonalityMode.unfiltered.prompt.contains("не в адрес человека"))
    }

    private func pdfData(_ text: String) -> Data {
        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 612, height: 792))
        return renderer.pdfData { context in
            context.beginPage()
            let paragraph = NSAttributedString(
                string: text,
                attributes: [.font: UIFont.systemFont(ofSize: 14)]
            )
            paragraph.draw(in: CGRect(x: 48, y: 48, width: 516, height: 700))
        }
    }
}
