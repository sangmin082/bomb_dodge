import Foundation

/// 판 위의 한 칸. row는 가는 방향의 줄로, 골인 지점이 0이고 출발점이 가장 크다. col은 그 줄 안에서의 자리.
/// 엔진은 길을 곧게 편 이 좌표로 굴러가고, 화면에는 `CourseMap`이 펼친 대로 그린다 (통로에서 위·아래·왼쪽으로 꺾인다).
struct Cell: Hashable {
    var col: Int
    var row: Int

    init(_ col: Int, _ row: Int) {
        self.col = col
        self.row = row
    }

    func distance(to other: Cell) -> Int {
        abs(col - other.col) + abs(row - other.row)
    }
}

/// 방의 너비(가는 방향에 수직). 길이는 스테이지(`Course`)마다 다르다.
enum Board {
    static let cols = 7
    /// 방과 방을 잇는 통로가 지나는 자리
    static let corridor = cols / 2
}

/// 판 위의 연속 좌표. 칸 (c, r)의 중심은 (c + 0.5, r + 0.5).
struct Vec: Equatable {
    var x: Double
    var y: Double

    static let zero = Vec(x: 0, y: 0)

    var length: Double { (x * x + y * y).squareRoot() }

    var cell: Cell {
        Cell(min(Board.cols - 1, max(0, Int(x.rounded(.down)))), Int(y.rounded(.down)))
    }

    static func center(of cell: Cell) -> Vec {
        Vec(x: Double(cell.col) + 0.5, y: Double(cell.row) + 0.5)
    }
}
