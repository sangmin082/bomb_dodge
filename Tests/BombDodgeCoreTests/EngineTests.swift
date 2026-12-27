import XCTest
@testable import BombDodgeCore

final class EngineTests: XCTestCase {

    private let frame = 1.0 / 60

    // MARK: - 길

    func testSeededRandomIsStable() {
        var a = SeededRandom(seed: 42), b = SeededRandom(seed: 42), c = SeededRandom(seed: 43)
        let xs = (0..<20).map { _ in a.int(1000) }
        XCTAssertEqual(xs, (0..<20).map { _ in b.int(1000) })
        XCTAssertNotEqual(xs, (0..<20).map { _ in c.int(1000) })
    }

    func testCourseLayout() {
        for stage in 1...Course.stageCount {
            let course = Course(stage: stage)
            XCTAssertEqual(course, Course(stage: stage), "같은 번호면 같은 길")
            XCTAssertFalse(course.zones.isEmpty)
            // 골인 지점과 출발점은 안전지대
            XCTAssertTrue(course.isSafe(row: 0) && course.isSafe(row: 1))
            XCTAssertTrue(course.isSafe(row: course.rows - 1) && course.isSafe(row: course.rows - 2))
            XCTAssertTrue(course.isGoal(row: 1) && !course.isGoal(row: 2))

            var below = course.rows
            for (index, zone) in course.zones.enumerated() {
                // 구간 사이마다 안전지대: 곧은 통로는 두 줄, 꺾이는 통로는 여섯 줄
                let gap = course.turns[index] == 0 ? Course.safeRows : Course.turnRows
                XCTAssertEqual(below - zone.bottom - 1, gap, "stage \(stage)")
                XCTAssertGreaterThanOrEqual(zone.height, 4)
                below = zone.top
                for beat in zone.beats {
                    XCTAssertFalse(beat.cells.isEmpty)
                    XCTAssertTrue(beat.cells.allSatisfy { zone.contains(row: $0.row) && course.contains($0) })
                    XCTAssertTrue(beat.phase >= 0 && beat.phase < 1)
                    XCTAssertLessThan(beat.cells.count, zone.height * Board.cols, "한 번에 전부 터지지는 않는다")
                }
                XCTAssertGreaterThanOrEqual(zone.warn, 0.45, "stage \(stage) \(zone.pattern)")
                XCTAssertLessThanOrEqual(zone.warn, zone.period * 0.55 + 1e-9)
            }
            XCTAssertEqual(below, Course.safeRows)
        }
    }

    func testNewPatternAppearsFirstAtItsUnlockStage() {
        for pattern in ZonePattern.allCases {
            XCTAssertEqual(Course(stage: pattern.unlockStage).zones.first?.pattern, pattern)
            for stage in 1..<pattern.unlockStage {
                XCTAssertFalse(Course(stage: stage).zones.contains { $0.pattern == pattern })
            }
        }
    }

    func testCoursesGetLonger() {
        XCTAssertEqual(Course(stage: 1).zones.count, 2)
        XCTAssertEqual(Course(stage: 60).zones.count, 6)
        XCTAssertGreaterThan(Course(stage: 60).rows, Course(stage: 1).rows)
        XCTAssertEqual(Course(stage: 1).world, 0)
        XCTAssertEqual(Course(stage: 10).world, 0)
        XCTAssertEqual(Course(stage: 11).world, 1)
        XCTAssertEqual(Course(stage: 60).world, 5)
    }

    func testCheckpointAndProgress() {
        let course = Course(stage: 8)
        XCTAssertEqual(course.checkpoint(forRow: course.rows - 2), Cell(3, course.rows - 1))
        let zone = course.zones[0]
        XCTAssertEqual(course.checkpoint(forRow: zone.top - 2), Cell(3, zone.top - 1))
        XCTAssertEqual(course.zoneAbove(row: course.rows - 1), zone)
        XCTAssertEqual(course.zoneAbove(row: zone.top - 1), course.zones[1])
        XCTAssertNil(course.zoneAbove(row: 1))
        XCTAssertEqual(course.progress(y: Double(course.rows) - 0.5), 0)
        XCTAssertEqual(course.progress(y: 0.5), 1)
    }

