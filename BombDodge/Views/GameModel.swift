import SwiftUI
import QuartzCore

/// 화면 주사율에 맞춰 프레임마다 불러 준다.
private final class FrameTicker: NSObject {
    var onFrame: ((CFTimeInterval) -> Void)?
    private var link: CADisplayLink?

    func start() {
        guard link == nil else { return }
        let link = CADisplayLink(target: self, selector: #selector(tick(_:)))
        link.add(to: .main, forMode: .common)
        self.link = link
    }

    func stop() {
        link?.invalidate()
        link = nil
    }

    @objc private func tick(_ link: CADisplayLink) {
        onFrame?(link.targetTimestamp)
    }
}

/// 게임 한 판을 굴리는 모델. 엔진(`Game`)을 프레임마다 진행시키고, 화면에 보일 값만 관찰 대상으로 내놓는다.
/// 판 그림은 `game`을 프레임마다 직접 읽어 그리므로 관찰하지 않는다.
@Observable
final class GameModel {
    enum Phase {
        case playing, paused, over
    }

    private(set) var level = 1
    private(set) var lives = Game.maxLives
    private(set) var pattern: BlastPattern
    private(set) var phase = Phase.playing
    /// 맞은 횟수 — 판 흔들기 애니메이션의 기준값
    private(set) var hitCount = 0
    private(set) var isNewBest = false

    @ObservationIgnored private(set) var game: Game
    /// 조이스틱 입력 (길이 1 이하)
    @ObservationIgnored var input = Vec.zero
    /// 이번 프레임에 실제로 쓴 입력 — 눈동자 방향
    @ObservationIgnored private(set) var facing = Vec.zero
    @ObservationIgnored private var pilot: AutoPilot?
    @ObservationIgnored private let ticker = FrameTicker()
    @ObservationIgnored private var lastFrame: CFTimeInterval?

    /// 첫 화면의 시범 플레이: 자동으로 피하고, 기록·진동이 없다.
    let isDemo: Bool

    init(demo: Bool = false) {
        isDemo = demo
        let game = Game(seed: GameModel.newSeed(demo: demo))
        self.game = game
        pattern = game.wave.pattern
        pilot = demo || LaunchOptions.autoPilot ? AutoPilot() : nil
    }

    private static func newSeed(demo: Bool) -> UInt64 {
        if let fixed = LaunchOptions.seed { return demo ? fixed + 1000 : fixed }
        return UInt64.random(in: 1...UInt64.max)
    }

    var cleared: Int { game.cleared }

    // MARK: - 진행

    func start() {
        ticker.onFrame = { [weak self] timestamp in self?.frame(timestamp) }
        ticker.start()
    }

    func stop() {
        ticker.stop()
        lastFrame = nil
    }

    func pause() {
        guard phase == .playing else { return }
        phase = .paused
        input = .zero
    }

    func resume() {
        guard phase == .paused else { return }
        lastFrame = nil
        phase = .playing
    }

    func restart() {
        game = Game(seed: GameModel.newSeed(demo: isDemo))
        if pilot != nil { pilot = AutoPilot() }
        level = 1
        lives = Game.maxLives
        pattern = game.wave.pattern
        isNewBest = false
        input = .zero
        lastFrame = nil
        phase = .playing
    }

    private func frame(_ timestamp: CFTimeInterval) {
        defer { lastFrame = timestamp }
        guard phase == .playing, let last = lastFrame else { return }
        // 앱이 잠깐 멈췄다 돌아와도 한 번에 멀리 건너뛰지 않게 한다.
        let dt = min(0.05, max(0, timestamp - last))
        var move = input
        if pilot != nil { move = pilot!.input(for: game) }
        facing = move
        handle(game.step(dt: dt, input: move))
    }

    private func handle(_ events: [GameEvent]) {
        for event in events {
            switch event {
            case .warned, .exploded:
                break
            case .hit(let livesLeft):
                lives = livesLeft
                hitCount += 1
                if !isDemo { Haptics.hit() }
            case .levelUp(let next):
                level = next
                pattern = game.wave.pattern
                if !isDemo { Haptics.tap() }
            case .lifeGained:
                lives = game.lives
                if !isDemo { Haptics.success() }
            case .gameOver:
                finish()
            }
        }
        // 시범 플레이는 너무 어려워지기 전에 처음부터 다시 한다.
        if isDemo, level > 24 { restart() }
    }

    private func finish() {
        if isDemo {
            restart()
            return
        }
        phase = .over
        isNewBest = Records.add(cleared: game.cleared)
        Haptics.failure()
    }
}
