import SwiftUI

struct WhiteboardView: View {
    var stage: BoardStage
    var progress: Double

    var body: some View {
        Canvas { context, size in
            let w = size.width
            let h = size.height
            let tooth = toothPath(in: CGRect(x: w * 0.28, y: h * 0.08, width: w * 0.44, height: h * 0.78))
            let outline = min(1, progressFor(.outline))
            context.stroke(
                tooth.trimmedPath(from: 0, to: outline),
                with: .color(Color(red: 0.75, green: 0.86, blue: 1)),
                lineWidth: 3
            )

            if progressFor(.caries) > 0.05 {
                var hole = Path()
                hole.addEllipse(in: CGRect(x: w * 0.40, y: h * 0.16, width: w * 0.16, height: h * 0.10))
                context.fill(hole, with: .color(Color(red: 0.35, green: 0.22, blue: 0.12).opacity(progressFor(.caries))))
            }

            if progressFor(.pulp) > 0.05 {
                var chamber = Path()
                chamber.addRoundedRect(
                    in: CGRect(x: w * 0.44, y: h * 0.30, width: w * 0.12, height: h * 0.22),
                    cornerSize: CGSize(width: 8, height: 8)
                )
                chamber.addRect(CGRect(x: w * 0.47, y: h * 0.50, width: w * 0.025, height: h * 0.24))
                chamber.addRect(CGRect(x: w * 0.515, y: h * 0.50, width: w * 0.025, height: h * 0.22))
                context.fill(chamber, with: .color(NerdTheme.accent.opacity(0.35 + 0.5 * progressFor(.pulp))))
            }

            if progressFor(.pressure) > 0.2 {
                let alpha = progressFor(.pressure)
                arrow(context, from: CGPoint(x: w * 0.62, y: h * 0.36), to: CGPoint(x: w * 0.78, y: h * 0.28), alpha: alpha)
                arrow(context, from: CGPoint(x: w * 0.38, y: h * 0.40), to: CGPoint(x: w * 0.22, y: h * 0.34), alpha: alpha)
            }
        }
        .background(Color(white: 0.07))
        .overlay(alignment: .bottomLeading) {
            if stage == .classes {
                VStack(alignment: .leading, spacing: 4) {
                    label("Острый: очаговый · диффузный", threshold: 0.15)
                    label("Хронический: фиброзный · гангренозный · гипертрофический", threshold: 0.45)
                    label("Обострение хронического", threshold: 0.75)
                }
                .padding(10)
            }
        }
        .overlay(alignment: .topLeading) {
            Text("Схема, не анатомический атлас")
                .font(.caption2)
                .foregroundStyle(NerdTheme.secondary)
                .padding(8)
        }
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private func progressFor(_ needed: BoardStage) -> Double {
        let order: [BoardStage] = [.outline, .caries, .pulp, .pressure, .classes]
        guard let current = order.firstIndex(of: stage), let need = order.firstIndex(of: needed) else { return 0 }
        if current > need { return 1 }
        if current == need { return progress }
        return 0
    }

    private func label(_ text: String, threshold: Double) -> some View {
        Text(text)
            .font(.caption.weight(.semibold))
            .foregroundStyle(.white)
            .opacity(progress > threshold ? 1 : 0.15)
    }

    private func toothPath(in rect: CGRect) -> Path {
        var path = Path()
        let crown = CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: rect.height * 0.42)
        path.addRoundedRect(in: crown, cornerSize: CGSize(width: 18, height: 18))
        path.move(to: CGPoint(x: rect.midX - rect.width * 0.18, y: crown.maxY))
        path.addLine(to: CGPoint(x: rect.midX - rect.width * 0.22, y: rect.maxY))
        path.move(to: CGPoint(x: rect.midX + rect.width * 0.12, y: crown.maxY))
        path.addLine(to: CGPoint(x: rect.midX + rect.width * 0.16, y: rect.maxY - 8))
        return path
    }

    private func arrow(_ context: GraphicsContext, from: CGPoint, to: CGPoint, alpha: Double) {
        var path = Path()
        path.move(to: from)
        path.addLine(to: to)
        context.stroke(path, with: .color(.white.opacity(alpha)), lineWidth: 2)
    }
}
