import SwiftUI

/// A readout (World Clock, Memory, the battery's figures…): its symbol, a caption that names it and its value; where
/// there is room, a second fact (how much there is in all, the day in that city) and, under a value that is a share of a
/// whole, that share as a bar.
///
/// Three rows tall, or about square, it is a tile: the symbol at the top, the caption right over the value at the bottom.
/// Two rows and wider, or over a bar on three, the symbol and the caption are one line at the top, and the value has all the
/// rest. Very wide, the words are a column at its start and the value is as large as it can be at its end, for most would
/// leave half the widget empty under a line. On one row the words start it and the value ends it, as in a list; three cells
/// wide a value nearly as long as that (a time) is under its caption, the two beside the symbol.
///
/// Which of these it is goes by the kind and the widget's size, never by what it reads or how large the island is.
nonisolated enum ReadingLayout {
    enum Arrangement: Int { case row, header, narrow, line, tile, tower, wide, split }

    static func arrangement(_ widget: IslandWidget, _ room: WidgetRoom) -> Arrangement {
        let showsWords = widget.shows(.label) || widget.shows(.detail), ratio = room.width / max(room.height, 1)
        guard isTall(room) else {
            if room.width < leastRow { return .narrow }
            if ratio >= 5 { return showsWords ? .line : .row }
            let isPair = isTime(widget.kind) && (widget.shows(.symbol) || isTwelveHour)
            return widget.shows(.label) && !isPair ? .split : .row
        }
        if isLarge(room) {
            return ratio < 0.8 ? .tower : ratio >= 1.5 && showsBar(widget) ? .header : .tile
        }
        guard ratio >= 1.5 else { return .tile }
        // (Beside anything a time with AM or PM would be much smaller than under it.)
        let isWide = ratio >= (showsWords ? 2.6 : 2) && !(isTwelveHour && isClock(widget.kind))
        return isWide ? .wide : .header
    }

    /// A time of the day, or how long until one: longer than the other values, about as long as two texts are.
    private static func isTime(_ kind: IslandWidgetKind) -> Bool { isClock(kind) || kind == .batteryTime }
    private static func isClock(_ kind: IslandWidgetKind) -> Bool { kind == .worldClock || kind == .batteryLastCharge }

    static func isTall(_ room: WidgetRoom) -> Bool { room.height >= 56 }

    /// On one row and two cells wide the value is in round figures: its decimals would set it smaller, or its caption.
    static func isRound(_ room: WidgetRoom) -> Bool { !isTall(room) || room.width < leastRow }

    /// Narrower than this is two cells.
    private static let leastRow: CGFloat = 100

    /// Whether the second fact is shown: switched on, and with room beside or under the rest.
    static func showsDetail(_ widget: IslandWidget, _ room: WidgetRoom) -> Bool {
        guard widget.shows(.detail) else { return false }
        return switch arrangement(widget, room) {
        case .narrow, .row, .split: false
        case .line, .tower, .wide: true
        case .header: room.width >= room.height * 2 || isLarge(room)
        case .tile: isLarge(room)
        }
    }

    /// Whether it is under the value, and read on after that ("of 494 GB").
    static func detailFollows(_ widget: IslandWidget, _ room: WidgetRoom) -> Bool {
        switch arrangement(widget, room) {
        case .tower: true
        case .tile: !widget.shows(.symbol)
        default: false
        }
    }

    /// Three rows tall: a tile has room for more than its value.
    private static func isLarge(_ room: WidgetRoom) -> Bool { room.height >= 108 }

    static func layout(_ widget: IslandWidget, _ room: WidgetRoom) -> WidgetLayout {
        let arrangement = arrangement(widget, room)
        let slots = switch arrangement {
        case .row: row(widget, room)
        case .header: header(widget, room)
        case .narrow: narrow(widget, room)
        case .line: line(widget, room)
        case .split: split(widget, room)
        case .wide: wide(widget, room)
        case .tile, .tower: tile(widget, room)
        }
        return WidgetLayout(arrangement: arrangement.rawValue, slots: slots)
    }

    // MARK: Its texts

    /// The captions of a kind whose name is always the same, in fewer and fewer words; the longest of a few, where it goes
    /// by what is read (the time left).
    static func captions(of kind: IslandWidgetKind) -> [String] {
        let chip = ChipSensors.shortName(ChipSensors.name)
        return switch kind {
        case .uptime: [String(localized: "Uptime")]
        case .diskSpace: [String(localized: "Free Space"), String(localized: "Free")]
        case .memory: [String(localized: "Memory Used"), String(localized: "Memory")]
        case .chipTemperature: [String(localized: "\(chip) Chip"), chip]
        case .batteryTime: [String(localized: "Remaining")]
        case .batteryHealth: [String(localized: "Battery Health"), String(localized: "Health")]
        case .batteryCycles: [String(localized: "Battery Cycles"), String(localized: "Cycles")]
        case .batteryPower: [String(localized: "Power")]
        case .batteryTemperature: [String(localized: "Battery")]
        case .charger: [String(localized: "Charger")]
        case .batteryLastCharge: [String(localized: "Last Charged"), String(localized: "Charged")]
        default: []
        }
    }

    /// How wide `widget`'s caption is, `points` large, or its shortest; nil: not known. A world clock's is its city's name.
    private static func captionWidth(_ widget: IslandWidget, _ points: CGFloat, isShort: Bool = false) -> CGFloat? {
        let all = widget.kind == .worldClock ? [WorldClockWidget.name(widget.config)] : captions(of: widget.kind)
        return (isShort ? all.last : all.first).map { TextMeasure.width($0, size: points, weight: .medium).rounded(.up) + 1 }
    }

    /// The size `widget`'s caption comes to be set at in `width`: a city's name has no shorter one, and what is under it is
    /// smaller than it.
    private static func nameSize(_ widget: IslandWidget, _ points: CGFloat, in width: CGFloat) -> CGFloat {
        // (That width has a point to spare.)
        guard widget.kind == .worldClock, let own = captionWidth(widget, points).map({ $0 - 1 }), own > width else { return points }
        return max(half(points * width / own), 9)
    }

    /// Type sizes go by half points; in a widget still growing out of nothing there is one too.
    private static func half(_ points: CGFloat) -> CGFloat { max((points * 2).rounded(.down) / 2, 1) }

    /// What a value ends in, set smaller than its figures.
    private static func unit(of kind: IslandWidgetKind) -> String? {
        switch kind {
        case .memory, .diskSpace: "\u{a0}GB"
        case .batteryPower, .charger: "\u{a0}W"
        case .chipTemperature, .batteryTemperature: isFahrenheit ? nil : "\u{202f}°C"
        default: nil
        }
    }

    /// Read without its letter there ("115°"), and in three figures. (Asked anew each time, as `isTwelveHour`: the values
    /// follow System Settings at once, and their room with them.)
    private static var isFahrenheit: Bool { Locale.current.measurementSystem == .us }

    /// About the longest a value comes to read, but for its unit: in round figures, or to a decimal.
    private static func longest(_ kind: IslandWidgetKind, isRound: Bool) -> String {
        switch kind {
        case .worldClock, .batteryLastCharge: time
        case .uptime: "8d 23h"
        case .batteryTime: "8h 58m"
        case .diskSpace, .batteryCycles: "888"
        case .charger: "88"
        case .batteryPower: isRound ? "+8.8" : "+88.8"
        case .batteryHealth: IslandFormat.percent(0.88)
        case .chipTemperature, .batteryTemperature: isFahrenheit ? "188°" : "88"
        default: isRound ? "8.8" : "88.8"
        }
    }

    /// A time as this Mac writes it.
    private static var time: String { isTwelveHour ? "10:58 PM" : "22:58" }
    private static var isTwelveHour: Bool { [.oneToTwelve, .zeroToEleven].contains(Locale.current.hourCycle) }

    /// One that comes now and then, longer than those a value is sized by: with room beside its words it has that.
    private static func rare(_ kind: IslandWidgetKind) -> String? {
        switch kind {
        case .uptime, .batteryTime: "23h 58m"
        case .chipTemperature where !isFahrenheit: "108"
        case .charger: "188"
        case .batteryHealth: IslandFormat.percent(1)
        default: nil
        }
    }

    /// How wide the longest value of `kind` is, `points` large.
    private static func valueWidth(_ kind: IslandWidgetKind, _ points: CGFloat, isRound: Bool) -> CGFloat {
        width(of: longest(kind, isRound: isRound), kind, points)
    }

    /// How wide `reading` is with its unit, `points` large.
    private static func width(of reading: String, _ kind: IslandWidgetKind, _ points: CGFloat) -> CGFloat {
        let text = reading + (unit(of: kind) ?? "")
        var width: CGFloat = 1, end = text.startIndex
        for unit in value(points, of: kind).units(in: text) {
            width += TextMeasure.width(String(text[end..<unit.lowerBound]), size: points, weight: .semibold, isFigure: true)
                + TextMeasure.width(String(text[unit]), size: points * TextSlot.unitShare, weight: .medium, isFigure: true)
            end = unit.upperBound
        }
        return (width + TextMeasure.width(String(text[end...]), size: points, weight: .semibold, isFigure: true)).rounded(.up)
    }

    /// How far a value's comma ("9,6 GB") reaches under its line, as a share of its size: 0 for one without.
    private static func hang(_ kind: IslandWidgetKind) -> CGFloat { kind == .memory || kind == .diskSpace || kind == .batteryPower ? 0.17 : 0 }

    /// From a value `points` large to the bar under it, or how much higher than letters it stands without one: a large
    /// one's comma would touch the bar or the widget's edge.
    private static func clearance(_ kind: IslandWidgetKind, _ points: CGFloat, overBar: Bool, _ room: WidgetRoom) -> CGFloat {
        overBar ? max(barGap, points * hang(kind) + commaGap) : max(points * hang(kind) - room.letterInset(.bottomLeading), 0)
    }

    /// How much further down than the line of a value `points` large its room ends: a comma reaches under a figure's box, and
    /// would lift its line by as much.
    private static func sink(_ kind: IslandWidgetKind, _ points: CGFloat) -> CGFloat { max(hang(kind) - TextSlot.figureHang, 0) * points }

    /// The largest value `height` has room for, with what is kept free under it.
    private static func tallest(_ kind: IslandWidgetKind, in height: CGFloat, overBar: Bool) -> CGFloat {
        guard overBar else { return height / LayoutKit.capHeight }
        return min((height - barGap) / LayoutKit.capHeight, (height - commaGap) / (LayoutKit.capHeight + hang(kind)))
    }

    private static func value(_ points: CGFloat, of kind: IslandWidgetKind, alignment: TextStyle.Alignment = .leading,
                              vertical: TextStyle.VerticalAlignment = .center) -> TextSlot {
        var slot = TextSlot.value(points, alignment: alignment, vertical: vertical)
        // (A percent sign is no word, which the others are known by.)
        if kind == .batteryHealth { slot.unit = percentSign } else { slot.hasSmallUnits = true }
        return slot
    }

    /// What this Mac writes after a share in percent; nil: it is before it.
    private static let percentSign = IslandFormat.percent(0.88).split(whereSeparator: \.isNumber).last.map(String.init)

    /// The second fact: as dim as the caption, and lighter.
    private static func detail(_ points: CGFloat, alignment: TextStyle.Alignment = .leading, vertical: TextStyle.VerticalAlignment = .center) -> TextSlot {
        var slot = TextSlot.caption(points, alignment: alignment, vertical: vertical)
        slot.weight = .regular
        return slot
    }

    /// The second fact's words, about as long as they come; or in fewer.
    private static func longestDetail(of kind: IslandWidgetKind, isShort: Bool = false) -> String {
        switch kind {
        case .worldClock: String(localized: "Today") + ", +8h"
        case .chipTemperature: String(localized: "Hottest \(longest(kind, isRound: true) + (unit(of: kind) ?? ""))")
        case .uptime: isShort ? String(localized: "Cool") : String(localized: "Running Cool")
        case .memory: String(localized: "\("128\u{a0}GB") Total")
        case .diskSpace: String(localized: "\("888\u{a0}GB") Total")
        case .batteryTime: String(localized: "\("88%") Charged")
        case .batteryCycles: String(localized: "of \("1000")")
        case .charger: String(localized: "Not Charging")
        case .batteryLastCharge: String(localized: "Yesterday")
        case .batteryPower: String(localized: "Charging")
        default: String(localized: "Normal")
        }
    }

    private static func detailWidth(_ kind: IslandWidgetKind, _ points: CGFloat, isShort: Bool = false) -> CGFloat {
        TextMeasure.width(longestDetail(of: kind, isShort: isShort), size: points, weight: .regular).rounded(.up) + 1
    }

    // MARK: Gaps

    /// Between two texts on one line that are not read as one.
    private static let textGap: CGFloat = 12
    /// Between words and the value at a row's end, at least.
    private static let wordGap: CGFloat = 10
    /// From a bar to the value over it, or to that one's comma, and from the value to the caption over that.
    private static let barGap: CGFloat = 10
    private static let commaGap: CGFloat = 5
    private static func captionGap(_ caption: CGFloat, over figure: CGFloat) -> CGFloat { max(caption * 0.62, figure * 0.17) }

    // MARK: The symbol

    /// The symbol a kind has nearly always: its place goes by its ink. (One it has at times is moved to the same line as it
    /// is drawn, `ReadingWidget`.)
    static func symbol(of kind: IslandWidgetKind) -> String {
        switch kind {
        case .worldClock: "globe"
        case .chipTemperature, .batteryTemperature: "thermometer.medium"
        case .memory: "memorychip"
        case .diskSpace: "internaldrive.fill"
        case .uptime: "clock.arrow.circlepath"
        case .batteryHealth: "heart.fill"
        case .batteryCycles: "arrow.triangle.2.circlepath"
        case .charger: "powerplug.fill"
        case .batteryLastCharge: "battery.100percent.bolt"
        default: "bolt.fill"
        }
    }

    /// Whether the caption is on one line with the symbol, right after it.
    static func isCaptionBesideInk(_ widget: IslandWidget, _ room: WidgetRoom) -> Bool {
        let arrangement = arrangement(widget, room)
        return widget.shows(.symbol) && (arrangement == .header || arrangement == .narrow)
    }

    /// Whether the symbol's ink is on the line the letters start on; else the symbol is in the middle of a row's round end,
    /// or across from the value.
    static func startsWithInk(_ widget: IslandWidget, _ room: WidgetRoom) -> Bool {
        switch arrangement(widget, room) {
        case .row, .line: room.width < leastRow
        case .narrow, .split, .tile, .tower, .wide: true
        case .header: widget.shows(.label) || showsDetail(widget, room) || !showsBar(widget)
        }
    }

    /// Where that symbol's ink starts and ends across its frame, as shares of it.
    private static func ink(of kind: IslandWidgetKind) -> ClosedRange<CGFloat> {
        switch kind {
        case .worldClock: 0.06...0.94
        case .chipTemperature, .batteryTemperature: 0.27...0.82
        case .memory: 0.08...0.92
        case .diskSpace: 0.07...0.93
        case .uptime: 0...0.94
        case .batteryHealth: 0.08...0.92
        case .batteryCycles: 0...1
        case .charger: 0.07...0.93
        case .batteryLastCharge: 0.05...0.95
        default: 0.22...0.78
        }
    }

    /// The symbol `side` large at the start of the widget's letters, its ink on their line; `x`: where that ink ends.
    private static func symbol(_ kind: IslandWidgetKind, side: CGFloat, share: CGFloat = 0.86, x: CGFloat, y: CGFloat) -> (slot: WidgetSlot, end: CGFloat) {
        let ink = ink(of: kind), start = x + 0.5 - side * ink.lowerBound
        return (.button(.symbol, CGRect(x: start, y: y, width: side, height: side), ButtonSlot(symbolShare: share, shapeSide: (side * 1.4).rounded())),
                start + side * ink.upperBound)
    }

    // MARK: The bar

    private static func showsBar(_ widget: IslandWidget) -> Bool {
        widget.kind.spec.element(.levelSlider) != nil && widget.shows(.levelSlider)
    }

    /// How thick the bar's line is, in the middle of its room (`ScrubTrack`'s, a little taller than the line).
    static func barHeight(_ room: WidgetRoom) -> CGFloat { isLarge(room) ? 8 : 6 }

    /// The line over `width` at `top`, in the room it is dragged by in Customize.
    private static func bar(x: CGFloat, top: CGFloat, width: CGFloat, _ room: WidgetRoom) -> WidgetSlot {
        .drawing(.levelSlider, CGRect(x: x, y: top, width: width, height: barHeight(room)).insetBy(dx: 0, dy: -4))
    }

    // MARK: On one row

    /// The caption right over the value, the two as one: as large as the row lets them be, a few points from its edges.
    private static func stacked(_ rect: CGRect, caption: CGFloat, figure: CGFloat, gap: CGFloat) -> (caption: CGRect, value: CGRect) {
        LayoutKit.pair(first: caption, second: figure, in: rect.insetBy(dx: 0, dy: -1), gap: rect.height * gap)
    }

    /// Two cells: the symbol, small, before the caption, over a value as wide as the widget; without a caption the symbol
    /// starts the row and the value ends it.
    private static func narrow(_ widget: IslandWidget, _ room: WidgetRoom) -> [WidgetSlot] {
        guard widget.shows(.label) else { return ends(widget, room) }
        let rect = CGRect(x: room.textMargin, y: 0, width: room.width - 2 * room.textMargin, height: room.height)
        let caption = LayoutKit.points(room.height, 0.36, 10...12.5), figure = LayoutKit.points(room.height, 0.71, 16...26)
        var (first, second) = stacked(rect, caption: caption, figure: figure, gap: 0.2), slots: [WidgetSlot] = []
        let side = (caption * 1.4).rounded(), symbol = symbol(widget.kind, side: side, share: 0.8, x: rect.minX, y: first.midY - side / 2)
        // A city's name would be too small beside it: that has the line for itself.
        let isLong = widget.kind == .worldClock && (captionWidth(widget, caption) ?? 0) * 0.88 > rect.maxX - symbol.end - 5
        if widget.shows(.symbol), !isLong {
            slots.append(symbol.slot)
            first.origin.x = symbol.end + 5
            first.size.width = rect.maxX - first.minX
        }
        return slots + [.text(.label, first, .caption(caption)), .text(.value, second, value(figure, of: widget.kind))]
    }

    /// The symbol before the rest of a row, in the middle of its round end as a control's button is, and where the rest starts.
    private static func leading(_ widget: IslandWidget, _ room: WidgetRoom) -> (symbol: [WidgetSlot], x: CGFloat) {
        guard widget.shows(.symbol) else { return ([], room.textMargin) }
        // Two cells wide it is smaller, and as near the edge as letters.
        guard room.width >= leastRow else {
            let side = (room.height * 0.62).rounded(), symbol = symbol(widget.kind, side: side, share: 0.8, x: room.textMargin, y: (room.height - side) / 2)
            return ([symbol.slot], symbol.end + 5)
        }
        // A wide one no larger than the others look, and as far from the row's end.
        let share: CGFloat = switch widget.kind {
        case .charger: 0.58
        case .batteryLastCharge: 0.5
        default: 0.62
        }
        let button = room.rowButton()
        return ([.button(.symbol, button, ButtonSlot(symbolShare: share))], button.maxX + 3)
    }

    /// A time under its caption, the two as large as the row lets them be.
    private static func row(_ widget: IslandWidget, _ room: WidgetRoom) -> [WidgetSlot] {
        guard widget.shows(.label) else { return ends(widget, room) }
        let (symbol, x) = leading(widget, room), rect = CGRect(x: x, y: 0, width: max(room.width - room.textMargin - x, 1), height: room.height)
        let caption = LayoutKit.points(room.height, 0.375, 10.5...13), figure = rowFigure(room)
        let (first, second) = stacked(rect, caption: caption, figure: figure, gap: 0.16)
        return symbol + [.text(.label, first, .caption(caption)), .text(.value, second, value(figure, of: widget.kind))]
    }

    /// Three cells, a short value: it ends the row as in a longer one, and the caption starts it, under the symbol — beside
    /// each other the three had room for only small letters.
    private static func split(_ widget: IslandWidget, _ room: WidgetRoom) -> [WidgetSlot] {
        let rect = CGRect(x: room.textMargin, y: 0, width: room.width - 2 * room.textMargin, height: room.height)
        // (A time leaves its caption less room, and is only here without a symbol.)
        let figure = isTime(widget.kind) ? LayoutKit.points(room.height, 0.68, 19...24) : rowFigure(room), showsSymbol = widget.shows(.symbol)
        let caption = LayoutKit.points(room.height, showsSymbol || isTime(widget.kind) ? 0.375 : 0.43, 10.5...15), gap: CGFloat = 6
        let width = endWidth(widget, figure, caption: caption, in: rect.width, gap: gap)
        var words = CGRect(x: rect.minX, y: 0, width: max(rect.width - width - gap, 1), height: room.height)
        var slots: [WidgetSlot] = []
        if showsSymbol {
            let side = (caption * 1.4).rounded(), band = LayoutKit.band(caption), between = room.height * 0.1
            let top = (room.height - side - between - band) / 2
            slots.append(symbol(widget.kind, side: side, share: 0.8, x: rect.minX, y: top).slot)
            words = CGRect(x: words.minX, y: top + side + between, width: words.width, height: band)
        }
        // (A name in fewer words has a line to itself; a city's day, or when it was charged, goes on a second one.)
        slots.append(.text(.label, words, .caption(caption, lines: isTime(widget.kind) ? 2 : 1)))
        let end = CGRect(x: rect.maxX - width, y: 0, width: width, height: room.height)
        return slots + [.text(.value, end, value(figure, of: widget.kind, alignment: .trailing))]
    }

    /// No words: the symbol starts the row and the value ends it, or is alone in the middle.
    private static func ends(_ widget: IslandWidget, _ room: WidgetRoom) -> [WidgetSlot] {
        let (symbol, x) = leading(widget, room), rect = CGRect(x: x, y: 0, width: max(room.width - room.textMargin - x, 1), height: room.height)
        return symbol + [.text(.value, rect, value(rowFigure(room), of: widget.kind, alignment: symbol.isEmpty ? .center : .trailing))]
    }

    /// A value on its row's height: a little larger the longer the row is.
    private static func rowFigure(_ room: WidgetRoom) -> CGFloat {
        LayoutKit.points(room.height, min(max(0.62 + room.width / room.height * 0.039, room.width < leastRow ? 0 : leastFigure), 1), 20...35)
    }

    /// The least of those from three cells on, as a share of the row's height.
    private static let leastFigure: CGFloat = 0.857

    /// The room a value `figure` large has at the end of a row `length` long, `gap` after the caption `points` large and a
    /// second fact `under` wide: its longest reading's, and a rare one's as far as the words leave it that.
    private static func endWidth(_ widget: IslandWidget, _ figure: CGFloat, caption points: CGFloat, under: CGFloat = 0, in length: CGFloat,
                                 gap: CGFloat) -> CGFloat {
        let own = min(valueWidth(widget.kind, figure, isRound: true), length * 0.6)
        guard let rare = rare(widget.kind) else { return own }
        let captions = widget.shows(.label) ? [false, true].compactMap { captionWidth(widget, points, isShort: $0) } : []
        let words = max(captions.first { $0 + gap + own <= length } ?? captions.last ?? 0, under)
        return max(own, min(width(of: rare, widget.kind, figure), length - words - gap))
    }

    /// The caption, the second fact under it, and the value at the row's end, on one middle.
    private static func line(_ widget: IslandWidget, _ room: WidgetRoom) -> [WidgetSlot] {
        var (slots, x) = leading(widget, room)
        let end = room.width - room.textMargin, isClose = isTime(widget.kind) && room.width < room.height * 7
        // Where a time leaves its words little room, it is no larger than in a shorter row, and nearer them.
        let figure = isClose ? LayoutKit.points(room.height, leastFigure, 20...35) : rowFigure(room)
        let showsDetail = showsDetail(widget, room), leastBar: CGFloat = 34
        var caption = LayoutKit.points(room.height, min(0.33 + room.width / room.height * 0.0155, 0.465), 11...16)
        let least = showsDetail ? detailWidth(widget.kind, max(caption - 1.5, 9), isShort: true) : 0, gap = isClose ? wordGap - 3 : wordGap
        var width = endWidth(widget, figure, caption: caption, under: least, in: end - x, gap: gap)
        // The time gives way to a longer city's name, which would be small beside it, by about a tenth of its size.
        if isClose, showsDetail, widget.kind == .worldClock, let name = captionWidth(widget, caption - 1.5) {
            width = min(width, max(end - x - gap - name, valueWidth(widget.kind, half(figure * 0.88), isRound: true)))
        }
        slots.append(.text(.value, CGRect(x: end - width, y: 0, width: width, height: room.height), value(figure, of: widget.kind, alignment: .trailing)))
        var rect = CGRect(x: x, y: 0, width: max(end - width - gap - x, 1), height: room.height)
        // Between the two, what is left of a long row is the bar's: in the same place in every kind, over each other.
        if showsBar(widget), widget.shows(.label) {
            let alike: [IslandWidgetKind] = [.memory, .diskSpace, widget.kind]
            let taken = alike.compactMap { captions(of: $0).first }.map { TextMeasure.width($0, size: caption, weight: .medium).rounded(.up) + 1 }.max() ?? 0
            let start = x + taken + wordGap, length = end - (alike.map { valueWidth($0, figure, isRound: true) }.max() ?? width) - textGap - start
            if length >= leastBar {
                rect.size.width = taken
                slots.append(bar(x: start, top: (room.height - barHeight(room)) / 2, width: length, room))
            }
        }
        // A name goes on a second line, and a city's day on one of its own.
        guard showsDetail else { return slots + [.text(.label, rect, .caption(isClose ? caption - 0.5 : caption, lines: 2))] }
        guard widget.shows(.label) else { return slots + [.text(.detail, rect, detail(caption - 1))] }
        caption = nameSize(widget, caption, in: rect.width)
        let second = max(caption - 1.5, 9.5)
        let (first, under) = LayoutKit.pair(first: caption, second: second, in: rect, gap: second * 0.55)
        return slots + [.text(.label, first, .caption(caption)), .text(.detail, under, detail(second))]
    }

    // MARK: Taller, a line of words over the value

    /// Where the letters of a line at the top end, `points` large.
    private static func lineEnd(_ points: CGFloat, _ room: WidgetRoom) -> CGFloat { room.letters.minY + 1 + LayoutKit.band(points) }

    /// The value's size under a line of words, and its room from there down to the widget's edge or its bar: the wider the
    /// widget is, the larger, so that a long one is about as wide as it, and a short one no smaller than in a wider widget.
    private static func underLine(_ widget: IslandWidget, _ room: WidgetRoom, hasLine: Bool = true) -> (figure: CGFloat, top: CGFloat, bottom: CGFloat) {
        let hasBar = showsBar(widget), isLarge = isLarge(room), line = lineEnd(room.header(symbol: false, caption: false).size, room)
        // Over a bar, about as far from the line over it as from the bar.
        let top = hasLine ? line + (hasBar ? barGap * (isLarge ? 1.5 : 1) : LayoutKit.sectionGap) : room.letters.minY
        let bottom = room.height - room.letterInset(.bottomLeading) - (hasBar ? barHeight(room) : 0)
        let long = isLarge ? room.height * 0.22 + room.width * 0.195 : room.height * 0.44 + room.width * 0.112
        let short = min(room.height * 0.2835 + room.width * 0.2077, room.height * tallestShare)
        let isShort = !isLarge && valueWidth(widget.kind, 100, isRound: false) < 262
        let most = min(tallest(widget.kind, in: bottom - top, overBar: hasBar), isLarge || !hasBar ? .infinity : room.height * 0.6)
        return (half(min(isShort ? max(short, long) : long, most)), top, bottom)
    }

    /// The largest a value is set on two rows, as a share of their height.
    private static let tallestShare: CGFloat = 0.76

    /// The symbol and the caption at the top, the second fact at that line's end; under them the value, over the bar.
    private static func header(_ widget: IslandWidget, _ room: WidgetRoom) -> [WidgetSlot] {
        let letters = room.letters, showsCaption = widget.shows(.label), showsDetail = showsDetail(widget, room), hasBar = showsBar(widget)
        let own = room.header(symbol: widget.shows(.symbol), caption: showsCaption), line = lineEnd(own.size, room)
        var slots: [WidgetSlot] = [], start = letters.minX
        if let frame = own.symbol {
            var symbol = symbol(widget.kind, side: frame.width, x: letters.minX, y: frame.minY)
            // By itself over a value that is over a bar, it would stand right on that: it is across from it.
            if !showsCaption, !showsDetail, hasBar { symbol.slot.frame.origin.x += letters.maxX - 0.5 - symbol.end }
            slots.append(symbol.slot)
            start = symbol.end + 6
        }
        if var caption = own.caption {
            (caption.origin.x, caption.size.width) = (start, max(letters.maxX - start, 1))
            if showsDetail {
                // A name that is known has what it takes, any other half of the line.
                caption.size.width = min(captionWidth(widget, own.size) ?? caption.width * 0.5, caption.width * 0.62)
            }
            slots.append(.text(.label, caption, .caption(own.size)))
            start = caption.maxX + textGap
        }
        if showsDetail {
            let points = own.size - 1, band = LayoutKit.band(points)
            slots.append(.text(.detail, CGRect(x: start, y: line - band, width: max(letters.maxX - start, 1), height: band),
                               detail(points, alignment: .trailing)))
        }
        let hasLine = own.bottom != nil || showsDetail, (figure, top, end) = underLine(widget, room, hasLine: hasLine)
        if hasBar { slots.append(bar(x: letters.minX, top: end, width: letters.width, room)) }
        let bottom = end - clearance(widget.kind, figure, overBar: hasBar, room) + sink(widget.kind, figure)
        slots.append(.text(.value, CGRect(x: letters.minX, y: top, width: letters.width, height: max(bottom - top, 1)),
                           value(figure, of: widget.kind, alignment: hasLine || hasBar ? .leading : .center, vertical: hasLine ? .bottom : .center)))
        return slots
    }

    // MARK: Taller, the words beside the value

    /// Very wide: the symbol at the top and the caption over the second fact at the bottom, as in a square, and beside
    /// them the value, as large as they leave it room for, at the widget's other end. A bar goes under it all.
    private static func wide(_ widget: IslandWidget, _ room: WidgetRoom) -> [WidgetSlot] {
        let letters = room.letters, hasBar = showsBar(widget)
        let showsSymbol = widget.shows(.symbol), showsCaption = widget.shows(.label), showsDetail = widget.shows(.detail)
        let points = LayoutKit.points(room.height, 0.165, 12.5...15), gap = isTime(widget.kind) ? LayoutKit.gap - 2 : LayoutKit.gap
        /// How wide the words are, and how large a value they leave room for.
        func column(isShort: Bool) -> (words: CGFloat, value: CGFloat) {
            // A caption too long for its third is told in fewer words, or set a little smaller.
            var words = showsCaption ? min(captionWidth(widget, points) ?? 0, letters.width * 0.34) : 0
            if showsDetail { words = max(words, min(detailWidth(widget.kind, showsCaption ? points - 1 : points, isShort: isShort), letters.width * 0.4)) }
            if showsSymbol { words = max(words, (room.height * 0.46).rounded()) }
            let free = letters.width - words - (words > 0 ? gap : 0)
            return (words, half(min(room.height * tallestShare, free / (valueWidth(widget.kind, 100, isRound: false) / 100))))
        }
        // The second fact in fewer words, where all of them would set the value smaller.
        let all = column(isShort: false), sizes = all.value < half(room.height * tallestShare) ? column(isShort: true) : all
        var slots: [WidgetSlot] = [], bottom = room.height - room.letterInset(.bottomLeading)
        if hasBar {
            slots.append(bar(x: letters.minX, top: bottom - barHeight(room), width: letters.width, room))
            bottom -= barHeight(room) + barGap + 1
        }
        let column = CGRect(x: letters.minX, y: letters.minY, width: sizes.words, height: bottom - letters.minY)
        var words: [(id: ElementID, slot: TextSlot, height: CGFloat)] = [], second = points
        if showsCaption {
            // Without the second fact there is room for a city's day under its name.
            let caption = nameSize(widget, points, in: column.width), lines = showsDetail ? 1 : 2
            words.append((.label, .caption(caption, vertical: showsSymbol ? .bottom : .center, lines: lines), LayoutKit.band(caption, lines: lines)))
            second = max(caption - 1, 9)
        }
        if showsDetail { words.append((.detail, detail(second), LayoutKit.band(second))) }
        if showsSymbol {
            let side = (room.height * (words.isEmpty ? 0.46 : hasBar ? 0.23 : 0.3)).rounded(), y = words.isEmpty ? column.midY - side / 2 : column.minY
            slots.append(symbol(widget.kind, side: side, x: column.minX, y: y).slot)
        }
        let between = second * 0.55, tall = words.reduce(0) { $0 + $1.height } + between * CGFloat(max(words.count - 1, 0))
        var y = showsSymbol ? bottom - tall : column.midY - tall / 2, line: CGFloat?
        for (id, slot, height) in words {
            slots.append(.text(id, CGRect(x: column.minX, y: y, width: column.width, height: height), slot))
            y += height
            line = line ?? y
            y += between
        }
        let x = column.maxX + (column.width > 0 ? gap : 0), figure = min(sizes.value, half(column.height / LayoutKit.capHeight))
        var frame = CGRect(x: x, y: column.minY, width: letters.maxX - x, height: column.height)
        // In the middle of the height — on the caption's line, where that is all but there and a comma has room under it.
        let under = hasBar ? barGap + 1 - commaGap : room.letterInset(.bottomLeading)
        let isOnLine = line.map { abs($0 - (frame.midY + LayoutKit.band(figure) / 2)) < 5 && figure * hang(widget.kind) <= under } ?? false
        if isOnLine, let line { frame.size.height = line + sink(widget.kind, figure) - frame.minY }
        slots.append(.text(.value, frame, value(figure, of: widget.kind, alignment: column.width > 0 ? .trailing : hasBar ? .leading : .center,
                                                vertical: isOnLine ? .bottom : .center)))
        return slots
    }

    // MARK: About square, or three rows tall

    /// The symbol at the top; at the bottom the caption right over the value, the two as one, over the bar. The second fact
    /// ends the symbol's line; where there is none, or two cells wide, it is under the rest.
    private static func tile(_ widget: IslandWidget, _ room: WidgetRoom) -> [WidgetSlot] {
        let letters = room.letters
        let showsSymbol = widget.shows(.symbol), showsCaption = widget.shows(.label), showsDetail = showsDetail(widget, room)
        let caption = LayoutKit.captionSize(min(room.width, room.height)) + 0.5, band = LayoutKit.band(caption), second = caption - 1
        var slots: [WidgetSlot] = [], top = letters.minY, bottom = room.height - room.letterInset(.bottomLeading)
        let side = LayoutKit.points(room.height, 0.23, 17...30).rounded()
        if showsSymbol { slots.append(symbol(widget.kind, side: side, x: letters.minX, y: top).slot) }
        if showsDetail {
            let tall = LayoutKit.band(second)
            if detailFollows(widget, room) {
                slots.append(.text(.detail, CGRect(x: letters.minX, y: bottom - tall, width: letters.width, height: tall), detail(second)))
                bottom -= tall + barGap
            } else {
                let x = letters.minX + side + LayoutKit.gap
                slots.append(.text(.detail, CGRect(x: x, y: top + (side - tall) / 2, width: max(letters.maxX - x, 1), height: tall),
                                   detail(second, alignment: .trailing)))
            }
        }
        if showsSymbol { top += side + room.height * 0.08 }
        let hasBar = isLarge(room) && showsBar(widget)
        if hasBar {
            slots.append(bar(x: letters.minX, top: bottom - barHeight(room), width: letters.width, room))
            bottom -= barHeight(room)
        }
        let isOver = showsSymbol || showsCaption
        let own = room.height * 0.3 + room.width * 0.16
        let free = bottom - top - (showsCaption ? band + captionGap(caption, over: own) : 0)
        // No larger than its width lets it be, or its caption would be over the room it leaves.
        let widest = letters.width / (valueWidth(widget.kind, 100, isRound: isRound(room)) / 100)
        let figure = half(min(own, tallest(widget.kind, in: free, overBar: hasBar), widest))
        bottom -= clearance(widget.kind, figure, overBar: hasBar, room)
        let tall = LayoutKit.band(figure)
        let frame = isOver ? CGRect(x: letters.minX, y: bottom - tall, width: letters.width, height: tall + sink(widget.kind, figure))
            : CGRect(x: letters.minX, y: top, width: letters.width, height: max(bottom - top, 1))
        if showsCaption {
            // Without a symbol it is what stands at the top.
            let y = showsSymbol ? frame.minY - captionGap(caption, over: figure) - band : top
            slots.append(.text(.label, CGRect(x: letters.minX, y: y, width: letters.width, height: band), .caption(caption)))
        }
        slots.append(.text(.value, frame, value(figure, of: widget.kind, alignment: isOver || hasBar || showsDetail ? .leading : .center,
                                                 vertical: isOver ? .bottom : .center)))
        return slots
    }
}
