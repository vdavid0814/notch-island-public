import SwiftUI

/// The calendar, the base of a grid of days: this month's name and its days in weeks, today on a red
/// disc and, where there is room, large beside them (`MonthCalendarLayout`). Drawn anew at midnight, never between.
struct MonthCalendarWidget: View {
    let widget: IslandWidget
    let room: WidgetRoom

    @Environment(\.widgetDate) private var fixedDate
    @Environment(\.locale) private var locale
    @Environment(\.calendar) private var calendar
    @Environment(\.timeZone) private var timeZone

    var body: some View {
        var calendar = calendar
        let _ = calendar.timeZone = timeZone
        if let fixedDate {
            content(MonthGrid(date: fixedDate, calendar: calendar, locale: locale))
        } else {
            PanelTimelineView(MidnightSchedule(calendar: calendar)) { [calendar] context in
                content(MonthGrid(date: context.date, calendar: calendar, locale: locale))
            }
        }
    }

    private func content(_ grid: MonthGrid) -> some View {
        WidgetCanvas(widget: widget, room: room) { part in
            switch part.id {
            case .todayWeekday:
                let weekday = grid.weekday.fitting(part)
                WidgetText(part: part, text: weekday.text, widest: weekday.widest, tint: MonthGridView.accent)
            case .todayNumber: WidgetText(part: part, text: "\(grid.today ?? 1)")
            case .label where part.text?.tone == .secondary:
                // Under today the month alone: the same wording in a narrow column and a wide one.
                WidgetText(part: part, text: grid.month.long, shorter: [grid.month.short])
            case .label:
                // Beside the days, or without them, the month over its year.
                let isStacked = part.text?.lines == 2
                WidgetText(part: part, text: isStacked ? MonthGrid.stacked(grid.title) : grid.title,
                           widest: isStacked ? MonthGrid.stacked(grid.widestTitle) : grid.widestTitle)
            default:
                MonthGridView(grid: grid, size: part.frame.size, look: widget.dayGridLook(of: part.id),
                              dayStyle: part.texts[.monthDays] ?? widget.textStyle(of: .monthDays), showsWeekdays: widget.shows(.monthWeekdays),
                              isUnderName: MonthCalendarLayout.arrangement(widget, room) == .over)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(grid.title))
    }
}

/// Every midnight, from the last one on. Not every 86,400 seconds: the day the clocks change is an hour longer or shorter,
/// and today was marked an hour off from then on.
nonisolated struct MidnightSchedule: TimelineSchedule {
    let calendar: Calendar

    func entries(from startDate: Date, mode: TimelineScheduleMode) -> AnyIterator<Date> {
        var next: Date? = calendar.startOfDay(for: startDate)
        return AnyIterator {
            defer { next = next.flatMap { calendar.dateInterval(of: .day, for: $0)?.end } }
            return next
        }
    }
}

/// The days of a month in weeks, as a calendar page lays them out.
nonisolated struct MonthGrid: Equatable, Sendable {
    /// The weekdays' narrow names, from the calendar's first weekday.
    var weekdays: [String]
    /// The columns of the weekend's days.
    var weekend: Set<Int>
    /// Each week's days; nil before the month's first day and after its last.
    var weeks: [[Int?]]
    var today: Int?
    var title: String
    /// The title with the year's longest month: sized for it, the letters are as large every month.
    var widestTitle: String
    /// The month's name, and today's weekday as Calendar writes it over the day, each short too.
    var month: Name
    var weekday: Name

    /// A name, and its short form for a narrow room.
    struct Name: Equatable, Sendable {
        var long: String
        var short: String
        /// All those it takes turns with (a week's days).
        var longs: [String] = []
        var shorts: [String] = []

        /// It in `part`, whole or short, the same way and as large on every day of the week. (No single letter, as Hungarian's
        /// "V", where all of them are read whole, a little smaller.)
        func fitting(_ part: PlacedPart) -> (text: String, widest: String?) {
            guard let slot = part.text else { return (long, nil) }
            func width(_ name: String) -> CGFloat { TextMeasure.width(name, size: slot.size, weight: slot.weight) }
            func widest(_ names: [String]) -> String? { names.max { width($0) < width($1) } }
            let least = shorts.contains { $0.count < 3 } ? 0.8 : 0.88, longest = widest(longs)
            return longest.map(width) ?? 0 <= part.frame.width / least ? (long, longest) : (short, widest(shorts))
        }
    }

    init(date: Date, calendar: Calendar, locale: Locale) {
        var calendar = calendar
        calendar.locale = locale
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        let first = calendar.firstWeekday - 1
        weekdays = (0..<7).map { symbols[(first + $0) % 7] }
        let start = calendar.dateInterval(of: .month, for: date)?.start ?? date
        let count = calendar.range(of: .day, in: .month, for: date)?.count ?? 30
        let offset = (calendar.component(.weekday, from: start) - calendar.firstWeekday + 7) % 7
        weekend = Set((0..<7).filter { column in
            calendar.date(byAdding: .day, value: column - offset, to: start).map { calendar.isDateInWeekend($0) } ?? false
        })
        var cells: [Int?] = Array(repeating: nil, count: offset) + (1...count).map(Optional.init)
        while cells.count % 7 != 0 { cells.append(nil) }
        weeks = stride(from: 0, to: cells.count, by: 7).map { Array(cells[$0..<$0 + 7]) }
        today = calendar.component(.day, from: date)
        let style = Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone)
        title = start.formatted(style.month(.wide).year())
        month = Name(long: start.formatted(style.month(.wide)), short: start.formatted(style.month(.abbreviated)))
        let week = (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: date) }
        let longs = week.map { $0.formatted(style.weekday(.wide)).uppercased(with: locale) }
        let shorts = week.map { $0.formatted(style.weekday(.abbreviated)).uppercased(with: locale) }
        weekday = Name(long: longs.first ?? "", short: shorts.first ?? "", longs: longs, shorts: shorts)
        let months = calendar.monthSymbols
        widestTitle = title.replacingOccurrences(of: months[calendar.component(.month, from: start) - 1], with: months.max { $0.count < $1.count } ?? "")
    }

    /// A title of two words, one over the other.
    static func stacked(_ title: String) -> String {
        let words = title.split(separator: " ")
        return words.count == 2 ? words.joined(separator: "\n") : title
    }
}

