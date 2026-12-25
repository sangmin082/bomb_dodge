import Foundation

/// 폭발 모양. 플레이어를 겨냥하는 모양은 경고가 뜨는 순간의 위치로 정해진다.
enum BlastShape: Equatable {
    case cells(Set<Cell>)
    /// 플레이어가 선 가로줄과 세로줄 전체
    case crossOnPlayer
    /// 플레이어 둘레 (2r+1)×(2r+1)
    case aroundPlayer(radius: Int)

    var isTargeted: Bool {
        if case .cells = self { return false }
        return true
    }

    func resolve(player: Cell) -> Set<Cell> {
        switch self {
        case .cells(let cells):
            return cells
        case .crossOnPlayer:
            return Set(Board.all.filter { $0.col == player.col || $0.row == player.row })
        case .aroundPlayer(let radius):
            return Set(Board.all.filter { abs($0.col - player.col) <= radius && abs($0.row - player.row) <= radius })
        }
    }
}

/// 한 번의 폭발 예고: 웨이브 시작 뒤 at초에 경고가 뜨고, 그로부터 warn초 뒤에 터진다.
struct WaveStep: Equatable {
    var at: Double
    var warn: Double
    var shape: BlastShape

    var explodeAt: Double { at + warn }
}

enum BlastPattern: String, CaseIterable {
    case scatter    // 무작위 칸
    case rows       // 가로줄 번갈아
    case columns    // 세로줄 번갈아
    case checker    // 체크무늬 번갈아
    case cross      // 플레이어를 겨냥한 십자
    case sweep      // 한쪽 끝에서 밀려오는 줄
    case ring       // 바깥에서 조여 오거나 안에서 퍼지는 고리
    case chase      // 플레이어 둘레를 따라다니는 폭발
    case slalom     // 구멍 하나만 뚫린 줄이 연달아
    case islands    // 안전한 칸 몇 개만 남기고 전부

    /// 이 단계부터 나온다. 처음 나오는 단계에서는 반드시 그 패턴이 나온다.
    var unlockLevel: Int {
        switch self {
        case .scatter: return 1
        case .rows: return 2
        case .columns: return 3
        case .checker: return 4
        case .cross: return 5
        case .sweep: return 6
        case .ring: return 8
        case .chase: return 10
        case .slalom: return 12
        case .islands: return 14
        }
    }
}

struct Wave: Equatable {
    var pattern: BlastPattern
    var steps: [WaveStep]

    /// 마지막 폭발이 터지는 시각
    var duration: Double { steps.map(\.explodeAt).max() ?? 0 }
}

/// 단계에 맞는 웨이브를 만든다.
/// 칸이 정해진 폭발은 어느 칸에서 시작해도 피할 길이 있는지(`Solver`) 확인하고, 없으면 여유를 늘려 다시 만든다.
enum WaveFactory {
    /// 경고부터 폭발까지의 기본 시간. 단계가 오를수록 짧아진다.
    static func warnTime(level: Int) -> Double {
        max(0.62, 1.5 - 0.03 * Double(level - 1))
    }

    static func pattern(level: Int, previous: BlastPattern?, rng: inout SeededRandom) -> BlastPattern {
        if let fresh = BlastPattern.allCases.first(where: { $0.unlockLevel == level }) { return fresh }
        let pool = BlastPattern.allCases.filter { $0.unlockLevel <= level && $0 != previous }
        return pool.isEmpty ? .scatter : rng.pick(pool)
    }

    static func make(level: Int, previous: BlastPattern? = nil, rng: inout SeededRandom) -> Wave {
        let pattern = pattern(level: level, previous: previous, rng: &rng)
        return make(pattern: pattern, level: level, rng: &rng)
    }

    static func make(pattern: BlastPattern, level: Int, rng: inout SeededRandom) -> Wave {
        for attempt in 0..<10 {
            let slack = 1 + 0.15 * Double(attempt)
            let wave = build(pattern, level: level, slack: slack, rng: &rng)
            if Solver.survivableFromEverywhere(wave) { return wave }
        }
        // 여기까지 오는 일은 없어야 하지만, 못 피하는 판을 내느니 쉬운 판을 낸다.
        let safe = Set(Board.all.filter { ($0.col + $0.row) % 2 == 0 })
        return Wave(pattern: pattern, steps: [WaveStep(at: 0, warn: 1.5, shape: .cells(safe))])
    }

