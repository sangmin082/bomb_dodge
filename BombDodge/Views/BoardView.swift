import SwiftUI

/// 지도(`CourseMap`)를 화면에 놓는 치수. 카메라가 보는 지도 위의 점이 화면 한가운데에 온다.
private struct BoardLayout {
    /// 가로에 보이는 칸 수 (방의 너비 7칸이 다 들어온다)
    static let span = 7.5

    let size: CGSize
    let map: CourseMap
    let camera: Vec

    var side: CGFloat { min(size.width / CGFloat(BoardLayout.span), size.height / CGFloat(Board.cols + 1)) }

    /// 지도 위의 연속 좌표 → 화면의 점
    func screen(_ point: Vec) -> CGPoint {
        CGPoint(x: size.width / 2 + CGFloat(point.x - camera.x) * side,
                y: size.height / 2 + CGFloat(point.y - camera.y) * side)
    }

    func origin(_ spot: Spot) -> CGPoint { screen(Vec(x: Double(spot.x), y: Double(spot.y))) }
    func origin(_ cell: Cell) -> CGPoint { origin(map.spot(of: cell)) }

    func center(_ cell: Cell) -> CGPoint {
        let o = origin(cell)
        return CGPoint(x: o.x + side / 2, y: o.y + side / 2)
    }

    func point(_ position: Vec) -> CGPoint { screen(map.point(position)) }

    /// 화면의 점 아래에 있는 칸 (길 밖이면 가장 가까운 칸)
    func cell(at point: CGPoint) -> Cell? {
        map.cell(nearX: camera.x + Double((point.x - size.width / 2) / side),
                 y: camera.y + Double((point.y - size.height / 2) / side))
    }

    /// 화면에 걸친 지도 칸의 범위
    var visible: (x: ClosedRange<Int>, y: ClosedRange<Int>) {
        let halfWidth = Double(size.width / side) / 2
        let halfHeight = Double(size.height / side) / 2
        return (Int((camera.x - halfWidth).rounded(.down)) - 1...Int((camera.x + halfWidth).rounded(.up)) + 1,
                Int((camera.y - halfHeight).rounded(.down)) - 1...Int((camera.y + halfHeight).rounded(.up)) + 1)
    }
}

/// 게임판. 주인공 둘레의 지도를 보여 주고, 프레임마다 엔진 상태를 읽어 Canvas에 그린다.
/// 칸을 누르거나 누른 채 끌면 그 칸으로 걸어간다.
struct BoardView: View {
    let model: GameModel

    private func layout(_ size: CGSize) -> BoardLayout {
        BoardLayout(size: size, map: model.game.course.map, camera: model.camera)
    }

