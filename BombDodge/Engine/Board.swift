import Foundation

/// 판 위의 한 칸. col은 왼쪽부터, row는 위부터 0.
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

/// 판 크기와 칸 계산. 세로 화면에 맞춘 7×9.
enum Board {
    static let cols = 7
    static let rows = 9

    static let all: [Cell] = (0..<rows).flatMap { row in (0..<cols).map { Cell($0, row) } }
    static let center = Cell(cols / 2, rows / 2)

    static func contains(_ cell: Cell) -> Bool {
        cell.col >= 0 && cell.col < cols && cell.row >= 0 && cell.row < rows
    }

    static func index(_ cell: Cell) -> Int { cell.row * cols + cell.col }

    /// 상하좌우로 붙은 칸
    static func neighbors(of cell: Cell) -> [Cell] {
        [Cell(cell.col + 1, cell.row), Cell(cell.col - 1, cell.row),
         Cell(cell.col, cell.row + 1), Cell(cell.col, cell.row - 1)].filter(contains)
    }

    /// 가장자리에서 몇 겹 안쪽인지 (테두리가 0)
    static func ring(of cell: Cell) -> Int {
        min(cell.col, cell.row, cols - 1 - cell.col, rows - 1 - cell.row)
    }

    static let maxRing = (min(cols, rows) - 1) / 2
}

/// 판 위의 연속 좌표. 칸 (c, r)의 중심은 (c + 0.5, r + 0.5).
struct Vec: Equatable {
    var x: Double
    var y: Double

    static let zero = Vec(x: 0, y: 0)

    var length: Double { (x * x + y * y).squareRoot() }

    /// 길이가 1을 넘으면 1로 줄인다 (조이스틱 입력)
    var clamped: Vec {
        let l = length
        return l > 1 ? Vec(x: x / l, y: y / l) : self
    }

    var cell: Cell {
        Cell(min(Board.cols - 1, max(0, Int(x.rounded(.down)))),
             min(Board.rows - 1, max(0, Int(y.rounded(.down)))))
    }

    static func center(of cell: Cell) -> Vec {
        Vec(x: Double(cell.col) + 0.5, y: Double(cell.row) + 0.5)
    }
}