    func testLaterStagesAreDeeper() {
        // 26스테이지부터 겹친 방이 나오고, 뒤로 갈수록 늘어난다.
        XCTAssertFalse((1..<20).contains { stage in Course(stage: stage).zones.contains { $0.overlay != nil } })
        func layered(_ stages: ClosedRange<Int>) -> Int {
            stages.reduce(0) { sum, stage in sum + Course(stage: stage).zones.filter { $0.overlay != nil }.count }
        }
        XCTAssertGreaterThan(layered(26...40), 5)
        XCTAssertGreaterThan(layered(41...60), layered(26...40))
        // 세계의 마지막 스테이지는 끝 방이 길다.
        for stage in stride(from: 10, through: 60, by: 10) {
            let course = Course(stage: stage)
            XCTAssertTrue(course.isBoss)
            XCTAssertGreaterThanOrEqual(course.zones.last!.height, 9, "stage \(stage)")
        }
        XCTAssertFalse(Course(stage: 11).isBoss)
        // 박자가 빨라진다.
        func tempo(_ stages: ClosedRange<Int>) -> Double {
            let zones = stages.flatMap { Course(stage: $0).zones }
            return zones.reduce(0) { $0 + $1.warn } / Double(zones.count)
        }
        XCTAssertLessThan(tempo(45...60), tempo(1...15))
    }

    func testDailyCourse() {
        var patterns = Set<ZonePattern>()
        for day in [20261226, 20261227, 20270101, 20270315, 20270704] {
            let course = Course(daily: day)
            XCTAssertEqual(course, Course(daily: day), "같은 날이면 같은 길")
            XCTAssertEqual(course.daily, day)
            XCTAssertEqual(course.zones.count, 5)
            XCTAssertGreaterThanOrEqual(course.stage, 38)
            XCTAssertFalse(course.isBoss)
            for zone in course.zones {
                XCTAssertTrue(Solver.traversable(zone), "day \(day) \(zone.pattern)")
                patterns.insert(zone.pattern)
            }
            // 자동 조종이 한 번도 안 맞고 깬다.
            var game = Game(course: course)
            var pilot = AutoPilot()
            var frames = 0
            while game.state == .playing, frames < 60 * 60 * 10 {
                game.go(to: pilot.target(for: game))
                game.step(dt: frame)
                frames += 1
            }
            XCTAssertEqual(game.state, .cleared, "day \(day)")
            XCTAssertEqual(game.stars, 3, "day \(day)")
        }
        XCTAssertNotEqual(Course(daily: 20261226), Course(daily: 20261227))
        XCTAssertGreaterThan(patterns.count, 4)
    }

    func testCourseBendsOnTheMap() {
        var headings = Set<Heading>()
        var courses = (1...Course.stageCount).map { Course(stage: $0) }
        courses += (0..<40).map { Course(daily: 20_261_201 + $0) }
        for course in courses {
            let map = course.map
            let name = "stage \(course.stage) daily \(course.daily ?? 0)"
            XCTAssertTrue(map.isValid, "\(name): 길이 저 자신과 겹친다")
            XCTAssertEqual(map.rows, course.rows)
            XCTAssertEqual(map.spot(of: course.start), Spot(x: 0, y: 0))
            XCTAssertEqual(map.heading(atRow: course.rows - 1), .right, "출발은 오른쪽으로")
            XCTAssertEqual(course.turns.count, course.zones.count)
            XCTAssertEqual(course.turns.first, 0)
            XCTAssertEqual(map.pivots.count, course.turns.filter { $0 != 0 }.count)

            // 칸마다 지도 위의 자리가 하나씩이고, 길 위에서 이웃이면 지도에서도 이웃이다.
            var seen = Set<Spot>()
            for row in 0..<course.rows {
                headings.insert(map.heading(atRow: row))
                for col in 0..<Board.cols where course.isWalkable(Cell(col, row)) {
                    let cell = Cell(col, row)
                    let spot = map.spot(of: cell)
                    XCTAssertTrue(seen.insert(spot).inserted, "\(name): \(cell)")
                    XCTAssertEqual(map.cells[spot], cell)
                    XCTAssertEqual(map.cell(nearX: Double(spot.x) + 0.5, y: Double(spot.y) + 0.5), cell)
                    let center = map.point(Vec.center(of: cell))
                    XCTAssertEqual(center.x, Double(spot.x) + 0.5, accuracy: 1e-9)
                    XCTAssertEqual(center.y, Double(spot.y) + 0.5, accuracy: 1e-9)
                    for next in [Cell(col + 1, row), Cell(col, row - 1)] where course.isWalkable(next) {
                        let other = map.spot(of: next)
                        XCTAssertEqual(abs(other.x - spot.x) + abs(other.y - spot.y), 1, "\(name): \(cell) → \(next)")
                    }
                }
            }
            // 꺾이는 자리는 방에서 두 칸 떨어진 통로다.
            for pivot in map.pivots.keys {
                for row in (pivot - 1)...(pivot + 1) { XCTAssertTrue(course.isSafe(row: row), name) }
            }
            // 통로를 따라 걸으면 지도 위에서도 끊기지 않는다 (모퉁이에서 튀지 않는다).
            var last = map.point(Vec(x: 3.72, y: Double(course.rows) - 0.5))
            var y = Double(course.rows) - 0.5
            while y > 0.5 {
                y -= 0.05
                guard course.isSafe(row: Int(y)) else { last = map.point(Vec(x: 3.72, y: y)); continue }
                let point = map.point(Vec(x: 3.72, y: y))
                XCTAssertLessThan(abs(point.x - last.x) + abs(point.y - last.y), 0.2, "\(name) y=\(y)")
                last = point
            }
            if course.daily == nil {
                XCTAssertEqual(course.turns.contains { $0 != 0 }, course.stage >= 2, name)
            }
        }
        // 오른쪽뿐 아니라 위·아래·왼쪽으로도 간다.
        XCTAssertEqual(headings, [.right, .left, .up, .down])
        // 오른쪽으로 가는 길에서 길 위의 "앞"은 지도의 오른쪽, 위로 꺾은 뒤에는 지도의 위쪽이다.
        let map = CourseMap(rows: 12, rooms: [2...4], pivots: [8: -1])
        XCTAssertEqual(map.heading(atRow: 11), .right)
        XCTAssertEqual(map.heading(atRow: 7), .up)
        XCTAssertEqual(map.spot(of: Cell(3, 7)), Spot(x: 3, y: -1))
        XCTAssertEqual(map.direction(Vec(x: 0, y: -1), atRow: 3), Vec(x: 0, y: -1))
        XCTAssertEqual(map.spot(of: Cell(0, 3)), Spot(x: 0, y: -5), "위로 갈 때 col 0은 왼쪽")
    }

