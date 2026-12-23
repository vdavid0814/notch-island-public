import SwiftUI

/// The time and the date: on one row the time and, at its end, the date; taller, the date over a time as large as the
/// width holds it. In a wide widget the two are one group in its middle, as the Lock Screen has them; about square, the date
/// is at the top on two lines and the time in the bottom corner; tall and narrow, the date over the hours over the minutes.
/// The time alone is larger, in the middle — in a square on two lines as well.
nonisolated enum DateTimeLayout {
    enum Arrangement: Int { case row, over, stacked }

    /// A time's width to its size: "22:58".
    static let timeWidth: CGFloat = 2.85
    /// Two figures' width to their size, and how tall two lines of them are.
    static let hourWidth: CGFloat = 1.3
    static let twoLines: CGFloat = LayoutKit.capHeight + LayoutKit.linePitch
    /// What is empty at a figure's sides, as a share of its size: large ones start this much further out, to be seen on
    /// one line with the small letters over them.
    static let bearing: CGFloat = 0.05
    /// The widest dates' width to their size: "Wednesday, September 30", "Wed, September 30", "September 30".
    private static let wideDate: CGFloat = 12.4
    private static let shortDate: CGFloat = 9.3
    private static let wideDay: CGFloat = 6.7
    /// Between the date and the time, at least; over a very large time a little more.
    private static let gap: CGFloat = 10
    /// This many times as wide as tall, a widget has both in its middle.
    private static let leastWide: CGFloat = 1.7

    static func arrangement(_ widget: IslandWidget, _ room: WidgetRoom) -> Arrangement {
        guard room.height >= 56 else { return .row }
        let narrow: CGFloat = widget.shows(.dateLine) ? 0.8 : 1.15
        return widget.shows(.readout) && room.height >= 100 && room.width < room.height * narrow ? .stacked : .over
    }

    static func layout(_ widget: IslandWidget, _ room: WidgetRoom) -> WidgetLayout {
        let arrangement = arrangement(widget, room), date = widget.shows(.dateLine) ? date(room) : nil
        let slots: [WidgetSlot] = switch arrangement {
        case .row: row(widget, room)
        case .over, .stacked:
            if widget.shows(.readout) { over(date, room, isStacked: arrangement == .stacked) } else if widget.shows(.dateLine) { dateAlone(room) } else { [] }
        }
        return WidgetLayout(arrangement: arrangement.rawValue, slots: slots)
    }

    // MARK: On one row

    private static func row(_ widget: IslandWidget, _ room: WidgetRoom) -> [WidgetSlot] {
        let showsTime = widget.shows(.readout), showsDate = widget.shows(.dateLine), margin = room.textMargin
        let rect = CGRect(x: margin, y: 0, width: max(room.width - 2 * margin, 1), height: room.height)
        // Beside the time while each is large enough to be read; else the time alone.
        guard showsTime, showsDate, rect.width >= 100 else {
            let size = min(LayoutKit.points(room.height, 0.86, 18...34), rect.width / timeWidth)
            if showsTime { return [.text(.readout, rect, .value(size, alignment: .center, widest: "00:00"))] }
            return showsDate ? [.text(.dateLine, rect, .name(LayoutKit.points(room.height, 0.55, 12...22), alignment: .center))] : []
        }
        // Over two lines as tall as the time, or on one where that is wide enough for all of it.
        let isWide = rect.width >= room.height * 6.5, most = room.height * (isWide ? 0.48 : 0.43)
        let time = min(LayoutKit.points(room.height, 0.86, 18...34), (rect.width - gap - most * 3.5) / timeWidth)
        let width = (time * timeWidth).rounded(.up), x = rect.minX + width + gap, left = max(rect.maxX - x, 1)
        // A little smaller where that is what its longest wording takes, or the next.
        let whole = left / (isWide ? wideDate : wideDay), size = whole >= room.height * 0.38 ? whole : isWide ? left / shortDate : most
        return [.text(.readout, CGRect(x: rect.minX, y: 0, width: width, height: rect.height), .value(time, widest: "00:00")),
                .text(.dateLine, CGRect(x: x, y: 0, width: left, height: rect.height),
                      .caption(LayoutKit.points(min(size, most), 1, 11...18), alignment: .trailing, lines: isWide ? 1 : 2))]
    }

    // MARK: Taller

    /// How the date is set over the time: on one line where that is read well, else its day over its date.
    private static func date(_ room: WidgetRoom) -> TextSlot {
        let width = room.letters.width, isTall = room.height >= 100, usual = room.height * 0.165
        if room.width < room.height * (isTall ? 1.6 : 1.2), !(isTall && room.width < 100) {
            // (Clearly smaller than the time: on two lines it is wide enough to be read first.)
            return .caption(LayoutKit.points(min(width / 5.4, max(width / wideDay, usual)), 1, 10...(isTall ? room.height * 0.138 : 15)), lines: 2)
        }
        // (No larger than leaves the weekday whole beside the month.)
        let most = isTall ? min(room.height * 0.162, width / wideDate / 0.95) : room.height * 0.2
        return .caption(LayoutKit.points(min(max(width / wideDate, min(width / shortDate, usual)), most), 1, 10...24))
    }

    /// `date` at the top and the time under it, at the bottom — in a wide widget both in the middle; the time alone there.
    private static func over(_ date: TextSlot?, _ room: WidgetRoom, isStacked: Bool) -> [WidgetSlot] {
        let bottom = room.height - (date == nil ? room.textMargin : room.letterInset(.bottomLeading)), top = room.textMargin + (date == nil ? 0 : 1)
        let band = date.map { LayoutKit.band($0.size, lines: $0.lines) } ?? 0, start = date == nil ? top : top + band + gap
        // (Two lines a little narrower than the room: as far from each other as from the date.)
        let across = isStacked ? hourWidth / 0.93 : timeWidth - 2 * bearing, height = max(bottom - start, 1)
        let tallest = isStacked ? height / twoLines : room.height * (date == nil ? 0.92 : 0.8)
        let size = (min(room.letters.width / across, height / LayoutKit.capHeight, tallest) * 2).rounded(.down) / 2, reach = bearing * size
        var rect = CGRect(x: room.textMargin - reach, y: start, width: max(room.width - 2 * (room.textMargin - reach), 1), height: height)
        let isWide = !isStacked && room.width >= room.height * leastWide, isMiddle = date == nil || isStacked || isWide
        var time = TextSlot.value(size, alignment: isMiddle ? .center : .leading, vertical: isWide || date == nil ? .center : .bottom, widest: "00:00")
        if isStacked { time.lines = 2 }
        guard var date else { return [.text(.readout, rect, time)] }
        date.alignment = time.alignment
        // (Small letters have a little empty before them as well.)
        if !isMiddle { rect.origin.x += 0.6 }
        var line = CGRect(x: room.textMargin, y: top, width: max(room.width - 2 * room.textMargin, 1), height: band)
        if isWide {
            let between = min(max(size * 0.17, gap), 14), figures = LayoutKit.band(size)
            line.origin.y = (room.height - band - between - figures) / 2
            (rect.origin.y, rect.size.height) = (line.maxY + between, figures)
        }
        return [.text(.dateLine, line, date), .text(.readout, rect, time)]
    }

    /// The day over its date, as large as "September 30" is held on one line, or in a narrow room "Wednesday".
    private static func dateAlone(_ room: WidgetRoom) -> [WidgetSlot] {
        let width = room.letters.width, size = max(min(width / 6.8, room.height * 0.36), min(width / 5.6, 14))
        return [.text(.dateLine, room.letters, .name(LayoutKit.points(size, 1, 11...40), alignment: .center, lines: 2))]
    }
}
