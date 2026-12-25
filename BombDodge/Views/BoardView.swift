import SwiftUI

/// 게임판. 프레임마다 엔진 상태를 읽어 Canvas에 그린다.
struct BoardView: View {
    let model: GameModel

    var body: some View {
        TimelineView(.animation) { timeline in
            Canvas { context, size in
                // timeline.date를 읽어야 프레임마다 다시 그린다.
                _ = timeline.date
                BoardPainter(game: model.game, facing: model.facing, size: size).draw(in: &context)
            }
        }
        .aspectRatio(CGFloat(Board.cols) / CGFloat(Board.rows), contentMode: .fit)
        .accessibilityHidden(true)
    }
}

private struct BoardPainter {
    let game: Game
    let facing: Vec
    let size: CGSize

    private var side: CGFloat { size.width / CGFloat(Board.cols) }

    private func rect(_ cell: Cell, inset: CGFloat) -> CGRect {
        CGRect(x: CGFloat(cell.col) * side, y: CGFloat(cell.row) * side, width: side, height: side)
            .insetBy(dx: inset, dy: inset)
    }

    func draw(in context: inout GraphicsContext) {
        let gap = side * 0.04
        let corner = side * 0.16

        // 바닥
        for cell in Board.all {
            let color = (cell.col + cell.row) % 2 == 0 ? Theme.cell : Theme.cellAlt
            context.fill(Path(roundedRect: rect(cell, inset: gap), cornerRadius: corner), with: .color(color))
        }

        // 경고: 칸이 점점 진해지고, 테두리가 가운데로 조여 들면 터진다 (색을 못 봐도 남은 시간을 알 수 있게).
        for blast in game.blasts.sorted(by: { $0.explodeAt > $1.explodeAt }) {
            let progress = blast.progress(at: game.time)
            let p = CGFloat(progress)
            let color = progress > 0.7 ? Theme.danger : Theme.warn
            for cell in blast.cells {
                context.fill(Path(roundedRect: rect(cell, inset: gap), cornerRadius: corner),
                             with: .color(color.opacity(0.16 + 0.5 * progress)))
                let inset = gap + (side * 0.5 - gap - side * 0.07) * p
                context.stroke(Path(roundedRect: rect(cell, inset: inset), cornerRadius: corner * (1 - p * 0.6)),
                               with: .color(color.opacity(0.95)), lineWidth: max(1.5, side * 0.055))
            }
        }

        // 폭발: 흰 섬광이 주황으로 식으며 퍼진다.
        for explosion in game.explosions {
            let age = min(1, max(0, (game.time - explosion.at) / 0.45))
            let a = CGFloat(age)
            for cell in explosion.cells {
                context.fill(Path(roundedRect: rect(cell, inset: gap * (1 - a)), cornerRadius: corner),
                             with: .color(Theme.danger.opacity(0.55 * (1 - age))))
                let radius = side * (0.18 + 0.36 * a)
                let center = CGPoint(x: (CGFloat(cell.col) + 0.5) * side, y: (CGFloat(cell.row) + 0.5) * side)
                let burst = Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
                context.fill(burst, with: .color((age < 0.3 ? Color.white : Theme.warn).opacity(0.9 * (1 - age))))
            }
        }

        drawPlayer(in: &context)
    }

    private func drawPlayer(in context: inout GraphicsContext) {
        let center = CGPoint(x: CGFloat(game.position.x) * side, y: CGFloat(game.position.y) * side)
        let radius = side * CGFloat(Game.playerRadius) * 1.15

        // 맞은 뒤 무적인 동안 깜빡인다.
        var alpha = 1.0
        if game.isInvulnerable, Int(game.time * 10) % 2 == 0 { alpha = 0.35 }
        if game.isOver { alpha = 0.35 }

        let shadow = CGRect(x: center.x - radius * 0.9, y: center.y + radius * 0.55, width: radius * 1.8, height: radius * 0.6)
        context.fill(Path(ellipseIn: shadow), with: .color(.black.opacity(0.3 * alpha)))

        let body = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
        context.fill(Path(ellipseIn: body), with: .color(Theme.player.opacity(alpha)))
        context.stroke(Path(ellipseIn: body), with: .color(Color.white.opacity(0.9 * alpha)), lineWidth: max(1.5, side * 0.045))

        // 눈은 가는 쪽을 본다.
        let look = facing.clamped
        let lookX = CGFloat(look.x), lookY = CGFloat(look.y)
        let eye = radius * 0.2
        let offsets: [CGFloat] = [-0.36, 0.36]
        for offset in offsets {
            let x = center.x + radius * offset + radius * 0.3 * lookX
            let y = center.y - radius * 0.08 + radius * 0.3 * lookY
            context.fill(Path(ellipseIn: CGRect(x: x - eye, y: y - eye, width: eye * 2, height: eye * 2)),
                         with: .color(Theme.background.opacity(alpha)))
        }
    }
}
