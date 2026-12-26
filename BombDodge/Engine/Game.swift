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
        invulnerableUntil = time + Game.graceTime
        state = .playing
        return true
    }

    /// 이 칸으로 걸어간다. 길 밖이면 가장 가까운 칸으로 (통로 옆을 누르면 통로로).
    mutating func go(to cell: Cell) {
        guard state == .playing else { return }
        var goal = Cell(min(Board.cols - 1, max(0, cell.col)), min(course.rows - 1, max(0, cell.row)))
        if course.isSafe(row: goal.row) { goal.col = Board.corridor }
        target = goal
    }

    /// (x, y)에 설 수 있는지
    private func canStand(x: Double, y: Double) -> Bool {
        course.isWalkable(Cell(Int(x.rounded(.down)), Int(y.rounded(.down))))
    }

    /// dt초만큼 진행한다.
    @discardableResult
    mutating func step(dt: Double) -> [GameEvent] {
        guard state == .playing, dt > 0 else { return [] }
        var events: [GameEvent] = []
        time += dt

        // 이동: 목표 칸의 가운데까지 곧게 걷는다.
        if let target {
            let goal = Vec.center(of: target)
            let delta = Vec(x: goal.x - position.x, y: goal.y - position.y)
            let distance = delta.length
            let reach = Game.speed * dt
            if distance <= reach {
                position = goal
                self.target = nil
            } else {
                facing = Vec(x: delta.x / distance, y: delta.y / distance)
                let ahead = Vec(x: position.x + facing.x * reach, y: position.y + facing.y * reach)
                // 벽에 막히면 벽을 따라 미끄러진다: 먼저 나아가는 쪽, 안 되면 옆으로.
                let forward = position.y + min(reach, abs(delta.y)) * (delta.y < 0 ? -1 : 1)
                let sideways = position.x + min(reach, abs(delta.x)) * (delta.x < 0 ? -1 : 1)
                if canStand(x: ahead.x, y: ahead.y) {
                    position = ahead
                } else if abs(delta.y) > 1e-9, canStand(x: position.x, y: forward) {
                    position.y = forward
                } else if abs(delta.x) > 1e-9, canStand(x: sideways, y: position.y) {
                    position.x = sideways
                } else {
                    self.target = nil
                }
            }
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
                        invulnerableUntil = time + Game.graceTime
                    }
                }
            }
        }
        explosions.removeAll { time - $0.at > 0.6 }
        return events
    }
}
