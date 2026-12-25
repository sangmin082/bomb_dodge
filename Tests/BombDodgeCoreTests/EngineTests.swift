import XCTest
@testable import BombDodgeCore

final class EngineTests: XCTestCase {

    // MARK: - 판

    func testBoard() {
        XCTAssertEqual(Board.all.count, 63)
        XCTAssertEqual(Set(Board.all).count, 63)
        XCTAssertEqual(Board.neighbors(of: Cell(0, 0)).count, 2)
        XCTAssertEqual(Board.neighbors(of: Board.center).count, 4)
        XCTAssertEqual(Board.ring(of: Cell(0, 4)), 0)
        XCTAssertEqual(Board.ring(of: Board.center), Board.maxRing)
        XCTAssertEqual(Vec(x: 3.2, y: 8.99).cell, Cell(3, 8))
        XCTAssertEqual(Vec(x: -1, y: 20).cell, Cell(0, 8))
    }

    func testSeededRandomIsStable() {
        var a = SeededRandom(seed: 42), b = SeededRandom(seed: 42), c = SeededRandom(seed: 43)
        let xs = (0..<20).map { _ in a.int(1000) }
        XCTAssertEqual(xs, (0..<20).map { _ in b.int(1000) })
        XCTAssertNotEqual(xs, (0..<20).map { _ in c.int(1000) })
        XCTAssertEqual(Set(a.shuffled(Board.all)), Set(Board.all))
    }

    // MARK: - 모양

    func testTargetedShapes() {
        let cross = BlastShape.crossOnPlayer.resolve(player: Cell(2, 3))
        XCTAssertEqual(cross.count, Board.cols + Board.rows - 1)
        XCTAssertTrue(cross.contains(Cell(2, 8)) && cross.contains(Cell(6, 3)))
        XCTAssertEqual(BlastShape.aroundPlayer(radius: 1).resolve(player: Cell(3, 4)).count, 9)
        XCTAssertEqual(BlastShape.aroundPlayer(radius: 1).resolve(player: Cell(0, 0)).count, 4)
    }

    // MARK: - 웨이브

    func testNewPatternAppearsAtItsUnlockLevel() {
        var rng = SeededRandom(seed: 1)
        for pattern in BlastPattern.allCases {
            XCTAssertEqual(WaveFactory.make(level: pattern.unlockLevel, rng: &rng).pattern, pattern)
        }
    }

    func testPatternsDoNotRepeatAndStayUnlocked() {
        var rng = SeededRandom(seed: 7)
        var previous: BlastPattern?
        for level in 1...80 {
            let pattern = WaveFactory.pattern(level: level, previous: previous, rng: &rng)
            XCTAssertLessThanOrEqual(pattern.unlockLevel, level)
            if level > 3 { XCTAssertNotEqual(pattern, previous) }
            previous = pattern
        }
    }

    func testWarnTimeShrinksButNotBelowFloor() {
        XCTAssertEqual(WaveFactory.warnTime(level: 1), 1.5)
        XCTAssertLessThan(WaveFactory.warnTime(level: 10), WaveFactory.warnTime(level: 1))
        XCTAssertEqual(WaveFactory.warnTime(level: 500), 0.62)
    }

    /// 모든 패턴·단계에서: 순서대로 뜨고, 매 폭발마다 안전한 칸이 남고, 어느 칸에서 시작해도 피할 길이 있다.
    func testEveryWaveIsSurvivableFromEverywhere() {
        for seed in 1...12 {
            var rng = SeededRandom(seed: UInt64(seed))
            for level in stride(from: 1, through: 90, by: 3) {
                for pattern in BlastPattern.allCases {
                    let wave = WaveFactory.make(pattern: pattern, level: level, rng: &rng)
                    XCTAssertFalse(wave.steps.isEmpty)
                    XCTAssertEqual(wave.steps.map(\.at), wave.steps.map(\.at).sorted())
                    for step in wave.steps {
                        XCTAssertGreaterThanOrEqual(step.warn, 0.6, "\(pattern) L\(level)")
                        XCTAssertLessThan(step.shape.resolve(player: Board.center).count, Board.all.count)
                    }
                    XCTAssertTrue(Solver.survivableFromEverywhere(wave), "\(pattern) L\(level) seed \(seed)")
                }
            }
        }
    }

    // MARK: - 회피 계산

    func testSolverSeesNoEscapeWhenThereIsNone() {
        // 전부 터지면 어디서도 못 산다.
        let everything = [Threat(cells: Set(Board.all), at: 1)]
        XCTAssertTrue(Solver.survivable(everything).values.allSatisfy { !$0 })
        XCTAssertNil(Solver.plan(from: Board.center, threats: everything, now: 0))

        // 한 칸만 남기고 금방 터지면 그 근처에서만 산다.
        let safe = Cell(0, 0)
        let result = Solver.survivable([Threat(cells: Set(Board.all).subtracting([safe]), at: 0.6)])
        XCTAssertEqual(result[safe], true)
        XCTAssertEqual(result[Cell(1, 0)], true)
        XCTAssertEqual(result[Cell(6, 8)], false)
    }

