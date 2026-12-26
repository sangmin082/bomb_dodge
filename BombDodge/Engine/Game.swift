import Foundation

/// 폭탄이 놓인(곧 터질) 칸들
struct Blast: Equatable {
    var cells: Set<Cell>
    var warnedAt: Double
    var explodeAt: Double

    /// 0(폭탄이 놓임) → 1(폭발)
    func progress(at time: Double) -> Double {
        let span = explodeAt - warnedAt
        return span <= 0 ? 1 : min(1, max(0, (time - warnedAt) / span))
    }
}

/// 방금 터진 폭발 (그리기용)
struct Explosion: Equatable {
    var cells: Set<Cell>
    var at: Double
}

enum GameEvent: Equatable {
    case hit(livesLeft: Int)
    case checkpoint
    case cleared(stars: Int)
    case failed
}

/// 스테이지 한 판의 상태와 진행. 화면과 무관하게 `step`만으로 굴러간다.
struct Game {
    enum State: Equatable {
        case playing, cleared, failed
    }

    /// 초당 이동 칸 수
    static let speed = 4.5
    static let maxLives = 3
    /// 맞은 뒤 무적 시간
    static let graceTime = 1.5

    let course: Course
    private(set) var time: Double = 0
    private(set) var lives = Game.maxLives
    private(set) var position: Vec
    /// 가고 있는 칸
    private(set) var target: Cell?
    /// 거기까지 가는 길 (지나갈 칸들, 마지막이 target)
    private(set) var route: [Cell] = []
    /// 마지막으로 움직인 방향 (길이 1)
    private(set) var facing = Vec(x: 0, y: -1)
    private(set) var blasts: [Blast] = []
    private(set) var explosions: [Explosion] = []
    /// 맞으면 돌아갈 자리
    private(set) var checkpoint: Cell
    private(set) var invulnerableUntil: Double = 0
    private(set) var state = State.playing
    /// 이어하기를 이미 썼는지 (한 판에 한 번)
    private(set) var hasRevived = false
    /// 구간·폭발마다 다음에 놓을 폭탄의 차례
    private var nextBlast: [[Int]]

    init(course: Course) {
        self.course = course
        position = Vec.center(of: course.start)
        checkpoint = course.checkpoint(forRow: course.start.row)
        // 처음부터 경고 시간을 다 채울 수 없는 폭발은 한 주기 건너뛴다.
        nextBlast = course.zones.map { zone in
            zone.beats.map { zone.explodeTime($0, 0) >= zone.warn ? 0 : 1 }
        }
    }

    init(stage: Int) {
        self.init(course: Course(stage: stage))
    }

    var playerCell: Cell {
        var cell = position.cell
        cell.row = min(course.rows - 1, max(0, cell.row))
        return cell
    }

    var isInvulnerable: Bool { time < invulnerableUntil }
    var isMoving: Bool { target != nil }
    /// 깼을 때의 별: 남은 목숨
    var stars: Int { state == .cleared ? lives : 0 }

    /// 실패한 판을 이어 한다: 마지막으로 지난 통로에서 목숨 하나로. 한 판에 한 번만 된다.
    @discardableResult
    mutating func revive() -> Bool {
        guard state == .failed, !hasRevived else { return false }
        hasRevived = true
        lives = 1
        position = Vec.center(of: checkpoint)
        target = nil
        route = []
        invulnerableUntil = time + Game.graceTime
        state = .playing
        return true
    }

    /// 이 칸으로 걸어간다. 벽을 돌아가는 가장 짧은 길로 간다.
    /// 길 밖이나 벽을 누르면 가장 가까운 칸으로 (통로 옆을 누르면 통로로).
    mutating func go(to cell: Cell) {
        guard state == .playing else { return }
        var goal = Cell(min(Board.cols - 1, max(0, cell.col)), min(course.rows - 1, max(0, cell.row)))
        if course.isSafe(row: goal.row) { goal.col = Board.corridor }
        guard let reachable = course.nearestWalkable(to: goal) else { return }
        if reachable == target { return }
        let path = course.path(from: playerCell, to: reachable)
        guard !path.isEmpty else { return }
        route = path
        target = reachable
    }

