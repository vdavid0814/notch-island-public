import SwiftUI

/// The clipboard: a line for each of the last copies, spread evenly from margin to margin, the symbols in a column of
/// their own before the texts — in a wide widget two or three such columns side by side, the newest copies down the first.
/// On one row, and where there are fewer copies than lines, each has as many lines as its share of the height holds. One
/// copy alone in a taller widget is its symbol at the top and as much of it as fits under it.
nonisolated enum ClipboardLayout {
    enum Arrangement: Int { case list, one, twoColumns, threeColumns, fourColumns }

    /// The copies it may show: as many as three columns hold in the tallest widget.
    static let rows = 1...15
    /// From one line to the next where nothing sets how many there are, and the least it comes to.
    private static let pitch: CGFloat = 24.5, leastPitch: CGFloat = 14
    /// A column reads well from this on, in letters of `listSize`: a symbol and some fifteen of them. On one row, where each
    /// copy has two lines, less will do.
    private static let leastColumn: CGFloat = 120, leastOnRow: CGFloat = 96
    private static let columnGap: CGFloat = 12
    private static let listSize: CGFloat = 13.5
    /// From a copy's last line to the next one's capitals, at the least.
    private static let between: CGFloat = 9
    /// All lines get smaller together, down to this share of their size, where each copy is whole on its line then, and stay as
    /// large as in a narrower widget where one is too long for that; where each has several, only a little, for another that is.
    private static let leastShare: CGFloat = 0.8, littleShare: CGFloat = 0.9

    static func arrangement(_ widget: IslandWidget, _ room: WidgetRoom) -> Arrangement {
        arrangement(columns(widget, room), room)
    }

    private static func arrangement(_ columns: ListColumns, _ room: WidgetRoom) -> Arrangement {
        if columns.count == 1, room.height >= 56 { return .one }
        return [.list, .twoColumns, .threeColumns, .fourColumns][min(columns.columns, 4) - 1]
    }

    /// The letters' size where `lines` share the height; on one row, where each copy has two lines.
    private static func size(_ room: WidgetRoom, lines: Int) -> CGFloat {
        lines == 1 ? LayoutKit.points(room.height, 0.465, 11...15) : LayoutKit.points(room.height / CGFloat(lines), 0.52, 9.5...15)
    }

    /// The lines that read well one under another in `room`.
    private static func held(_ room: WidgetRoom, _ pitch: CGFloat) -> Int { max(Int(room.height / pitch), 1) }

    /// As many copies as set; else as many as there are lines for in all its columns. No more than were copied (`WidgetRoom
    /// .hidden`): they share the room then, unless they were arranged by hand.
    private static func columns(_ widget: IslandWidget, _ room: WidgetRoom) -> ListColumns {
        let lines = held(room, pitch), isOne = lines == 1, least = (isOne ? leastOnRow : leastColumn) * max(size(room, lines: lines) / listSize, 1)
        let fitting = ListColumns.fitting(room.letters.width, least: least, gap: columnGap, most: isOne ? 4 : 3)
        let copies = widget.hasPlacedParts ? nil : rows.first { room.hidden.contains(.clipText($0)) }.map { $0 - 1 }
        if widget.config.count == nil, let copies, copies < lines * fitting { return ListColumns(all: copies, fitting: fitting, lines: lines, gap: columnGap) }
        let wanted = min(widget.config.count ?? lines * fitting, copies ?? rows.upperBound)
        // One row stays one line (`setting` has the one middle), where more were set than its columns hold too.
        return ListColumns(wanted, fitting: fitting, lines: lines, most: isOne ? 1 : held(room, leastPitch), gap: columnGap)
    }

    /// How many copies it shows at its size on a page's own cells (Settings' stepper).
    static func count(_ widget: IslandWidget) -> Int {
        columns(widget, WidgetRoom(outer: WidgetZoom.designSize(span: widget.frame.size), padding: WidgetMetrics.padding(for: widget))).count
    }

    static func layout(_ widget: IslandWidget, _ room: WidgetRoom) -> WidgetLayout {
        let columns = columns(widget, room), arrangement = arrangement(columns, room)
        return WidgetLayout(arrangement: arrangement.rawValue, slots: arrangement == .one ? one(widget, room) : list(widget, room, columns))
    }

    /// The copies that have a symbol: all of them, until some were taken away.
    private static func symbolRows(_ widget: IslandWidget, _ count: Int) -> [Int] {
        guard widget.shows(.clipSymbols) else { return [] }
        return (widget.config.symbolRows ?? Array(1...count)).filter { $0 <= count }
    }

    // MARK: The list

    /// How each copy is set, whatever it reads: the size of its letters, on how many lines at most, and the middles of the
    /// copies of a column from its top.
    private struct Setting {
        var size: CGFloat
        var lines: Int
        var middles: [CGFloat]

        /// A symbol's place before its text, and from its column's leading edge to the text.
        var symbolSide: CGFloat { (size * 1.15).rounded() }
        var symbolLead: CGFloat { symbolSide + 3 }

        /// How tall the letters' room is, the same for every copy: to half way to the next one's and to a point past the
        /// inside, less what reaches over and hangs under them (`WidgetLayout.boxed`).
        func room(in room: WidgetRoom) -> CGFloat {
            let reach = 0.21 * size, pitch = middles.count > 1 ? middles[1] - middles[0] : .infinity
            let edge = min(middles[0], room.height - (middles.last ?? 0)) + 1
            return max(min(pitch / 2, edge) - reach, LayoutKit.band(size, lines: lines) / 2) * 2
        }
    }

    /// As many copies as read well one under another: a line each. Fewer: larger letters, each on as many lines as its share
    /// of the height holds. More: smaller. The first's letters as far from the top as from the side, the last's from the bottom.
    private static func setting(_ room: WidgetRoom, _ columns: ListColumns) -> Setting {
        let count = columns.lines, full = held(room, pitch)
        guard full > 1 else {
            let size = size(room, lines: 1)
            return Setting(size: size, lines: LayoutKit.band(size, lines: 2) <= room.height - 3 ? 2 : 1, middles: [room.height / 2])
        }
        let top = room.letters.minY, bottom = room.height - room.letterInset(.bottomLeading)
        let base = size(room, lines: max(count, full))
        /// What each copy's letters have of the height.
        let share = (room.letters.height + between) / CGFloat(count) - between
        let size = count < full ? LayoutKit.points(share, 0.44, base...(base + 3)) : base
        let lines = max(Int((share - LayoutKit.band(size)) / (size * LayoutKit.linePitch)), 0) + 1
        let band = LayoutKit.band(size, lines: lines), first = top + band / 2, step = count > 1 ? (bottom - band / 2 - first) / CGFloat(count - 1) : 0
        return Setting(size: size, lines: lines, middles: (0..<count).map { first + CGFloat($0) * step })
    }

    /// The size the copies there are now are set in: their setting's, or all a little smaller where that shows them whole
    /// that would be cut (`WidgetRoom.whole`); on one row, as large as they are on a line each, where that is no smaller.
    private static func size(_ room: WidgetRoom, _ columns: ListColumns, _ setting: Setting) -> CGFloat {
        let whole = (1...columns.count).compactMap { room.whole[.clipText($0)] }, size = setting.size
        if room.isRow, whole.count == columns.count, let line = whole.map({ $0.first ?? 0 }).min(), line >= size * littleShare { return min(line, size + 1) }
        let sizes = whole.compactMap(\.last)
        if setting.lines == 1, sizes.contains(where: { $0 < size * leastShare }) { return size }
        return ListColumns.size(size, least: size * (setting.lines == 1 ? leastShare : littleShare), whole: sizes)
    }

    /// No list's letters are larger than this (`WidgetRoom.whole` is asked for no more).
    static let mostSize: CGFloat = 18

    private static func list(_ widget: IslandWidget, _ room: WidgetRoom, _ columns: ListColumns) -> [WidgetSlot] {
        let symbols = symbolRows(widget, columns.count), setting = setting(room, columns), size = size(room, columns, setting)
        // The texts of a column all start where they do beside a symbol.
        let lead = symbols.isEmpty ? 0 : setting.symbolLead
        let width = columns.width(in: room.letters.width), middles = setting.middles
        // Alone on a row, the symbol is in the middle of its round end, where one with a button has that.
        let inset = room.isRow && columns.columns == 1 && !symbols.isEmpty ? max(room.rowButton().midX - setting.symbolSide / 2 - room.textMargin + 1, 0) : 0
        // Every line is as large, and fades out where it is longer.
        var text = TextSlot(size: size, least: size, overflow: .truncate, weight: .medium, lines: setting.lines)
        // Beside another column a text has its column's room and its line's, and no more if Customize sets it larger.
        text.isExact = columns.columns > 1
        let band = text.isExact ? setting.room(in: room) : LayoutKit.band(setting.size, lines: setting.lines)
        return (1...columns.count).flatMap { row in
            let place = columns.place(of: row - 1)
            let x = room.textMargin + CGFloat(place.column) * (width + columns.gap), middle = middles[place.line]
            let line = WidgetSlot.text(.clipText(row), CGRect(x: x + inset + lead, y: middle - band / 2, width: max(width - inset - lead, 1), height: band),
                                        text)
            guard symbols.contains(row) else { return [line] }
            let side = setting.symbolSide, symbol = CGRect(x: x + inset - 1, y: middle - side / 2, width: side, height: side)
            return [.button(.clipSymbol(row), symbol, ButtonSlot(symbolShare: 0.78, shapeSide: side + 3)), line]
        }
    }

    // MARK: One copy

    private static func one(_ widget: IslandWidget, _ room: WidgetRoom) -> [WidgetSlot] {
        let header = room.header(symbol: !symbolRows(widget, 1).isEmpty, caption: false)
        let top = header.bottom.map { $0 + LayoutKit.sectionGap + 3 } ?? room.textMargin
        let bottom = room.height - room.letterInset(.bottomLeading)
        // (A long one smaller, to be read whole.)
        let size = LayoutKit.points(room.height, 0.26, 18...22)
        let frame = CGRect(x: room.textMargin, y: top, width: max(room.width - 2 * room.textMargin, 1), height: max(bottom - top, 1))
        let text = WidgetSlot.text(.clipText(1), frame, TextSlot(size: size, least: size * 0.6, weight: .medium, vertical: .bottom, lines: 8))
        guard let symbol = header.symbol else { return [text] }
        return [.button(.clipSymbol(1), symbol, header.button), text]
    }

    // MARK: Clicks

    /// The whole widget, its padding too, shared out between its copies, each's part from its upper neighbour's to its
    /// lower one's: a click on one copies it again.
    static func clicks(_ widget: IslandWidget, _ room: WidgetRoom) -> [CGRect] {
        let columns = columns(widget, room), outer = room.outer
        guard arrangement(columns, room) != .one else { return [CGRect(origin: .zero, size: outer)] }
        /// The edges of `middles`' parts of `length`.
        func edges(_ middles: [CGFloat], _ length: CGFloat) -> [CGFloat] {
            [0] + zip(middles, middles.dropFirst()).map { ($0 + $1) / 2 } + [length]
        }
        let width = columns.width(in: room.letters.width)
        let down = edges(setting(room, columns).middles.map { $0 + room.padding }, outer.height)
        let across = edges((0..<columns.columns).map { room.padding + room.textMargin + width / 2 + CGFloat($0) * (width + columns.gap) }, outer.width)
        return (0..<columns.count).map { index in
            let place = columns.place(of: index)
            // The last copy has what is under it too.
            let bottom = index == columns.count - 1 ? outer.height : down[place.line + 1]
            return CGRect(x: across[place.column], y: down[place.line], width: across[place.column + 1] - across[place.column],
                          height: bottom - down[place.line])
        }
    }
}
