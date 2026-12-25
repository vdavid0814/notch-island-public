import SwiftUI

/// Up Next: the coming events of the user's calendars, each with its calendar's colour, its title and its time, and Join
/// where it is held in a call. A click on an event shows it in Calendar.
///
/// It reads `CalendarService`'s events, leased while it is shown, and never asks for the calendars by itself: until they are
/// allowed it is a button that does. A picture shows sample events and reads nothing.
struct UpNextWidget: View {
    let widget: IslandWidget
    let room: WidgetRoom

    @Environment(AppModel.self) private var model
    @Environment(\.isWidgetPreview) private var isPreview
    @Environment(\.isElementEditing) private var isEditing
    @Environment(\.widgetDate) private var fixedDate
    @Environment(\.locale) private var locale
    @Environment(\.timeZone) private var timeZone

    nonisolated static var title: String { String(localized: "Up Next") }

    var body: some View {
        WidgetCanvas(widget: widget, room: room) { part in
            if part.id == .label {
                WidgetText(part: part, text: Self.title)
            } else if let fixedDate {
                list(part, at: fixedDate)
            } else {
                // The tick is the last full minute's: an event that starts between two is told as the notice tells it.
                PanelTimelineView(.everyMinute) { list(part, at: isPreview ? $0.date : max($0.date, .now)) }
            }
        }
        .whileShown {
            if !isPreview { model.calendar.acquire() }
        } stop: {
            if !isPreview { model.calendar.release() }
        }
    }

    @ViewBuilder private func list(_ part: PlacedPart, at now: Date) -> some View {
        var calendar = Calendar(identifier: .gregorian)
        let _ = calendar.timeZone = timeZone
        let size = part.frame.size, service = model.calendar
        let made = isPreview ? CalendarService.samples(now: now, calendar: calendar) : model.meetings.demoEvents
        if made == nil, service.access != .granted {
            Button { if !isEditing { service.requestAccess() } } label: {
                ListEmpty(room: WidgetRoom(size: size, padding: LayoutKit.textInset), symbol: "calendar.badge.exclamationmark",
                          wordings: [String(localized: "Click to allow calendar access"), String(localized: "Click to allow access"), String(localized: "Allow access")])
                    .contentShape(.rect)
            }
            .buttonStyle(WidgetButtonPress())
            .help("Your events are read on this Mac only")
        } else {
            let events = Self.coming(made ?? service.events, hidden: model.preferences.meetings.hiddenCalendars, now: now, calendar: calendar)
            if events.isEmpty {
                // Nothing said before the first read, a moment after the widget is first shown.
                if !isEditing, made != nil || service.hasRead {
                    ListEmpty(room: WidgetRoom(size: size, padding: LayoutKit.textInset), symbol: "calendar",
                              wordings: [String(localized: "Nothing in the next 7 days"), String(localized: "Nothing coming up"), String(localized: "No events")])
                }
            } else {
                UpNextList(events: events, columns: UpNextLayout.columns(widget, size: size, events: events.count), size: size,
                           times: UpNextTimes(now: now, calendar: calendar, locale: locale), open: open, join: join)
            }
        }
    }

    /// The events to show, soonest first: not over, declined or cancelled, nor in a calendar switched off; one that is in two
    /// calendars once. Those of a whole day come after its others: they are not what is next.
    nonisolated static func coming(_ events: [CalendarEvent], hidden: Set<String> = [], now: Date, calendar: Calendar) -> [CalendarEvent] {
        var seen = Set<String>()
        return events
            .filter { $0.end > now && !$0.isOff && !hidden.contains($0.calendarID) && seen.insert($0.occurrence).inserted }
            .map { (event: $0, day: calendar.startOfDay(for: max($0.start, now))) }
            .sorted { a, b in
                if a.day != b.day { return a.day < b.day }
                if a.event.isAllDay != b.event.isAllDay { return b.event.isAllDay }
                return (a.event.start, a.event.title) < (b.event.start, b.event.title)
            }
            .map(\.event)
    }

    private func open(_ event: CalendarEvent) {
        guard !isPreview, !isEditing, !model.meetings.isDemo else { return }
        MeetingStyle.showInCalendar(event)
        model.controller.collapse()
    }

    private func join(_ event: CalendarEvent) {
        guard !isPreview, !isEditing else { return }
        model.meetings.join(event)
        model.controller.collapse()
    }
}

