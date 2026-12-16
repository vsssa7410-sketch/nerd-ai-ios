import SwiftUI

struct LiveLessonView: View {
    @Environment(AppState.self) private var app
    @State private var sceneIndex = 0
    @State private var progress = 0.0
    @State private var playing = false
    @State private var phase: LessonPhase = .teach
    @State private var checkIndex = 0
    @State private var correct = 0
    @State private var reaction = ""
    @State private var interruptText = ""
    @State private var savedDone: (() -> Void)?
    @State private var savedProgress: ((Double) -> Void)?
    @State private var baseProgress = 0.0

    private var scene: LessonScene { PulpitisLesson.scenes[sceneIndex] }

    var body: some View {
        VStack(spacing: 12) {
            Text(PulpitisLesson.disclaimer)
                .font(.caption2)
                .foregroundStyle(NerdTheme.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)

            WhiteboardView(stage: scene.stage, progress: phase == .teach ? progress : 1)
                .frame(height: 230)

            HStack {
                Text(phase == .teach ? scene.title : "Проверка")
                    .font(.headline)
                Spacer()
                Text("\(sceneIndex + 1)/\(PulpitisLesson.scenes.count)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(NerdTheme.secondary)
            }

            if phase == .teach {
                Text(scene.narration)
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.9))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .lineLimit(4)
                controls
                interruptField
            } else if phase == .check, checkIndex < PulpitisLesson.checks.count {
                checkBlock
            } else {
                summary
            }
        }
        .padding(16)
        .background(NerdTheme.background)
        .navigationTitle("Живой урок")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear(perform: attachSpeaker)
        .onDisappear(perform: detachSpeaker)
    }

    private var controls: some View {
        HStack(spacing: 10) {
            Button(playing ? "Пауза" : (progress > 0.05 ? "Продолжить" : "Начать")) {
                if playing { pause() } else { playCurrent() }
            }
            .buttonStyle(.borderedProminent)
            .tint(NerdTheme.accent)

            Button("Сначала сцену") { restartScene() }
                .buttonStyle(.bordered)

            Button("Стоп") { stopAll() }
                .buttonStyle(.bordered)
        }
    }

    private var interruptField: some View {
        HStack {
            TextField("Перебить урок вопросом", text: $interruptText)
                .textFieldStyle(.roundedBorder)
            Button("Спросить") { askInterrupt() }
                .disabled(interruptText.trimmingCharacters(in: .whitespaces).isEmpty)
        }
    }

    private var checkBlock: some View {
        let item = PulpitisLesson.checks[checkIndex]
        return VStack(alignment: .leading, spacing: 8) {
            Text(item.prompt).font(.body.weight(.semibold))
            ForEach(item.options.indices, id: \.self) { index in
                Button(item.options[index]) { grade(item, index: index) }
                    .buttonStyle(.bordered)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            if !reaction.isEmpty {
                Text(reaction).font(.footnote)
                Button(checkIndex + 1 < PulpitisLesson.checks.count ? "Следующий вопрос" : "Итог") {
                    reaction = ""
                    if checkIndex + 1 < PulpitisLesson.checks.count {
                        checkIndex += 1
                    } else {
                        phase = .done
                        LessonStore.save(correct: correct, total: PulpitisLesson.checks.count)
                        app.robotState = .speaking
                        _ = app.tts.speak("Проверка закрыта. Верных ответов \(correct) из \(PulpitisLesson.checks.count).", maxCharacters: 400)
                    }
                }
            }
        }
    }

    private var summary: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Итог урока").font(.headline)
            Text("Пульпит — воспаление пульпы внутри зуба. Основной путь — кариес через дентинные канальцы. Боль сильная, потому что экссудату некуда деться в жёсткой камере. Острый пульпит: очаговый и диффузный. Хронический: фиброзный, гангренозный, гипертрофический, плюс обострение.")
                .font(.footnote)
            Text("Верных: \(correct) из \(PulpitisLesson.checks.count). Балл посчитан по факту, не по остроте шутки.")
                .font(.footnote.weight(.semibold))
        }
    }

    private func attachSpeaker() {
        savedDone = app.tts.onDone
        savedProgress = app.tts.onProgress
        app.tts.onProgress = { value in
            progress = baseProgress + (1 - baseProgress) * value
        }
        app.tts.onDone = {
            playing = false
            app.robotState = .idle
            if phase == .teach {
                advance()
            }
        }
    }

    private func detachSpeaker() {
        app.tts.onDone = nil
        app.tts.onProgress = nil
        app.tts.stop()
        app.tts.onDone = savedDone
        app.tts.onProgress = savedProgress
        app.robotState = .idle
    }

    private func playCurrent() {
        phase = .teach
        playing = true
        let text: String
        if progress > 0.08 && progress < 0.98 {
            baseProgress = progress
            text = Self.remaining(scene.narration, progress: progress)
        } else {
            baseProgress = 0
            progress = 0
            text = scene.narration
        }
        app.robotState = .speaking
        let started = app.tts.speak(text, maxCharacters: 1600)
        if !started {
            playing = false
            app.robotState = .idle
        }
    }

    private func pause() {
        playing = false
        app.tts.stop()
        app.robotState = .idle
    }

    private func restartScene() {
        app.tts.stop()
        progress = 0
        baseProgress = 0
        playCurrent()
    }

    private func stopAll() {
        app.tts.stop()
        playing = false
        progress = 0
        baseProgress = 0
        sceneIndex = 0
        app.robotState = .idle
    }

    private static func remaining(_ text: String, progress: Double) -> String {
        let units = Array(text.utf16)
        let cut = min(units.count - 1, max(0, Int(Double(units.count) * progress)))
        let tail = String(decoding: units.dropFirst(cut), as: UTF16.self)
        return tail.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func advance() {
        guard phase == .teach else { return }
        if sceneIndex + 1 < PulpitisLesson.scenes.count {
            sceneIndex += 1
            progress = 0
            playCurrent()
        } else {
            phase = .check
            app.robotState = .idle
        }
    }

    private func askInterrupt() {
        let question = interruptText.trimmingCharacters(in: .whitespacesAndNewlines)
        interruptText = ""
        pause()
        app.robotState = .thinking
        if let local = PulpitisLesson.groundedAnswer(for: question) {
            reaction = local
            speakAside(local)
            return
        }
        let guardrail = app.personality.prompt + "\nОтвечай только в рамках урока о пульпите. Если факта в уроке нет, так и скажи. Не добавляй лечение и не выдумывай источник."
        Task {
            let reply = await app.router.answer(history: [], user: question, chunks: [lessonContext], system: guardrail)
            reaction = reply
            speakAside(reply)
        }
    }

    private func speakAside(_ text: String) {
        app.robotState = .speaking
        app.tts.onDone = {
            app.robotState = .idle
            attachSpeaker()
            playing = false
        }
        _ = app.tts.speak(text, maxCharacters: 700)
    }

    private var lessonContext: String {
        PulpitisLesson.scenes.map(\.narration).joined(separator: " ")
    }

    private func grade(_ item: LessonCheck, index: Int) {
        if index == item.correctIndex {
            correct += 1
            reaction = app.personality.praise() + " " + item.fact
            app.robotState = .speaking
        } else {
            reaction = app.personality.jab() + " " + item.fact
            app.robotState = .speaking
        }
        _ = app.tts.speak(reaction, maxCharacters: 700)
    }
}

private enum LessonPhase {
    case teach
    case check
    case done
}
