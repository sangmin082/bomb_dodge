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
/// 판 그림은 `game`과 `cameraTop`을 프레임마다 직접 읽어 그리므로 관찰하지 않는다.
@Observable
final class GameModel {
    enum Phase {
        case playing, paused, cleared, failed
    }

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
    /// 화면 맨 위에 보이는 줄 (소수점 포함)
    @ObservationIgnored private(set) var cameraTop: Double = 0
    /// 화면에 들어오는 줄 수 — 판을 그리는 쪽에서 알려 준다.
    @ObservationIgnored var visibleRows: Double = 12 {
        didSet { if abs(visibleRows - oldValue) > 0.01 { cameraTop = cameraGoal } }
    }
    @ObservationIgnored private var pilot: AutoPilot?
    @ObservationIgnored private let ticker = FrameTicker()
    @ObservationIgnored private var lastFrame: CFTimeInterval?

    init(stage: Int) {
        self.stage = stage
        game = Game(stage: stage)
        pilot = LaunchOptions.autoPilot ? AutoPilot() : nil
        cameraTop = cameraGoal
    }

    var hasNextStage: Bool { stage < Course.stageCount }

    /// 주인공이 화면 아래쪽 1/3 지점에 오도록 한 카메라 위치
    private var cameraGoal: Double {
        let rows = Double(game.course.rows)
        // 길이 화면보다 짧으면 바닥에 붙인다.
        guard rows > visibleRows else { return rows - visibleRows }
        return min(rows - visibleRows, max(0, game.position.y - visibleRows * 0.62))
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

    func restart() {
        load(stage: stage)
    }

    func nextStage() {
        load(stage: min(Course.stageCount, stage + 1))
    }

    private func load(stage: Int) {
        self.stage = stage
        game = Game(stage: stage)
        if pilot != nil { pilot = AutoPilot() }
        lives = Game.maxLives
        stars = 0
        hasMoved = false
        lastFrame = nil
        cameraTop = cameraGoal
        phase = .playing
    }

    private func frame(_ timestamp: CFTimeInterval) {
        defer { lastFrame = timestamp }
        guard phase == .playing, let last = lastFrame else { return }
        // 앱이 잠깐 멈췄다 돌아와도 한 번에 멀리 건너뛰지 않게 한다.
        let dt = min(0.05, max(0, timestamp - last))
        if pilot != nil { game.go(to: pilot!.target(for: game)) }
        handle(game.step(dt: dt))
        cameraTop += (cameraGoal - cameraTop) * min(1, dt * 7)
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
                StageProgress.record(stage: stage, stars: earned)
                phase = .cleared
                Haptics.success()
            case .failed:
                phase = .failed
                Haptics.failure()
            }
        }
    }
}
