import Foundation

/// 화면에 펼친 지도 위의 한 칸. x는 오른쪽, y는 아래쪽으로 커진다. 출발점이 (0, 0).
struct Spot: Hashable {
    var x: Int
    var y: Int
}

/// 길이 나아가는 방향 (지도 위에서)
struct Heading: Hashable {
    var dx: Int
    var dy: Int

    static let right = Heading(dx: 1, dy: 0)
    static let left = Heading(dx: -1, dy: 0)
    static let up = Heading(dx: 0, dy: -1)
    static let down = Heading(dx: 0, dy: 1)

    /// +1이면 시계 방향(오른쪽 → 아래), -1이면 반시계 방향(오른쪽 → 위)으로 꺾는다.
    func turned(_ turn: Int) -> Heading {
        switch turn {
        case 1: return Heading(dx: -dy, dy: dx)
        case -1: return Heading(dx: dy, dy: -dx)
        default: return self
        }
    }

    /// 방의 너비 방향 (col이 커지는 쪽)
    var normal: Heading { Heading(dx: -dy, dy: dx) }
}

/// 길(`Course`)을 지도 위에 펼친 모습. 엔진은 길을 곧게 편 좌표(`Cell`, `Vec`)로 굴러가고,
/// 통로에서 길이 위·아래·왼쪽으로 꺾이는 것은 이 지도가 맡는다. 방은 통째로 돌려 놓일 뿐 생김새는 그대로다.
struct CourseMap: Equatable {
    let rows: Int
    /// 길이 꺾이는 통로 줄
    let pivots: [Int: Int]
    /// 줄마다 가운데(통로 자리) 칸이 놓인 곳
    private(set) var centers: [Spot] = []
    /// 그 줄로 들어올 때와 나갈 때의 방향 (꺾이는 줄에서만 다르다)
    private(set) var into: [Heading] = []
    private(set) var out: [Heading] = []
    /// 지도 위의 칸 → 길 위의 칸 (방의 벽 자리도 들어 있다)
    private(set) var cells: [Spot: Cell] = [:]
    /// 길이 저 자신과 겹치거나 맞닿지 않는지
    private(set) var isValid = true

    /// rooms는 방이 차지하는 줄들, pivots는 꺾이는 통로 줄과 꺾는 방향.
    init(rows: Int, rooms: [ClosedRange<Int>], pivots: [Int: Int]) {
        self.rows = rows
        self.pivots = pivots
        centers = Array(repeating: Spot(x: 0, y: 0), count: rows)
        into = Array(repeating: .right, count: rows)
        out = Array(repeating: .right, count: rows)

        var heading = Heading.right
        var center = Spot(x: 0, y: 0)
        for row in stride(from: rows - 1, through: 0, by: -1) {
            centers[row] = center
            into[row] = heading
            let isRoom = rooms.contains { $0.contains(row) }
            if !isRoom, let turn = pivots[row] { heading = heading.turned(turn) }
            out[row] = heading

            let normal = into[row].normal
            for col in isRoom ? Array(0..<Board.cols) : [Board.corridor] {
                let offset = col - Board.corridor
                let spot = Spot(x: center.x + offset * normal.dx, y: center.y + offset * normal.dy)
                // 먼저 놓인 다른 구간과 겹치거나 바로 붙으면 안 된다 (한 칸은 띄운다).
                for dy in -1...1 {
                    for dx in -1...1 {
                        if let other = cells[Spot(x: spot.x + dx, y: spot.y + dy)], abs(other.row - row) > 2 {
                            isValid = false
                        }
                    }
                }
                cells[spot] = Cell(col, row)
            }
            center = Spot(x: center.x + heading.dx, y: center.y + heading.dy)
        }
    }

    /// 길 위의 칸이 지도에서 놓인 곳
    func spot(of cell: Cell) -> Spot {
        let row = min(rows - 1, max(0, cell.row))
        let normal = into[row].normal
        let offset = cell.col - Board.corridor
        return Spot(x: centers[row].x + offset * normal.dx, y: centers[row].y + offset * normal.dy)
    }

    /// 그 줄에서 길이 나아가는 방향
    func heading(atRow row: Int) -> Heading {
        out[min(rows - 1, max(0, row))]
    }

    /// 길 위의 연속 좌표 → 지도 위의 연속 좌표 (칸 (x, y)의 중심은 (x + 0.5, y + 0.5))
    func point(_ position: Vec) -> Vec {
        let row = min(rows - 1, max(0, Int(position.y.rounded(.down))))
        // 줄 가운데에서 출발점 쪽으로 얼마나 물러나 있는지
        let back = position.y - (Double(row) + 0.5)
        let heading = back > 0 ? into[row] : out[row]
        var side = position.x - (Double(Board.corridor) + 0.5)
        // 꺾이는 자리 근처에서는 통로 가운데로 모아, 모퉁이를 돌 때 자리가 튀지 않게 한다.
        for pivot in (row - 1)...(row + 1) where pivots[pivot] != nil {
            side *= min(1, abs(position.y - (Double(pivot) + 0.5)))
        }
        let normal = heading.normal
        return Vec(x: Double(centers[row].x) + 0.5 - back * Double(heading.dx) + side * Double(normal.dx),
                   y: Double(centers[row].y) + 0.5 - back * Double(heading.dy) + side * Double(normal.dy))
    }

    /// 길 위에서의 움직임(방향)이 지도에서는 어느 쪽인지
    func direction(_ facing: Vec, atRow row: Int) -> Vec {
        let heading = heading(atRow: row)
        let normal = heading.normal
        return Vec(x: -facing.y * Double(heading.dx) + facing.x * Double(normal.dx),
                   y: -facing.y * Double(heading.dy) + facing.x * Double(normal.dy))
    }

    /// 지도 위의 점 아래에 있는 칸. 길 밖이면 가장 가까운 칸.
    func cell(nearX x: Double, y: Double) -> Cell? {
        if let exact = cells[Spot(x: Int(x.rounded(.down)), y: Int(y.rounded(.down)))] { return exact }
        var best: Cell?
        var bestDistance = Double.infinity
        for (spot, cell) in cells {
            let dx = Double(spot.x) + 0.5 - x
            let dy = Double(spot.y) + 0.5 - y
            let distance = dx * dx + dy * dy
            // 거리가 같으면 늘 같은 칸을 고른다.
            if distance < bestDistance - 1e-9
                || (abs(distance - bestDistance) <= 1e-9 && best.map({ (cell.row, cell.col) < ($0.row, $0.col) }) == true) {
                best = cell
                bestDistance = distance
            }
        }
        return best
    }
}
