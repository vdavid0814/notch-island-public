import SwiftUI

/// How a widget that lists things (the clipboard's copies, the apps that used the battery) shares its room out: one under
/// another and, where it is wide, in columns side by side — the first is full before the next one starts, so the newest,
/// or the largest, is always at the top of the first.
nonisolated struct ListColumns: Equatable {
    /// How many things it shows, in how many columns, and how many lines a column has (the last one may be shorter).
    let count: Int
    let columns: Int
    let lines: Int
    /// Between two columns.
    let gap: CGFloat

    /// `wanted` things in no more columns than are `fitting` side by side: in as few as hold them on the `lines` that
    /// read well one under another, closer together where they need it, but on no more than `most`.
    init(_ wanted: Int, fitting: Int, lines: Int, most: Int, gap: CGFloat) {
        columns = max(min(fitting, Self.shared(wanted, by: lines)), 1)
        self.lines = max(min(Self.shared(wanted, by: columns), most), 1)
        count = max(min(wanted, columns * self.lines), 1)
        self.gap = gap
    }

    /// As many things as there are, fewer than the room holds: over as many of the columns that are `fitting` side by side as
    /// they about fill, on no more than `lines` one under another, so little of the width is left empty.
    init(all count: Int, fitting: Int, lines: Int, gap: CGFloat) {
        let count = max(count, 1)
        /// The share of the places in so many columns that stay empty.
        func empty(_ columns: Int) -> CGFloat { 1 - CGFloat(count) / CGFloat(columns * Self.shared(count, by: columns)) }
        let held = (1...max(fitting, 1)).filter { Self.shared(count, by: $0) <= lines }
        let columns = held.last { empty($0) < 0.2 } ?? held.min { empty($0) < empty($1) } ?? max(fitting, 1)
        (self.count, self.columns, self.lines, self.gap) = (count, columns, Self.shared(count, by: columns), gap)
    }

    /// How many columns at least `least` wide go into `width`, up to `most`.
    static func fitting(_ width: CGFloat, least: CGFloat, gap: CGFloat, most: Int) -> Int {
        max(min(Int((width + gap) / (least + gap)), most), 1)
    }

    /// `count` in groups of `size`: how many groups.
    private static func shared(_ count: Int, by size: Int) -> Int { (count + max(size, 1) - 1) / max(size, 1) }

    /// How wide a column is in `width`.
    func width(in width: CGFloat) -> CGFloat { max((width - gap * CGFloat(columns - 1)) / CGFloat(columns), 1) }

    /// Which column a thing (from 0) is in, and on which line of it.
    func place(of index: Int) -> (column: Int, line: Int) { (index / lines, index % lines) }

    /// The one size all lines of a list are set in: `size`, or as much smaller, down to `least`, as it takes to show those
    /// whole that would be cut. (`whole`: how large each is whole. One that is cut even at `least` makes no other smaller.)
    static func size(_ size: CGFloat, least: CGFloat, whole: [CGFloat]) -> CGFloat {
        whole.filter { $0 >= least && $0 < size }.min() ?? size
    }
}
