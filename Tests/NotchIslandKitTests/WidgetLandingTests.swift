import CoreGraphics
import Testing
@testable import NotchIslandKit

/// Where a widget lands: under the pointer, in the largest size the room there is allows, no larger than it comes in.
@MainActor struct WidgetLandingTests {
    private static let grid = BoardGrid(columns: 12, rows: 3, gap: 5)

    /// A board full but for `free`.
    private func board(free: [GridRect]) -> WidgetBoard {
        var widgets: [IslandWidget] = []
        for row in 0..<3 {
            for column in 0..<12 {
                let cell = GridRect(column: column, row: row, width: 1, height: 1)
                if !free.contains(where: { $0.intersects(cell) }) { widgets.append(IslandWidget(kind: .wifi, frame: cell, options: [])) }
            }
        }
        return WidgetBoard(widgets: widgets, grid: Self.grid)
    }

    private func cell(_ column: Int, _ row: Int) -> GridRect { GridRect(column: column, row: row, width: 1, height: 1) }

    @Test func theLastFreeCellTakesAnyKindThatCanBeOneCell() {
        for kind in IslandWidgetKind.allCases {
            var board = board(free: [cell(7, 1)])
            let id = board.add(kind)
            guard Self.grid.minimum(for: kind) == GridSize(width: 1, height: 1) else { #expect(id == nil, "\(kind.rawValue)"); continue }
            #expect(id.flatMap(board.widget)?.frame == cell(7, 1), "\(kind.rawValue)")
        }
    }

    @Test func aWidgetWithRoomForItComesAtItsOwnSize() {
        for kind in IslandWidgetKind.allCases {
            var board = WidgetBoard(widgets: [], grid: Self.grid)
            let id = board.add(kind)
            #expect(id.flatMap(board.widget)?.frame.size == Self.grid.defaultSize(for: kind), "\(kind.rawValue)")
        }
    }

    /// The largest size that fits, whichever way it lies: none that fits is larger, nor as large and nearer to its own shape.
    @Test func withTooLittleRoomItIsAsLargeAsThatIs() {
        for free in [GridRect(column: 2, row: 1, width: 2, height: 1), GridRect(column: 4, row: 0, width: 1, height: 3),
                     GridRect(column: 5, row: 0, width: 3, height: 2), GridRect(column: 0, row: 2, width: 12, height: 1)] {
            let board = board(free: [free])
            for kind in IslandWidgetKind.allCases {
                var added = board
                let lower = Self.grid.minimum(for: kind), wanted = Self.grid.defaultSize(for: kind)
                let id = added.add(kind)
                #expect((id != nil) == (lower.width <= free.width && lower.height <= free.height), "\(kind.rawValue) in \(free)")
                guard let size = id.flatMap(added.widget)?.frame.size else { continue }
                let upper = Self.grid.maximum(for: kind), most = wanted.width * wanted.height
                func area(_ size: GridSize) -> Int { size.width * size.height }
                func away(_ size: GridSize) -> Int { abs(size.width - wanted.width) + abs(size.height - wanted.height) }
                let fitting = (lower.width...min(upper.width, free.width)).flatMap { width in
                    (lower.height...min(upper.height, free.height)).map { GridSize(width: width, height: $0) }
                }.filter { area($0) <= most }
                #expect(fitting.contains(size), "\(kind.rawValue) in \(free)")
                #expect(!fitting.contains { area($0) > area(size) || area($0) == area(size) && away($0) < away(size) }, "\(kind.rawValue) \(size) in \(free)")
            }
        }
    }

    /// Wide gaps take a wide one, tall ones a tall one, not a corner of it.
    @Test func aGapOfAnotherShapeIsFilled() {
        func size(_ kind: IslandWidgetKind, in free: GridRect) -> GridSize? {
            var board = board(free: [free])
            return board.add(kind).flatMap(board.widget)?.frame.size
        }
        // They come as 3×1, 2×1, 7×2 and 5×2.
        #expect(size(.battery, in: GridRect(column: 4, row: 0, width: 1, height: 3)) == GridSize(width: 1, height: 3))
        #expect(size(.wifi, in: GridRect(column: 4, row: 0, width: 1, height: 3)) == GridSize(width: 1, height: 2))
        #expect(size(.fanControl, in: GridRect(column: 1, row: 0, width: 4, height: 3)) == GridSize(width: 4, height: 3))
        #expect(size(.timer, in: GridRect(column: 0, row: 2, width: 12, height: 1)) == GridSize(width: 10, height: 1))
    }

    @Test func droppedOnASmallGapItTakesThatNotALargerOneElsewhere() {
        let board = board(free: [cell(3, 0), GridRect(column: 6, row: 0, width: 4, height: 3)])
        let size = Self.grid.defaultSize(for: .battery), anchor = GridRect(column: 3, row: 0, width: size.width, height: size.height)
        #expect(board.landing(of: .battery, at: anchor, over: cell(3, 0)) == cell(3, 0))
        #expect(board.landing(of: .battery, at: GridRect(column: 7, row: 1, width: size.width, height: size.height), over: cell(7, 1))?.size == size)
    }

    @Test func nearItsPlaceItMovesOverRatherThanShrinks() {
        let free = GridRect(column: 4, row: 1, width: 2, height: 2), board = board(free: [free])
        let anchor = GridRect(column: 5, row: 1, width: 2, height: 2)
        #expect(board.landing(of: .battery, at: anchor, over: cell(5, 1)) == free)
    }

    @Test func overAnotherWidgetItHasNoPlaceOfItsOwn() {
        let board = board(free: [cell(3, 0)])
        #expect(board.landing(of: .battery, at: GridRect(column: 8, row: 0, width: 2, height: 2), over: cell(8, 0)) == nil)
        #expect(board.nearest(.battery, to: GridRect(column: 8, row: 0, width: 2, height: 2)) == cell(3, 0))
    }

    @Test func aMovedWidgetFitsWhereItIsLetGoAndIsItselfAgainWithRoom() {
        var board = WidgetBoard(widgets: [IslandWidget(kind: .battery, frame: GridRect(column: 0, row: 0, width: 2, height: 2), options: IslandWidgetKind.battery.defaultOptions),
                                          IslandWidget(kind: .wifi, frame: GridRect(column: 5, row: 0, width: 2, height: 1), options: []),
                                          IslandWidget(kind: .bluetooth, frame: GridRect(column: 8, row: 0, width: 2, height: 2), options: [])], grid: Self.grid)
        let id = board.widgets[0].id
        // Its own place does not stand in its way.
        #expect(board.landing(of: .battery, at: GridRect(column: 1, row: 0, width: 2, height: 2), over: cell(1, 0), excluding: id) == GridRect(column: 1, row: 0, width: 2, height: 2))
        let small = board.landing(of: .battery, at: GridRect(column: 7, row: 0, width: 2, height: 2), over: cell(7, 0), excluding: id)
        #expect(small == GridRect(column: 7, row: 0, width: 1, height: 3))
        guard let small else { return }
        board.update(id) { $0.setOffset(ElementOffset(x: 3, y: 2), of: .batteryRing); $0.designSize = GridSize(width: 2, height: 2) }
        let before = board.widget(id)
        let hasLanded = board.setFrame(small, for: id), isBack = board.setFrame(GridRect(column: 0, row: 0, width: 2, height: 2), for: id)
        #expect(hasLanded && isBack)
        #expect(board.widget(id)?.offsets == before?.offsets)
    }

    /// Every point of the board is in the cell drawn there; past its edge, in none.
    @Test func thePointersCell() {
        let geometry = WidgetBoardGeometry(size: CGSize(width: 568, height: 138), grid: Self.grid)
        for row in 0..<3 {
            for column in 0..<12 {
                let rect = geometry.frame(for: cell(column, row))
                #expect(geometry.cell(at: CGPoint(x: rect.midX, y: rect.midY)) == cell(column, row))
                #expect(geometry.cell(at: CGPoint(x: rect.minX + 0.5, y: rect.maxY - 0.5)) == cell(column, row))
            }
        }
        for point in [CGPoint(x: -1, y: 20), CGPoint(x: 20, y: 150), CGPoint(x: 580, y: 20), CGPoint(x: 20, y: -1)] { #expect(geometry.cell(at: point) == nil) }
    }
}
