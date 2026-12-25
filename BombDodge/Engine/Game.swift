import Foundation

/// 경고가 뜬(곧 터질) 폭발
struct Blast: Equatable {
    var cells: Set<Cell>
    var warnedAt: Double
    var explodeAt: Double

    /// 0(경고 시작) → 1(폭발)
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
    case warned
    case exploded
    case hit(livesLeft: Int)
    case levelUp(Int)
    case lifeGained
    case gameOver
}

/// 게임 한 판의 상태와 진행. 화면과 무관하게 `step`만으로 굴러간다.
struct Game {
    /// 초당 이동 칸 수
    static let speed = 4.5
    static let maxLives = 3
    /// 맞은 뒤 무적 시간
    static let graceTime = 1.5
    /// 웨이브 사이 쉬는 시간
    static let restTime = 0.7
    /// 이 단계 수마다 목숨 하나를 돌려준다.
    static let lifeEvery = 10
    /// 플레이어 반지름 (칸 단위) — 판 밖으로 나가지 않게 막는 데 쓴다.
    static let playerRadius = 0.3

    private(set) var rng: SeededRandom
    private(set) var time: Double = 0
    private(set) var level = 1
    private(set) var lives = Game.maxLives
    private(set) var position = Vec.center(of: Board.center)
    private(set) var blasts: [Blast] = []
    private(set) var explosions: [Explosion] = []
    private(set) var wave: Wave
    private(set) var waveStart: Double
    private(set) var nextStep = 0
    private(set) var invulnerableUntil: Double = 0
    private(set) var lastHitAt: Double = -10
    private(set) var isOver = false

    init(seed: UInt64, startDelay: Double = 1.2) {
        var rng = SeededRandom(seed: seed)
        wave = WaveFactory.make(level: 1, rng: &rng)
        self.rng = rng
        waveStart = startDelay
    }

    /// 깬 웨이브 수 = 점수
    var cleared: Int { level - 1 }
    var playerCell: Cell { position.cell }
    var isInvulnerable: Bool { time < invulnerableUntil }

    /// 지금 보이는 폭발 예정 (자동 조종·테스트용)
    var threats: [Threat] { blasts.map { Threat(cells: $0.cells, at: $0.explodeAt) } }

    /// dt초만큼 진행한다. input은 길이 1 이하의 방향(조이스틱).
    @discardableResult
    mutating func step(dt: Double, input: Vec) -> [GameEvent] {
        guard !isOver, dt > 0 else { return [] }
        var events: [GameEvent] = []
        time += dt

        // 이동
        let move = input.clamped
        let r = Game.playerRadius
        position.x = min(Double(Board.cols) - r, max(r, position.x + move.x * Game.speed * dt))
        position.y = min(Double(Board.rows) - r, max(r, position.y + move.y * Game.speed * dt))

        // 새 경고
        while nextStep < wave.steps.count, waveStart + wave.steps[nextStep].at <= time {
            let step = wave.steps[nextStep]
            let warnedAt = waveStart + step.at
            blasts.append(Blast(cells: step.shape.resolve(player: playerCell),
                                warnedAt: warnedAt, explodeAt: warnedAt + step.warn))
            nextStep += 1
            events.append(.warned)
        }

        // 폭발
        let due = blasts.filter { $0.explodeAt <= time }
        if !due.isEmpty {
            blasts.removeAll { $0.explodeAt <= time }
            events.append(.exploded)
            for blast in due {
                explosions.append(Explosion(cells: blast.cells, at: time))
                if blast.cells.contains(playerCell), !isInvulnerable {
                    lives -= 1
                    lastHitAt = time
                    invulnerableUntil = time + Game.graceTime
                    events.append(.hit(livesLeft: lives))
                    if lives <= 0 {
                        isOver = true
                        events.append(.gameOver)
                        return events
                    }
                }
            }
        }
        explosions.removeAll { time - $0.at > 0.6 }

        // 웨이브가 끝나면 잠깐 쉬고 다음 단계
        if nextStep >= wave.steps.count, blasts.isEmpty, time >= waveStart + wave.duration + Game.restTime {
            level += 1
            events.append(.levelUp(level))
            if level % Game.lifeEvery == 1, lives < Game.maxLives {
                lives += 1
                events.append(.lifeGained)
            }
            wave = WaveFactory.make(level: level, previous: wave.pattern, rng: &rng)
            waveStart = time
            nextStep = 0
        }
        return events
    }
}
