import Foundation

/// 스스로 골인 지점까지 가는 자동 조종. 지도의 시범과 "지나갈 수 있는 길인지" 검증하는 테스트에 쓴다.
/// 안전지대에서 구간 바로 아래까지 올라간 뒤, `Solver`가 찾은 길을 한 칸씩 따라간다.
struct AutoPilot {
    private var path: [Cell] = []
    private var plannedAt: Double = 0
    private var lives = -1

    init() {}

    /// 지금 가야 할 칸
    mutating func target(for game: Game) -> Cell {
        // 맞아서 돌아갔으면 길을 다시 찾는다.
        if game.lives != lives {
            lives = game.lives
            path = []
        }
        if !path.isEmpty {
            let index = Int((game.time - plannedAt) / Solver.tick) + 1
            if index < path.count { return path[index] }
            path = []
        }

        let cell = game.playerCell
        let zone = game.course.zone(atRow: cell.row) ?? game.course.zoneAbove(row: cell.row)
        guard let zone else { return Cell(Board.corridor, 0) }

        if !zone.contains(row: cell.row) {
            // 구간 바로 아랫줄까지 올라가서 멈춘 뒤 길을 찾는다.
            let entry = Cell(Board.corridor, zone.bottom + 1)
            if cell != entry || game.isMoving { return entry }
        }
        guard let route = Solver.route(through: zone, from: cell, at: game.time) else { return cell }
        path = route
        plannedAt = game.time
        return route[min(1, route.count - 1)]
    }
}
