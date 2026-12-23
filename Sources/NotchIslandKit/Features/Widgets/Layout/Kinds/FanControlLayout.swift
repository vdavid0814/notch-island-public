import SwiftUI

/// The fans and the chip. On one row each is a small dial with its name over its reading beside it, and
/// the graph after them, the texts in more words in a longer row. Taller, `DialRow`: large dials with
/// their readings inside and the graph after them where that is wide enough, else over a graph as wide as the widget.
/// Without the graph, where two side by side would be small in the height, they are over one another.
nonisolated enum FanControlLayout {
    /// A graph narrower than this is left out.
    static let leastGraph: CGFloat = 72

    static func layout(_ widget: IslandWidget, _ room: WidgetRoom) -> WidgetLayout {
        room.isRow ? row(widget, room) : tall(widget, room)
    }

    /// The texts beside the dials; nil where the dials have them inside. `scale`: how much larger Customize made the
    /// part.
    static func beside(_ widget: IslandWidget, _ room: WidgetRoom, scale: CGFloat = 1) -> DialBesideTexts? {
        guard room.isRow || [.wide, .rows].contains(dials(widget, room).place) else { return nil }
        let layout = layout(widget, room)
        guard let fan = layout[.fanDial]?.frame.size else { return nil }
        var texts = DialBesideTexts(in: fan, whole: speed.whole, bare: speed.bare)
        let side = min(fan.width, fan.height), taken = side + DialBesideTexts.gap(side), named = named(side)
        let rooms = [(fan.width - taken, speed)] + (layout[.tempDial].map { [($0.frame.width - taken, warmth)] } ?? [])
        // Both numbers in one size, as large as both have room for, and both with their units or neither.
        texts.showsUnits = rooms.allSatisfy { max($0.0, 1) / $0.1.whole >= leastNumber(side) }
        texts.number = min(number(side), rooms.map { max($0.0, 1) / (texts.showsUnits ? $0.1.whole : $0.1.bare) }.min() ?? 1) * scale
        texts.name = name(side) * scale
        // Both dials' words or neither's: the two read alike. And none where a part is still to come: in a wider widget
        // that would take their room again.
        texts.showsWords = fan.width - taken >= named.fan && layout[.tempDial].map { $0.frame.width - taken >= named.chip } ?? true
            && [.tempDial, .tempGraph].allSatisfy { !widget.shows($0) || layout[$0] != nil }
        return texts
    }

    /// A name's size beside a dial `side` wide, and the largest a number's is.
    static func name(_ side: CGFloat) -> CGFloat { LayoutKit.points(side, 0.375, 10.5...13) }
    static func number(_ side: CGFloat) -> CGFloat { LayoutKit.points(side, 0.64, 14...24) }
    /// A number gets no smaller than this for the sake of its unit, or of the graph.
    private static func leastNumber(_ side: CGFloat) -> CGFloat { number(side) * 0.77 }
    /// The room "8,888 rpm" needs to its size, and "8,888"; "100 °C", and "160°".
    private static let speed: (whole: CGFloat, bare: CGFloat) = (DialBesideTexts.speedWithUnit, DialBesideTexts.speed)
    private static let warmth: (whole: CGFloat, bare: CGFloat) = (2.75, 2.45)

    /// How wide a dial's name is with its word after it, beside a dial `side` wide: the widest it comes to read.
    private static func named(_ side: CGFloat) -> (fan: CGFloat, chip: CGFloat) {
        func widest(_ name: String, _ words: [String]) -> CGFloat {
            words.map { TextMeasure.width(DialWord.after(name, $0), size: self.name(side), weight: .medium) }.max()?.rounded(.up) ?? 0
        }
        return (widest(FanControlWidget.fan, FanControlWidget.modes), widest(FanControlWidget.chip, FanControlWidget.warmths))
    }

    // MARK: Taller

    private static func tall(_ widget: IslandWidget, _ room: WidgetRoom) -> WidgetLayout {
        let row = dials(widget, room)
        var layout = WidgetLayout(arrangement: row.place.rawValue * 2 + row.dials.count)
        layout.slots = zip([ElementID.fanDial, .tempDial], row.dials).map { .drawing($0, $1, isRound: true) }
        if let graph = row.graph { layout.slots.append(.drawing(.tempGraph, graph)) }
        return layout
    }

    private static func dials(_ widget: IslandWidget, _ room: WidgetRoom) -> DialRow {
        let showsGraph = widget.shows(.tempGraph)
        // Beside a dial there is room for its number at least.
        let two = widget.shows(.tempDial) ? DialRow(count: 2, showsGraph: showsGraph, beside: leastBeside, in: room) : nil
        var row = two.flatMap { $0.dials.isEmpty ? nil : $0 } ?? DialRow(count: 1, showsGraph: showsGraph, in: room)
        if row.place == .wide {
            if let large = large(row, in: room) { return large }
            // Each as wide as its reading needs: the two numbers as large as both fit in.
            if let first = row.dials.first, row.dials.count > 1 {
                let whole = CGRect(x: first.minX, y: first.minY, width: row.dials[1].maxX - first.minX, height: first.height)
                row.dials = columns(whole, side: first.height, between: DialRow.between)
            }
        }
        if !showsGraph, widget.shows(.tempDial), let over = overOneAnother(row.dials, in: room) { return over }
        // The fan's dial is always there, however small.
        if row.dials.isEmpty { row.dials = [room.ring()] }
        return row
    }

    /// A small dial with its texts beside it is this wide to its height at least.
    private static let leastBeside: CGFloat = 2.3

    /// Without a graph, the fan's dial over the chip's: each beside its texts, or, in two cells, with them inside. nil: side
    /// by side, or alone, they fill the widget better.
    private static func overOneAnother(_ dials: [CGRect], in room: WidgetRoom) -> DialRow? {
        let outer = room.outer
        guard room.height > room.width * 0.9, dials.count < 2 || dials[0].width < room.height * 0.55 else { return nil }
        if room.width >= room.height * 0.9 {
            let side = ((room.height - DialRow.between) / 2).rounded(.down), width = room.width - room.textMargin
            guard side >= DialRow.least else { return nil }
            return DialRow(.rows, [0, room.height - side].map { CGRect(x: 0, y: $0, width: width, height: side) })
        }
        // As far from the widget's edges as from one another.
        let space = LayoutKit.closest, height = (outer.height - 3 * space) / 2, diameter = min(height / DialRow.aspect, outer.width - 2 * space).rounded(.down)
        guard diameter >= DialRow.least else { return nil }
        let tall = diameter * DialRow.aspect, gap = (outer.height - 2 * tall) / 3
        return DialRow(.column, [gap, 2 * gap + tall].map { CGRect(x: (room.width - diameter) / 2, y: $0 - room.padding, width: diameter, height: tall) })
    }

    /// In a long widget the two dials with all their texts inside and the graph after them, rather than small ones far
    /// apart over it: where they are three quarters as large as the widget holds them and the graph half as wide again as
    /// it is tall.
    static func large(_ row: DialRow, in room: WidgetRoom) -> DialRow? {
        let outer = room.outer, count = CGFloat(row.dials.count), full = min(room.height, outer.height * 0.883).rounded(.down)
        let gap = ((outer.height - full * DialRow.aspect) / 2).rounded(), margin = room.textMargin + room.padding
        let diameter = min(full, (outer.width - margin - room.height * 1.5 - LayoutKit.gap - (count + 1) * gap) / count).rounded(.down)
        guard diameter >= full * 0.75 else { return nil }
        let height = diameter * DialRow.aspect, start = count * (diameter + gap) + gap + LayoutKit.gap
        let bottom = max(room.letterInset(.bottomLeading), room.letterInset(.bottomTrailing))
        var large = row
        large.place = .after
        large.dials = row.dials.indices.map {
            CGRect(x: gap - room.padding + CGFloat($0) * (diameter + gap), y: (room.height - height) / 2, width: diameter, height: height)
        }
        large.graph = CGRect(x: start - room.padding, y: room.textMargin,
                             width: outer.width - margin - start, height: max(room.height - room.textMargin - bottom, 1))
        return large
    }

    /// Two dials `side` tall with their texts beside them, over `whole`: each as wide as its reading needs, with its unit
    /// where the numbers stay about as large, and half of what is left over.
    private static func columns(_ whole: CGRect, side: CGFloat, between: CGFloat) -> [CGRect] {
        let taken = side + DialBesideTexts.gap(side), room = whole.width - between - 2 * taken
        let isWhole = room / (speed.whole + warmth.whole) >= leastNumber(side)
        let shares = isWhole ? (fan: speed.whole, chip: warmth.whole) : (fan: speed.bare, chip: warmth.bare)
        let points = min(room / (shares.fan + shares.chip), number(side)), spare = room - points * (shares.fan + shares.chip)
        let fan = taken + points * shares.fan + spare / 2
        return [CGRect(x: whole.minX, y: whole.minY, width: fan, height: whole.height),
                CGRect(x: whole.minX + fan + between, y: whole.minY, width: whole.width - fan - between, height: whole.height)]
    }

    // MARK: One row

    /// The room of a dial `side` wide and of its texts beside it, the fan's and the chip's ("160°"), their numbers `number`
    /// large: those alone, or `inFull`, their units after them and the dials' words after their names.
    private static func needed(_ side: CGFloat, _ number: CGFloat, inFull: Bool) -> (fan: CGFloat, chip: CGFloat) {
        func width(_ texts: CGFloat) -> CGFloat { (side + DialBesideTexts.gap(side) + texts).rounded(.up) }
        guard inFull else { return (width(speed.bare * number), width(warmth.bare * number)) }
        let named = named(side)
        return (width(max(speed.whole * number, named.fan)), width(max(warmth.whole * number, named.chip)))
    }

    /// Dials nearer a row's ends than this stand in them, as round as they are.
    private static let leastSpare: CGFloat = 24

    private static func row(_ widget: IslandWidget, _ room: WidgetRoom) -> WidgetLayout {
        let button = room.rowButton(), side = button.height, small = leastNumber(side)
        // Nearer each other where the room is short: the second dial's arc is round.
        var between: CGFloat = room.outer.width < room.outer.height * 5 ? 9 : 12
        let whole = CGRect(x: button.minX, y: button.minY, width: room.width - button.minX - room.textMargin, height: side)
        let least = needed(side, small, inFull: false), showsChip = widget.shows(.tempDial) && whole.width >= least.fan + between + least.chip
        var widths = showsChip ? columns(whole, side: side, between: between).map(\.width) : [whole.width]
        var graph: CGRect?, first = whole.minX
        if widget.shows(.tempGraph) {
            func start(_ size: (fan: CGFloat, chip: CGFloat)) -> CGFloat { size.fan + between + (showsChip ? size.chip + between : 0) }
            /// The dials with their numbers as large as leaves the graph `least`; nil: even small ones do not.
            func fitting(inFull: Bool, least: CGFloat) -> (fan: CGFloat, chip: CGFloat)? {
                stride(from: number(side), through: small, by: -0.5).lazy.map { needed(side, $0, inFull: inFull) }.first { whole.width - start($0) >= least }
            }
            // In full where that leaves the graph a good part of the row.
            let least = max(room.height * 2.5, leastGraph)
            if let size = fitting(inFull: true, least: max(least * 1.25, whole.width * 0.29))
                ?? fitting(inFull: false, least: max(least, whole.width * 0.295)) {
                widths = showsChip ? [size.fan, size.chip] : [size.fan]
                graph = CGRect(x: whole.minX + start(size), y: 2, width: whole.width - start(size), height: room.height - 4)
            }
        }
        // A longer row than the dials fill: as far from each other as from its ends, as they stand in a taller widget.
        let full = needed(side, number(side), inFull: true), own = showsChip ? [full.fan, full.chip] : [full.fan]
        let spare = ((room.outer.width - own.reduce(0, +)) / CGFloat(own.count + 1)).rounded()
        if graph == nil, spare >= leastSpare { (widths, between, first) = (own, spare, spare - room.padding) }
        var layout = WidgetLayout(arrangement: 10 + (showsChip ? 1 : 0) + (graph == nil ? 0 : 2))
        var x = first
        for (id, width) in zip([ElementID.fanDial, .tempDial], widths) {
            layout.slots.append(.drawing(id, CGRect(x: x, y: whole.minY, width: width, height: whole.height), isRound: true))
            x += width + between
        }
        if let graph { layout.slots.append(.drawing(.tempGraph, graph)) }
        return layout
    }
}