    // MARK: - 패턴별 생성

    private static func build(_ pattern: BlastPattern, level: Int, slack: Double, rng: inout SeededRandom) -> Wave {
        let warn = warnTime(level: level) * slack
        var steps: [WaveStep] = []

        switch pattern {
        case .scatter:
            let density = min(0.62, 0.30 + 0.012 * Double(level)) / slack
            let volleys = level < 6 ? 1 : (level < 16 ? 2 : 3)
            let count = max(1, Int(Double(Board.all.count) * density))
            for i in 0..<volleys {
                let cells = Set(rng.shuffled(Board.all).prefix(count))
                steps.append(WaveStep(at: Double(i) * max(0.8, warn) * slack, warn: warn, shape: .cells(cells)))
            }

        case .rows, .columns, .checker:
            let repeats = min(5, 2 + level / 8)
            let gap = max(0.8, warn) * slack
            let first = rng.int(2)
            for i in 0..<repeats {
                let parity = (first + i) % 2
                let cells = Board.all.filter { cell in
                    switch pattern {
                    case .rows: return cell.row % 2 == parity
                    case .columns: return cell.col % 2 == parity
                    default: return (cell.col + cell.row) % 2 == parity
                    }
                }
                steps.append(WaveStep(at: Double(i) * gap, warn: warn, shape: .cells(Set(cells))))
            }

        case .cross:
            let count = min(7, 3 + level / 6)
            let gap = max(0.75, warn)
            for i in 0..<count {
                steps.append(WaveStep(at: Double(i) * gap, warn: max(0.8, warn), shape: .crossOnPlayer))
            }

        case .chase:
            let count = min(9, 4 + level / 5)
            let gap = max(0.55, warn * 0.7)
            for i in 0..<count {
                steps.append(WaveStep(at: Double(i) * gap, warn: max(0.7, warn), shape: .aroundPlayer(radius: 1)))
            }

        case .sweep:
            let vertical = rng.bool()
            let reversed = rng.bool()
            let lines = vertical ? Board.rows : Board.cols
            let gap = max(0.45, 0.7 - 0.01 * Double(level)) * slack
            for i in 0..<lines {
                let line = reversed ? lines - 1 - i : i
                let cells = Board.all.filter { vertical ? $0.row == line : $0.col == line }
                steps.append(WaveStep(at: Double(i) * gap, warn: warn, shape: .cells(Set(cells))))
            }

        case .ring:
            let inward = rng.bool()
            let gap = max(0.6, warn * 0.8) * slack
            // 조여 올 때는 한가운데가, 퍼질 때는 테두리가 안전하게 남는다.
            let order = inward ? Array(0..<Board.maxRing) : Array((1...Board.maxRing).reversed())
            for (i, ring) in order.enumerated() {
                let cells = Board.all.filter { Board.ring(of: $0) == ring }
                steps.append(WaveStep(at: Double(i) * gap, warn: warn, shape: .cells(Set(cells))))
            }

        case .slalom:
            let lines = Board.rows
            let reversed = rng.bool()
            let gap = max(0.5, 0.75 - 0.01 * Double(level)) * slack
            var hole = rng.int(Board.cols - 1)
            for i in 0..<lines {
                let row = reversed ? lines - 1 - i : i
                // 구멍은 두 칸 너비, 줄마다 한 칸까지만 옮겨 간다.
                let cells = Board.all.filter { $0.row == row && $0.col != hole && $0.col != hole + 1 }
                steps.append(WaveStep(at: Double(i) * gap, warn: warn, shape: .cells(Set(cells))))
                hole = min(Board.cols - 2, max(0, hole + rng.int(3) - 1))
            }

        case .islands:
            let count = max(1, 3 - level / 12)
            let islands = Set(rng.shuffled(Board.all).prefix(count))
            let farthest = Board.all.map { cell in islands.map { cell.distance(to: $0) }.min() ?? 0 }.max() ?? 0
            // 가장 먼 칸에서도 닿을 수 있을 만큼 기다려 준다.
            let needed = Double(farthest) * Solver.moveTime * 1.2 + 0.4
            steps.append(WaveStep(at: 0, warn: max(warn, needed * slack),
                                  shape: .cells(Set(Board.all).subtracting(islands))))
        }

        return Wave(pattern: pattern, steps: steps)
    }
}