    func testRoomsHaveShapesAndSafeSpots() {
        var layouts = Set<ZoneLayout>()
        for stage in 1...Course.stageCount {
            let course = Course(stage: stage)
            for zone in course.zones {
                layouts.insert(zone.layout)
                XCTAssertFalse(zone.safeSpots.isEmpty, "stage \(stage): 안전 칸이 있어야 한다")
                let exploding = zone.beats.reduce(into: Set<Cell>()) { $0.formUnion($1.cells) }
                XCTAssertTrue(exploding.isDisjoint(with: zone.safeSpots), "안전 칸은 터지지 않는다")
                XCTAssertTrue(exploding.isDisjoint(with: zone.walls), "벽은 터지지 않는다")
                XCTAssertTrue(zone.safeSpots.isDisjoint(with: zone.walls))
                for wall in zone.walls { XCTAssertFalse(course.isWalkable(wall)) }
                for spot in zone.safeSpots { XCTAssertTrue(course.isSafeSpot(spot) && course.isWalkable(spot)) }
                // 첫 줄과 끝 줄은 트여 있다.
                XCTAssertFalse(zone.walls.contains { $0.row == zone.top || $0.row == zone.bottom })
                XCTAssertLessThanOrEqual(zone.layout.unlockStage, stage)
            }
            // 출발점에서 골인 지점까지 걸어갈 수 있다.
            XCTAssertFalse(course.path(from: course.start, to: Cell(Board.corridor, 0)).isEmpty, "stage \(stage)")
        }
        XCTAssertEqual(layouts, Set(ZoneLayout.allCases))
        XCTAssertTrue(Course(stage: 1).zones.allSatisfy { $0.layout == .open })
        // 새 생김새는 처음 나오는 스테이지의 마지막 방에서 보여 준다.
        for layout in ZoneLayout.allCases where layout != .open {
            XCTAssertEqual(Course(stage: layout.unlockStage).zones.last?.layout, layout)
        }
    }