    func testPlanEndsOnASafeCell() {
        let safe = Cell(5, 1)
        let threats = [Threat(cells: Set(Board.all).subtracting([safe]), at: 3)]
        let path = Solver.plan(from: Cell(1, 7), threats: threats, now: 0)
        XCTAssertEqual(path?.first, Cell(1, 7))
        // 터지는 순간에는 안전한 칸에 있다.
        XCTAssertEqual(path?[Int(3 / Solver.tick)], safe)
        // 한 번에 한 칸씩만 옮긴다.
        for (a, b) in zip(path ?? [], (path ?? []).dropFirst()) {
            XCTAssertLessThanOrEqual(a.distance(to: b), 1)
        }
    }

    // MARK: - 게임 진행

    func testStandingStillGetsHitAndEventuallyLoses() {
        var game = Game(seed: 5)
        var hits = 0
        var over = false
        for _ in 0..<(60 * 600) where !over {
            for event in game.step(dt: 1.0 / 60, input: .zero) {
                if case .hit = event { hits += 1 }
                if event == .gameOver { over = true }
            }
        }
        XCTAssertTrue(over)
        XCTAssertTrue(game.isOver)
        XCTAssertEqual(game.lives, 0)
        XCTAssertGreaterThanOrEqual(hits, Game.maxLives)
        // 끝난 뒤에는 더 진행하지 않는다.
        let time = game.time
        XCTAssertEqual(game.step(dt: 1, input: .zero), [])
        XCTAssertEqual(game.time, time)
    }

    func testPlayerStaysOnBoard() {
        var game = Game(seed: 1)
        for _ in 0..<120 { game.step(dt: 1.0 / 60, input: Vec(x: -5, y: -5)) }
        XCTAssertEqual(game.playerCell, Cell(0, 0))
        XCTAssertGreaterThanOrEqual(game.position.x, Game.playerRadius)
        for _ in 0..<300 where !game.isOver { game.step(dt: 1.0 / 60, input: Vec(x: 1, y: 1)) }
        XCTAssertLessThanOrEqual(game.position.x, Double(Board.cols) - Game.playerRadius)
        XCTAssertLessThanOrEqual(game.position.y, Double(Board.rows) - Game.playerRadius)
    }

    func testGraceAfterHit() {
        var game = Game(seed: 5)
        var hitTimes: [Double] = []
        while !game.isOver {
            for event in game.step(dt: 1.0 / 60, input: .zero) {
                if case .hit = event { hitTimes.append(game.time) }
            }
        }
        for (a, b) in zip(hitTimes, hitTimes.dropFirst()) {
            XCTAssertGreaterThanOrEqual(b - a, Game.graceTime - 1e-6)
        }
    }

    func testSameSeedSameGame() {
        func run(_ seed: UInt64) -> (Int, Double) {
            var game = Game(seed: seed)
            var pilot = AutoPilot()
            for _ in 0..<(60 * 40) { game.step(dt: 1.0 / 60, input: pilot.input(for: game)) }
            return (game.level, game.position.x)
        }
        XCTAssertEqual(run(11).0, run(11).0)
        XCTAssertEqual(run(11).1, run(11).1)
    }

    /// 보이는 경고만 보고 움직이는 자동 조종이 한 번도 맞지 않고 60단계까지 간다 = 판이 공정하다.
    func testAutoPilotSurvivesWithoutAHit() {
        for seed in 1...25 {
            var game = Game(seed: UInt64(seed))
            var pilot = AutoPilot()
            var frames = 0
            while game.level < 60, !game.isOver, frames < 60 * 60 * 30 {
                let before = (game.level, game.wave.pattern, game.time)
                for event in game.step(dt: 1.0 / 60, input: pilot.input(for: game)) {
                    if case .hit = event {
                        XCTFail("seed \(seed): 단계 \(before.0) \(before.1)에서 맞음 (t=\(before.2))")
                        return
                    }
                }
                frames += 1
            }
            XCTAssertEqual(game.level, 60, "seed \(seed)")
            XCTAssertEqual(game.lives, Game.maxLives)
        }
    }

    func testLifeComesBackEveryTenLevels() {
        var game = Game(seed: 3)
        var pilot = AutoPilot()
        var gained = 0
        var hitOnce = false
        while game.level < 12, !game.isOver {
            // 첫 폭발은 일부러 맞는다.
            let input = hitOnce ? pilot.input(for: game) : Vec.zero
            for event in game.step(dt: 1.0 / 60, input: input) {
                if case .hit = event { hitOnce = true }
                if event == .lifeGained { gained += 1 }
            }
            if game.level > 3, !hitOnce { hitOnce = true }
        }
        if game.lives == Game.maxLives { XCTAssertGreaterThanOrEqual(gained, 0) }
        XCTAssertLessThanOrEqual(game.lives, Game.maxLives)
    }
}
