import Foundation

/// 폭발 구간을 지나갈 길이 있는지 따져 보는 계산기.
/// 폭발이 주기적이므로 (칸, 주기 안의 시각)만 보면 된다.
/// 시간을 잘게 나누고, 한 칸 옮기는 동안에는 떠나는 칸과 가는 칸 둘 다에 걸쳐 있다고 본다(실제보다 불리하게).
/// 속도도 실제의 80%로 잡아서, 여기서 길이 있으면 사람 손으로도 여유가 조금 있다.
enum Solver {
    /// 한 칸 옮기는 데 걸린다고 보는 시간
    static let moveTime = 1.0 / (Game.speed * 0.8)
    static let subticks = 3
    static var tick: Double { moveTime / Double(subticks) }

    /// 주기를 틱의 정수배로 맞춘다.
    static func quantize(_ period: Double) -> Double {
        max(1, (period / tick).rounded(.up)) * tick
    }

    static func ticks(in zone: Zone) -> Int {
        max(1, Int((zone.period / tick).rounded()))
    }

    /// 주기 안의 틱마다 터지는 칸
    static func danger(_ zone: Zone) -> [Set<Cell>] {
        let count = ticks(in: zone)
        var danger = Array(repeating: Set<Cell>(), count: count)
        for beat in zone.beats {
            let at = beat.phase * zone.period
            let k = Int((at / tick).rounded(.down))
            // 경계에 걸친 폭발, 한 프레임 늦게 터지는 폭발까지 앞뒤 틱 모두 위험하다고 본다.
            for index in [k - 1, k, k + 1] {
                let lower = Double(index) * tick
                if at >= lower - 0.02 && at <= lower + tick + 1e-9 {
                    danger[((index % count) + count) % count].formUnion(beat.cells)
                }
            }
        }
        return danger
    }

    /// from에서 time에 출발해 방 건너편 통로(top - 1번 줄)에 닿는 가장 빠른 길.
    /// 틱마다 있어야 할(향해야 할) 칸의 목록이다. 길이 없으면 nil.
    static func route(through zone: Zone, from origin: Cell, at time: Double) -> [Cell]? {
        struct State: Hashable {
            var cell: Cell
            var phase: Int
        }
        let count = ticks(in: zone)
        let danger = danger(zone)
        let start = Int((time / tick).rounded(.down))
        func phase(_ k: Int) -> Int { (start + k) % count }
        func allowed(_ cell: Cell) -> Bool {
            // 방 안은 어디든, 방 앞뒤의 통로는 가운데 한 칸만
            guard cell.col >= 0, cell.col < Board.cols else { return false }
            if zone.contains(row: cell.row) { return !zone.walls.contains(cell) }
            return (cell.row == zone.top - 1 || cell.row == zone.bottom + 1) && cell.col == Board.corridor
        }
        guard allowed(origin) else { return nil }

        // arrivals[k]: 틱 k가 시작될 때 처음 닿는 칸과 그 앞 (칸, 틱)
        var arrivals: [Int: [(cell: Cell, from: Cell, at: Int)]] = [0: [(origin, origin, 0)]]
        var parent: [Int: [Cell: (Cell, Int)]] = [:]
        var visited = Set<State>()
        let horizon = count * (zone.height + 4) * Board.cols + 64

        var k = 0
        while k <= horizon {
            defer { k += 1 }
            guard let batch = arrivals[k] else { continue }
            arrivals[k] = nil
            for item in batch {
                let state = State(cell: item.cell, phase: phase(k))
                if visited.contains(state) { continue }
                visited.insert(state)
                parent[k, default: [:]][item.cell] = (item.from, item.at)

                if item.cell.row == zone.top - 1 {
                    var path = Array(repeating: item.cell, count: k + 1)
                    var cell = item.cell
                    var at = k
                    while at > 0, let (from, since) = parent[at]?[cell] {
                        // 옮기는 동안에는 가는 칸을 향한다.
                        for index in (since + 1)...at { path[index] = cell }
                        cell = from
                        at = since
                    }
                    path[0] = origin
                    return path
                }

                if danger[phase(k)].contains(item.cell) { continue }
                arrivals[k + 1, default: []].append((item.cell, item.cell, k))
                let neighbors = [Cell(item.cell.col, item.cell.row - 1), Cell(item.cell.col + 1, item.cell.row),
                                 Cell(item.cell.col - 1, item.cell.row), Cell(item.cell.col, item.cell.row + 1)]
                for next in neighbors where allowed(next) {
                    let safe = (k..<(k + subticks)).allSatisfy {
                        !danger[phase($0)].contains(item.cell) && !danger[phase($0)].contains(next)
                    }
                    if safe { arrivals[k + subticks, default: []].append((next, item.cell, k)) }
                }
            }
        }
        return nil
    }

    /// 아래 안전지대에서 기다리다 들어가면 위 안전지대까지 갈 수 있는지
    static func traversable(_ zone: Zone) -> Bool {
        route(through: zone, from: Cell(Board.corridor, zone.bottom + 1), at: 0) != nil
    }
}
