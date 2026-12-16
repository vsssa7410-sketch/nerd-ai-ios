import SwiftUI

struct MessageBubble: View {
    var turn: Turn

    private var isUser: Bool { turn.role == .user }

    var body: some View {
        HStack(alignment: .bottom, spacing: 0) {
            if isUser { Spacer(minLength: 48) }
            Text(turn.text)
                .font(.body)
                .foregroundStyle(.white)
                .textSelection(.enabled)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: 320, alignment: .leading)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(isUser ? NerdTheme.bubbleUser : NerdTheme.bubbleBot, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            if !isUser { Spacer(minLength: 48) }
        }
        .accessibilityLabel(isUser ? "Ты" : "NERD")
        .accessibilityValue(turn.text)
    }
}
