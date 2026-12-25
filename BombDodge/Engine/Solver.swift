import Foundation

/// 폭발 예정: 이 칸들이 at초에 터진다.
struct Threat: Equatable {
    var cells: Set<Cell>
    var at: Double
}

/// 피할 길이 있는지 따져 보는 계산기.
/// 시간을 잘게 나누고, 한 칸 옮기는 동안에는 떠나는 칸과 가는 칸 둘 다에 걸쳐 있다고 본다(실제보다 불리하게).
/// 속도도 실제의 80%로 잡아서, 여기서 길이 있으면 사람 손으로도 여유가 조금 있다.
enum Solver {
    /// 한 칸 옮기는 데 걸린다고 보는 시간
    static let moveTime = 1.0 / (Game.speed * 0.8)
    static let subticks = 3
    static var tick: Double { moveTime / Double(subticks) }

    /// 틱 k 동안 터지는 칸
    private static func danger(_ threats: [Threat], from start: Double, ticks: Int) -> [Set<Cell>] {
        var danger = Array(repeating: Set<Cell>(), count: ticks)
        for threat in threats {
            let k = Int(((threat.at - start) / tick).rounded(.down))
            // 경계에 걸친 폭발은 앞뒤 틱 모두 위험하다고 본다.
            for index in [k - 1, k, k + 1] where index >= 0 && index < ticks {
                let lower = start + Double(index) * tick
                if threat.at >= lower - 1e-9 && threat.at <= lower + tick + 1e-9 {
                    danger[index].formUnion(threat.cells)
                }
            }
        }
        return danger
    }

    private static func tickCount(_ threats: [Threat], from start: Double) -> Int {
        let last = threats.map(\.at).max() ?? start
        return max(1, Int(((last - start) / tick).rounded(.up)) + 2)
    }

    /// 시작 시각에 각 칸에 서 있을 때 끝까지 살아남을 길이 있는지
    static func survivable(_ threats: [Threat], from start: Double = 0) -> [Cell: Bool] {
        let ticks = tickCount(threats, from: start)
        let danger = danger(threats, from: start, ticks: ticks)
        var alive = Array(repeating: Set(Board.all), count: ticks + subticks + 1)

        for k in stride(from: ticks - 1, through: 0, by: -1) {
            var now = Set<Cell>()
            for cell in Board.all {
                if danger[k].contains(cell) { continue }
                if alive[k + 1].contains(cell) { now.insert(cell); continue }
                for next in Board.neighbors(of: cell) where alive[min(k + subticks, ticks)].contains(next) {
                    let span = k..<min(k + subticks, ticks)
                    if span.allSatisfy({ !danger[$0].contains(cell) && !danger[$0].contains(next) }) {
                        now.insert(cell)
                        break
                    }
                }
            }
            alive[k] = now
        }
        return Dictionary(uniqueKeysWithValues: Board.all.map { ($0, alive[0].contains($0)) })
    }

    /// 칸이 정해진 폭발만 놓고, 어느 칸에서 시작해도 피할 수 있는지.
    /// 플레이어를 겨냥하는 폭발은 경고 시간이 충분하도록 만들어 두므로 따지지 않는다.
    static func survivableFromEverywhere(_ wave: Wave) -> Bool {
        let threats: [Threat] = wave.steps.compactMap { step in
            if case .cells(let cells) = step.shape { return Threat(cells: cells, at: step.explodeAt) }
            return nil
        }
        // 경고가 뜨기 전에는 어디가 터질지 모르므로, 첫 경고가 뜨는 순간부터 센다.
        let start = wave.steps.map(\.at).min() ?? 0
        return threats.isEmpty || survivable(threats, from: start).values.allSatisfy { $0 }
    }

    /// 지금 보이는 폭발을 모두 피하는 길. 틱마다 있어야 할 칸의 목록이다. 길이 없으면 nil.
    /// 끝났을 때 판 가운데에 가까운 길을 고른다.
    static func plan(from origin: Cell, threats: [Threat], now: Double) -> [Cell]? {
        guard !threats.isEmpty else { return [origin] }
        let ticks = tickCount(threats, from: now)
        let danger = danger(threats, from: now, ticks: ticks)

        // best[k][cell]: 틱 k가 시작될 때 cell에 있게 되는 길 중 가장 덜 움직이는 것 (움직인 횟수, 앞 칸, 앞 틱)
        var best: [[Cell: (moves: Int, from: Cell, at: Int)]] = Array(repeating: [:], count: ticks + 1)
        best[0][origin] = (0, origin, 0)

        for k in 0..<ticks {
            // 사전 순회 순서는 실행마다 달라서, 칸 순서대로 돈다 (같은 판이면 같은 길).
            for cell in Board.all {
                guard let state = best[k][cell], !danger[k].contains(cell) else { continue }
                if state.moves < best[k + 1][cell]?.moves ?? .max {
                    best[k + 1][cell] = (state.moves, cell, k)
                }
                let end = min(k + subticks, ticks)
                for next in Board.neighbors(of: cell) where state.moves + 1 < best[end][next]?.moves ?? .max {
                    if (k..<end).allSatisfy({ !danger[$0].contains(cell) && !danger[$0].contains(next) }) {
                        best[end][next] = (state.moves + 1, cell, k)
                    }
                }
            }
        }

        func rank(_ cell: Cell) -> (Int, Int, Int) {
            (cell.distance(to: Board.center), best[ticks][cell]?.moves ?? .max, Board.index(cell))
        }
        guard let goal = best[ticks].keys.min(by: { rank($0) < rank($1) }) else { return nil }

        var path = Array(repeating: goal, count: ticks + 1)
        var cell = goal
        var k = ticks
        while k > 0, let (_, from, at) = best[k][cell] {
            // 옮기는 동안에는 가는 칸을 향한다.
            for index in (at + 1)...k { path[index] = cell }
            cell = from
            k = at
        }
        path[0] = origin
        return path
    }
}
