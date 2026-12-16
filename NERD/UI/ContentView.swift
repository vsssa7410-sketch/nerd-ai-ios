import Observation
import SwiftUI

struct ContentView: View {
    @Environment(AppState.self) private var app
    @State private var showSettings = false
    @State private var showExam = false
    @FocusState private var composerFocused: Bool

    var body: some View {
        ZStack {
            NerdTheme.background.ignoresSafeArea()
            VStack(spacing: 0) {
                header
                RobotView(state: app.robotState)
                    .frame(height: robotHeight)
                    .animation(.easeInOut(duration: 0.25), value: composerFocused)
                    .animation(.easeInOut(duration: 0.25), value: app.robotState)
                status
                if let banner = app.banner {
                    Button {
                        app.banner = nil
                    } label: {
                        Text(banner)
                            .font(.footnote)
                            .foregroundStyle(Color(white: 0.78))
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity)
                    }
                    .padding(.horizontal, 28)
                    .padding(.bottom, 6)
                }
                chat
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            InputDock(showExam: $showExam, focused: $composerFocused)
        }
        .sheet(isPresented: $showSettings) {
            SettingsView()
        }
        .sheet(isPresented: $showExam) {
            ExamView()
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text("NERD AI")
                    .font(.system(size: 22, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
                HStack(spacing: 6) {
                    Text("01")
                        .foregroundStyle(NerdTheme.tertiary)
                    Circle()
                        .fill(modeColor)
                        .frame(width: 6, height: 6)
                    Text(app.router.mode.rawValue)
                        .foregroundStyle(NerdTheme.secondary)
                        .lineLimit(1)
                }
                .font(.system(size: 13, weight: .medium, design: .rounded))
            }
            Spacer(minLength: 8)
            Button {
                showSettings = true
            } label: {
                Image(systemName: "gearshape")
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel("Настройки")
        }
        .padding(.horizontal, 20)
        .padding(.top, 4)
    }

    private var status: some View {
        Text(statusLine)
            .font(.system(size: 13, weight: .medium, design: .rounded))
            .foregroundStyle(NerdTheme.secondary)
            .lineLimit(1)
            .frame(height: 18)
            .padding(.bottom, 4)
    }

    private var chat: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 10) {
                    if app.turns.isEmpty && app.robotState != .thinking {
                        Text("Спроси вслух или напиши.\nPDF цепляется плюсом.")
                            .font(.callout)
                            .foregroundStyle(NerdTheme.tertiary)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity)
                            .padding(.top, 28)
                    }
                    ForEach(app.turns) { turn in
                        MessageBubble(turn: turn)
                            .id(turn.id)
                    }
                    if app.robotState == .thinking {
                        thinkingBubble
                            .id("thinking")
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 12)
            }
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: app.turns.count) { _, _ in
                scrollToEnd(proxy)
            }
            .onChange(of: app.robotState) { _, _ in
                scrollToEnd(proxy)
            }
            .onChange(of: composerFocused) { _, focused in
                if focused { scrollToEnd(proxy) }
            }
            .onAppear { scrollToEnd(proxy) }
        }
    }

    private var thinkingBubble: some View {
        HStack {
            Text("…")
                .font(.body.weight(.semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(NerdTheme.bubbleBot, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            Spacer(minLength: 48)
        }
        .accessibilityLabel("NERD думает")
    }

    private var robotHeight: CGFloat {
        switch app.robotState {
        case .listening, .speaking:
            240
        case .idle, .thinking:
            composerFocused ? 148 : 240
        }
    }

    private var statusLine: String {
        let activity: String
        switch app.robotState {
        case .idle: activity = "на связи"
        case .listening: activity = "слушаю"
        case .thinking: activity = "думаю"
        case .speaking: activity = "говорю"
        }
        if let name = app.pdfName {
            return "\(name)  ·  \(activity)"
        }
        return activity
    }

    private var modeColor: Color {
        switch app.router.mode {
        case .online: NerdTheme.accent
        case .model: Color(red: 0.55, green: 0.78, blue: 0.64)
        case .fallback: Color(white: 0.45)
        }
    }

    private func scrollToEnd(_ proxy: ScrollViewProxy) {
        withAnimation(.easeOut(duration: 0.2)) {
            if app.robotState == .thinking {
                proxy.scrollTo("thinking", anchor: .bottom)
            } else if let id = app.turns.last?.id {
                proxy.scrollTo(id, anchor: .bottom)
            }
        }
    }
}

#Preview {
    ContentView()
        .environment(AppState())
        .preferredColorScheme(.dark)
}
