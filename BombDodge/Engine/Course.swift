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
    case zigzag     // 빗금이 비스듬히 차례차례
    case press      // 양쪽 끝에서 가운데로 조여 오며
    case flow       // 들어온 곳에서부터 길을 따라 흘러가며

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
        case .zigzag: return 32
        case .press: return 42
        case .flow: return 4
        }
    }
}

/// 방의 생김새. 벽(밟을 수 없는 칸)이 길을 만든다. 첫 줄과 끝 줄은 늘 트여 있다.
enum ZoneLayout: String, CaseIterable {
    case open       // 벽 없이 트인 방
    case donut      // 가운데 덩어리를 두고 위아래 두 갈래 길
    case lanes      // 벽 두 줄로 나뉜 세 갈래 길
    case serpentine // 벽을 번갈아 돌아가는 구불구불한 길
    case pillars    // 기둥이 격자로 선 방
    case winding    // 세 칸 너비로 굽이치는 길

    /// 이 스테이지부터 나온다.
    var unlockStage: Int {
        switch self {
        case .open: return 1
        case .donut: return 3
        case .lanes: return 6
        case .serpentine: return 8
        case .pillars: return 11
        case .winding: return 14
        }
    }

    /// 방의 i번째 줄(들어가는 쪽이 0)에서 col 자리가 벽인지
    func isWall(col: Int, index i: Int, height: Int) -> Bool {
        guard i > 0, i < height - 1 else { return false }
        switch self {
        case .open:
            return false
        case .donut:
            return col >= 2 && col <= 4
        case .lanes:
            return col == 2 || col == 4
        case .serpentine:
            guard i % 2 == 1 else { return false }
            return i % 4 == 1 ? col < Board.cols - 2 : col > 1
        case .pillars:
            return i % 2 == 1 && col % 2 == 1
        case .winding:
            let track = [3, 4, 5, 4, 3, 2, 1, 2]
            return abs(col - track[i % track.count]) > 1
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
    /// 겹쳐 놓은 두 번째 패턴 (뒤쪽 스테이지의 겹친 방)
    var overlay: ZonePattern? = nil
    var layout: ZoneLayout = .open
    /// 벽: 밟을 수 없는 칸
    var walls: Set<Cell> = []
    /// 안전 칸: 방 안에 있지만 절대 터지지 않는다. 여기서 박자를 기다린다.
    var safeSpots: Set<Cell> = []

    var bottom: Int { top + height - 1 }

    func contains(row: Int) -> Bool { row >= top && row <= bottom }

    /// beat의 n번째 폭발 시각
    func explodeTime(_ beat: Beat, _ n: Int) -> Double {
        (beat.phase + Double(n)) * period
    }
}

/// 스테이지 하나의 길. 폭탄이 터지는 방(구간)들이 한 칸 너비의 좁은 통로로 이어진다.
/// 길은 통로에서 위·아래·왼쪽으로 꺾이기도 한다(`CourseMap`). 엔진은 길을 곧게 편 좌표로 굴러간다.
/// 통로는 안전지대이고, 맞으면 마지막으로 밟은 통로로 돌아간다. 출발점과 골인 지점도 통로다.
struct Course: Equatable {
    static let stageCount = 60
    static let stagesPerWorld = 10
    static let safeRows = 2
    /// 길이 꺾이는 통로의 길이 (방끼리 겹치지 않게 길다)
    static let turnRows = 6

    /// 스테이지 번호. 오늘의 피하기에서는 난이도와 배경을 정하는 수준(스테이지 번호에 해당)이다.
    let stage: Int
    /// 오늘의 피하기라면 그 날짜(yyyymmdd)
    let daily: Int?
    let rows: Int
    /// 출발점에서 가까운 구간부터
    let zones: [Zone]
    /// 구간마다, 그 구간 앞 통로에서 길이 꺾이는 방향 (0: 곧게, 1: 시계 방향, -1: 반시계 방향)
    let turns: [Int]
    /// 지도 위에 펼친 모습
    let map: CourseMap

    var world: Int { (stage - 1) / Course.stagesPerWorld }
    /// 세계의 마지막 스테이지: 끝에 길고 겹친 방이 나온다.
    var isBoss: Bool { daily == nil && stage % Course.stagesPerWorld == 0 }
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
        guard contains(cell) else { return false }
        guard let zone = zone(atRow: cell.row) else { return cell.col == Board.corridor }
        return !zone.walls.contains(cell)
    }

    /// 방 안의 안전 칸인지
    func isSafeSpot(_ cell: Cell) -> Bool {
        zone(atRow: cell.row)?.safeSpots.contains(cell) ?? false
    }

    /// from에서 to까지 걸어가는 가장 짧은 길 (from 다음 칸부터 to까지). 같은 칸이면 [to], 갈 수 없으면 빈 배열.
    func path(from: Cell, to: Cell) -> [Cell] {
        guard isWalkable(from), isWalkable(to) else { return [] }
        if from == to { return [to] }
        var parent: [Cell: Cell] = [from: from]
        var queue = [from]
        var head = 0
        while head < queue.count {
            let cell = queue[head]
            head += 1
            if cell == to { break }
            for next in [Cell(cell.col, cell.row - 1), Cell(cell.col + 1, cell.row),
                         Cell(cell.col - 1, cell.row), Cell(cell.col, cell.row + 1)]
            where parent[next] == nil && isWalkable(next) {
                parent[next] = cell
                queue.append(next)
            }
        }
        guard parent[to] != nil else { return [] }
        var path = [to]
        while let before = parent[path[0]], before != from { path.insert(before, at: 0) }
        return path
    }

    /// cell에서 가장 가까운 밟을 수 있는 칸
    func nearestWalkable(to cell: Cell) -> Cell? {
        if isWalkable(cell) { return cell }
        var best: Cell?
        for row in max(0, cell.row - 4)...min(rows - 1, cell.row + 4) {
            for col in 0..<Board.cols where isWalkable(Cell(col, row)) {
                if best == nil || Cell(col, row).distance(to: cell) < best!.distance(to: cell) { best = Cell(col, row) }
            }
        }
        return best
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
        self.init(level: stage, seed: UInt64(stage) &* 7919 &+ 12345, daily: nil)
    }

    /// 오늘의 피하기: 날짜(yyyymmdd)만으로 정해진다. 뒤쪽 스테이지 수준의 겹친 방들이 나온다.
    init(daily day: Int) {
        var rng = SeededRandom(seed: UInt64(day) &* 2_654_435_761 &+ 97)
        self.init(level: 38 + rng.int(20), seed: UInt64(day) &* 104_729 &+ 7, daily: day)
    }

    private init(level: Int, seed: UInt64, daily: Int?) {
        stage = level
        self.daily = daily
        var rng = SeededRandom(seed: seed)
        let ease = Double(min(level, Course.stageCount) - 1) / Double(Course.stageCount - 1)
        let boss = daily != nil || level % Course.stagesPerWorld == 0

        let count = daily != nil ? 5 : min(6, 2 + level / 5)
        let unlocked = ZonePattern.allCases.filter { $0.unlockStage <= level }
        let fresh = daily == nil ? ZonePattern.allCases.first { $0.unlockStage == level } : nil

        var patterns: [ZonePattern] = []
        for index in 0..<count {
            // 새 패턴은 첫 구간에서 바로 보여 준다.
            if index == 0, let fresh { patterns.append(fresh); continue }
            let pool = unlocked.filter { $0 != patterns.last }
            patterns.append(pool.isEmpty ? .rows : rng.pick(pool))
        }
        // 뒤로 갈수록 방이 길어진다. 보스 스테이지의 마지막 방은 훨씬 길다.
        var heights = patterns.map { _ in 4 + rng.int(min(5, 2 + level / 12)) }
        if boss { heights[count - 1] = 9 + min(2, level / 25) }

        // 겹친 방: 두 패턴이 한 방에서 같이 돈다. 26스테이지부터 하나, 41부터 둘, 보스 방은 20부터.
        var layered = Set<Int>()
        let wanted = daily != nil ? 2 : (level >= 41 ? 2 : (level >= 26 ? 1 : 0))
        let candidates = rng.shuffled(Array(1..<count))
        for index in candidates.prefix(wanted) { layered.insert(index) }
        if boss, level >= 20 { layered.insert(count - 1) }

        // 길이 꺾이는 곳: 방의 내용과는 다른 난수로 정한다.
        var turnRng = SeededRandom(seed: seed &* 31 &+ 977)
        let plan = Course.planTurns(heights: heights, level: level, rng: &turnRng)
        turns = plan.turns
        map = plan.map
        let gaps = plan.turns.map { $0 == 0 ? Course.safeRows : Course.turnRows }

        let total = plan.map.rows
        rows = total

        var zones: [Zone] = []
        var bottom = total - Course.safeRows - 1
        for (index, (pattern, height)) in zip(patterns, heights).enumerated() {
            let top = bottom - height + 1
            var overlay: ZonePattern?
            if layered.contains(index) {
                overlay = rng.pick([ZonePattern.scatter, .wave, .shutter].filter { $0 != pattern })
            }
            // 생김새: 처음 두 스테이지는 트인 방, 그 뒤로는 열린 것 가운데서 고른다 (트인 방은 가끔만).
            var layout = ZoneLayout.open
            let shapes = ZoneLayout.allCases.filter { $0 != .open && $0.unlockStage <= level }
            if !shapes.isEmpty, rng.int(4) != 0 { layout = rng.pick(shapes) }
            if let first = ZoneLayout.allCases.first(where: { $0.unlockStage == level }), index == count - 1, daily == nil {
                layout = first   // 새 생김새는 마지막 방에서 보여 준다
            }
            zones.append(Course.makeZone(pattern, overlay: overlay, layout: layout, top: top, height: height,
                                         ease: ease, rng: &rng))
            if index + 1 < count { bottom = top - gaps[index + 1] - 1 }
        }
        self.zones = zones
    }

    /// 통로마다 길을 꺾을지 정하고 지도에 펼쳐 본다. 길이 저 자신과 겹치면 다시 뽑는다.
    /// 1스테이지는 곧은 길이고, 그 뒤로는 적어도 한 번은 꺾인다.
    private static func planTurns(heights: [Int], level: Int, rng: inout SeededRandom) -> (turns: [Int], map: CourseMap) {
        let count = heights.count
        func layout(_ turns: [Int], _ early: [Bool]) -> CourseMap {
            let gaps = turns.map { $0 == 0 ? safeRows : turnRows }
            let total = heights.reduce(0, +) + gaps.reduce(0, +) + safeRows
            var rooms: [ClosedRange<Int>] = []
            var pivots: [Int: Int] = [:]
            var bottom = total - safeRows - 1
            for index in 0..<count {
                let top = bottom - heights[index] + 1
                rooms.append(top...bottom)
                if index + 1 < count {
                    // 꺾이는 자리: 방을 나와 두 칸 뒤이거나, 다음 방 두 칸 앞
                    if turns[index + 1] != 0 { pivots[top - (early[index + 1] ? 2 : turnRows - 1)] = turns[index + 1] }
                    bottom = top - gaps[index + 1] - 1
                }
            }
            return CourseMap(rows: total, rooms: rooms, pivots: pivots)
        }
        let straight = Array(repeating: 0, count: count)
        let noEarly = Array(repeating: true, count: count)
        guard level >= 2, count >= 2 else { return (straight, layout(straight, noEarly)) }
        for _ in 0..<40 {
            var turns = straight
            var early = noEarly
            for index in 1..<count {
                // 넷에 셋은 꺾는다.
                if rng.int(4) != 0 { turns[index] = rng.bool() ? 1 : -1 }
                early[index] = rng.bool()
            }
            guard turns.contains(where: { $0 != 0 }) else { continue }
            let map = layout(turns, early)
            if map.isValid { return (turns, map) }
        }
        return (straight, layout(straight, noEarly))
    }

    /// 지나갈 길이 있는지(`Solver`) 확인하고, 없으면 주기를 늘려 다시 만든다.
    private static func makeZone(_ pattern: ZonePattern, overlay: ZonePattern?, layout: ZoneLayout, top: Int,
                                 height: Int, ease: Double, rng: inout SeededRandom) -> Zone {
        let seed = rng.next()
        for attempt in 0..<12 {
            var local = SeededRandom(seed: seed)
            let zone = build(pattern, overlay: overlay, layout: layout, top: top, height: height, ease: ease,
                             slack: 1 + 0.15 * Double(attempt), rng: &local)
            if Solver.traversable(zone) { return zone }
        }
        // 겹친 방이 끝내 안 되면 겹치지 않은 방으로, 그래도 안 되면 트인 방으로
        var local = SeededRandom(seed: seed)
        if overlay != nil {
            return makeZone(pattern, overlay: nil, layout: layout, top: top, height: height, ease: ease, rng: &local)
        }
        if layout != .open {
            return makeZone(pattern, overlay: nil, layout: .open, top: top, height: height, ease: ease, rng: &local)
        }
        // 여기까지 오는 일은 없어야 하지만, 못 지나가는 구간을 내느니 쉬운 구간을 낸다.
        return build(.rows, overlay: nil, layout: .open, top: top, height: height, ease: 0, slack: 1.5, rng: &local)
    }

    private static func build(_ pattern: ZonePattern, overlay: ZonePattern?, layout: ZoneLayout, top: Int, height: Int,
                              ease: Double, slack: Double, rng: inout SeededRandom) -> Zone {
        let bottom = top + height - 1
        // 벽과 바닥. 줄 번호는 들어가는 쪽(bottom)이 0번째다.
        var walls = Set<Cell>()
        var floor: [Cell] = []
        for row in top...bottom {
            for col in 0..<Board.cols {
                if layout.isWall(col: col, index: bottom - row, height: height) {
                    walls.insert(Cell(col, row))
                } else {
                    floor.append(Cell(col, row))
                }
            }
        }
        // 안전 칸: 통로 줄(가운데)과 첫·끝 줄은 피한다. 뒤로 갈수록 줄어든다.
        let spots = floor.filter { $0.col != Board.corridor && $0.row != top && $0.row != bottom }
        let wanted = max(1, Int((Double(height) / 2.5 * (1 - 0.6 * ease)).rounded()))
        let safeSpots = Set(rng.shuffled(spots).prefix(wanted))
        let cells = floor.filter { !safeSpots.contains($0) }
        let entry = Cell(Board.corridor, bottom)

        let baseWarn = 1.0 - 0.42 * ease
        var (period, beats) = beats(pattern, cells: cells, walls: walls, entry: entry, top: top, height: height,
                                    ease: ease, light: false, rng: &rng)
        if let overlay {
            // 두 번째 패턴은 성기게, 박자를 반 박 어긋나게 얹는다.
            let (other, extra) = Course.beats(overlay, cells: cells, walls: walls, entry: entry, top: top,
                                              height: height, ease: ease, light: true, rng: &rng)
            period = max(period, other) * 1.15
            let shift = 0.5 / Double(max(1, extra.count))
            for beat in extra {
                beats.append(Beat(phase: (beat.phase + shift).truncatingRemainder(dividingBy: 1), cells: beat.cells))
            }
        }
        period = Solver.quantize(period * slack)
        let warn = min(baseWarn * (1 + (slack - 1) * 0.5), period * 0.55)
        return Zone(pattern: pattern, top: top, height: height, period: period, warn: warn,
                    beats: beats.filter { !$0.cells.isEmpty }, overlay: overlay, layout: layout,
                    walls: walls, safeSpots: safeSpots)
    }

    /// 패턴 하나의 주기와 폭발들. light면 다른 패턴 위에 얹을 성긴 판.
    /// cells는 터질 수 있는 칸(벽과 안전 칸을 뺀 바닥).
    private static func beats(_ pattern: ZonePattern, cells: [Cell], walls: Set<Cell>, entry: Cell, top: Int,
                              height: Int, ease: Double, light: Bool,
                              rng: inout SeededRandom) -> (Double, [Beat]) {
        let basePeriod = 2.6 - 1.15 * ease
        var period = basePeriod
        var beats: [Beat] = []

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
            let density = light ? 0.14 + 0.06 * ease : 0.3 + 0.2 * ease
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

        case .flow:
            // 들어온 곳에서부터 걸어서 몇 칸 떨어졌는지에 따라, 길을 따라 흘러가듯 차례로 터진다.
            var steps: [Cell: Int] = [entry: 0]
            var queue = [entry]
            var head = 0
            while head < queue.count {
                let cell = queue[head]
                head += 1
                for next in [Cell(cell.col, cell.row - 1), Cell(cell.col + 1, cell.row),
                             Cell(cell.col - 1, cell.row), Cell(cell.col, cell.row + 1)]
                where steps[next] == nil && next.col >= 0 && next.col < Board.cols
                    && next.row >= top && next.row < top + height && !walls.contains(next) {
                    steps[next] = steps[cell]! + 1
                    queue.append(next)
                }
            }
            let count = 4
            period = Double(count) * (0.5 - 0.14 * ease)
            beats = group({ cell, _ in (steps[cell] ?? 0) % count }, count: count)

        case .zigzag:
            // 빗금 네 벌이 차례로 터진다.
            let forward = rng.bool()
            period = 4 * (0.52 - 0.16 * ease)
            beats = group({ cell, index in
                let slant = (cell.col + index) % 4
                return forward ? slant : 3 - slant
            }, count: 4)

        case .press:
            // 양쪽 끝 줄부터 가운데로 조여 오고, 가운데가 터진 뒤 잠깐 쉰다.
            let half = Board.cols / 2
            period = Double(half + 3) * (0.5 - 0.15 * ease)
            for step in 0...half {
                let hit = cells.filter { $0.col == step || $0.col == Board.cols - 1 - step }
                beats.append(Beat(phase: Double(step) / Double(half + 3), cells: Set(hit)))
            }
        }

        return (period, beats)
    }
}
