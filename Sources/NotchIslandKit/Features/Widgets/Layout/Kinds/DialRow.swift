import SwiftUI

/// Dials in a row and a graph: Fan Control's two, System's loads.
///
/// Where the graph is goes by the widget's shape. Where it is wide, the graph is after dials as tall as the widget;
/// taller, it is under them, as wide as the widget — the dials small there, each with its name and its reading beside
/// it, or, where those have no room, larger, with their texts inside. A larger widget never loses it: the dials give way.
///
/// A dial is a circle open at the bottom with its name in the opening, so what is seen of it is a
/// little lower than it is wide (`aspect`): it stands in the widget with the same room over it, under
/// it and, where the dials fill the widget, at its sides and between them.
nonisolated struct DialRow: Equatable, Sendable {
    /// Where the graph is: nowhere, after the dials, under them, or under dials beside their texts. Without one, the
    /// dials may stand over one another, their texts inside or beside them.
    enum Graph: Int { case none, after, under, wide, column = 10, rows }

    var place = Graph.none
    /// Each dial's edges in the widget's inside, from its first, its texts' room with it where they are beside it
    /// (`Graph.wide`); empty where they have no room.
    var dials: [CGRect] = []
    /// The graph's: its letters start and end where every widget's do.
    var graph: CGRect?

    /// A dial's height, from the top of its arc to the foot of its name, to its width.
    static let aspect: CGFloat = 0.94
    /// Smaller than this a dial has no room for its value: it is left out.
    static let least: CGFloat = 48
    /// Smaller than this over a graph, one beside its texts is no larger than on one row: left to larger ones.
    private static let leastBeside: CGFloat = 36
    /// The graph under those: the line, the strokes and the captions, each with room to spare.
    private static let leastUnder: CGFloat = 60
    /// Dials give way to a graph beside them down to this share of their size, no further.
    private static let shrink: CGFloat = 0.75
    /// How wide a graph after the dials is to its height: this looks well; where it is there or nowhere, this will do.
    private static let wellAfter: CGFloat = 1.65
    private static let leastAfter: CGFloat = 1.1
    /// Between dials beside their texts, and between them and the graph under them.
    static let between: CGFloat = 12

    /// `count` dials and, where `showsGraph`, the graph in the best place it has room in. `beside`: how wide a dial is
    /// with its texts beside it, to its height, at least.
    init(count: Int, showsGraph: Bool, beside: CGFloat = DialBesideTexts.least, in room: WidgetRoom) {
        guard showsGraph, count > 0 else {
            self = Self.alone(count, in: room)
            return
        }
        // One beside its texts leaves half the width over the graph empty: a narrower graph after it first.
        let after = Self.after(count, share: count == 1 ? Self.leastAfter : Self.wellAfter, in: room)
        self = after ?? Self.wide(count, share: beside, in: room) ?? Self.under(count, in: room) ?? Self.after(count, share: Self.leastAfter, in: room)
            ?? Self.alone(count, in: room)
    }

    init(_ place: Graph, _ dials: [CGRect], _ graph: CGRect? = nil) {
        self.place = place
        self.dials = dials
        self.graph = graph
    }

    /// Dials alone, spread over the width.
    private static func alone(_ count: Int, in room: WidgetRoom) -> DialRow {
        let outer = room.outer, number = CGFloat(count)
        guard count > 0 else { return DialRow(.none, []) }
        let diameter = min(full(room), widest(count, in: room))
        guard diameter >= least else { return DialRow(.none, []) }
        return DialRow(.none, row(count, diameter, gap: (outer.width - number * diameter) / (number + 1), in: room))
    }

    /// The graph after the dials, at least as wide to its height as `share`; the dials as much smaller as that takes.
    private static func after(_ count: Int, share: CGFloat, in room: WidgetRoom) -> DialRow? {
        let outer = room.outer, full = full(room), number = CGFloat(count)
        // Between dials as much as over and under them.
        let gap = ((outer.height - full * aspect) / 2).rounded(), margin = room.textMargin + room.padding
        let diameter = min(full, (outer.width - margin - room.height * share - LayoutKit.gap - (number + 1) * gap) / number).rounded(.down)
        // All its texts, where a larger one would have them.
        guard diameter >= max(full * shrink, min(full, DialTexts.full)) else { return nil }
        let start = number * (diameter + gap) + gap + LayoutKit.gap
        let top = room.textMargin, bottom = max(room.letterInset(.bottomLeading), room.letterInset(.bottomTrailing))
        return DialRow(.after, row(count, diameter, gap: gap, in: room),
                       CGRect(x: start - room.padding, y: top, width: outer.width - margin - start, height: max(room.height - top - bottom, 1)))
    }

    /// The dials beside their texts, in columns as wide, over a graph with its captions.
    private static func wide(_ count: Int, share: CGFloat, in room: WidgetRoom) -> DialRow? {
        let top = room.textMargin, whole = room.width - 2 * top, bottom = lowest(room)
        // As large as leaves the graph all it draws.
        let height = min((bottom - top) * 0.38, bottom - top - between - leastUnder).rounded(.down), start = top + height + between
        let width = (whole - between * CGFloat(count - 1)) / CGFloat(count)
        guard height >= leastBeside, width >= height * share else { return nil }
        return DialRow(.wide, (0..<count).map { CGRect(x: top + CGFloat($0) * (width + between), y: top, width: width, height: height) },
                       CGRect(x: top, y: start, width: whole, height: bottom - start))
    }

    /// The dials at the widget's top, as far from it as from the sides, no larger than leaves the graph under them its
    /// captions. Where the graph is too narrow for any, or that would leave the dials without all their texts and the
    /// widget has room for larger ones, it is a low strip: a line that still says something.
    private static func under(_ count: Int, in room: WidgetRoom) -> DialRow? {
        let bottom = lowest(room), width = room.width - 2 * room.textMargin, between = LayoutKit.sectionGap + 3
        let gap = LayoutKit.closest - room.padding, isNarrow = width < FanHeatGraph.textWidth
        func largest(over height: CGFloat) -> CGFloat {
            min(full(room), widest(count, in: room), ((bottom - gap - between - height) / aspect).rounded(.down))
        }
        let captioned = max(room.height * 0.42, FanHeatGraph.textHeight), strip = isNarrow ? 26 : room.height * 0.27
        let isLow = isNarrow || largest(over: captioned) < DialTexts.full && largest(over: strip) >= DialTexts.full
        let height = isLow ? strip : captioned, diameter = largest(over: height)
        guard diameter >= least else { return nil }
        let across = (room.outer.width - CGFloat(count) * diameter) / CGFloat(count + 1)
        let top = min(max(across - room.padding, gap), (room.height - diameter * aspect) / 2, max(bottom - height - between - diameter * aspect, gap))
        let dials = row(count, diameter, gap: across, in: room).map { $0.offsetBy(dx: 0, dy: top - $0.minY) }
        let start = top + diameter * aspect + between
        return DialRow(.under, dials, CGRect(x: room.textMargin, y: start, width: width, height: bottom - start))
    }

    /// A dial as large as the widget's height holds it.
    private static func full(_ room: WidgetRoom) -> CGFloat {
        min(room.height, room.outer.height * 0.883, room.width).rounded(.down)
    }

    /// `count` of them as large as the width holds them.
    private static func widest(_ count: Int, in room: WidgetRoom) -> CGFloat {
        ((room.outer.width - CGFloat(count + 1) * LayoutKit.closest) / CGFloat(max(count, 1))).rounded(.down)
    }

    /// Where a graph at the widget's bottom ends.
    private static func lowest(_ room: WidgetRoom) -> CGFloat {
        room.height - max(room.letterInset(.bottomLeading), room.letterInset(.bottomTrailing))
    }

    private static func row(_ count: Int, _ diameter: CGFloat, gap: CGFloat, in room: WidgetRoom) -> [CGRect] {
        let height = diameter * aspect
        return (0..<count).map { index in
            CGRect(x: gap - room.padding + CGFloat(index) * (diameter + gap), y: (room.height - height) / 2, width: diameter, height: height)
        }
    }

    /// The dial's own diameter in its frame, however Customize sized that.
    static func diameter(in size: CGSize) -> CGFloat { max(min(size.width, size.height / aspect), 1) }
}

