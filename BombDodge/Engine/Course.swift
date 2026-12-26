import Foundation

/// 폭발 구간의 패턴. 모두 일정한 주기로 되풀이된다.
enum ZonePattern: String, CaseIterable {
    case rows       // 가로줄이 한 줄 걸러 번갈아
    case gates      // 구멍 뚫린 벽이 줄줄이
    case columns    // 세로줄이 한 줄 걸러 번갈아
    case checker    // 체크무늬 번갈아
    case wave       // 줄이 위나 아래로 차례차례
    case scatter    // 정해진 칸 묶음이 돌아가며
    case shutter    // 세로줄이 옆으로 차례차례
    case lattice    // 격자 줄이 돌아가며
    case patrol     // 세 칸짜리 덩어리가 좌우로 오가며
    case diamond    // 가운데에서 마름모로 퍼지며

    /// 이 스테이지에서 처음 나온다.
    var unlockStage: Int {
        switch self {
        case .rows: return 1
        case .gates: return 2
        case .columns: return 3
        case .checker: return 5
        case .wave: return 7
        case .scatter: return 9
        case .shutter: return 12
        case .lattice: return 15
        case .patrol: return 19
        case .diamond: return 24
        }
    }
}

/// 주기 안의 한 번의 폭발: 주기의 phase(0..<1) 지점마다 cells가 터진다.
struct Beat: Equatable {
    var phase: Double
    var cells: Set<Cell>
}

/// 폭발 구간. top..bottom 줄을 차지하고, period초마다 같은 폭발이 되풀이된다.
struct Zone: Equatable {
    var pattern: ZonePattern
    var top: Int
    var height: Int
    var period: Double
    /// 터지기 이만큼 전에 폭탄이 놓인다.
    var warn: Double
    var beats: [Beat]

    var bottom: Int { top + height - 1 }

    func contains(row: Int) -> Bool { row >= top && row <= bottom }

    /// beat의 n번째 폭발 시각
    func explodeTime(_ beat: Beat, _ n: Int) -> Double {
        (beat.phase + Double(n)) * period
    }
}

/// 스테이지 하나의 길. 폭탄이 터지는 방(구간)들이 한 칸 너비의 좁은 통로로 이어진다.
/// 통로(두 칸)는 안전지대이고, 맞으면 마지막으로 밟은 통로로 돌아간다. 출발점과 골인 지점도 통로다.
struct Course: Equatable {
    static let stageCount = 60
    static let stagesPerWorld = 10
    static let safeRows = 2

    let stage: Int
    let rows: Int
    /// 출발점에서 가까운 구간부터
    let zones: [Zone]

    var world: Int { (stage - 1) / Course.stagesPerWorld }
    var start: Cell { Cell(Board.corridor, rows - 1) }

    func contains(_ cell: Cell) -> Bool {
        cell.col >= 0 && cell.col < Board.cols && cell.row >= 0 && cell.row < rows
    }

    func zone(atRow row: Int) -> Zone? {
        zones.first { $0.contains(row: row) }
    }

    func isSafe(row: Int) -> Bool { zone(atRow: row) == nil }

    /// 밟을 수 있는 칸: 방 안은 어디든, 통로는 가운데 한 칸
    func isWalkable(_ cell: Cell) -> Bool {
        contains(cell) && (cell.col == Board.corridor || !isSafe(row: cell.row))
    }
    func isGoal(row: Int) -> Bool { row < Course.safeRows }

    /// row보다 위에 있는 가장 가까운 폭발 구간
    func zoneAbove(row: Int) -> Zone? {
        zones.first { $0.bottom < row }
    }

    /// 안전지대의 줄 row에서 맞았을 때 돌아올 자리: 그 안전지대의 아랫줄 가운데
    func checkpoint(forRow row: Int) -> Cell {
        var bottom = row
        while bottom + 1 < rows, isSafe(row: bottom + 1) { bottom += 1 }
        return Cell(Board.corridor, bottom)
    }

    /// 0(출발) → 1(골인)
    func progress(y: Double) -> Double {
        let span = Double(rows - Course.safeRows) - 0.5
        return min(1, max(0, (Double(rows) - 0.5 - y) / span))
    }

    // MARK: - 만들기

    /// 스테이지 번호만으로 정해진다 (누구에게나 같은 길).
    init(stage: Int) {
        self.stage = stage
        var rng = SeededRandom(seed: UInt64(stage) &* 7919 &+ 12345)
        let ease = Double(min(stage, Course.stageCount) - 1) / Double(Course.stageCount - 1)

        let count = min(6, 2 + stage / 5)
        let unlocked = ZonePattern.allCases.filter { $0.unlockStage <= stage }
        let fresh = ZonePattern.allCases.first { $0.unlockStage == stage }

        var patterns: [ZonePattern] = []
        for index in 0..<count {
            // 새 패턴은 첫 구간에서 바로 보여 준다.
            if index == 0, let fresh { patterns.append(fresh); continue }
            let pool = unlocked.filter { $0 != patterns.last }
            patterns.append(pool.isEmpty ? .rows : rng.pick(pool))
        }
        let heights = patterns.map { _ in 4 + rng.int(min(4, 2 + stage / 15)) }

        let total = heights.reduce(0, +) + Course.safeRows * (count + 1)
        rows = total

        var zones: [Zone] = []
        var bottom = total - Course.safeRows - 1
        for (pattern, height) in zip(patterns, heights) {
            let top = bottom - height + 1
            zones.append(Course.makeZone(pattern, top: top, height: height, ease: ease, rng: &rng))
            bottom = top - Course.safeRows - 1
        }
        self.zones = zones
    }