    var body: some View {
        GeometryReader { proxy in
            TimelineView(.animation) { timeline in
                Canvas { context, size in
                    // timeline.date를 읽어야 프레임마다 다시 그린다.
                    _ = timeline.date
                    BoardPainter(game: model.game, layout: layout(size)).draw(in: &context)
                }
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        if let cell = layout(proxy.size).cell(at: value.location) { model.go(to: cell) }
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
        let o = origin(cell)
        return o.x > -side * 1.5 && o.x < size.width + side * 0.5 && o.y > -side * 1.5 && o.y < size.height + side * 0.5
    }

    private func square(at center: CGPoint, _ length: CGFloat) -> CGRect {
        CGRect(x: center.x - length / 2, y: center.y - length / 2, width: length, height: length)
    }

    func draw(in context: inout GraphicsContext) {
        let course = game.course
        context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(world.background))

        // 화면에 걸친 칸만 그린다.
        let visible = layout.visible
        drawScenery(in: &context, visible: visible)

        var cells: [Cell] = []
        for y in visible.y {
            for x in visible.x {
                if let cell = course.map.cells[Spot(x: x, y: y)], course.isWalkable(cell) { cells.append(cell) }
            }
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
            // 통로와 방 안의 안전 칸은 밝은 색
            let safeSpot = course.isSafeSpot(cell)
            let calm = safeSpot || course.isSafe(row: cell.row)
            var color = calm ? (light ? world.safe.0 : world.safe.1) : (light ? world.tile.0 : world.tile.1)
            if course.isGoal(row: cell.row) { color = light ? Theme.paper : Theme.yellow }
            let o = origin(cell)
            let rect = CGRect(x: o.x + gap, y: o.y + gap, width: side - gap * 2, height: side - gap * 2)
            context.fill(Path(roundedRect: rect.offsetBy(dx: 0, dy: side * 0.05), cornerRadius: corner),
                         with: .color(world.edge))
            context.fill(Path(roundedRect: rect, cornerRadius: corner), with: .color(color))
            // 타일 윗변의 밝은 빛
            let shine = CGRect(x: rect.minX + side * 0.1, y: rect.minY + side * 0.07, width: rect.width - side * 0.2, height: side * 0.07)
            context.fill(Path(roundedRect: shine, cornerRadius: side * 0.035), with: .color(Color.white.opacity(0.22)))

            // 안전 칸에는 동그란 표시: 여기서는 터지지 않는다
            if safeSpot {
                let ring = Path(ellipseIn: square(at: center(cell), side * 0.44))
                context.stroke(ring, with: .color(Theme.ink.opacity(0.2)), lineWidth: side * 0.07)
            }

            // 통로에는 가는 방향 화살표
            if course.isSafe(row: cell.row), !course.isGoal(row: cell.row) {
                let c = center(cell)
                let heading = course.map.heading(atRow: cell.row)
                var arrow = Path()
                arrow.move(to: CGPoint(x: -side * 0.08, y: -side * 0.14))
                arrow.addLine(to: CGPoint(x: side * 0.08, y: 0))
                arrow.addLine(to: CGPoint(x: -side * 0.08, y: side * 0.14))
                let turn = CGAffineTransform(translationX: c.x, y: c.y)
                    .rotated(by: atan2(CGFloat(heading.dy), CGFloat(heading.dx)))
                context.stroke(arrow.applying(turn), with: .color(Theme.ink.opacity(0.22)),
                               style: StrokeStyle(lineWidth: side * 0.075, lineCap: .round, lineJoin: .round))
            }
        }

        // 골인 깃발: 길의 끝
        let flagSpot = center(Cell(Board.corridor, 0))
        if isVisible(Cell(Board.corridor, 0)) {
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

    /// 주인공: 서 있을 때, 걸을 때(두 장을 번갈아), 맞은 직후의 모습이 다르다.
    private func drawPlayer(in context: inout GraphicsContext) {
        let spot = layout.point(game.position)
        let x = spot.x
        let y = spot.y
        let hurt = game.isInvulnerable

        var name = "player"
        if hurt {
            name = "player_hurt"
        } else if game.isMoving {
            name = Int(game.time / 0.13) % 2 == 0 ? "player_walk1" : "player_walk2"
        }
        let sprite = context.resolve(Image(name))

        // 맞은 뒤 무적인 동안 깜빡인다.
        let alpha = hurt && Int(game.time * 10) % 2 == 0 ? 0.45 : 1.0

        // 걸을 때 통통 튄다.
        let hop = game.isMoving ? abs(sin(CGFloat(game.time) * 14)) : 0
        let shadowWidth = side * (0.6 - 0.12 * hop)
        let shadow = CGRect(x: x - shadowWidth / 2, y: y + side * 0.24, width: shadowWidth, height: side * 0.2)
        context.fill(Path(ellipseIn: shadow), with: .color(Theme.ink.opacity(0.25)))

        var layer = context
        layer.opacity = alpha
        let width = side * (1.0 - 0.05 * hop)
        let height = side * (1.0 + 0.05 * hop)
        // 걷는 그림은 오른쪽을 본다. 지도에서 왼쪽으로 갈 때는 뒤집는다.
        let heading = game.course.map.direction(game.facing, atRow: game.playerCell.row)
        let goingLeft = game.isMoving && !hurt && heading.x < -0.3
        layer.translateBy(x: x, y: y - height * 0.58 - side * 0.1 * hop)
        if goingLeft { layer.scaleBy(x: -1, y: 1) }
        layer.draw(sprite, in: CGRect(x: -width / 2, y: 0, width: width, height: height))
    }

    // MARK: - 길 밖 꾸미기

    /// 자리마다 정해진 0..<1 값 (스테이지가 같으면 늘 같은 풍경)
    private func noise(_ along: Int, _ lane: Int, _ salt: UInt64) -> Double {
        var h = UInt64(bitPattern: Int64(along &* 73_856_093 ^ lane &* 19_349_663))
        h = h &+ salt &* 0x9E37_79B9_7F4A_7C15 &+ UInt64(game.course.stage) &* 83_492_791
        h ^= h >> 33
        h = h &* 0xFF51_AFD7_ED55_8CCD
        h ^= h >> 33
        h = h &* 0xC4CE_B9FE_1A85_EC53
        h ^= h >> 33
        return Double(h % 10_000) / 10_000
    }

    /// 길 밖 빈 땅에 얼룩과 세계별 장식(덤불·선인장·나무…)을 흩어 놓는다.
    private func drawScenery(in context: inout GraphicsContext, visible: (x: ClosedRange<Int>, y: ClosedRange<Int>)) {
        let course = game.course
        let decor = context.resolve(Image("decor_\(world.index)"))
        for y in visible.y {
            for x in visible.x {
                let cell = course.map.cells[Spot(x: x, y: y)]
                if let cell, course.isWalkable(cell) { continue }
                let o = layout.origin(Spot(x: x, y: y))
                let spot = CGPoint(x: o.x + side * CGFloat(0.5 + (noise(x, y, 1) - 0.5) * 0.5),
                                   y: o.y + side * CGFloat(0.5 + (noise(x, y, 2) - 0.5) * 0.5))
                let pick = noise(x, y, 3)
                // 방 안의 벽 자리는 장식으로 촘촘히 채워 막힌 곳임을 보여 준다.
                if pick < (cell != nil ? 0.7 : 0.12) {
                    context.draw(decor, in: square(at: spot, side * CGFloat(0.8 + 0.3 * noise(x, y, 4))))
                } else if pick < 0.42 {
                    let width = side * CGFloat(0.25 + 0.45 * noise(x, y, 4))
                    let patch = CGRect(x: spot.x - width / 2, y: spot.y - width / 4, width: width, height: width / 2)
                    context.fill(Path(ellipseIn: patch), with: .color(world.edge.opacity(0.22)))
                }
            }
        }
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
                // 끝에는 깃발, 지금 자리에는 주인공
                context.draw(context.resolve(Image("flag")),
                             in: CGRect(x: size.width - 20, y: size.height / 2 - 20, width: 26, height: 26))
                let head = min(size.width - 12, max(12, size.width * progress))
                context.draw(context.resolve(Image("player")),
                             in: CGRect(x: head - 13, y: size.height / 2 - 14, width: 26, height: 26))
            }
        }
        .frame(height: 28)
        .accessibilityHidden(true)
    }
}
