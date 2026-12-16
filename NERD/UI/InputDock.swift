import Observation
import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct InputDock: View {
    @Environment(AppState.self) private var app
    @Binding var showExam: Bool
    var focused: FocusState<Bool>.Binding

    @State private var text = ""
    @State private var importing = false

    private var canSend: Bool {
        !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !app.isBusy && !app.stt.isListening
    }

    var body: some View {
        HStack(alignment: .bottom, spacing: 8) {
            Menu {
                Button("Режим экзамена", systemImage: "graduationcap") {
                    showExam = true
                }
            } label: {
                dockIcon("plus", filled: false, active: false)
            } primaryAction: {
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                importing = true
            }
            .accessibilityLabel("Прикрепить PDF")
            .accessibilityHint("Удерживайте, чтобы открыть режим экзамена")

            Button {
                UIImpactFeedbackGenerator(style: .soft).impactOccurred()
                app.startVoice()
            } label: {
                dockIcon(app.conversation ? "waveform" : "mic.fill", filled: true, active: app.conversation)
            }
            .accessibilityLabel(app.conversation ? "Закончить разговор" : "Говорить")

            TextField("Спроси NERD", text: $text, axis: .vertical)
                .lineLimit(1...4)
                .focused(focused)
                .submitLabel(.send)
                .textFieldStyle(.plain)
                .foregroundStyle(.white)
                .padding(.horizontal, 4)
                .padding(.vertical, 8)
                .disabled(app.stt.isListening)
                .onSubmit(submit)

            Button(action: submit) {
                Image(systemName: "arrow.up")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 36, height: 36)
                    .background(canSend ? NerdTheme.accent : Color(white: 0.22), in: Circle())
            }
            .disabled(!canSend)
            .accessibilityLabel("Отправить")
        }
        .padding(.leading, 8)
        .padding(.trailing, 8)
        .padding(.vertical, 8)
        .background(NerdTheme.elevated, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        .padding(.horizontal, 12)
        .padding(.top, 6)
        .padding(.bottom, 8)
        .background(NerdTheme.background)
        .fileImporter(isPresented: $importing, allowedContentTypes: [.pdf]) { result in
            guard case .success(let url) = result else { return }
            app.importPDF(url)
        }
        .onChange(of: app.stt.transcript) { _, value in
            if app.stt.isListening { text = value }
        }
        .onChange(of: app.stt.isListening) { _, listening in
            if !listening { text = "" }
        }
    }

    private func submit() {
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty, !app.isBusy else { return }
        text = ""
        focused.wrappedValue = false
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        app.send(value)
    }

    private func dockIcon(_ name: String, filled: Bool, active: Bool) -> some View {
        Image(systemName: name)
            .font(.system(size: 16, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: 36, height: 36)
            .background(active ? Color.red.opacity(0.88) : Color(white: filled ? 0.2 : 0.16), in: Circle())
    }
}
