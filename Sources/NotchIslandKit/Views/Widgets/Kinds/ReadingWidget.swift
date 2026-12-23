import AppKit
import SwiftUI

/// What a readout shows now: its value, what names it and its symbol; a second fact, and what share of a whole the value is.
struct WidgetReading: Equatable {
    /// A value in round figures, and the widest it may come to show.
    struct Brief: Equatable {
        var value: String
        var widest: String?
    }

    var value: String
    /// The widest it may come to show: sized for it, so the type does not jump as the reading changes.
    var widest: String?
    /// The value for a small widget; nil: as it is.
    var brief: Brief?
    var symbol: String
    /// What the value is.
    var caption: String
    /// Fewer and fewer words for it: the first there is room for is shown. The other texts have theirs in one list.
    var shorter: [String]
    /// The caption where the second fact is not shown and is needed to read the value right (the day a city is in).
    var fuller: [String]?
    /// The second fact, read on its own; empty: none is known now.
    var detail: [String]
    /// The second fact read on after the value ("of 494 GB"), where it is right under that.
    var following: [String]?
    /// The value's share of a whole, 0…1; nil: not known now, or no share.
    var share: Double?

    init(_ value: String, widest: String? = nil, brief: Brief? = nil, symbol: String, caption: [String], fuller: [String]? = nil,
         detail: [String] = [], following: [String]? = nil, share: Double? = nil) {
        self.value = value
        self.widest = widest
        self.brief = brief
        self.symbol = symbol
        self.caption = caption.first ?? ""
        shorter = Array(caption.dropFirst())
        self.fuller = fuller
        self.detail = detail
        self.following = following
        self.share = share
    }
}

/// A readout, the base of every widget that shows one value (World Clock first): its symbol, a caption
/// and the value, a second fact and a bar (`ReadingLayout`), each moved and styled on its own in Customize.
struct ReadingWidget: View {
    let widget: IslandWidget
    let room: WidgetRoom
    let reading: WidgetReading

    @Environment(\.controlSize) private var controlSize

