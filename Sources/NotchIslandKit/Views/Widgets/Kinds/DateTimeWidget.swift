import SwiftUI

/// The time and today's date (`DateTimeLayout`). Ticks once a minute, on the minute, only while shown.
struct DateTimeWidget: View {
    let widget: IslandWidget
    let room: WidgetRoom

    @Environment(\.widgetDate) private var fixedDate
    @Environment(\.locale) private var locale
    @Environment(\.timeZone) private var zone

    var body: some View {
        Group {
            if let fixedDate {
                content(fixedDate)
            } else {
                PanelTimelineView(.everyMinute) { content($0.date) }
            }
        }
        .accessibilityElement(children: .combine)
    }

    static func timeText(_ date: Date) -> String { date.formatted(.dateTime.hour().minute()) }

    /// The date as Customize shows and sizes it (on its own, the widget picks the longest wording that fits).
    static func dateText(_ date: Date) -> String { date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)) }

    private func content(_ date: Date) -> some View {
        WidgetCanvas(widget: widget, room: room) { part in
            if part.id == .readout {
                TimeFigures(part: part, date: date, locale: locale, zone: zone)
            } else if part.style.isPlaced {
                // Placed in Customize: "Thu, 24 Sep" and shorter.
                let wordings = DateWording(locale: locale, zone: zone).placed(date)
                let held = part.held(wordings)
                WidgetText(part: part, text: held[0], shorter: Array(held.dropFirst()))
            } else {
                let wording = DateWording(locale: locale, zone: zone).fitting(part, date: date)
                WidgetText(part: part, text: wording.text, widest: wording.widest)
            }
        }
    }
}

/// A date in words: "Thursday, 24 September", or its day over its date, each shorter where the room is.
private struct DateWording {
    let locale: Locale
    let zone: TimeZone

    /// How it is said: the day, the date after it or under it.
    private enum Style: CaseIterable {
        case long, longMonth, short
        case stackedLong, stackedDay, stackedShort

        static let line = [long, longMonth, short], stacked = [stackedLong, stackedDay, stackedShort]
    }

    /// The longest wording that is whole in `part` on any day of the year, about as large as its layout sets it: the same all
    /// year, and the letters as large every day. Where none is, the shortest, as large as it is today.
    @MainActor func fitting(_ part: PlacedPart, date: Date) -> (text: String, widest: String?) {
        let styles = part.text?.lines == 2 ? Style.stacked : Style.line, slot = part.text ?? .caption(12)
        let style = styles.first { DateWording.width(widest($0), slot: slot) <= part.frame.width / 0.9 }
        return style.map { (text(date, $0), widest($0)) } ?? (text(date, styles[styles.count - 1]), nil)
    }

    func placed(_ date: Date) -> [String] {
        [text(date, Style.short), text(date, Style.stackedShort), text(date, .dateTime.day().month(.abbreviated))]
    }

    private func text(_ date: Date, _ style: Style) -> String {
        switch style {
        case .long: text(date, .dateTime.weekday(.wide).day().month(.wide))
        case .longMonth: text(date, .dateTime.weekday(.abbreviated).day().month(.wide))
        case .short: text(date, .dateTime.weekday(.abbreviated).day().month(.abbreviated))
        case .stackedLong: text(date, .dateTime.weekday(.wide)) + "\n" + text(date, .dateTime.day().month(.wide))
        case .stackedDay: text(date, .dateTime.weekday(.wide)) + "\n" + text(date, .dateTime.day().month(.abbreviated))
        case .stackedShort: text(date, .dateTime.weekday(.abbreviated)) + "\n" + text(date, .dateTime.day().month(.abbreviated))
        }
    }

    private func text(_ date: Date, _ style: Date.FormatStyle) -> String {
        var style = style
        style.locale = locale
        style.timeZone = zone
        return date.formatted(style)
    }

    // MARK: The widest day of the year

    @MainActor private static var known: [String: String] = [:]

    /// The widest a year's dates come to be in `style`: the widest weekday on a late day of each month.
    @MainActor private func widest(_ style: Style) -> String {
        let key = "\(locale.identifier)|\(style)"
        if let known = Self.known[key] { return known }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let slot = TextSlot.caption(12)
        func longest(_ dates: [Date], _ reading: (Date) -> String) -> Date? {
            dates.max { Self.width(reading($0), slot: slot) < Self.width(reading($1), slot: slot) }
        }
        let week = (20...26).compactMap { calendar.date(from: DateComponents(year: 2026, month: 1, day: $0, hour: 12)) }
        let weekday = longest(week) { text($0, .dateTime.weekday(.wide)) }.map { calendar.component(.weekday, from: $0) }
        let days = (1...12).flatMap { month in (20...26).compactMap { calendar.date(from: DateComponents(year: 2026, month: month, day: $0, hour: 12)) } }
            .filter { calendar.component(.weekday, from: $0) == weekday }
        let text = longest(days) { text($0, style) }.map { text($0, style) } ?? ""
        Self.known[key] = text
        return text
    }