/// How the texts beside a dial are set, alike beside each of a row: the name's size, the number's, and what goes after
/// each — the dial's word ("Fan · Auto") and the number's unit.
nonisolated struct DialBesideTexts: Equatable, Sendable {
    var name: CGFloat
    var number: CGFloat
    var showsUnits: Bool
    var showsWords = false

    /// The room "8,888" needs to its size, and "8,888 rpm" (the unit as `TextSlot.unitShare` sets it): a little
    /// more than they are wide, so neither is set smaller there than a shorter one beside it (`DialReading.fitted`).
    static let speed: CGFloat = 2.9
    static let speedWithUnit: CGFloat = 4.1
    /// The room "100%" needs to its size.
    static let percent: CGFloat = 2.7
    /// A dial and its texts beside it are at least this wide to its height: room for "3,400" to be read well.
    static let least: CGFloat = 2.13
    /// And this for "3,400 rpm".
    static let leastWithUnit: CGFloat = 2.8

    /// In a part `size` large, `scale` as large as laid out. `whole` and `bare`: the room the widest reading beside any
    /// of the dials needs, to its size, with its unit and without: all are as large as that one.
    init(in size: CGSize, whole: CGFloat, bare: CGFloat, scale: CGFloat = 1) {
        let side = min(size.height, size.width), width = max(size.width - side - Self.gap(side), 1), number = Self.number(side)
        showsUnits = width / whole >= number * 0.85
        name = Self.name(side) * scale
        self.number = min(number, width / (showsUnits ? whole : bare)) * scale
    }

    /// A name's size beside a dial `side` wide, and a number's.
    static func name(_ side: CGFloat) -> CGFloat { LayoutKit.points(side, 0.26, 9.5...13) }
    static func number(_ side: CGFloat) -> CGFloat { LayoutKit.points(side, 0.46, 14...24) }
    /// Between a dial `side` wide and its texts.
    static func gap(_ side: CGFloat) -> CGFloat { max(side * 0.2, 7) }
}