    func testTapWalksAroundWalls() {
        // 벽이 있는 방에서 멀리 눌러도 벽을 밟지 않고 돌아간다.
        for stage in [8, 14, 23, 40] {
            let course = Course(stage: stage)
            var game = Game(course: course)
            let goal = Cell(Board.corridor, course.zones[0].top - 1)
            game.go(to: goal)
            XCTAssertEqual(game.target, goal)
            XCTAssertEqual(game.route.last, goal)
            var frames = 0
            while game.isMoving, game.state == .playing, frames < 60 * 30 {
                let lives = game.lives
                game.step(dt: frame)
                XCTAssertTrue(course.isWalkable(game.playerCell), "stage \(stage): 벽 안 \(game.playerCell)")
                if game.lives != lives { game.go(to: goal) }
                frames += 1
            }
            if game.state == .playing { XCTAssertEqual(game.playerCell, goal, "stage \(stage)") }
        }
        // 벽을 누르면 가장 가까운 바닥으로 간다.
        let course = Course(stage: 3)
        let wall = course.zones.last!.walls.first!
        XCTAssertNotNil(course.nearestWalkable(to: wall))
        XCTAssertTrue(course.isWalkable(course.nearestWalkable(to: wall)!))
        XCTAssertEqual(course.path(from: course.start, to: course.start), [course.start])
        XCTAssertTrue(course.path(from: course.start, to: wall).isEmpty)
    }

    // MARK: - 길 찾기

    func testEveryZoneIsTraversable() {
        for stage in 1...Course.stageCount {
            for zone in Course(stage: stage).zones {
                XCTAssertTrue(Solver.traversable(zone), "stage \(stage) \(zone.pattern)")
                XCTAssertEqual(zone.period / Solver.tick, (zone.period / Solver.tick).rounded(), accuracy: 1e-6)
            }
        }
    }

    func testSolverSeesNoRouteThroughAWallThatNeverRests() {
        // 구간 전체를 덮는 벽이 틱마다 터지면 지나갈 수 없다.
        let cells = Set((0..<Board.cols).map { Cell($0, 5) })
        let period = Solver.quantize(Solver.tick * 4)
        let beats = (0..<4).map { Beat(phase: Double($0) / 4, cells: cells) }
        let wall = Zone(pattern: .rows, top: 5, height: 1, period: period, warn: 0.1, beats: beats)
        XCTAssertFalse(Solver.traversable(wall))

        // 가끔만 터지면 지나갈 수 있고, 길은 한 칸씩 이어진다.
        let slow = Zone(pattern: .rows, top: 5, height: 1, period: Solver.quantize(2), warn: 0.5,
                        beats: [Beat(phase: 0, cells: cells)])
        let route = Solver.route(through: slow, from: Cell(3, 6), at: 0)
        XCTAssertEqual(route?.first, Cell(3, 6))
        XCTAssertEqual(route?.last?.row, 4)
        for (a, b) in zip(route ?? [], (route ?? []).dropFirst()) {
            XCTAssertLessThanOrEqual(a.distance(to: b), 1)
        }
    }

    // MARK: - 게임 진행

    func testWalksToTappedCellAndStops() {
        var game = Game(stage: 1)
        let start = game.course.start
        // 통로 옆(벽)을 누르면 통로의 그 줄로 간다.
        game.go(to: Cell(start.col + 2, start.row - 1))
        XCTAssertTrue(game.isMoving)
        for _ in 0..<60 { game.step(dt: frame) }
        XCTAssertFalse(game.isMoving)
        XCTAssertEqual(game.position, Vec.center(of: Cell(start.col, start.row - 1)))
        // 길 밖을 눌러도 길 안에 머문다.
        game.go(to: Cell(99, 999))
        for _ in 0..<120 { game.step(dt: frame) }
        XCTAssertEqual(game.playerCell, start)
    }

    /// 방 구석에서 통로를 눌러도 벽을 뚫지 않고 문으로 돌아 나간다.
    func testWallsBlockAndSlide() {
        for stage in [1, 20, 45] {
            var game = Game(stage: stage)
            let zone = game.course.zones[0]
            let corner = Cell(0, zone.bottom)
            let door = Cell(Board.corridor, zone.bottom + 2)
            game.go(to: corner)
            var visited = Set<Cell>()
            for _ in 0..<(60 * 4) {
                game.step(dt: frame)
                if !game.isMoving, game.playerCell == corner { break }
            }
            // 맞아서 돌아갔을 수도 있으니, 구석에 닿은 경우에만 돌아 나오는 길을 본다.
            guard game.playerCell == corner else { continue }
            game.go(to: door)
            for _ in 0..<(60 * 4) where game.isMoving {
                let lives = game.lives
                game.step(dt: frame)
                if game.lives != lives { break }
                visited.insert(game.playerCell)
                XCTAssertTrue(game.course.isWalkable(game.playerCell), "stage \(stage): 벽 안 \(game.playerCell)")
            }
            if game.lives == Game.maxLives || visited.contains(door) {
                XCTAssertTrue(visited.contains(door) || !game.isMoving)
            }
        }
        let course = Course(stage: 1)
        XCTAssertTrue(course.isWalkable(course.start))
        XCTAssertFalse(course.isWalkable(Cell(0, course.rows - 1)))
        XCTAssertTrue(course.isWalkable(Cell(0, course.zones[0].bottom)))
    }