/// When an event is, said as people do and as its row has room for: the longest first.
nonisolated struct UpNextTimes {
    let now: Date
    let calendar: Calendar
    let locale: Locale

    /// Under its title: "In 12 min · 2:30 – 3:00 PM", "Tomorrow · 9:00 AM".
    func wordings(_ event: CalendarEvent) -> [String] {
        let days = days(to: event.start), place = MeetingNotice.place(event).map { " · " + $0 } ?? ""
        if event.isAllDay {
            guard days > 0 else { return [String(localized: "All day")] }
            return [day(event.start, .wide), day(event.start, .abbreviated)]
        }
        if event.start <= now {
            let end = calendar.isDate(event.end, inSameDayAs: now) ? time(event.end) : day(event.end, .wide)
            return [String(localized: "Now · until \(end)") + place, String(localized: "Now · until \(end)"), String(localized: "Until \(end)"),
                    String(localized: "Now")]
        }
        let span = MeetingNotice.span(event, locale: locale, timeZone: calendar.timeZone), start = time(event.start)
        let minutes = MeetingSchedule.minutes(until: event.start, from: now)
        if minutes <= Self.near {
            let left = String(localized: "In \(IslandFormat.minutes(minutes))")
            return ["\(left) · \(span)", "\(left) · \(start)", left]
        }
        if days == 0 { return [span + place, span, start] }
        let (long, short) = (day(event.start, .wide), day(event.start, .abbreviated))
        return ["\(long) · \(span)", "\(short) · \(span)", "\(long) · \(start)", "\(short) · \(start)", short]
    }

    /// Beside its title, where a row is one line: "12 min", "2:30 PM", "Fri 9:00 AM".
    func short(_ event: CalendarEvent) -> [String] {
        let days = days(to: event.start)
        if event.isAllDay { return [days > 0 ? day(event.start, .abbreviated) : String(localized: "All day")] }
        if event.start <= now { return [String(localized: "Now")] }
        let minutes = MeetingSchedule.minutes(until: event.start, from: now)
        if minutes <= Self.near { return [IslandFormat.minutes(minutes)] }
        let name = day(event.start, .abbreviated)
        return days == 0 ? [time(event.start)] : ["\(name) \(time(event.start))", name]
    }

    /// About to start, or running: its Join is the one to press.
    func isDue(_ event: CalendarEvent) -> Bool { event.start.timeIntervalSince(now) <= 15 * 60 }

    /// From this many minutes on the time of day says more than how long it is.
    private static let near = 60

    private func days(to date: Date) -> Int {
        calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: date)).day ?? 0
    }

    private func time(_ date: Date) -> String {
        var style = Date.FormatStyle(date: .omitted, time: .shortened, locale: locale)
        style.timeZone = calendar.timeZone
        return date.formatted(style)
    }

    /// "Tomorrow", then the weekday; a week from now, which has today's name, the date.
    private func day(_ date: Date, _ width: Date.FormatStyle.Symbol.Weekday) -> String {
        let days = days(to: date)
        if days == 1, width == .wide { return String(localized: "Tomorrow") }
        var style: Date.FormatStyle = days < 7 ? .dateTime.weekday(width) : .dateTime.day().month(.abbreviated)
        style.locale = locale
        style.timeZone = calendar.timeZone
        return date.formatted(style)
    }
}

/// The rows. Those of a column share its height, the first at its top; no further apart than they read well.
struct UpNextList: View {
    let events: [CalendarEvent]
    let columns: ListColumns
    let size: CGSize
    let times: UpNextTimes
    let open: (CalendarEvent) -> Void
    let join: (CalendarEvent) -> Void

    private static let tallest: CGFloat = 24, widestGap: CGFloat = 12

    var body: some View {
        let lines = CGFloat(columns.lines), pitch = (size.height + UpNextLayout.rowGap) / lines
        let height = min(pitch - UpNextLayout.rowGap, Self.tallest)
        let gap = lines > 1 ? min((size.height - height * lines) / (lines - 1), Self.widestGap) : 0
        let shown = Array(events.prefix(columns.count)), width = columns.width(in: size.width)
        let setting = UpNextRow.Setting(shown, size: CGSize(width: width, height: height))
        HStack(alignment: .top, spacing: columns.gap) {
            ForEach(0..<columns.columns, id: \.self) { column in
                VStack(alignment: .leading, spacing: gap) {
                    ForEach(shown.dropFirst(column * columns.lines).prefix(columns.lines), id: \.occurrence) { event in
                        UpNextRow(event: event, setting: setting, times: times, open: open, join: join)
                    }
                }
                .frame(width: width, alignment: .leading)
            }
        }
        // One row alone stands in the middle of what it has.
        .frame(width: size.width, height: size.height, alignment: columns.lines == 1 && size.height < 36 ? .leading : .topLeading)
    }
}

/// One event: its calendar's colour as a bar, its title over its time (beside it where the row is low), and Join.
private struct UpNextRow: View {
    let event: CalendarEvent
    let setting: Setting
    let times: UpNextTimes
    let open: (CalendarEvent) -> Void
    let join: (CalendarEvent) -> Void

    /// How all the rows of a list are set.
    struct Setting {
        let size: CGSize
        /// One line: the time beside the title.
        let isLow: Bool
        /// The title's size: smaller where that shows one whole that would be cut.
        let points: CGFloat
        /// Join's capsule; as wide as it is high, a camera stands in it for the word.
        let join: CGSize
        /// Times end where Join starts, also beside an event without one.
        let hasJoins: Bool