/// Where a dial's texts are, in the square round its circle: the value in its middle, a word over it, a
/// line under it, its name in the arc's opening — each no wider than the circle is at its height, clear
/// of the arc. A small dial has no line under its value, and the others larger.
nonisolated struct DialTexts: Equatable, Sendable {
    var value: CGRect
    var name: CGRect
    var word: CGRect
    var detail: CGRect?
    /// The word alone in the middle (the fans standing still).
    var alone: CGRect
    /// The value's size, the other texts', and the word's alone.
    var valueSize: CGFloat
    var captionSize: CGFloat
    var aloneSize: CGFloat
    /// The widest any of them is set, made larger in Customize: the arc's inside.
    var widest: CGFloat

    /// The arc's line.
    static func line(_ diameter: CGFloat) -> CGFloat { max(diameter * 0.059, 2) }
    /// From here a dial has all of its texts; under it all but the line under the value.
    static let full: CGFloat = 62

    init(diameter: CGFloat) {
        let middle = diameter / 2, isFull = diameter >= Self.full
        // The circle letters keep in: the arc's inner edge, and a little off it.
        let inner = middle - Self.line(diameter) - max(diameter * 0.055, 3.5)
        widest = 2 * inner
        // With a line under it the value is a little over the middle; without one a little under it, the word over it
        // as clear of the arc as it is of the name.
        let center = diameter * (isFull ? -0.02 : 0.03)
        /// A line of letters `band` tall, its middle `y` under the dial's, with `spare` round it to grow in.
        func room(_ y: CGFloat, band: CGFloat, spare: CGFloat = 0) -> CGRect {
            let reach = abs(y) + band / 2
            let width = 2 * max(inner * inner - reach * reach, 1).squareRoot()
            return CGRect(x: middle - width / 2, y: middle + y - band / 2 - spare, width: width, height: band + 2 * spare)
        }
        valueSize = isFull ? LayoutKit.points(diameter, 0.25, 14...32) : LayoutKit.points(diameter, 0.27, 9...16)
        captionSize = isFull ? LayoutKit.points(diameter, 0.13, 8.5...14) : LayoutKit.points(diameter, 0.16, 7.5...9)
        aloneSize = LayoutKit.points(diameter, 0.17, 9...21)
        let band = LayoutKit.band(valueSize), small = LayoutKit.band(captionSize)
        value = room(center, band: band, spare: band * 0.25)
        alone = room(0, band: LayoutKit.band(aloneSize), spare: 2)
        let away = band / 2 + diameter * 0.075 + small / 2
        word = room(center - away, band: small, spare: 1)
        if isFull { detail = room(center + away, band: small, spare: 1) }
        // Between the arc's two ends, on the line they end on.
        let width = diameter * 0.52, foot = diameter * (DialRow.aspect - 0.012)
        name = CGRect(x: middle - width / 2, y: foot - small, width: width, height: small).insetBy(dx: 0, dy: -diameter * 0.03)
    }
}