    /// How wide its widest line is, as large as `slot` sets it.
    private static func width(_ text: String, slot: TextSlot) -> CGFloat {
        text.split(separator: "\n").map { TextMeasure.width(String($0), size: slot.size, weight: slot.weight) }.max() ?? 0
    }
}

/// The time of day in figures: "10:52", its "AM" small after it; where it has two lines, the hours over the minutes.
struct TimeFigures: View {
    let part: PlacedPart
    let date: Date
    let locale: Locale
    let zone: TimeZone
    /// Without its AM or PM, for larger figures: a dial beside it says which of the two it can be.
    var isShort = false

    var body: some View {
        let text = text(date), shorter = part.text?.lines == 2 ? [Self.stacked(text)].compactMap { $0 } : []
        let part = withUnit(Self.period(text))
        WidgetText(part: part, text: text, widest: widest, shorter: shorter)
            .offset(x: shift(part, text, shorter))
    }

    private func text(_ date: Date) -> String {
        var style = Date.FormatStyle.dateTime.hour().minute()
        style.locale = locale
        style.timeZone = zone
        let text = date.formatted(style)
        guard isShort, let first = text.firstIndex(where: \.isNumber), let last = text.lastIndex(where: \.isNumber) else { return text }
        return String(text[first...last])
    }

    /// As wide as the widest time of this half of the day ("22:58"), so the time keeps its size as the minutes go by.
    private var widest: String? {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let hour = Self.period(text(date)) != nil && calendar.component(.hour, from: date) < 12 ? 10 : 22
        let time = calendar.date(bySettingHour: hour, minute: 58, second: 0, of: date).map(text)
        return part.text?.lines == 2 ? time.flatMap(Self.stacked) : time
    }

    /// What a time ends in after its figures: " AM".
    private static func period(_ text: String) -> String? {
        text.lastIndex(where: \.isNumber).map { String(text[text.index(after: $0)...]) }.flatMap { $0.isEmpty ? nil : $0 }
    }

    /// The hours over the minutes, without what stands between or after them.
    private static func stacked(_ text: String) -> String? {
        let figures = text.split { !$0.isNumber }
        return figures.count == 2 ? figures.joined(separator: "\n") : nil
    }

    private func withUnit(_ unit: String?) -> PlacedPart {
        guard let unit, var slot = part.text else { return part }
        var part = part
        slot.unit = unit
        part.slot.content = .text(slot)
        return part
    }

    // MARK: Where it is seen to stand

    /// How far it is moved to stand where it is seen to: its first figure's edge on the line of the letters over it — a 1 has
    /// much more empty before it than a 2, all figures being as wide — or, in the middle, all of it there, its AM or PM too.
    private func shift(_ part: PlacedPart, _ text: String, _ shorter: [String]) -> CGFloat {
        let (shown, reading) = WidgetText.shown(part, text, shorter: shorter, widest: widest), alignment = part.style.alignment ?? part.text?.alignment
        // (A background stays round its box.)
        guard let slot = shown.text, slot.lines == 1, part.style.background == nil else { return 0 }
        let fitted = WidgetText.fitted(shown, text: reading)
        guard let line = fitted.lines.first, fitted.lines.count == 1 else { return 0 }
        let font = TextFit.font(shown.style, slot: slot, points: fitted.points)
        let ink = CTLineGetBoundsWithOptions(CTLineCreateWithAttributedString(NSAttributedString(string: String(reading.prefix(1)), attributes: [.font: font])),
                                             .useGlyphPathBounds)
        switch alignment {
        case .leading: return DateTimeLayout.bearing * slot.size - ink.minX
        case .center: return (shown.frame.width - line.width) / 2 - line.x - max(ink.minX - DateTimeLayout.bearing * fitted.points, 0) / 2
        default: return 0
        }
    }
}

nonisolated private extension PlacedPart {
    /// `wordings`, longest first, from the first one on that its slot holds as large as Customize set it: the room a text
    /// set larger is given reaches over what is beside it, and a wider widget's longer wording would too.
    func held(_ wordings: [String]) -> [String] {
        guard let text, let size = style.size.map({ CGFloat($0) }), size > text.size, let last = wordings.last else { return wordings }
        func width(_ wording: String) -> CGFloat {
            wording.split(separator: "\n").map { TextMeasure.width(String($0), size: size, weight: text.weight) }.max() ?? 0
        }
        let fitting = wordings.drop { width($0) > slot.frame.width }
        return fitting.isEmpty ? [last] : Array(fitting)
    }
}