/// The weekdays' letters over the weeks, today's number on a disc — as the grid's look sets them
/// (`DayGridLook`): a background behind each day and one behind the whole grid; the numbers in
/// their own type, size and colour (`ElementID.monthDays`), the weekdays in the same typeface.
///
/// Its room is measured in numbers (`MonthCalendarLayout`): the first and last columns' stand at its
/// sides and the last week's at its bottom, the weekdays' letters at its top — with a background behind
/// each day, that background instead of the number.
struct MonthGridView: View {
    let grid: MonthGrid
    let size: CGSize
    var look: DayGridLook = .plain
    var dayStyle: TextStyle = .plain
    var showsWeekdays = true
    /// Under the month's name, not beside today, whose weekday is on the line of the weekdays' letters.
    var isUnderName = false

    @Environment(\.displayScale) private var displayScale
    @Environment(\.isElementEditing) private var isEditing
    @Environment(\.widgetLayerPass) private var layerPass
    @Environment(AppModel.self) private var model

    static let accent = Color.red
    /// The grid's own background reaches this far round the numbers: to the widget's padding.
    private static let plateReach: CGFloat = 5
    /// That background's corners are as round as a button this tall: concentric with the widget's.
    private static let plateCorner: CGFloat = 28

    var body: some View {
        let page = page
        ZStack {
            if showsWeekdays {
                ForEach(Array(grid.weekdays.enumerated()), id: \.offset) { column, name in
                    Text(verbatim: name)
                        .font(Font(page.letterFont))
                        .foregroundStyle(.tertiary)
                        .standing(at: page.centre(column: column, row: 0), capHeight: page.letterFont.capHeight)
                }
                .opacity(layerPass == .underlay ? 0 : 1)
            }
            // The marks under all of the numbers: today's may reach towards those round it.
            ForEach(look.day.isShown ? page.days : page.days.filter { $0.number == grid.today }) { day in
                mark(day, page: page)
                    .frame(width: page.side, height: page.side)
                    .position(page.centre(column: day.column, row: day.row))
            }
            ForEach(page.days) { number($0, page: page) }
        }
        .frame(width: size.width, height: size.height)
        .background {
            if look.grid.isShown, drawsSurface(look.grid) {
                LookSurface(material: look.grid.material, fill: look.grid.fill, fillColor: look.grid.fillColor,
                            shape: RoundedRectangle(cornerRadius: look.grid.corners.radius(height: Self.plateCorner), style: .continuous))
                    .padding(-Self.plateReach)
            }
        }
        .shows(.text("28", part: .innerText(.monthDays, CGRect(origin: .zero, size: page.room), page.slot, style: dayStyle), points: page.font.pointSize),
               as: .monthDays, isEditing: isEditing)
    }

