import SwiftUI

/// The shelf: its files over a line of the tray, the count and, in the trailing corner, AirDrop and Clear. On one row all
/// of that on one line, the files between the count and the buttons where there is room for two; very wide, or wide and tall,
/// the tray, the count and the buttons in a column of their own, and the files, larger and each with its name, beside it. Without
/// the count, the files as tall as the widget, and the buttons in its two trailing corners. Without the files, the tray at the
/// top and the count large in the bottom corner, as a readout has its symbol and its value.
///
/// An empty shelf has no buttons (`WidgetRoom.hidden`): one group in the middle says to drop files there.
nonisolated enum ShelfLayout {
    enum Arrangement: Int { case row, files, tall, strip, column, empty, corners }

    static func arrangement(_ widget: IslandWidget, _ room: WidgetRoom) -> Arrangement {
        // (Arranged by hand, all of it stays where it is with files.)
        if isEmpty(room), widget.shows(.shelfCount), !widget.hasPlacedParts { return .empty }
        guard widget.shows(.previews) else { return room.height < 56 ? .row : .tall }
        if room.height < 56 { return stripRoom(widget, room).width >= ShelfGrid.leastRow ? .strip : .row }
        if columnWidth(widget, room) != nil { return .column }
        if !widget.shows(.shelfCount), !actions(widget, room).isEmpty, room.width >= leastBetweenCorners { return .corners }
        return filesFrame(widget, room).height >= ShelfGrid.least ? .files : .tall
    }

    static func layout(_ widget: IslandWidget, _ room: WidgetRoom) -> WidgetLayout {
        let arrangement = arrangement(widget, room), last = buttons(room)
        let slots = switch arrangement {
        case .row: line(widget, room, size: rowSize(room), last: last)
        case .strip: strip(widget, room)
        case .files: [.drawing(.previews, filesFrame(widget, room))] + line(widget, room)
        case .tall: tall(widget, room, last: last)
        case .column: column(widget, room)
        case .corners: corners(widget, room)
        case .empty: empty(widget, room)
        }
        return WidgetLayout(arrangement: arrangement.rawValue, slots: slots)
    }

    // MARK: Its parts

    static func isEmpty(_ room: WidgetRoom) -> Bool { room.hidden.contains(.shelfAirDrop) }

    /// The buttons there are now, from the first.
    private static func actions(_ widget: IslandWidget, _ room: WidgetRoom) -> [ElementID] {
        [ElementID.shelfAirDrop, .shelfClear].filter { widget.shows(.shelfActions) && !room.hidden.contains($0) }
    }

    /// The count, or on an empty shelf, dimmer, the words that say what to do.
    private static func count(_ size: CGFloat, _ room: WidgetRoom, vertical: TextStyle.VerticalAlignment = .center, lines: Int = 1) -> TextSlot {
        var slot = TextSlot.name(size, vertical: vertical, lines: lines)
        if isEmpty(room) { slot.tone = .secondary }
        return slot
    }

    /// The count's room to its size ("8 items"): it is set smaller, and Clear gives way, before it is a figure alone.
    private static let leastCount: CGFloat = 3.6
    /// The same for two digits of them ("24 items").
    private static let wholeCount: CGFloat = 4.2
    /// The tray to the count's size, and the room between the two.
    private static let trayShare: CGFloat = 1.5, trayGap: CGFloat = 7

    /// The tray beside the count.
    private static func tray(_ size: CGFloat, x: CGFloat, middle: CGFloat) -> WidgetSlot {
        let side = (size * trayShare).rounded()
        return .button(.shelfTray, CGRect(x: x, y: middle - side / 2, width: side, height: side),
                       ButtonSlot(symbolShare: 0.78, shapeSide: (side * 1.4).rounded()))
    }

    /// Clear's place, the last of the line's: in the widget's bottom trailing corner.
    private static func buttons(_ room: WidgetRoom) -> CGRect {
        guard room.height >= 56 else {
            let button = room.rowButton()
            return button.offsetBy(dx: room.width - button.minX - button.maxX, dy: 0)
        }
        let side = LayoutKit.points(room.height, 0.26, 28...36).rounded()
        return room.rect(CGSize(width: side, height: side), in: .bottomTrailing)
    }

    /// AirDrop and Clear, the last at `last`, as many as leave the texts `least` from the leading edge: Clear gives way
    /// first.
    private static func actions(_ widget: IslandWidget, _ room: WidgetRoom, last: CGRect, least: CGFloat) -> [WidgetSlot] {
        let step = last.width + LayoutKit.buttonGap, shown = actions(widget, room)
        let count = min(shown.count, max(Int((last.maxX + LayoutKit.buttonGap - least) / step), 0))
        return shown.prefix(count).enumerated().map { index, id in
            .button(id, last.offsetBy(dx: -CGFloat(count - 1 - index) * step, dy: 0), ButtonSlot(anchor: .bottomTrailing))
        }
    }

    // MARK: The files over a line

    /// The files' room: as wide as the widget, over the line of the count and the buttons there are.
    private static func filesFrame(_ widget: IslandWidget, _ room: WidgetRoom) -> CGRect {
        let top = line(widget, room).map(\.frame.minY).min()
        return CGRect(x: 1, y: 1, width: max(room.width - 2, 1), height: max((top.map { $0 - LayoutKit.sectionGap } ?? room.height - 1) - 1, 1))
    }

    /// The line under the files.
    private static func line(_ widget: IslandWidget, _ room: WidgetRoom) -> [WidgetSlot] {
        line(widget, room, size: LayoutKit.points(room.height, 0.12, 13...15), last: buttons(room))
    }

    /// The count's size beside the buttons: smaller than `size` where that leaves both their places, or
    /// down to `least`, where it leaves AirDrop its own. `fitting`: how large it is up to an edge.
    private static func besideButtons(_ widget: IslandWidget, _ room: WidgetRoom, size: CGFloat, least: CGFloat, last: CGRect,
                                      fitting: (CGFloat) -> CGFloat) -> CGFloat {
        guard !actions(widget, room).isEmpty else { return size }
        let both = fitting(last.minX - last.width - LayoutKit.buttonGap - LayoutKit.gap), one = fitting(last.minX - LayoutKit.gap)
        return min(size, both >= max(size * 0.8, least) ? both : one >= least ? one : size)
    }

    /// The count's size on one row.
    private static func rowSize(_ room: WidgetRoom) -> CGFloat { LayoutKit.points(room.height, 0.46, 12...16) }

    /// The tray, the count beside it and the buttons at the end, all on `last`'s middle.
    private static func line(_ widget: IslandWidget, _ room: WidgetRoom, size: CGFloat, last: CGRect) -> [WidgetSlot] {
        guard widget.shows(.shelfCount) else {
            let slots = actions(widget, room, last: last, least: 0)
            return room.height < 56 ? room.centered(widget, slots) : slots
        }
        // In a narrow widget both smaller, so the count still reads beside the tray.
        let start = max(room.textMargin - 1, 0)
        func fitting(_ end: CGFloat) -> CGFloat { ((end - start - trayGap) / (leastCount + trayShare) * 2).rounded(.down) / 2 }
        let most = besideButtons(widget, room, size: min(size, fitting(room.width - 4)), least: 13, last: last, fitting: fitting)
        let least = start + (most * trayShare).rounded() + trayGap + most * leastCount + LayoutKit.gap
        let actions = actions(widget, room, last: last, least: least)
        let end = actions.first.map { $0.frame.minX - LayoutKit.gap } ?? room.width - 4
        // Two digits of them in words too, where they are not much smaller for it.
        let size = min(most, max(((end - start - trayGap) / (wholeCount * 0.96 + trayShare) * 2).rounded(.down) / 2, min(most, 13)))
        let x = start + (size * trayShare).rounded() + trayGap
        let band = LayoutKit.band(size)
        // On the buttons' middle, where they would be under the files too; with neither, in the corner.
        let isInCorner = actions.isEmpty && room.height >= 56 && !widget.shows(.previews)
        let middle = isInCorner ? room.height - room.letterInset(.bottomLeading) - band / 2 : last.midY
        return [tray(size, x: start, middle: middle),
                .text(.shelfCount, CGRect(x: x, y: middle - band / 2, width: max(end - x, 1), height: band), count(size, room))] + actions
    }

    // MARK: On one row

    /// Where the count ends that stands before the files: room for two digits of them, if that leaves room for two files as
    /// large as the buttons.
    private static func countWidth(_ widget: IslandWidget, _ room: WidgetRoom) -> CGFloat {
        let size = rowSize(room), whole = (size * wholeCount).rounded(), least = (size * leastCount).rounded()
        return stripRoom(widget, room, count: whole).width >= 2 * (room.rowButton().height - 1) + ShelfGrid.gap ? whole : least
    }

    private static func stripRoom(_ widget: IslandWidget, _ room: WidgetRoom) -> CGRect {
        stripRoom(widget, room, count: countWidth(widget, room))
    }

    /// The files in that room: what as many as go there leave of it at their full size is shared by its two ends.
    private static func stripFrame(_ widget: IslandWidget, _ room: WidgetRoom) -> CGRect {
        let frame = stripRoom(widget, room), count = ShelfGrid.count(in: frame.size)
        return frame.insetBy(dx: max(frame.width - ShelfGrid(count, in: frame.size).size(of: count).width, 0) / 2, dy: 0)
    }

    /// The files' room on one row, as tall as its buttons: between the count, `count` wide, and those.
    private static func stripRoom(_ widget: IslandWidget, _ room: WidgetRoom, count: CGFloat) -> CGRect {
        let last = buttons(room), size = rowSize(room), actions = actions(widget, room)
        let start = widget.shows(.shelfCount) ? max(room.textMargin - 1, 0) + (size * trayShare).rounded() + trayGap + count + LayoutKit.gap : room.rowInset
        let end = actions.isEmpty ? room.width - room.rowInset
            : last.maxX - CGFloat(actions.count) * (last.width + LayoutKit.buttonGap) + LayoutKit.buttonGap - LayoutKit.gap
        return CGRect(x: start, y: last.minY, width: max(end - start, 0), height: last.height)
    }

    /// The line with the files in it.
    private static func strip(_ widget: IslandWidget, _ room: WidgetRoom) -> [WidgetSlot] {
        let files = stripFrame(widget, room), size = rowSize(room), band = LayoutKit.band(size), start = max(room.textMargin - 1, 0)
        let buttons = actions(widget, room, last: buttons(room), least: 0)
        guard widget.shows(.shelfCount) else { return [.drawing(.previews, files)] + buttons }
        let x = start + (size * trayShare).rounded() + trayGap
        return [.drawing(.previews, files), tray(size, x: start, middle: room.height / 2),
                .text(.shelfCount, CGRect(x: x, y: (room.height - band) / 2, width: countWidth(widget, room), height: band), count(size, room))] + buttons
    }

    // MARK: Beside a column

    /// How wide the column of the tray, the count and the buttons is; nil: what is left beside it is too narrow for the files
    /// with their names, or it is one row, or two that are not long.
    private static func columnWidth(_ widget: IslandWidget, _ room: WidgetRoom) -> CGFloat? {
        let actions = actions(widget, room), button = buttons(room), size = columnSize(room), isLow = room.height < 100
        guard !isLow || room.height >= 56 && room.width >= room.height * leastLong, widget.shows(.shelfCount) else { return nil }
        let buttons = CGFloat(actions.count) * (button.width + LayoutKit.buttonGap) - LayoutKit.buttonGap
        let tray = isLow ? (size * trayShare).rounded() + trayGap - 1 : 0
        let width = max(room.width - button.maxX + buttons, room.textMargin + tray + (size * wholeCount).rounded())
        return room.width - width - columnGap >= 3 * ShelfGrid.leastNamed + 2 * ShelfGrid.gap ? width : nil
    }

    /// Two rows this many times as wide as tall are too long for a line under the files: most of it would be empty.
    private static let leastLong: CGFloat = 4.5
    /// Between the column and the files: they are two things side by side.
    private static let columnGap: CGFloat = 16
    private static func columnSize(_ room: WidgetRoom) -> CGFloat { LayoutKit.points(room.height, 0.12, 13...16) }

    /// The tray at the top, the count over the buttons at the bottom — in a low one the tray before the count, in the middle of
    /// what is over the buttons; the files as tall as the widget beside them.
    private static func column(_ widget: IslandWidget, _ room: WidgetRoom) -> [WidgetSlot] {
        let width = columnWidth(widget, room) ?? 0, x = width + columnGap, margin = room.textMargin
        let side = buttons(room).width, first = room.rect(CGSize(width: side, height: side), in: .bottomLeading)
        let actions = actions(widget, room).enumerated().map { index, id in
            WidgetSlot.button(id, first.offsetBy(dx: CGFloat(index) * (side + LayoutKit.buttonGap), dy: 0), ButtonSlot(anchor: .bottomLeading))
        }
        let files = WidgetSlot.drawing(.previews, CGRect(x: x, y: 1, width: max(room.width - 1 - x, 1), height: max(room.height - 2, 1)))
        let size = columnSize(room), band = LayoutKit.band(size)
        guard room.height >= 100 else {
            let middle = actions.isEmpty ? room.height / 2 : (first.minY - room.padding) / 2, tray = tray(size, x: max(margin - 1, 0), middle: middle)
            let start = tray.frame.maxX + trayGap
            return [files, tray, .text(.shelfCount, CGRect(x: start, y: middle - band / 2, width: max(width - start, 1), height: band), count(size, room))] + actions
        }
        let bottom = actions.isEmpty ? room.height - room.letterInset(.bottomLeading) : first.minY - LayoutKit.sectionGap - 2
        return [files] + actions
            + [largeTray(room), .text(.shelfCount, CGRect(x: margin, y: bottom - band, width: max(width - margin, 1), height: band),
                                      count(size, room, vertical: .bottom))]
    }

    // MARK: Without the count

    /// Narrower, the buttons stand under the files: beside them there would be room for one.
    private static let leastBetweenCorners: CGFloat = 110

    /// AirDrop in the top trailing corner, Clear in the bottom one, the files as tall as the widget beside them, as far from
    /// each other across as down: what is over is between them and the buttons.
    private static func corners(_ widget: IslandWidget, _ room: WidgetRoom) -> [WidgetSlot] {
        let last = buttons(room)
        var files = CGRect(x: 1, y: 1, width: max(last.minX - LayoutKit.gap - 1, 1), height: max(room.height - 2, 1))
        let count = ShelfGrid.count(in: files.size), close = CGSize(width: ShelfGrid(count, in: files.size).close, height: files.height)
        if close.width < files.width, ShelfGrid.count(in: close) == count { files.size = close }
        return [.drawing(.previews, files), .button(.shelfAirDrop, room.rect(last.size, in: .topTrailing), ButtonSlot(anchor: .topTrailing)),
                .button(.shelfClear, last, ButtonSlot(anchor: .bottomTrailing))]
    }

    // MARK: Without the files

    /// The tray where it stands alone: in the top leading corner.
    private static func largeTray(_ room: WidgetRoom) -> WidgetSlot {
        let side = LayoutKit.points(room.height, 0.3, 22...32).rounded()
        return .button(.shelfTray, CGRect(x: room.textMargin - 1, y: room.textMargin - 1, width: side, height: side),
                       ButtonSlot(anchor: .topLeading, symbolShare: 0.86))
    }

    /// Without the files: the tray at the top, the count down to the bottom leading corner.
    private static func tall(_ widget: IslandWidget, _ room: WidgetRoom, last: CGRect) -> [WidgetSlot] {
        let margin = room.textMargin
        let whole = min(LayoutKit.points(room.height, 0.28, 16...36), LayoutKit.points(room.width, 0.17, 19...36), (room.width - 2 * margin) / leastCount)
        let size = isEmpty(room) ? LayoutKit.points(room.height, 0.17, 13...18)
            : besideButtons(widget, room, size: whole, least: 16, last: last) { (($0 - margin) / leastCount * 2).rounded(.down) / 2 }
        let actions = actions(widget, room, last: last, least: widget.shows(.shelfCount) ? margin + size * leastCount + LayoutKit.gap : 0)
        guard widget.shows(.shelfCount) else { return room.centered(widget, actions) }
        let tray = largeTray(room)
        // On the buttons' middle, or, without them, in the corner.
        let bottom = actions.isEmpty ? room.height - room.letterInset(.bottomLeading) : last.midY + LayoutKit.band(size) / 2
        let top = tray.frame.maxY + LayoutKit.sectionGap
        let end = actions.first.map { $0.frame.minX - LayoutKit.gap } ?? room.width - margin
        return [tray, .text(.shelfCount, CGRect(x: margin, y: top, width: max(end - margin, 1), height: max(bottom - top, 1)),
                            count(size, room, vertical: .bottom, lines: 2))] + actions
    }

    /// The files in a row in the layouts of version 5 (`LegacyLayout`): square, as large as it allows.
    static func files(_ count: Int, in row: CGSize) -> (side: CGFloat, gap: CGFloat) {
        let side = max(min(row.height, (row.width - CGFloat(count - 1) * LayoutKit.gap) / CGFloat(count)), 1).rounded(.down)
        return (side, count > 1 ? (row.width - CGFloat(count) * side) / CGFloat(count - 1) : 0)
    }

    // MARK: Empty

    /// Nothing on it: the tray and the words that say what to do, together in the middle, in the files' room, which is all
    /// of the widget then.
    private static func empty(_ widget: IslandWidget, _ room: WidgetRoom) -> [WidgetSlot] {
        let zone: [WidgetSlot] = widget.shows(.previews) ? [.drawing(.previews, room.bounds)] : [], margin = room.textMargin + 3
        guard room.height >= 56 else {
            let size = rowSize(room) - 1, side = (size * trayShare).rounded(), band = LayoutKit.band(size)
            let words = min(TextMeasure.width(ShelfWidget.countText(0), size: size, weight: .semibold) + 1, max(room.width - 2 * margin - side - trayGap, 1))
            let x = (room.width - side - trayGap - words) / 2
            return zone + [tray(size, x: x, middle: room.height / 2),
                           .text(.shelfCount, CGRect(x: x + side + trayGap, y: (room.height - band) / 2, width: words, height: band), count(size, room))]
        }
        let size = LayoutKit.points(min(room.height, room.width), 0.13, 12...14), side = LayoutKit.points(room.height, 0.3, 24...34).rounded()
        // On two lines in a narrow widget.
        let lines = TextMeasure.width(ShelfWidget.countText(0), size: size, weight: .semibold) > room.width - 2 * margin ? 2 : 1
        let band = LayoutKit.band(size, lines: lines), top = (room.height - side - LayoutKit.sectionGap - band) / 2
        var text = count(size, room, vertical: .top, lines: lines)
        text.alignment = .center
        return zone + [.button(.shelfTray, CGRect(x: (room.width - side) / 2, y: top, width: side, height: side), ButtonSlot(symbolShare: 0.86)),
                       .text(.shelfCount, CGRect(x: margin, y: top + side + LayoutKit.sectionGap, width: max(room.width - 2 * margin, 1), height: band), text)]
    }
}