        init(_ events: [CalendarEvent], size: CGSize) {
            self.size = size
            isLow = size.height < 17
            hasJoins = events.contains { $0.call != nil }
            let height = isLow ? min(size.height + 3, 17) : min(size.height + 1, 22)
            let word = FadingLine.width(String(localized: "Join"), Self.joinPoints(height), .semibold) + height * 0.9
            join = CGSize(width: isLow || size.width < 150 ? height : word.rounded(.up), height: height)
            let large = isLow ? min(max(size.height * 0.95, 10), 12.5) : min(max(size.height / (LayoutKit.capHeight * (1 + timeShare) + between), 11), 13)
            guard !isLow else { points = large; return }
            let width = size.width, join = join.width
            points = ListColumns.size(large, least: 10.5, whole: events.map { event in
                let room = Self.room(width, join: event.call == nil ? 0 : join)
                return stride(from: large, through: 10.5, by: -0.5).first { FadingLine.width(MeetingStyle.title(event), $0, .semibold) <= room } ?? 0
            })
        }

        static func joinPoints(_ height: CGFloat) -> CGFloat { min(height * 0.57, 12) }

        static func room(_ width: CGFloat, join: CGFloat) -> CGFloat { max(width - bar - gap - (join > 0 ? join + gap : 0), 1) }
    }

    private static let bar: CGFloat = 3, gap: CGFloat = 7
    /// The two lines' share of the title's size: capitals, the room between, and the time's capitals.
    private static let timeShare: CGFloat = 0.86, between: CGFloat = 0.42

    var body: some View {
        let size = setting.size, points = setting.points
        let room = Setting.room(size.width, join: event.call != nil || setting.isLow && setting.hasJoins ? setting.join.width : 0)
        HStack(spacing: Self.gap) {
            Button { open(event) } label: {
                HStack(spacing: Self.gap) {
                    Capsule().fill(MeetingStyle.color(event)).frame(width: Self.bar, height: size.height)
                    if setting.isLow { line(points, room) } else { pair(points, room) }
                }
                .frame(height: size.height)
                .contentShape(.rect)
            }
            .buttonStyle(WidgetButtonPress())
            .help(MeetingStyle.title(event))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("\(MeetingStyle.title(event)), \(times.wordings(event)[0])"))
            .accessibilityAddTraits(.isButton)
            if let call = event.call {
                Button { join(event) } label: { joinLabel }
                    .buttonStyle(WidgetButtonPress())
                    .help("Join in \(call.service.title)")
                    .accessibilityLabel(Text("Join \(MeetingStyle.title(event))"))
            }
        }
        .frame(width: size.width, height: size.height, alignment: .leading)
    }

    private func pair(_ points: CGFloat, _ room: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: points * Self.between) {
            FadingLine(texts: [MeetingStyle.title(event)], size: points, weight: .semibold, room: room)
            FadingLine(texts: times.wordings(event), size: points * Self.timeShare, weight: .medium, room: room)
                .foregroundStyle(.secondary)
        }
    }

    private func line(_ points: CGFloat, _ room: CGFloat) -> some View {
        let wordings = times.short(event), most = room * 0.45
        let time = wordings.first { FadingLine.width($0, points, .medium) <= most } ?? wordings[wordings.count - 1]
        let width = min(FadingLine.width(time, points, .medium), room)
        return HStack(spacing: Self.gap) {
            FadingLine(texts: [MeetingStyle.title(event)], size: points, weight: .semibold, room: max(room - width - Self.gap, 1))
            FadingLine(texts: [time], size: points, weight: .medium, room: width, alignment: .trailing).foregroundStyle(.secondary)
        }
    }

    // MARK: Join

    private var joinLabel: some View {
        let isDue = times.isDue(event), (width, height) = (setting.join.width, setting.join.height)
        return Group {
            if width > height {
                Text("Join").font(.system(size: Setting.joinPoints(height), weight: .semibold))
            } else {
                Image(systemName: "video.fill").font(.system(size: height * 0.42, weight: .semibold))
            }
        }
        .foregroundStyle(isDue ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
        .frame(width: width, height: height)
        .background(isDue ? AnyShapeStyle(MeetingStyle.join) : AnyShapeStyle(.primary.opacity(0.14)), in: .capsule)
        .contentShape(.capsule)
    }
}

/// A line of a list in the first of its wordings there is room for; one too long even so with its last letters fading out,
/// never with dots.
private struct FadingLine: View {
    let texts: [String]
    let size: CGFloat
    let weight: Font.Weight
    let room: CGFloat
    var alignment: Alignment = .leading

    static func width(_ text: String, _ size: CGFloat, _ weight: Font.Weight) -> CGFloat {
        TextMeasure.width(text, size: size, weight: weight == .semibold ? .semibold : .medium).rounded(.up) + 1
    }

    var body: some View {
        let whole = texts.first { Self.width($0, size, weight) <= room }
        let text = Text(whole ?? texts.last ?? "")
            .font(.system(size: size, weight: weight).monospacedDigit())
            .lineLimit(1)
            .fixedSize()
            .frame(width: room, height: LayoutKit.band(size), alignment: alignment)
        if whole == nil {
            text.mask {
                HStack(spacing: 0) {
                    Color.black
                    LinearGradient(colors: [.black, .clear], startPoint: .leading, endPoint: .trailing).frame(width: min(size, room / 3))
                }
                // What hangs under the letters' line shows too.
                .padding(.vertical, -size * 0.4)
            }
        } else {
            text
        }
    }
}