    /// 지금 자리에서 그 칸 가운데까지 벽에 걸리지 않고 곧게 갈 수 있는지
    private func canWalkStraight(to cell: Cell) -> Bool {
        let goal = Vec.center(of: cell)
        let delta = Vec(x: goal.x - position.x, y: goal.y - position.y)
        let steps = max(1, Int((delta.length / 0.12).rounded(.up)))
        for step in 1...steps {
            let t = Double(step) / Double(steps)
            let x = position.x + delta.x * t
            let y = position.y + delta.y * t
            // 벽 모서리를 스치지 않게 몸 너비만큼 여유를 둔다.
            for (dx, dy) in [(0.0, 0.0), (0.22, 0.0), (-0.22, 0.0), (0.0, 0.22), (0.0, -0.22)] {
                let cell = Cell(Int((x + dx).rounded(.down)), Int((y + dy).rounded(.down)))
                if !course.isWalkable(cell) { return false }
            }
        }
        return true
    }

    /// dt초만큼 진행한다.
    @discardableResult
    mutating func step(dt: Double) -> [GameEvent] {
        guard state == .playing, dt > 0 else { return [] }
        var events: [GameEvent] = []
        time += dt

        // 이동: 길을 따라 걷되, 곧게 갈 수 있는 데까지는 질러간다.
        if target != nil {
            var reach = Game.speed * dt
            while reach > 1e-9, !route.isEmpty {
                var skip = 0
                for index in stride(from: min(route.count - 1, 8), through: 1, by: -1) where canWalkStraight(to: route[index]) {
                    skip = index
                    break
                }
                if skip > 0 { route.removeFirst(skip) }
                let goal = Vec.center(of: route[0])
                let delta = Vec(x: goal.x - position.x, y: goal.y - position.y)
                let distance = delta.length
                if distance <= reach {
                    position = goal
                    reach -= distance
                    route.removeFirst()
                } else {
                    facing = Vec(x: delta.x / distance, y: delta.y / distance)
                    position.x += facing.x * reach
                    position.y += facing.y * reach
                    reach = 0
                }
            }
            if route.isEmpty { target = nil }
        }

        let cell = playerCell
        if course.isGoal(row: cell.row) {
            state = .cleared
            events.append(.cleared(stars: lives))
            return events
        }
        if course.isSafe(row: cell.row) {
            let reached = course.checkpoint(forRow: cell.row)
            if reached.row < checkpoint.row {
                checkpoint = reached
                events.append(.checkpoint)
            }
        }

        // 새 폭탄
        for (z, zone) in course.zones.enumerated() {
            for (b, beat) in zone.beats.enumerated() {
                while zone.explodeTime(beat, nextBlast[z][b]) - zone.warn <= time {
                    let explodeAt = zone.explodeTime(beat, nextBlast[z][b])
                    blasts.append(Blast(cells: beat.cells, warnedAt: explodeAt - zone.warn, explodeAt: explodeAt))
                    nextBlast[z][b] += 1
                }
            }
        }

        // 폭발
        let due = blasts.filter { $0.explodeAt <= time }
        if !due.isEmpty {
            blasts.removeAll { $0.explodeAt <= time }
            for blast in due {
                explosions.append(Explosion(cells: blast.cells, at: time))
                if blast.cells.contains(cell), !isInvulnerable, state == .playing {
                    lives -= 1
                    events.append(.hit(livesLeft: lives))
                    if lives <= 0 {
                        state = .failed
                        events.append(.failed)
                    } else {
                        // 마지막 안전지대에서 다시 시작한다.
                        position = Vec.center(of: checkpoint)
                        target = nil
                        route = []
                        invulnerableUntil = time + Game.graceTime
                    }
                }
            }
        }
        explosions.removeAll { time - $0.at > 0.6 }
        return events
    }
}
