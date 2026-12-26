import SwiftUI

/// 화면에 눕혀 그린 길의 치수. 출발점이 왼쪽, 골인 지점이 오른쪽이고 방의 너비(7칸)가 세로로 놓인다.
private struct BoardLayout {
    /// 가로에 보이는 칸 수
    static let span = 7.5

    let size: CGSize
    let rows: Int
    let cameraLeft: Double

    var side: CGFloat { min(size.width / CGFloat(BoardLayout.span), size.height / CGFloat(Board.cols + 1)) }
    var visibleSpan: Double { Double(size.width / side) }
    /// 길의 윗변 (세로 가운데에 둔다)
    var top: CGFloat { (size.height - side * CGFloat(Board.cols)) / 2 }

    func origin(_ cell: Cell) -> CGPoint {
        CGPoint(x: CGFloat(Double(rows - 1 - cell.row) - cameraLeft) * side, y: top + CGFloat(cell.col) * side)
    }

    func center(_ cell: Cell) -> CGPoint {
        let o = origin(cell)
        return CGPoint(x: o.x + side / 2, y: o.y + side / 2)
    }

    func point(_ position: Vec) -> CGPoint {
        CGPoint(x: CGFloat(Double(rows) - position.y - cameraLeft) * side, y: top + CGFloat(position.x) * side)
    }

    /// 화면의 점 아래에 있는 칸 (길 밖일 수 있다)
    func cell(at point: CGPoint) -> Cell {
        let along = Int((cameraLeft + Double(point.x / side)).rounded(.down))
        return Cell(Int(((point.y - top) / side).rounded(.down)), rows - 1 - along)
    }
}

/// 게임판. 길의 일부를 가로로 보여 주고, 프레임마다 엔진 상태를 읽어 Canvas에 그린다.
/// 칸을 누르거나 누른 채 끌면 그 칸으로 걸어간다.
struct BoardView: View {
    let model: GameModel

    private func layout(_ size: CGSize) -> BoardLayout {
        BoardLayout(size: size, rows: model.game.course.rows, cameraLeft: model.cameraLeft)
    }

    var body: some View {
        GeometryReader { proxy in
            TimelineView(.animation) { timeline in
                Canvas { context, size in
                    // timeline.date를 읽어야 프레임마다 다시 그린다.
                    _ = timeline.date
                    let layout = layout(size)
                    model.visibleSpan = layout.visibleSpan
                    BoardPainter(game: model.game, layout: layout).draw(in: &context)
                }
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        model.go(to: layout(proxy.size).cell(at: value.location))
                    }
            )
        }
        .accessibilityElement()
        .accessibilityIdentifier("board")
    }
}

private struct BoardPainter {
    let game: Game
    let layout: BoardLayout

    private var size: CGSize { layout.size }
    private var side: CGFloat { layout.side }
    private var world: World { World.of(stage: game.course.stage) }

    private func origin(_ cell: Cell) -> CGPoint { layout.origin(cell) }
    private func center(_ cell: Cell) -> CGPoint { layout.center(cell) }

    private func isVisible(_ cell: Cell) -> Bool {
        let x = origin(cell).x
        return x > -side * 1.5 && x < size.width + side * 0.5
    }

    private func square(at center: CGPoint, _ length: CGFloat) -> CGRect {
        CGRect(x: center.x - length / 2, y: center.y - length / 2, width: length, height: length)
    }

    func draw(in context: inout GraphicsContext) {
        let course = game.course
        context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(world.background))

        // 화면에 걸친 줄만 그린다.
        let leftmost = Int(layout.cameraLeft.rounded(.down)) - 1
        let rightmost = Int((layout.cameraLeft + layout.visibleSpan).rounded(.up))
        let rows = (0..<course.rows).filter { row in
            let along = course.rows - 1 - row
            return along >= leftmost && along <= rightmost
        }
        var cells: [Cell] = []
        for row in rows {
            for col in 0..<Board.cols where course.isWalkable(Cell(col, row)) { cells.append(Cell(col, row)) }
        }

        // 바닥: 방과 통로 둘레에 먹선, 타일마다 아랫변에 두께
        let gap = side * 0.03
        let corner = side * 0.14
        let rim = side * 0.1
        for cell in cells {
            let o = origin(cell)
            let rect = CGRect(x: o.x - rim, y: o.y - rim, width: side + rim * 2, height: side + rim * 2 + side * 0.06)
            context.fill(Path(roundedRect: rect, cornerRadius: corner + rim), with: .color(Theme.ink))
        }
        for cell in cells {
            let light = (cell.col + cell.row) % 2 == 0
            var color = course.isSafe(row: cell.row) ? (light ? world.safe.0 : world.safe.1) : (light ? world.tile.0 : world.tile.1)
            if course.isGoal(row: cell.row) { color = light ? Theme.paper : Theme.yellow }
            let o = origin(cell)
            let rect = CGRect(x: o.x + gap, y: o.y + gap, width: side - gap * 2, height: side - gap * 2)
            context.fill(Path(roundedRect: rect.offsetBy(dx: 0, dy: side * 0.05), cornerRadius: corner),
                         with: .color(world.edge))
            context.fill(Path(roundedRect: rect, cornerRadius: corner), with: .color(color))
        }