    /// Its background, and today's disc — in the days' own shape where they have one: its corners no longer
    /// showed round a disc.
    @ViewBuilder private func mark(_ day: Page.Day, page: Page) -> some View {
        let shape = RoundedRectangle(cornerRadius: look.day.isShown ? look.day.corners.radius(height: page.side) : page.side / 2, style: .continuous)
        if look.day.isShown, drawsSurface(look.day) {
            LookSurface(material: look.day.material, fill: look.day.fill, fillColor: look.day.fillColor, shape: shape)
        }
        if day.number == grid.today {
            shape.fill(Self.accent).opacity(layerPass == .underlay ? 0 : 1)
        }
    }

    private func number(_ day: Page.Day, page: Page) -> some View {
        let isToday = day.number == grid.today
        let font = isToday ? page.todayFont : page.font
        return Text(verbatim: "\(day.number)")
            .font(Font(font))
            .underline(dayStyle.isUnderlined)
            .strikethrough(dayStyle.isStruckThrough)
            .foregroundStyle(isToday ? AnyShapeStyle(.white) : color(isWeekend: grid.weekend.contains(day.column)))
            .standing(at: page.centre(column: day.column, row: day.row), capHeight: font.capHeight)
            .opacity(layerPass == .underlay ? 0 : 1)
    }

    /// Zoomed in Customize, glass is drawn under the picture of the rest (`SharpZoom`).
    private func drawsSurface(_ surface: SurfaceLook) -> Bool {
        layerPass == .all || (layerPass == .underlay) == surface.isGlass
    }

    /// The numbers' colour: the style's; on Automatic white, the weekend's dimmer, as Calendar has them.
    private func color(isWeekend: Bool) -> AnyShapeStyle {
        switch dayStyle.color {
        case .automatic: isWeekend ? AnyShapeStyle(.secondary) : AnyShapeStyle(.primary)
        case .custom(let rgb): AnyShapeStyle(rgb.color)
        case .artwork: AnyShapeStyle(model.media.artworkColor.map { Color($0) } ?? .islandAccent)
        }
    }

    // MARK: Where the days are

    private var page: Page {
        // Today's disc may reach past the room: to 7 pt from the widget's edge, and no nearer the edge of the grid's own background than 2.
        Page(grid: grid, size: size, style: dayStyle, showsWeekdays: showsWeekdays, isUnderName: isUnderName, hasMarks: look.day.isShown,
             reach: look.grid.isShown ? Self.plateReach - 2 : 4, pixel: 1 / displayScale)
    }

    /// The grid laid out: its type, and where each day is.
    private struct Page {
        struct Day: Identifiable {
            var number: Int
            var column: Int
            /// Counted with the weekdays' line.
            var row: Int
            var id: Int { number }
        }

        var days: [Day] = []
        /// How the numbers are set, before their style, and the room each has.
        let slot: TextSlot
        let room: CGSize
        let font: NSFont
        let todayFont: NSFont
        let letterFont: NSFont
        /// A day's mark: today's disc, the background behind each.
        let side: CGFloat
        /// The middles of the first column and of each row, and from one column to the next.
        private let left: CGFloat
        private let rows: [CGFloat]
        private let step: CGFloat