/// How the files stand in their room (`ElementID.previews`): in rows, square and as large as so many of them can be there,
/// a fixed gap apart. Each has its name where there is room for it: under it where it is large, beside it where a few stand
/// in a low, wide room.
nonisolated struct ShelfGrid: Equatable {
    enum Names { case none, under, beside }

    /// Below this a file's picture shows nothing of it.
    static let least: CGFloat = 22
    /// Between two files.
    static let gap: CGFloat = 5
    /// What two files on one row take at the least, a little larger there: one alone says no more than the count.
    static let leastRow: CGFloat = 2 * (least + 1) + gap
    /// A name reads from this width on, under a picture as large as `leastPicture`; beside one, from this many times its
    /// letters' size on (some ten of them).
    static let leastNamed: CGFloat = 52
    private static let leastPicture: CGFloat = 38, leastBeside: CGFloat = 5.6
    /// Over a name on two lines a picture may be a little smaller.
    private static let leastOverTwo: CGFloat = 30
    /// With its name beside it a file is no larger than this.
    private static let mostBeside: CGFloat = 64
    /// The least letters of a name.
    private static let leastName: CGFloat = 10.5
    /// Between a file and its name, and a name beside one and the next file.
    static let nameGap: CGFloat = 5
    private static let besideGap: CGFloat = 12
    /// Enough of a file to know it by, where there are as many as the room holds.
    private static let dense: CGFloat = 34

    /// How many side by side and one over another are seen at once.
    var columns: Int
    var rows: Int
    /// How large a file is, and how wide its room with its name.
    var side: CGFloat
    var cell: CGFloat
    var names: Names
    /// The names' letters, and on how many lines they are at most.
    var nameSize: CGFloat
    var nameLines: Int
    /// From one file to the next, across and down.
    var gaps: CGSize

    var capacity: Int { columns * rows }

    /// `count` files in `size`: in as many rows as they are largest in, with their names before a little larger without.
    /// `names`: what those are, so that they have the room they need, and no more.
    init(_ count: Int, in size: CGSize, names: [String] = []) {
        let count = max(count, 1)
        self.init(columns: count, rows: 1, names: .none, in: size)
        for rows in 1...max(Int((size.height + Self.gap) / (Self.least + Self.gap)), 1) {
            for kind in [Names.under, .beside, .none] {
                let other = ShelfGrid(columns: (count + rows - 1) / rows, rows: rows, names: kind, in: size, told: names)
                switch kind {
                case .none: break
                case .under: if other.cell < Self.leastNamed || other.side < Self.leastPicture { continue }
                case .beside: if other.side < Self.least || other.isCramped(names) { continue }
                }
                if other.worth(in: size, names) > worth(in: size, names) + 0.5 { self = other }
            }
        }
        // A long name goes on over a second line, rather than its end be left out.
        guard self.names == .under, isAnyLonger(names, than: cell) else { return }
        let other = ShelfGrid(columns: columns, rows: rows, names: .under, lines: 2, in: size, told: names)
        if other.side >= Self.leastOverTwo { self = other }
    }

    /// The files as version 5 had them (`WidgetConfig.drawsAsBefore`): on one row from the first edge to the last.
    static func before(_ count: Int, in size: CGSize) -> ShelfGrid {
        var grid = ShelfGrid(columns: max(count, 1), rows: 1, names: .none, in: size)
        let files = ShelfLayout.files(max(count, 1), in: size)
        (grid.side, grid.cell, grid.gaps.width) = (files.side, files.side, files.gap)
        return grid
    }

    /// How well so many are seen: the larger, and the better with their names; under them, in a low room, where they about
    /// fill its width; beside a few on one row less so where the end of one is left out.
    private func worth(in size: CGSize, _ told: [String]) -> CGFloat {
        guard names != .none else { return side }
        let isLow = names == .under && size.height < 100, across = CGFloat(columns) * (cell + gaps.width) - gaps.width
        let isCut = names == .beside && rows == 1 && isAnyLonger(told, than: nameWidth * CGFloat(nameLines) * 0.85)
        return side * 1.7 * (isLow ? min(across / (size.width * 0.7), 1) : 1) * (isCut ? 0.75 : 1)
    }

    /// Whether the names beside the files are shorter than they are, and too short to read.
    private func isCramped(_ told: [String]) -> Bool {
        nameWidth < max(Self.leastBeside * nameSize, side * 1.1) && (told.isEmpty || isAnyLonger(told, than: nameWidth))
    }

    private func isAnyLonger(_ told: [String], than width: CGFloat) -> Bool { Self.width(told, nameSize) > width }

    /// `size`, or up to a fifth smaller where the names, or, on two lines, the words these begin with, are whole in `width` so.
    private static func size(_ size: CGFloat, for names: [String], lines: Int, in width: CGFloat) -> CGFloat {
        // (A name goes on over the next line after its signs too.)
        let parts = lines == 1 ? names : names.flatMap { $0.split(separator: " ").prefix(lines).flatMap { $0.split { "-_.".contains($0) } }.map(String.init) }
        let least = max(size * 0.8, lines == 1 ? 9 : 10) / size, longest: CGFloat = parts.map { Self.width([$0], size) }.filter { $0 * least <= width }.max() ?? 0
        return longest > width ? (size * width / longest * 2).rounded(.down) / 2 : size
    }

    /// How wide the longest of them is on one line.
    private static func width(_ names: [String], _ size: CGFloat) -> CGFloat {
        names.map { TextMeasure.width($0, size: size, weight: .medium).rounded(.up) + 2 }.max() ?? 0
    }

    private init(columns: Int, rows: Int, names: Names, lines: Int = 1, in size: CGSize, told: [String] = []) {
        let gap = CGSize(width: names == .beside ? Self.besideGap : Self.gap, height: names == .under ? (lines > 1 ? 6 : LayoutKit.gap) : Self.gap)
        let across = (size.width - CGFloat(columns - 1) * gap.width) / CGFloat(columns)
        let down = (size.height - CGFloat(rows - 1) * gap.height) / CGFloat(rows)
        (self.columns, self.rows, self.names) = (columns, rows, names)
        switch names {
        case .none:
            side = max(min(across, down), 1).rounded(.down)
            (cell, nameSize, nameLines) = (side, 0, 0)
        case .under:
            nameLines = lines
            nameSize = LayoutKit.points(min(across, down), 0.15, Self.leastName...13)
            side = max(min(across, down - Self.nameGap - Self.nameHeight(nameSize, lines)), 1).rounded(.down)
            // A name may be wider than its file: up to half as wide again, or as far as it goes.
            cell = min(across, max(side * 1.5, Self.width(told, nameSize) / CGFloat(lines))).rounded(.down)
            nameSize = Self.size(nameSize, for: told, lines: lines, in: cell)
        case .beside:
            side = max(min(across, down, Self.mostBeside), 1).rounded(.down)
            nameSize = LayoutKit.points(side, 0.5, 11...(side > 50 ? 14 : 12.5))
            nameLines = side >= 30 ? 2 : 1
            var width = told.isEmpty ? .infinity : Self.width(told, nameSize)
            // (Too long for the one line of a low one: on two, in smaller letters.)
            if nameLines == 1, side >= 26, !told.isEmpty, width > across - side - Self.nameGap - 1 {
                (nameSize, nameLines) = (Self.leastName, 2)
                width = Self.width(told, nameSize) * 0.7
            }
            cell = min(across, side + Self.nameGap + 1 + width).rounded(.down)
            nameSize = Self.size(nameSize, for: told, lines: nameLines, in: cell - side - Self.nameGap - 1)
        }
        // What is left where not one more would go in brings the last to the end of its row, if that is not far; a few with
        // their names under them are as far apart however wide the room is.
        func spread(_ length: CGFloat, _ count: Int, _ part: CGFloat, _ gap: CGFloat) -> CGFloat {
            guard count > 1 else { return gap }
            let left = length - CGFloat(count) * (part + gap) + gap, each = left / CGFloat(count - 1), most = max(part * 0.35, 3)
            return names == .under || left < part + gap && (names != .none || each <= most) ? gap + max(min(each, most), 0) : gap
        }
        gaps = gap
        gaps.width = spread(size.width, columns, cell, gap.width)
        // Down about as far apart as across.
        gaps.height = min(spread(size.height, rows, height, gap.height), max(gaps.width, gap.height) + 3)
    }

    /// How many files `size` is laid out for where nothing sets how many: with their names where it holds two rows of those or
    /// is a long one, else rather one more, a little smaller, than a gap at the end of a row.
    static func count(in size: CGSize) -> Int {
        func held(_ length: CGFloat, _ part: CGFloat, _ gap: CGFloat) -> Int { Int((length + gap) / (part + gap)) }
        let named = held(size.height, leastPicture + nameGap + nameHeight(leastName, 1), LayoutKit.gap)
        if named > 1 || named == 1 && size.width > size.height * 3.2 { return named * max(held(size.width, leastNamed, gap), 1) }
        return most(in: size)
    }

    /// The most it shows at once; more scroll.
    static func most(in size: CGSize) -> Int {
        let rows = max(Int((size.height + gap) / (dense + gap)), 1), row = (size.height - CGFloat(rows - 1) * gap) / CGFloat(rows)
        return rows * max(Int((size.width + gap) / (row + gap) + 0.3), size.width >= leastRow ? 2 : 1)
    }

    /// Where the file at `index` (from 0) of `count` stands: row after row; where they scroll, down column after column, so
    /// that the first of them are those seen.
    func origin(of index: Int, count: Int) -> CGPoint {
        let (column, row) = count > capacity ? (index / rows, index % rows) : (index % columns, index / columns)
        return CGPoint(x: CGFloat(column) * (cell + gaps.width), y: CGFloat(row) * (height + gaps.height))
    }

    /// How wide a full row is with no more between two files than has to be.
    var close: CGFloat { CGFloat(columns) * (cell + Self.gap) - Self.gap }

    /// How large `count` files are together.
    func size(of count: Int) -> CGSize {
        let across = count > capacity ? (count + rows - 1) / rows : min(count, columns), down = min((count + columns - 1) / columns, rows)
        return CGSize(width: CGFloat(across) * (cell + gaps.width) - gaps.width, height: CGFloat(down) * (height + gaps.height) - gaps.height)
    }

    /// A file with its name.
    var height: CGFloat { side + (names == .under ? Self.nameGap + Self.nameHeight(nameSize, nameLines) : 0) }

    /// A name's own width.
    var nameWidth: CGFloat { names == .beside ? cell - side - Self.nameGap - 1 : cell }

    /// What a name takes, with what hangs under its last line.
    private static func nameHeight(_ size: CGFloat, _ lines: Int) -> CGFloat { (LayoutKit.band(size, lines: lines) + 0.24 * size).rounded(.up) }

    /// How a name is set: in the middle under its file, or beside it.
    var name: TextSlot {
        var slot = TextSlot.caption(nameSize, alignment: names == .under ? .center : .leading, vertical: names == .under ? .top : .center, lines: nameLines)
        slot.least = nameSize
        slot.overflow = .truncate
        return slot
    }
}