    func testStartZoneIsSafeForever() {
        var game = Game(stage: 30)
        for _ in 0..<(60 * 30) { game.step(dt: frame) }
        XCTAssertEqual(game.lives, Game.maxLives)
        XCTAssertEqual(game.state, .playing)
    }

    func testStandingInAZoneLosesALifeAndReturnsToCheckpoint() {
        var game = Game(stage: 1)
        let zone = game.course.zones[0]
        game.go(to: Cell(3, zone.bottom))
        var hits = 0
        for _ in 0..<(60 * 20) where hits == 0 {
            for event in game.step(dt: frame) {
                if case .hit(let left) = event {
                    hits += 1
                    XCTAssertEqual(left, Game.maxLives - 1)
                }
            }
        }
        XCTAssertEqual(hits, 1)
        XCTAssertEqual(game.playerCell, game.course.start)
        XCTAssertTrue(game.isInvulnerable)
        XCTAssertFalse(game.isMoving)
    }

    func testThreeHitsFail() {
        var game = Game(stage: 1)
        let zone = game.course.zones[0]
        var events: [GameEvent] = []
        for _ in 0..<(60 * 120) where game.state == .playing {
            if !game.isMoving, !game.isInvulnerable { game.go(to: Cell(3, zone.bottom)) }
            events += game.step(dt: frame)
        }
        XCTAssertEqual(game.state, .failed)
        XCTAssertEqual(game.lives, 0)
        XCTAssertEqual(events.last, .failed)
        XCTAssertEqual(game.stars, 0)
        // 끝난 뒤에는 더 진행하지 않는다.
        let time = game.time
        XCTAssertEqual(game.step(dt: 1), [])
        XCTAssertEqual(game.time, time)
    }

    func testReviveOncePerGame() {
        var game = Game(stage: 1)
        let zone = game.course.zones[0]
        XCTAssertFalse(game.revive(), "실패하기 전에는 이어할 수 없다")
        func playUntilFailed() {
            for _ in 0..<(60 * 120) where game.state == .playing {
                if !game.isMoving, !game.isInvulnerable { game.go(to: Cell(3, zone.bottom)) }
                game.step(dt: frame)
            }
        }
        playUntilFailed()
        XCTAssertEqual(game.state, .failed)
        XCTAssertTrue(game.revive())
        XCTAssertEqual(game.state, .playing)
        XCTAssertEqual(game.lives, 1)
        XCTAssertEqual(game.playerCell, game.checkpoint)
        XCTAssertTrue(game.isInvulnerable)
        playUntilFailed()
        XCTAssertEqual(game.state, .failed)
        XCTAssertFalse(game.revive(), "한 판에 한 번만")
    }

    func testBombsAreWarnedBeforeTheyExplode() {
        var game = Game(stage: 20)
        for _ in 0..<(60 * 20) {
            game.step(dt: frame)
            for blast in game.blasts {
                let zone = game.course.zone(atRow: blast.cells.first!.row)!
                XCTAssertEqual(blast.explodeAt - blast.warnedAt, zone.warn, accuracy: 1e-9)
                XCTAssertGreaterThanOrEqual(blast.warnedAt, -1e-9, "경고 없이 터지는 폭탄은 없다")
            }
        }
    }

    /// 자동 조종이 60개 스테이지를 모두 한 번도 맞지 않고 깬다 = 모든 길이 지나갈 수 있다.
    func testAutoPilotClearsEveryStageWithoutAHit() {
        for stage in 1...Course.stageCount {
            var game = Game(stage: stage)
            var pilot = AutoPilot()
            var checkpoints = 0
            var frames = 0
            while game.state == .playing, frames < 60 * 60 * 10 {
                game.go(to: pilot.target(for: game))
                for event in game.step(dt: frame) {
                    if case .hit = event {
                        XCTFail("stage \(stage): \(game.course.zone(atRow: game.playerCell.row)?.pattern.rawValue ?? "?")에서 맞음 (t=\(game.time))")
                    }
                    if event == .checkpoint { checkpoints += 1 }
                }
                frames += 1
            }
            XCTAssertEqual(game.state, .cleared, "stage \(stage)")
            XCTAssertEqual(game.stars, 3, "stage \(stage)")
            XCTAssertEqual(checkpoints, game.course.zones.count - 1, "stage \(stage)")
        }
    }
}
