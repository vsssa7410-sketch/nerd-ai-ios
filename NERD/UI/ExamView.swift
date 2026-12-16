import Observation
import SwiftUI

struct ExamView: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss

    @State private var questions: [ExamQuestion] = []
    @State private var index = 0
    @State private var score = 0
    @State private var picked: Int?
    @State private var phase: Phase = .loading
    @State private var generation = 0

    private enum Phase {
        case loading, needDocument, question, verdict, failed
    }

    var body: some View {
        NavigationStack {
            ZStack {
                NerdTheme.background.ignoresSafeArea()
                content
                    .padding(.horizontal, 20)
            }
            .navigationTitle("Экзамен")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Закрыть") { dismiss() }
                }
            }
        }
        .presentationBackground(NerdTheme.background)
        .presentationDragIndicator(.visible)
        .task(id: generation) { await reload() }
    }

    @ViewBuilder
    private var content: some View {
        switch phase {
        case .loading:
            VStack(spacing: 14) {
                ProgressView()
                    .tint(.white)
                Text("Сочиняю вопросы по документу…")
                    .font(.callout)
                    .foregroundStyle(NerdTheme.secondary)
            }
        case .needDocument:
            notice(
                title: "Сначала нужен PDF",
                text: "Прикрепи файл плюсом внизу чата. Без текста я могу только остроумно развести руками."
            )
        case .failed:
            VStack(spacing: 16) {
                notice(
                    title: "Не собрал билет",
                    text: "В документе мало текста, или модель сегодня молчит. Лёгкий режим тоже ничего не нашёл."
                )
                Button("Попробовать ещё раз") { generation += 1 }
                    .buttonStyle(.borderedProminent)
            }
        case .verdict:
            verdict
        case .question:
            if questions.indices.contains(index) {
                questionCard(questions[index])
            }
        }
    }

    private func questionCard(_ question: ExamQuestion) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Вопрос \(index + 1) из \(questions.count)")
                .font(.system(size: 13, weight: .medium, design: .rounded))
                .foregroundStyle(NerdTheme.secondary)
            Text(question.question)
                .font(.title3.weight(.semibold))
                .foregroundStyle(.white)
                .fixedSize(horizontal: false, vertical: true)
            VStack(spacing: 8) {
                ForEach(Array(question.options.enumerated()), id: \.offset) { option, title in
                    optionButton(question: question, option: option, title: title)
                }
            }
            if picked != nil, !question.explanation.isEmpty {
                Text(question.explanation)
                    .font(.callout)
                    .foregroundStyle(NerdTheme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if picked != nil {
                Button(index + 1 < questions.count ? "Дальше" : "Результат") {
                    if index + 1 < questions.count {
                        index += 1
                        picked = nil
                    } else {
                        phase = .verdict
                    }
                }
                .buttonStyle(.borderedProminent)
                .frame(maxWidth: .infinity, alignment: .trailing)
            }
            Spacer(minLength: 0)
        }
        .padding(.top, 8)
    }

    private func optionButton(question: ExamQuestion, option: Int, title: String) -> some View {
        let letters = ["А", "Б", "В", "Г"]
        return Button {
            guard picked == nil else { return }
            picked = option
            if option == question.correctIndex { score += 1 }
        } label: {
            HStack(alignment: .top, spacing: 10) {
                Text(letters[option])
                    .font(.subheadline.weight(.semibold))
                    .frame(width: 22, alignment: .leading)
                Text(title)
                    .font(.body)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(optionColor(question: question, option: option), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(picked != nil)
    }

    private func optionColor(question: ExamQuestion, option: Int) -> Color {
        guard let picked else { return Color(white: 0.12) }
        if option == question.correctIndex { return Color(red: 0.22, green: 0.48, blue: 0.34) }
        if option == picked { return Color(red: 0.55, green: 0.24, blue: 0.24) }
        return Color(white: 0.12)
    }

    private var verdict: some View {
        VStack(spacing: 18) {
            Spacer()
            Text("\(score) из \(questions.count)")
                .font(.system(size: 44, weight: .semibold, design: .rounded))
                .foregroundStyle(.white)
            Text(verdictText)
                .font(.title3)
                .foregroundStyle(NerdTheme.secondary)
                .multilineTextAlignment(.center)
            HStack(spacing: 12) {
                Button("Ещё раз") { generation += 1 }
                    .buttonStyle(.bordered)
                Button("Закрыть") { dismiss() }
                    .buttonStyle(.borderedProminent)
            }
            Spacer()
        }
    }

    private var verdictText: String {
        let ratio = Double(score) / Double(max(questions.count, 1))
        switch ratio {
        case 0.99...:
            return "Идеально. Я даже немного обиделся."
        case 0.75..<0.99:
            return "Крепко. NERD одобряет, хоть и скрепя сервоприводы."
        case 0.5..<0.75:
            return "Живём. Шпаргалку я вроде не видел."
        default:
            return "Документ победил. Реванш, или сделаем вид, что так и задумано?"
        }
    }

    private func notice(title: String, text: String) -> some View {
        VStack(spacing: 10) {
            Text(title)
                .font(.title3.weight(.semibold))
                .foregroundStyle(.white)
            Text(text)
                .font(.body)
                .foregroundStyle(NerdTheme.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func reload() async {
        guard !app.pdfChunks.isEmpty else {
            phase = .needDocument
            return
        }
        phase = .loading
        picked = nil
        let result = await app.makeExam(count: 4)
        guard !Task.isCancelled else { return }
        if result.isEmpty {
            phase = .failed
        } else {
            questions = result
            index = 0
            score = 0
            picked = nil
            phase = .question
        }
    }
}