    /// 지나갈 길이 있는지(`Solver`) 확인하고, 없으면 주기를 늘려 다시 만든다.
    private static func makeZone(_ pattern: ZonePattern, top: Int, height: Int, ease: Double,
                                 rng: inout SeededRandom) -> Zone {
        let seed = rng.next()
        for attempt in 0..<12 {
            var local = SeededRandom(seed: seed)
            let zone = build(pattern, top: top, height: height, ease: ease,
                             slack: 1 + 0.15 * Double(attempt), rng: &local)
            if Solver.traversable(zone) { return zone }
        }
        // 여기까지 오는 일은 없어야 하지만, 못 지나가는 구간을 내느니 쉬운 구간을 낸다.
        var local = SeededRandom(seed: seed)
        return build(.rows, top: top, height: height, ease: 0, slack: 1.5, rng: &local)
    }

    private static func build(_ pattern: ZonePattern, top: Int, height: Int, ease: Double, slack: Double,
                              rng: inout SeededRandom) -> Zone {
        let basePeriod = 2.6 - 1.0 * ease
        let baseWarn = 1.0 - 0.38 * ease
        var period = basePeriod
        var beats: [Beat] = []

        let cells: [Cell] = (0..<height).flatMap { index in (0..<Board.cols).map { Cell($0, top + index) } }
        func group(_ key: (Cell, Int) -> Int?, count: Int) -> [Beat] {
            (0..<count).map { k in
                Beat(phase: Double(k) / Double(count), cells: Set(cells.filter { key($0, $0.row - top) == k }))
            }
        }

        switch pattern {
        case .rows:
            beats = group({ _, index in index % 2 }, count: 2)

        case .columns:
            beats = group({ cell, _ in cell.col % 2 }, count: 2)

        case .checker:
            beats = group({ cell, index in (cell.col + index) % 2 }, count: 2)

        case .gates:
            period = basePeriod * 0.8
            // 한 줄 걸러 벽. 벽마다 두 칸짜리 구멍이 있고, 벽 사이 줄은 터지지 않는다.
            for (order, index) in stride(from: 0, to: height, by: 2).enumerated() {
                let hole = rng.int(Board.cols - 1)
                let wall = cells.filter { $0.row - top == index && $0.col != hole && $0.col != hole + 1 }
                beats.append(Beat(phase: (Double(order) * 0.37).truncatingRemainder(dividingBy: 1), cells: Set(wall)))
            }

        case .wave:
            let down = rng.bool()
            period = Double(height) * (0.55 - 0.2 * ease)
            beats = group({ _, index in down ? index : height - 1 - index }, count: height)

        case .shutter:
            let right = rng.bool()
            period = Double(Board.cols) * (0.42 - 0.14 * ease)
            beats = group({ cell, _ in right ? cell.col : Board.cols - 1 - cell.col }, count: Board.cols)

        case .scatter:
            let density = 0.3 + 0.2 * ease
            let count = max(1, Int(Double(cells.count) * density))
            beats = (0..<3).map { k in
                Beat(phase: Double(k) / 3, cells: Set(rng.shuffled(cells).prefix(count)))
            }

        case .lattice:
            period = basePeriod * 1.1
            for k in 0..<3 {
                let lines = cells.filter { (cell: Cell) -> Bool in
                    cell.col % 3 == k || (cell.row - top) % 3 == k
                }
                beats.append(Beat(phase: Double(k) / 3.0, cells: Set(lines)))
            }

        case .patrol:
            // 두 줄마다 세 칸 너비 덩어리가 좌우로 오간다. 층마다 반대로 움직인다.
            let track = [0, 1, 2, 3, 4, 3, 2, 1]
            period = Double(track.count) * (0.36 - 0.1 * ease)
            for step in 0..<track.count {
                let hit = cells.filter { (cell: Cell) -> Bool in
                    let layer = (cell.row - top) / 2
                    let left = track[(step + layer * 4) % track.count]
                    return cell.col >= left && cell.col < left + 3
                }
                beats.append(Beat(phase: Double(step) / Double(track.count), cells: Set(hit)))
            }

        case .diamond:
            let center = Cell(Board.cols / 2, top + height / 2)
            let farthest = cells.map { $0.distance(to: center) }.max() ?? 0
            let steps = farthest + 3
            period = Double(steps) * (0.4 - 0.12 * ease)
            for distance in 0...farthest {
                let ring = cells.filter { $0.distance(to: center) == distance }
                beats.append(Beat(phase: Double(distance) / Double(steps), cells: Set(ring)))
            }
        }

        period = Solver.quantize(period * slack)
        let warn = min(baseWarn * (1 + (slack - 1) * 0.5), period * 0.55)
        return Zone(pattern: pattern, top: top, height: height, period: period, warn: warn,
                    beats: beats.filter { !$0.cells.isEmpty })
    }
}
