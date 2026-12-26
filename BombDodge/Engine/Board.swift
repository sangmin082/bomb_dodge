import Foundation

/// 판 위의 한 칸. col은 왼쪽부터 0, row는 맨 위(골인 지점)부터 0.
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

/// 길의 너비. 길이는 스테이지(`Course`)마다 다르다.
enum Board {
    static let cols = 7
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
