import Foundation

/// 보이는 경고만 보고 피하는 자동 조종. 첫 화면의 시범 플레이와 "피할 수 있는 판인지" 검증하는 테스트에 쓴다.
struct AutoPilot {
    private var path: [Cell] = []
    private var plannedAt: Double = 0
    private var seen: [Threat] = []
    private var stale = true

    init() {}

    /// 이번 프레임의 조이스틱 입력
    mutating func input(for game: Game) -> Vec {
        let threats = game.threats
        if threats != seen {
            // 폭발이 터져서 줄어든 것뿐이면 길을 그대로 따라간다.
            let added = threats.contains { !seen.contains($0) }
            seen = threats
            if added || path.isEmpty { stale = true }
        }
        // 칸 사이를 건너는 중에는 길이 안 나올 수 있다. 그때는 가던 길을 마저 가고 다음 프레임에 다시 찾는다.
        if stale, let fresh = Solver.plan(from: game.playerCell, threats: threats, now: game.time) {
            path = fresh
            plannedAt = game.time
            stale = false
        }
        let index = min(path.count - 1, max(0, Int((game.time - plannedAt) / Solver.tick) + 1))
        let target = path.isEmpty ? Vec.center(of: Board.center) : Vec.center(of: path[index])
        let dx = target.x - game.position.x
        let dy = target.y - game.position.y
        let distance = (dx * dx + dy * dy).squareRoot()
        if distance < 0.02 { return .zero }
        // 가까우면 지나치지 않게 속도를 줄인다.
        let scale = min(1, distance / (Game.speed / 60)) / distance
        return Vec(x: dx * scale, y: dy * scale)
    }
}