        // 골인 깃발: 오른쪽 끝
        let flagSpot = center(Cell(Board.corridor, 0))
        if flagSpot.x < size.width + side * 2 {
            let flag = context.resolve(Image("flag"))
            context.draw(flag, in: square(at: CGPoint(x: flagSpot.x + side * 0.12, y: flagSpot.y - side * 0.42), side * 1.5))
        }

        // 가는 곳 표시
        if let target = game.target {
            let ring = Path(ellipseIn: square(at: center(target), side * 0.62))
            context.stroke(ring, with: .color(Color.white.opacity(0.9)),
                           style: StrokeStyle(lineWidth: side * 0.07, lineCap: .round, dash: [side * 0.12, side * 0.14]))
        }

        drawBlasts(in: &context)
        drawPlayer(in: &context)
        drawExplosions(in: &context)
    }

    /// 폭탄: 칸이 붉어지고, 폭탄 둘레의 고리가 줄어들면 터진다 (색을 못 봐도 남은 시간을 알 수 있게).
    private func drawBlasts(in context: inout GraphicsContext) {
        let bomb = context.resolve(Image("bomb"))
        let gap = side * 0.03
        let corner = side * 0.14
        for blast in game.blasts.sorted(by: { $0.explodeAt > $1.explodeAt }) {
            let progress = CGFloat(blast.progress(at: game.time))
            let age = CGFloat(game.time - blast.warnedAt)
            // 툭 떨어지며 커지고, 터질 때가 되면 떤다.
            let pop = min(1, age / 0.14)
            let tremble = progress > 0.6 ? 1 + 0.07 * sin(age * 38) : 1
            let length = side * 0.74 * pop * tremble
            for cell in blast.cells where isVisible(cell) {
                let o = origin(cell)
                let rect = CGRect(x: o.x + gap, y: o.y + gap, width: side - gap * 2, height: side - gap * 2)
                context.fill(Path(roundedRect: rect, cornerRadius: corner),
                             with: .color(Theme.red.opacity(0.18 + 0.42 * Double(progress))))
                let c = center(cell)
                context.draw(bomb, in: square(at: CGPoint(x: c.x + side * 0.03, y: c.y - side * 0.02), length))
                var arc = Path()
                arc.addArc(center: c, radius: side * 0.41, startAngle: .degrees(-90),
                           endAngle: .degrees(-90 + 360 * Double(1 - progress)), clockwise: false)
                context.stroke(arc, with: .color(Color.white.opacity(0.95)),
                               style: StrokeStyle(lineWidth: side * 0.075, lineCap: .round))
            }
        }
    }

    private func drawExplosions(in context: inout GraphicsContext) {
        let boom = context.resolve(Image("boom"))
        for explosion in game.explosions {
            let age = CGFloat(min(1, max(0, (game.time - explosion.at) / 0.45)))
            var layer = context
            layer.opacity = Double(1 - age * age)
            for cell in explosion.cells where isVisible(cell) {
                layer.draw(boom, in: square(at: center(cell), side * (0.7 + 0.65 * age)))
            }
        }
    }

    private func drawPlayer(in context: inout GraphicsContext) {
        let player = context.resolve(Image("player"))
        let spot = layout.point(game.position)
        let x = spot.x
        let y = spot.y

        // 맞은 뒤 무적인 동안 깜빡인다.
        var alpha = 1.0
        if game.isInvulnerable, Int(game.time * 10) % 2 == 0 { alpha = 0.35 }

        // 걸을 때 통통 튄다.
        let hop = game.isMoving ? abs(sin(CGFloat(game.time) * 14)) : 0
        let shadow = CGRect(x: x - side * 0.3, y: y + side * 0.24, width: side * 0.6, height: side * 0.2)
        context.fill(Path(ellipseIn: shadow), with: .color(Theme.ink.opacity(0.25 * alpha)))

        var layer = context
        layer.opacity = alpha
        let width = side * (0.92 - 0.05 * hop)
        let height = side * (0.92 + 0.05 * hop)
        layer.draw(player, in: CGRect(x: x - width / 2, y: y - height * 0.58 - side * 0.1 * hop, width: width, height: height))
    }
}

/// 길을 얼마나 왔는지 보여 주는 막대. 프레임마다 엔진을 직접 읽는다.
struct CourseProgressBar: View {
    let model: GameModel

    var body: some View {
        TimelineView(.animation) { timeline in
            Canvas { context, size in
                _ = timeline.date
                let progress = CGFloat(model.game.course.progress(y: model.game.position.y))
                let track = CGRect(x: 0, y: size.height / 2 - 5, width: size.width, height: 10)
                context.fill(Path(roundedRect: track, cornerRadius: 5), with: .color(Theme.ink.opacity(0.2)))
                let done = CGRect(x: 0, y: track.minY, width: max(10, size.width * progress), height: 10)
                context.fill(Path(roundedRect: done, cornerRadius: 5), with: .color(Theme.yellow))
                context.stroke(Path(roundedRect: track, cornerRadius: 5), with: .color(Theme.ink), lineWidth: 2)
                // 구간 사이 안전지대마다 눈금
                let course = model.game.course
                for zone in course.zones.dropFirst() {
                    let at = CGFloat(course.progress(y: Double(zone.bottom) + 1.5)) * size.width
                    context.fill(Path(ellipseIn: CGRect(x: at - 3, y: size.height / 2 - 3, width: 6, height: 6)),
                                 with: .color(Theme.ink))
                }
            }
        }
        .frame(height: 16)
        .accessibilityHidden(true)
    }
}