    var body: some View {
        let showsDetail = ReadingLayout.showsDetail(widget, room)
        let brief = ReadingLayout.isRound(room) ? reading.brief : nil
        let value = brief?.value ?? reading.value, own = [reading.caption] + reading.shorter
        let caption = showsDetail ? own : reading.fuller ?? own
        let detail = ReadingLayout.detailFollows(widget, room) ? reading.following ?? reading.detail : reading.detail
        WidgetCanvas(widget: widget, room: room) { part in
            switch part.id {
            case .symbol:
                WidgetButton(part: part, symbol: reading.symbol, role: .symbol, drawsChanges: false)
                    .offset(x: startsWithInk(part) ? ink(ReadingLayout.symbol(of: widget.kind), part).minX - ink(reading.symbol, part).minX : 0)
            case .label:
                words(caption, part).offset(x: captionShift(part))
            case .detail:
                words(detail, part)
            case .levelSlider:
                bar(part)
            default:
                let widest = brief?.widest ?? reading.widest
                WidgetText(part: part, text: value, widest: widest)
                    .offset(x: widget.drawsAsBefore ? 0 : FigureInk.shift(value, in: WidgetText.sized(part, widest: widest)))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(caption.first ?? ""): \(value)"))
        .accessibilityValue(Text(showsDetail ? detail.first ?? "" : ""))
    }

    /// The longest wording that is whole at its full size: the texts of all the readouts beside each other are as large.
    private func words(_ words: [String], _ part: PlacedPart) -> some View {
        var words = words
        if !part.style.isPlaced, let slot = part.text, slot.lines == 1,
           let first = words.firstIndex(where: { !$0.contains("\n") && WidgetText.fitted(part, text: $0).points >= slot.size * 0.97 }) {
            words.removeFirst(first)
        }
        return WidgetText(part: part, text: words.first ?? "", shorter: Array(words.dropFirst()))
    }

    // MARK: A symbol the kind has only at times (a plug, an exclamation mark)

    /// Its ink starts where that of the usual one does, and a caption beside it as far after it.
    private func startsWithInk(_ part: PlacedPart) -> Bool {
        !widget.drawsAsBefore && reading.symbol != ReadingLayout.symbol(of: widget.kind) && !part.look.material.hasShape && ReadingLayout.startsWithInk(widget, room)
    }

    private func ink(_ symbol: String, _ part: PlacedPart) -> CGRect { WidgetButton.symbolFrame(symbol, in: part) }

    private func captionShift(_ caption: PlacedPart) -> CGFloat {
        guard !caption.style.isPlaced, ReadingLayout.isCaptionBesideInk(widget, room),
              let part = WidgetPlacement.parts(of: widget, in: room).first(where: { $0.id == .symbol }), startsWithInk(part) else { return 0 }
        return ink(reading.symbol, part).width - ink(ReadingLayout.symbol(of: widget.kind), part).width
    }

    /// Drawn as a level's line is (`ProgressLook`), as thick as the layout has it, and only read.
    private func bar(_ part: PlacedPart) -> some View {
        var look = part.line
        look.barThickness *= Double(ReadingLayout.barHeight(room) / ScrubTrack.thickness(controlSize))
        return ScrubTrack(position: reading.share ?? 0, duration: 1, look: look, drawsOnLayer: false, isAdjustable: false) { _ in } commit: {}
    }
}

/// Where a value's figures are seen to start and end, which is not where their room does.
@MainActor private enum FigureInk {
    /// How far `text` is moved across in its box. At a line's start its first figure's ink is on the line the symbol and the
    /// caption start on: figures are all as wide, and a large 1 stood well inside it.
    static func shift(_ text: String, in part: PlacedPart) -> CGFloat {
        guard let slot = part.text, part.style.background == nil else { return 0 }
        let fitted = WidgetText.fitted(part, text: text)
        guard fitted.lines.count == 1 else { return 0 }
        switch part.style.alignment ?? slot.alignment {
        case .leading: return line - start(of: text, style: part.style, slot: slot) * fitted.points
        default: return 0
        }
    }

    /// How far after a line's start a caption's letters have their ink.
    private static let line: CGFloat = 0.8

    private static var known: [String: CGFloat] = [:]

    /// Where the first figure of `text` has its ink, as a share of its size.
    private static func start(of text: String, style: TextStyle, slot: TextSlot) -> CGFloat {
        guard let first = text.first else { return 0 }
        let key = "\(first)\(style.design)\(style.isBold)\(style.isItalic)"
        if let start = known[key] { return start }
        let font = TextFit.font(style, slot: slot, points: 100)
        let written = CTLineCreateWithAttributedString(NSAttributedString(string: String(first), attributes: [.font: font]))
        let ink = CTLineGetBoundsWithOptions(written, .useGlyphPathBounds)
        let start = ink.isNull ? 0 : ink.minX / 100
        known[key] = start
        return start
    }
}

/// The time in another city: the city's time, its name (or the user's caption, and a day before or
/// after where it is one) and a globe. Ticks once a minute, on the minute, only while shown.
struct WorldClockWidget: View {
    let widget: IslandWidget
    let room: WidgetRoom

    @Environment(\.widgetDate) private var fixedDate
    @Environment(\.locale) private var locale
    @Environment(\.timeZone) private var home

    var body: some View {
        if let fixedDate {
            ReadingWidget(widget: widget, room: room, reading: Self.reading(widget.config, at: fixedDate, locale: locale, home: home))
        } else {
            PanelTimelineView(.everyMinute) { context in
                ReadingWidget(widget: widget, room: room, reading: Self.reading(widget.config, at: context.date, locale: locale, home: home))
            }
        }
    }

    /// Cupertino's, until a city is set.
    nonisolated static let defaultZone = "America/Los_Angeles"

    /// The city a time zone is named after ("Europe/Budapest" → "Budapest").
    nonisolated static func city(_ zone: TimeZone) -> String {
        zone.identifier.split(separator: "/").last.map { $0.replacingOccurrences(of: "_", with: " ") } ?? zone.identifier
    }

    nonisolated static func zone(_ config: WidgetConfig) -> TimeZone {
        config.timeZone.flatMap(TimeZone.init(identifier:)) ?? TimeZone(identifier: defaultZone) ?? .current
    }

    /// The caption: the user's name for it, else the city's (Cupertino's own).
    nonisolated static func name(_ config: WidgetConfig) -> String {
        config.label ?? (config.timeZone == nil ? "Cupertino" : city(zone(config)))
    }

    /// How many days ahead of `home`'s the day there is.
    private static func days(_ config: WidgetConfig, at date: Date, home: TimeZone) -> Int {
        let zone = zone(config)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = home
        let here = calendar.dateComponents([.year, .month, .day], from: date)
        calendar.timeZone = zone
        let away = calendar.dateComponents([.year, .month, .day], from: date)
        return calendar.dateComponents([.day], from: here, to: away).day ?? 0
    }

    /// How far the clocks there are ahead ("+5h 30m") or behind; nil: they read the same.
    private static func ahead(_ config: WidgetConfig, at date: Date, locale: Locale, home: TimeZone) -> String? {
        let seconds = zone(config).secondsFromGMT(for: date) - home.secondsFromGMT(for: date)
        guard seconds != 0 else { return nil }
        let apart = Duration.seconds(abs(seconds)).formatted(.units(allowed: [.hours, .minutes], width: .narrow).locale(locale))
        return (seconds > 0 ? "+" : "−") + apart
    }

    static func reading(_ config: WidgetConfig, at date: Date, locale: Locale, home: TimeZone) -> WidgetReading {
        var style = Date.FormatStyle.dateTime.hour().minute()
        style.timeZone = zone(config)
        style.locale = locale
        // As wide as the widest time ("22:58" there), so the value does not jump as the minutes go by.
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone(config)
        let widest = calendar.date(bySettingHour: 22, minute: 58, second: 0, of: date)?.formatted(style)
        let name = name(config), days = days(config, at: date, home: home), ahead = ahead(config, at: date, locale: locale, home: home)
        let day = days == 0 ? String(localized: "Today") : days > 0 ? String(localized: "Tomorrow") : String(localized: "Yesterday")
        // Where the day is not told by itself, another one is told with the name, under it or in as many words as there is room for.
        let fuller = days == 0 ? nil : ["\(name)\n\(day)", String(localized: "\(name) · \(day)"),
                                        days > 0 ? String(localized: "\(name) +1 day") : String(localized: "\(name) −1 day"),
                                        days > 0 ? String(localized: "\(name) +1d") : String(localized: "\(name) −1d"), name]
        return WidgetReading(date.formatted(style), widest: widest, symbol: "globe", caption: [name], fuller: fuller,
                             detail: ahead.map { ["\(day), \($0)", days == 0 ? $0 : day] } ?? [day])
    }
}