        /// Between the backgrounds behind two days.
        private static let gap: CGFloat = 1.5

        init(grid: MonthGrid, size: CGSize, style: TextStyle, showsWeekdays: Bool, isUnderName: Bool, hasMarks: Bool, reach: CGFloat, pixel: CGFloat) {
            let count = CGFloat(grid.weeks.count + (showsWeekdays ? 1 : 0))
            slot = MonthCalendarLayout.day(in: size, weeks: grid.weeks.count, showsWeekdays: showsWeekdays, hasMarks: hasMarks)
            let widest = slot.widest ?? ""
            // One size for all, their widest's. Set larger in Customize, as large as keeps them and today's disc apart.
            let cell = CGSize(width: size.width / 7, height: size.height / count)
            room = CGSize(width: hasMarks ? min(cell.width, cell.height) * 0.84 : cell.width * 0.9, height: cell.height * 0.62)
            let points = TextFit.fit(widest, in: room, style: style, slot: slot, isBox: false).points
            font = TextFit.font(style, slot: slot, points: points)
            var today = slot, letters = slot
            today.weight = .bold
            letters.weight = .semibold
            todayFont = TextFit.font(style, slot: today, points: points)
            letterFont = TextFit.font(style, slot: letters, points: points * MonthCalendarLayout.weekdayShare)
            let width = TextFit.width(of: widest, font: font), cap = font.capHeight
            // Whole pixels from a mark's middle to its edge, or a circle is not round.
            func even(_ side: CGFloat, _ rule: FloatingPointRoundingRule) -> CGFloat { max((side / (2 * pixel)).rounded(rule) * 2 * pixel, 1) }
            // What stands at the room's edges: the backgrounds, as large as all of them have room, or the numbers — at the
            // bottom a little higher where today's disc would reach too far past it.
            let disc = max(points * 1.68, width * 1.15)
            let row = showsWeekdays ? (size.height - (letterFont.capHeight - Self.gap) / 2) / (count - 0.5) : (size.height + Self.gap) / count
            let mark = even(min((size.width + Self.gap) / 7, row) - Self.gap, .down)
            let edge = hasMarks ? CGSize(width: mark, height: mark) : CGSize(width: width, height: max(cap, disc - 2 * reach))
            left = edge.width / 2
            step = (size.width - edge.width) / 6
            // The weeks up from the bottom, on whole pixels, so all are as far apart; what is over goes over the first — under
            // the month's name, over the weekdays' letters.
            let top = (showsWeekdays ? letterFont.capHeight : edge.height) / 2, bottom = size.height - edge.height / 2
            let pitch = ((bottom - top) / (count - 1) / pixel).rounded(.down) * pixel
            let weeks = grid.weeks.indices.map { bottom - CGFloat(grid.weeks.count - 1 - $0) * pitch }
            rows = (showsWeekdays ? [isUnderName ? bottom - CGFloat(grid.weeks.count) * pitch : top] : []) + weeks
            // Today's disc alone clears the numbers round it.
            side = hasMarks ? mark : even(max(min(disc, 2 * pitch - cap - 3, 2 * step - width - 3), width * 1.15), .toNearestOrAwayFromZero)
            for (week, cells) in grid.weeks.enumerated() {
                for (column, number) in cells.enumerated() {
                    if let number { days.append(Day(number: number, column: column, row: week + (showsWeekdays ? 1 : 0))) }
                }
            }
        }

        /// A day's middle.
        func centre(column: Int, row: Int) -> CGPoint { CGPoint(x: left + CGFloat(column) * step, y: rows[row]) }
    }
}

private extension View {
    /// A line of type with its capitals' middle at `point`: placed by its baseline, as seen, not by its line.
    func standing(at point: CGPoint, capHeight: CGFloat) -> some View {
        fixedSize()
            .alignmentGuide(.top) { $0[.firstTextBaseline] }
            .frame(width: 0, height: 0, alignment: .top)
            .position(x: point.x, y: point.y + capHeight / 2)
    }
}
