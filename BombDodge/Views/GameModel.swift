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

/// 스테이지 한 판을 굴리는 모델. 엔진(`Game`)을 프레임마다 진행시키고, 화면에 보일 값만 관찰 대상으로 내놓는다.
/// 판 그림은 `game`과 `cameraLeft`를 프레임마다 직접 읽어 그리므로 관찰하지 않는다.
@Observable
final class GameModel {
    enum Phase {
        case playing, paused, cleared, failed
    }

    /// 스테이지(번호) 또는 오늘의 피하기(날짜)
    enum Mode: Equatable {
        case stage(Int)
        case daily(Int)

        var course: Course {
            switch self {
            case .stage(let stage): return Course(stage: stage)
            case .daily(let day): return Course(daily: day)
            }
        }
    }

    private(set) var mode: Mode

    private(set) var stage: Int
    private(set) var lives = Game.maxLives
    private(set) var phase = Phase.playing
    /// 맞은 횟수 — 판 흔들기 애니메이션의 기준값
    private(set) var hitCount = 0
    /// 깼을 때 받은 별
    private(set) var stars = 0
    /// 한 번이라도 칸을 눌렀는지 (안내 문구를 지운다)
    private(set) var hasMoved = false

    @ObservationIgnored private(set) var game: Game
    /// 화면 왼쪽 끝에 보이는 자리. 출발점 쪽 끝이 0이고 오른쪽(골인 지점)으로 갈수록 커진다 (칸 단위, 소수점 포함).
    @ObservationIgnored private(set) var cameraLeft: Double = 0
    /// 화면 가로에 들어오는 칸 수 — 판을 그리는 쪽에서 알려 준다.
    @ObservationIgnored var visibleSpan: Double = 7.5 {
        didSet { if abs(visibleSpan - oldValue) > 0.01 { cameraLeft = cameraGoal } }
    }
    @ObservationIgnored private var pilot: AutoPilot?
    @ObservationIgnored private let ticker = FrameTicker()
    @ObservationIgnored private var lastFrame: CFTimeInterval?

    init(mode: Mode) {
        self.mode = mode
        let course = mode.course
        // 오늘의 피하기에서는 길의 수준이 배경(세계)을 정한다.
        stage = course.stage
        game = Game(course: course)
        pilot = LaunchOptions.autoPilot ? AutoPilot() : nil
        cameraLeft = cameraGoal
    }

    var isDaily: Bool { if case .daily = mode { return true } else { return false } }
    var hasNextStage: Bool { !isDaily && stage < Course.stageCount }
    /// 실패한 판을 이어 할 수 있는지 (한 판에 한 번)
    var canRevive: Bool { phase == .failed && !game.hasRevived }

    /// 주인공이 화면 왼쪽 1/3 지점에 오도록 한 카메라 위치 (갈 길이 오른쪽에 넓게 보인다)
    private var cameraGoal: Double {
        let length = Double(game.course.rows)
        // 길이 화면보다 짧으면 가운데에 둔다.
        guard length > visibleSpan else { return (length - visibleSpan) / 2 }
        let along = length - game.position.y
        return min(length - visibleSpan, max(0, along - visibleSpan * 0.36))
    }

    // MARK: - 조작

    func go(to cell: Cell) {
        guard phase == .playing, pilot == nil else { return }
        game.go(to: cell)
        if !hasMoved { hasMoved = true }
    }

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
    }

    func resume() {
        guard phase == .paused else { return }
        lastFrame = nil
        phase = .playing
    }

    /// 광고를 보고 이어 한다.
    func revive() {
        guard game.revive() else { return }
        lives = game.lives
        lastFrame = nil
        phase = .playing
    }

    func restart() {
        load(mode)
    }

    func nextStage() {
        guard hasNextStage else { return }
        load(.stage(stage + 1))
    }

    private func load(_ mode: Mode) {
        self.mode = mode
        let course = mode.course
        stage = course.stage
        game = Game(course: course)
        if pilot != nil { pilot = AutoPilot() }
        lives = Game.maxLives
        stars = 0
        hasMoved = false
        lastFrame = nil
        cameraLeft = cameraGoal
        phase = .playing
    }

    private func frame(_ timestamp: CFTimeInterval) {
        defer { lastFrame = timestamp }
        guard phase == .playing, let last = lastFrame else { return }
        // 앱이 잠깐 멈췄다 돌아와도 한 번에 멀리 건너뛰지 않게 한다.
        let dt = min(0.05, max(0, timestamp - last))
        if pilot != nil { game.go(to: pilot!.target(for: game)) }
        handle(game.step(dt: dt))
        cameraLeft += (cameraGoal - cameraLeft) * min(1, dt * 7)
    }

    private func handle(_ events: [GameEvent]) {
        for event in events {
            switch event {
            case .hit(let livesLeft):
                lives = livesLeft
                hitCount += 1
                Haptics.hit()
            case .checkpoint:
                Haptics.tap()
            case .cleared(let earned):
                stars = earned
                switch mode {
                case .stage(let stage): StageProgress.record(stage: stage, stars: earned)
                case .daily(let day): DailyChallenge.record(day: day, stars: earned)
                }
                phase = .cleared
                Haptics.success()
            case .failed:
                phase = .failed
                Haptics.failure()
            }
        }
    }
}
