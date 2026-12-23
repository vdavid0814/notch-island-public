import SwiftUI

/// The calendar: the month's name over its days, both to the same margins — in a small one the days alone, large enough to
/// be read. Wider, today stands beside the days, as Calendar's own widget has it: the weekday, its number large, and the
/// month at the bottom. Without the days, today large, or the name.
nonisolated enum MonthCalendarLayout {
    enum Arrangement: Int { case days, over, beside, name, today }

    /// The name over the days from this height on as far from the edge as any text; lower, both nearer.
    private static let leastOver: CGFloat = 96
    /// Lower, a name over them leaves the days too small unless it is this many times as wide as tall.
    private static let leastNamed: CGFloat = 1.9
    /// Beside them, in a widget short of that, from this width on.
    private static let leastBeside: CGFloat = 200
    private static func besideGap(_ room: WidgetRoom) -> CGFloat { room.width < leastBeside ? 10 : 14 }
    /// Today beside them from this width on: narrower, the days would be too close to each other. On two rows, whose
    /// days are smaller, sooner.
    private static let leastForToday: CGFloat = 210
    private static let leastForTodayLow: CGFloat = 160
    /// The narrowest today is read well in, and the most of the width it takes.
    private static let leastToday: CGFloat = 40
    private static let mostToday: CGFloat = 0.37

    static func arrangement(_ widget: IslandWidget, _ room: WidgetRoom) -> Arrangement {
        let showsToday = showsToday(widget)
        guard widget.shows(.monthGrid) else { return showsToday ? .today : .name }
        if showsToday, room.width >= (room.height < leastOver ? leastForTodayLow : leastForToday) { return .today }
        guard widget.shows(.label), room.height >= leastOver || room.width >= room.height * leastNamed else { return .days }
        return room.height < leastOver && room.width >= leastBeside ? .beside : .over
    }

    private static func showsToday(_ widget: IslandWidget) -> Bool { widget.shows(.todayWeekday) || widget.shows(.todayNumber) }

    /// Where the numbers and the letters stand: the first column's and the last week's at the margins, today's disc
    /// reaches past them.
    private static func letters(_ room: WidgetRoom) -> CGRect {
        let margin = room.textMargin, bottom = room.height - max(room.letterInset(.bottomLeading), room.letterInset(.bottomTrailing))
        return CGRect(x: margin, y: margin, width: max(room.width - 2 * margin, 1), height: max(bottom - margin, 1))
    }

    /// What is left for today beside days nearly as large as they are alone (`day(in:)`: a line of twelve numbers' size,
    /// by the height of five weeks).
    private static func todayWidth(_ room: WidgetRoom) -> CGFloat {
        let rect = letters(room), days = min(rect.height / 7.6, largestDay) * 12 * (room.height < leastOver ? 0.95 : 0.9)
        return max(min(rect.width - besideGap(room) - days, rect.width * mostToday), leastToday).rounded(.down)
    }

    static func layout(_ widget: IslandWidget, _ room: WidgetRoom) -> WidgetLayout {
        let arrangement = arrangement(widget, room)
        var layout = WidgetLayout(arrangement: arrangement.rawValue)
        var days = letters(room)
        switch arrangement {
        case .name:
            guard widget.shows(.label) else { return layout }
            layout.slots = [.text(.label, days, .name(LayoutKit.points(min(days.width / 5.6, room.height * 0.36), 1, 14...40), alignment: .center, lines: 2))]
        case .days: break
        case .over:
            let isLow = room.height < leastOver, name = isLow ? 10.5 : LayoutKit.captionSize(room.height) + 1.5, band = LayoutKit.band(name)
            if isLow { days = days.insetBy(dx: 0, dy: -3) }
            layout.slots = [.text(.label, CGRect(x: days.minX, y: days.minY, width: days.width, height: band), .name(name))]
            let bottom = days.maxY
            // A background behind them reaches up towards the name.
            days.origin.y += band + (isLow ? 6 : LayoutKit.sectionGap + (widget.dayGridLook(of: .monthGrid).grid.isShown ? 6 : 2))
            days.size.height = max(bottom - days.minY, 1)
        case .beside:
            let width = min(max(room.width * 0.34, 72), 96).rounded()
            layout.slots = [.text(.label, CGRect(x: days.minX, y: days.minY, width: width, height: days.height),
                                  .name(LayoutKit.points(room.height, 0.23, 14...20), lines: 2))]
            days = after(width, in: days, room)
        case .today:
            let width = widget.shows(.monthGrid) ? todayWidth(room) : days.width
            layout.slots = today(widget, room, in: CGRect(x: days.minX, y: days.minY, width: width, height: days.height))
            days = after(width, in: days, room)
        }
        if widget.shows(.monthGrid) { layout.slots.append(.drawing(.monthGrid, days)) }
        return layout
    }

    /// What is left of `rect` beside `width` of it.
    private static func after(_ width: CGFloat, in rect: CGRect, _ room: WidgetRoom) -> CGRect {
        let start = width + besideGap(room)
        return CGRect(x: rect.minX + start, y: rect.minY, width: max(rect.width - start, 1), height: rect.height)
    }

    /// The weekday on the line of the days' own, the month on the last week's, and today's number large between the two.
    /// Without the days all of it larger, in the widget's middle.
    private static func today(_ widget: IslandWidget, _ room: WidgetRoom, in rect: CGRect) -> [WidgetSlot] {
        let isAlone = !widget.shows(.monthGrid), alignment: TextStyle.Alignment = isAlone ? .center : .leading
        let hasWeekday = widget.shows(.todayWeekday), hasNumber = widget.shows(.todayNumber), hasName = widget.shows(.label)
        // (The month is not shortened in a narrow one.)
        let caption = !isAlone ? min(LayoutKit.points(room.height, 0.13, 10...13), max(rect.width * 0.17, 10))
            : hasNumber ? LayoutKit.points(room.height, 0.135, 12...17) : LayoutKit.points(min(rect.width / 7.2, room.height * 0.25), 1, 12...30)
        let band = LayoutKit.band(caption)
        let top = rect.minY + (hasWeekday ? band : 0), bottom = rect.maxY - (hasName ? band : 0)
        var slots: [WidgetSlot] = []
        func line(_ height: CGFloat, at y: CGFloat) -> CGRect { CGRect(x: rect.minX, y: y, width: rect.width, height: height) }
        if hasWeekday {
            // (With no number, in the middle of its place too.)
            let y = hasNumber ? rect.minY : hasName ? rect.midY - band * 1.5 : rect.midY - band / 2
            slots.append(.text(.todayWeekday, line(band, at: y), TextSlot(size: caption, least: 8.5, weight: .semibold, alignment: alignment, tone: .accent)))
        }
        if hasNumber {
            // (Two figures are a little wider than their size.)
            let gaps = CGFloat((hasWeekday ? 1 : 0) + (hasName ? 1 : 0)) * 9, share: CGFloat = isAlone ? 0.8 : room.height < leastOver ? 0.6 : 0.55
            let number = (min((bottom - top - gaps) / LayoutKit.capHeight, room.height * share, rect.width / 1.14) * 2).rounded(.down) / 2
            // (What is empty at a large figure's sides starts further out: it is seen on one line with the letters.)
            let frame = line(bottom - top, at: top).insetBy(dx: -0.05 * number, dy: hasWeekday || hasName ? 4 + 0.035 * number : 0)
            slots.append(.text(.todayNumber, frame, .value(number, alignment: alignment, weight: .regular, widest: "28")))
        }
        if hasName {
            let y = hasNumber || !hasWeekday ? rect.maxY - band : rect.midY + band * 0.5
            slots.append(.text(.label, line(band, at: y), .caption(caption, alignment: alignment)))
        }
        return slots
    }

    // MARK: The days

    /// How a day's number is set in a grid of days `size` large: as large as its rows and columns stay
    /// apart, and with `hasMarks`, a background behind each, as large as stays inside those.
    static func day(in size: CGSize, weeks: Int, showsWeekdays: Bool, hasMarks: Bool = false) -> TextSlot {
        let halfDay = LayoutKit.capHeight / 2, halfFirst = showsWeekdays ? halfDay * weekdayShare : halfDay
        let steps = CGFloat(weeks + (showsWeekdays ? 1 : 0) - 1)
        /// From the first line's middle to the last's, in rows a number is `share` of.
        func byHeight(_ share: CGFloat) -> CGFloat { size.height / (halfFirst + halfDay + steps / share) }
        // Closer together where they would be small.
        let byHeight = hasMarks ? byHeight(0.58) : max(byHeight(0.64), min(byHeight(0.76), wellRead))
        // Seven numbers of two digits, and between them half a number's size at least.
        let points = (min(byHeight, size.width / 12, largestDay) * 4).rounded(.down) / 4
        return TextSlot(size: max(points, 5), least: 4, weight: .medium, alignment: .center, hasEvenDigits: true, widest: "28")
    }

    /// The largest a day's number is.
    private static let largestDay: CGFloat = 12.5
    /// As large as this the weeks do not come closer together for it.
    private static let wellRead: CGFloat = 9
    /// The weekdays' letters, as a share of the numbers' size.
    static let weekdayShare: CGFloat = 0.8
}
