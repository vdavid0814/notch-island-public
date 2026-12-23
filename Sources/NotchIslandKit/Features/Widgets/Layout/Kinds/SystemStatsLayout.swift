import SwiftUI

/// The system's loads. On one row they are side by side: each its name over its value over its bar; wider, the two on a
/// line over the bar. In two cells they are over one another. Taller, their graph from the size it can be read at, with
/// the loads: over it, side by side, while the widget is about square; wide, one over another before it; or, their values
/// switched off, the graph alone.
/// Dials, where they are switched on, stand as Fan Control's do (`DialRow`). With neither, a ring for each, or, where
/// rings would be small or lost in the widget, each load's name and value over its bar.
///
/// A value is as large as two figures leave it beside its name: the rare "100%" is set smaller in the same room.
///
/// A load's bar, ring or dial has its line's colour in the graph (`LoadGraph.tint`): it is that line's name too.
nonisolated enum SystemStatsLayout {
    enum Arrangement: Int { case lines, meters, blocks, rings, namedRings, row, meterColumns, blockColumns, graph, lineColumns }

    /// How one load is drawn: a bar between its name and its value, under the two on one line, or under
    /// the value under the name; a ring with both inside, or its name under it; a dial, or one beside its texts.
    enum Style: Equatable, Sendable { case line, meter, block, ring, namedRing, dial, dialBeside }

    /// Where the graph is to the loads: its number is added to the arrangement's.
    private enum GraphPlace: Int { case none = 0, afterDials = 10, underDials = 20, underWideDials = 30, after = 40, under = 50 }

    /// What a size is laid out as: how the loads stand and in which part of the widget, and the graph beside that.
    private struct Plan {
        var arrangement: Arrangement
        var area: CGRect
        var place = GraphPlace.none
        var graph: CGRect?
        var dials: [CGRect] = []
    }

    /// In the order they are drawn.
    static let loads: [ElementID] = [.cpuLoad, .gpuLoad, .memoryLoad]

    /// How wide a graph is to its height at least: narrower, minutes of it are a jumble.
    private static let leastShape: CGFloat = 1.2
    /// A ring narrower than this has no room for its value and its name, and than this none for its value.
    private static let leastRing: CGFloat = 62
    private static let leastNamedRing: CGFloat = 44

    /// Rings side by side fill at least this much of the widget's width, and of its height at least that.
    private static let leastFilled: CGFloat = 0.6
    private static let leastTall: CGFloat = 0.6
    /// One alone in a taller widget has as much room over and under it as its bar would fill.
    private static let leastTallAlone: CGFloat = 0.8

    static func shown(_ widget: IslandWidget) -> [ElementID] { loads.filter(widget.shows) }

    static func style(_ widget: IslandWidget, _ room: WidgetRoom) -> Style {
        let plan = plan(widget, room)
        return switch plan.arrangement {
        case .lines, .lineColumns: .line
        case .meters, .meterColumns: .meter
        case .blocks, .blockColumns, .graph: .block
        case .rings: .ring
        case .namedRings: .namedRing
        case .row: plan.place == .underWideDials ? .dialBeside : .dial
        }
    }

    /// The loads stand with the graph, each in its line's colour: they say which line is which. nil: a room that is not
    /// known, taken for one the loads' values or dials have a place in.
    static func namesLines(_ widget: IslandWidget, _ room: WidgetRoom? = nil) -> Bool {
        let standBeside = room.map { plan(widget, $0).arrangement != .graph } ?? (widget.shows(.statsValues) || widget.shows(.statsDials))
        return standBeside && !shown(widget).contains { widget.progressLook(of: $0).fillColor != .automatic }
    }

    // MARK: What a size is laid out as

    private static func plan(_ widget: IslandWidget, _ room: WidgetRoom) -> Plan {
        let count = shown(widget).count, letters = room.letters
        if room.isRow {
            // As version 5 had them: a line each, side by side where those are long.
            guard !widget.drawsAsBefore else { return Plan(arrangement: room.width >= 100 * CGFloat(max(count, 2)) ? .lineColumns : .lines, area: letters) }
            return Plan(arrangement: rowArrangement(count, in: room), area: letters)
        }
        let showsGraph = widget.shows(.statsGraph)
        if widget.shows(.statsDials), let dials = dials(count, showsGraph: showsGraph, in: room) { return dials }
        if showsGraph, let plan = widget.shows(.statsValues) ? after(count, in: room) ?? under(count, in: room) : alone(in: room) { return plan }
        let number = CGFloat(count), ring = ringSide(room, count: number), isWide = ring * number >= room.outer.width * leastFilled
        if isWide, ring >= leastRing, ring >= room.height * (count == 1 ? leastTallAlone : leastTall) { return Plan(arrangement: .rings, area: letters) }
        // Rings lost in the widget: the loads as wide as it is instead, their values large over long bars.
        if !isWide || count == 1 { return Plan(arrangement: .blockColumns, area: letters) }
        let side = namedRingSide(room, count: number)
        if side >= leastNamedRing, side + nameHeight(side) >= letters.height * 0.7 { return Plan(arrangement: .namedRings, area: letters) }
        return Plan(arrangement: overOneAnother(count, height: letters.height), area: letters)
    }

    private static func rowArrangement(_ count: Int, in room: WidgetRoom) -> Arrangement {
        if count == 1 { return .meters }
        // Two cells: one over another.
        if room.outer.width < room.outer.height * 2.6 { return count > 2 ? .lines : .meters }
        return columnWidth(room.letters, count, gap: rowGap(room)) >= 62 * unit(room) ? .meterColumns : .blockColumns
    }

    /// The dials and the graph with them; nil where dials alone would be small in the height (three cells square):
    /// the lines fill it.
    private static func dials(_ count: Int, showsGraph: Bool, in room: WidgetRoom) -> Plan? {
        var row = DialRow(count: count, showsGraph: showsGraph, in: room)
        if row.place == .wide, let large = FanControlLayout.large(row, in: room) { row = large }
        guard let dial = row.dials.first, row.graph != nil || dial.height >= room.height * 0.5 else { return nil }
        let place: GraphPlace = switch row.place {
        case .none, .column, .rows: .none
        case .after: .afterDials
        case .under: .underDials
        case .wide: .underWideDials
        }
        return Plan(arrangement: .row, area: room.letters, place: place, graph: row.graph, dials: row.dials)
    }

    /// The loads one over another in a column, and the graph after it as tall as the widget's letters: where that leaves
    /// it wider than tall.
    private static func after(_ count: Int, in room: WidgetRoom) -> Plan? {
        let letters = room.letters, width = min(max(letters.width * 0.3, 68), 120).rounded(), gap = letters.width < 190 ? 13 : LayoutKit.gap * 2
        let graph = CGRect(x: letters.minX + width + gap, y: letters.minY, width: letters.width - width - gap, height: letters.height)
        guard graph.width >= graph.height * leastShape else { return nil }
        return Plan(arrangement: overOneAnother(count, height: letters.height),
                    area: CGRect(x: letters.minX, y: letters.minY, width: width, height: letters.height), place: .after, graph: graph)
    }

    /// The loads side by side, their values large, and the graph under them: where that leaves it its captions and
    /// wider than tall.
    private static func under(_ count: Int, in room: WidgetRoom) -> Plan? {
        let letters = room.letters, texts = headerTexts(width: columnWidth(letters, count), height: letters.height)
        let height = blockHeight(texts), start = letters.minY + height + LayoutKit.sectionGap + 4
        let graph = CGRect(x: letters.minX, y: start, width: letters.width, height: letters.maxY - start)
        guard graph.height >= FanHeatGraph.textHeight, graph.width >= graph.height * leastShape else { return nil }
        let area = CGRect(x: letters.minX, y: letters.minY, width: letters.width, height: height)
        return Plan(arrangement: .blockColumns, area: area, place: .under, graph: graph)
    }

    /// The graph over all of the widget; nil: too narrow for its lines' names.
    private static func alone(in room: WidgetRoom) -> Plan? {
        let letters = room.letters
        return letters.width >= 128 ? Plan(arrangement: .graph, area: letters, graph: letters) : nil
    }

    private static func overOneAnother(_ count: Int, height: CGFloat) -> Arrangement {
        blockHeight(height, count: CGFloat(count)) >= 40 ? .blocks : .meters
    }

    static func layout(_ widget: IslandWidget, _ room: WidgetRoom) -> WidgetLayout {
        let loads = shown(widget)
        guard !loads.isEmpty else { return WidgetLayout() }
        let plan = plan(widget, room), area = plan.area, count = CGFloat(loads.count)
        let frames: [CGRect]
        switch plan.arrangement {
        case .lines:
            // From the row's top to its bottom, as far from both as from one another.
            let height = LayoutKit.band(texts(widget, room).value)
            frames = over(loads.count, height: height, gap: count > 1 ? (room.height - count * height) / (count - 1) : 0, in: area)
        case .lineColumns: frames = columns(loads.count, height: LayoutKit.band(texts(widget, room).value), gap: 12, in: area)
        case .meterColumns: frames = columns(loads.count, height: meterHeight(texts(widget, room)), gap: rowGap(room), in: area)
        case .blockColumns where room.isRow: frames = columns(loads.count, height: room.height, in: area)
        case .blockColumns: frames = columns(loads.count, height: area.height, in: area)
        case .meters where room.isRow && loads.count > 1:
            // Two of them take all of a row's height.
            let area = area.insetBy(dx: 0, dy: -3)
            let height = meterHeight(texts(widget, room))
            frames = over(loads.count, height: height, gap: (area.height - count * height) / (count - 1), in: area)
        case .meters:
            // The first at the top, the last at the bottom, as much between each.
            let height = meterHeight(texts(widget, room))
            frames = over(loads.count, height: height, gap: count > 1 ? (area.height - count * height) / (count - 1) : 0, in: area)
        case .blocks: frames = over(loads.count, height: blockHeight(area.height, count: count), gap: blockGap, in: area)
        case .rings:
            let side = ringSide(room, count: count)
            frames = beside(loads.count, CGSize(width: side, height: side), in: room)
        case .namedRings:
            let side = namedRingSide(room, count: count)
            frames = beside(loads.count, CGSize(width: side, height: side + nameHeight(side)), in: room)
        case .row: frames = plan.dials
        case .graph: frames = []
        }
        var layout = WidgetLayout(arrangement: plan.arrangement.rawValue + plan.place.rawValue)
        let isRound = [.rings, .namedRings, .row].contains(plan.arrangement)
        layout.slots = zip(loads, frames).map { .drawing($0, $1, isRound: isRound) }
        if let graph = plan.graph { layout.slots.append(.drawing(.statsGraph, graph)) }
        return layout
    }

    /// `count` as wide as `area`, one over another, together in its middle.
    private static func over(_ count: Int, height: CGFloat, gap: CGFloat, in area: CGRect) -> [CGRect] {
        let whole = CGFloat(count) * height + CGFloat(count - 1) * gap, top = area.midY - whole / 2
        return (0..<count).map { CGRect(x: area.minX, y: top + CGFloat($0) * (height + gap), width: area.width, height: height) }
    }

    /// `count` as wide as each other, side by side over `area`'s width, in the middle of its height.
    private static func columns(_ count: Int, height: CGFloat, gap: CGFloat? = nil, in area: CGRect) -> [CGRect] {
        let gap = gap ?? columnGap(area), width = columnWidth(area, count, gap: gap)
        return (0..<count).map { CGRect(x: area.minX + CGFloat($0) * (width + gap), y: area.midY - height / 2, width: width, height: height) }
    }

    /// `count` side by side, as much between them as at the widget's sides.
    private static func beside(_ count: Int, _ size: CGSize, in room: WidgetRoom) -> [CGRect] {
        let gap = (room.outer.width - CGFloat(count) * size.width) / CGFloat(count + 1)
        return (0..<count).map {
            CGRect(x: gap - room.padding + CGFloat($0) * (size.width + gap), y: (room.height - size.height) / 2, width: size.width, height: size.height)
        }
    }

    // MARK: Lines

    /// Between blocks over one another.
    private static let blockGap: CGFloat = 16

    /// Between loads side by side whose bars are under their texts: more the wider they are.
    private static func columnGap(_ area: CGRect) -> CGFloat { min(max(area.width * 0.06, 10), 22).rounded() }

    /// On one row, each name and value at the two ends of a bar: so far apart that a value is seen with its own name.
    private static func rowGap(_ room: WidgetRoom) -> CGFloat { min(max(room.letters.width * 0.1, 20), 32).rounded() }

    /// How large a row is to a small one: its type grows with it.
    private static func unit(_ room: WidgetRoom) -> CGFloat { max(room.outer.height / 41, 1) }

    private static func columnWidth(_ area: CGRect, _ count: Int, gap: CGFloat? = nil) -> CGFloat {
        (area.width - (gap ?? columnGap(area)) * CGFloat(count - 1)) / CGFloat(max(count, 1))
    }

    /// The type of a load's name and of its value at its bar.
    nonisolated struct Texts: Equatable, Sendable {
        var name: CGFloat
        var value: CGFloat
        /// The bar's thickness.
        var bar: CGFloat

        init(name: CGFloat, value: CGFloat, bar: CGFloat? = nil) {
            (self.name, self.value, self.bar) = (name, value, bar ?? SystemStatsLayout.barHeight(name))
        }
    }

    /// The type version 5 had on one row (`WidgetConfig.drawsAsBefore`).
    private static func textsBefore(_ arrangement: Arrangement, _ count: Int, in room: WidgetRoom) -> Texts {
        let size: CGFloat = arrangement == .lineColumns || count == 1 ? 13 : room.width < 100 ? 8.5 : count > 2 ? 9 : 10
        return Texts(name: size, value: size)
    }

    static func texts(_ widget: IslandWidget, _ room: WidgetRoom) -> Texts {
        let count = CGFloat(max(shown(widget).count, 1)), plan = plan(widget, room), area = plan.area, unit = unit(room)
        if widget.drawsAsBefore, room.isRow { return textsBefore(plan.arrangement, Int(count), in: room) }
        switch plan.arrangement {
        case .lines: return texts(widget, name: 10.5 * unit, value: 10.5 * unit, in: area.width)
        case .meters where room.isRow && count > 1: return texts(widget, name: 10.5 * unit, value: 12.5 * unit, in: area.width, bar: 2.5 * unit)
        case .meters where room.isRow:
            return texts(widget, name: LayoutKit.points(area.width, 0.17, 11 * unit...13.5 * unit), value: 19 * unit, in: area.width, bar: 5 * unit)
        case .blockColumns where room.isRow:
            let width = columnWidth(area, Int(count))
            return Texts(name: 10 * unit, value: LayoutKit.points(width, 0.36, 10...15.5 * unit), bar: 3.5 * unit)
        case .meterColumns:
            let width = columnWidth(area, Int(count), gap: rowGap(room))
            return texts(widget, name: LayoutKit.points(width, 0.15, 11 * unit...13 * unit), value: LayoutKit.points(width, 0.225, 16 * unit...19 * unit),
                         in: width, bar: 5 * unit)
        case .meters:
            // Under each other in little height, the bars give way before the figures.
            let height = area.height / count, isTight = height < 28
            let name = min(LayoutKit.points(height, isTight ? 0.48 : 0.38, 10...14), LayoutKit.points(area.width, 0.17, 10...14))
            return texts(widget, name: name, value: LayoutKit.points(height, isTight ? 0.64 : 0.54, 12...26), in: area.width, bar: isTight ? 4 : nil)
        case .blocks:
            let size = CGSize(width: area.width, height: blockHeight(area.height, count: count))
            return Texts(name: LayoutKit.points(size.height, 0.24, 10...14),
                         value: min(LayoutKit.points(size.height, 0.5, 14...40), LayoutKit.points(size.width, 0.38, 14...40)))
        case .blockColumns where plan.place == .none:
            let height = area.height
            return Texts(name: LayoutKit.points(height, 0.19, 12...14),
                         value: min(LayoutKit.points(height, 0.56, 18...60), LayoutKit.points(columnWidth(area, Int(count)), 0.45, 18...60)),
                         bar: LayoutKit.points(height, 0.1, 7...10))
        case .blockColumns:
            return headerTexts(width: columnWidth(area, Int(count)), height: room.letters.height)
        default: return Texts(name: 13.5, value: 17, bar: 6)
        }
    }

    /// The bar's thickness beside, or under, type of `size`.
    static func barHeight(_ size: CGFloat) -> CGFloat { size < 10 ? 3 : LayoutKit.points(size, 0.5, 4...9).rounded() }

    /// A name `name` large and a value up to `value` large on one line `width` wide, the widest of the names clear of the
    /// widest two figures ("88%"): the value as much smaller as that takes, no smaller than the name; where it would be, both.
    private static func texts(_ widget: IslandWidget, name: CGFloat, value: CGFloat, in width: CGFloat, bar: CGFloat? = nil) -> Texts {
        // Their widths by their size, a hair more than each is at these sizes (`TextMeasure`), and half a name between them.
        let widest = shown(widget).map { TextMeasure.width(SystemStatsWidget.title($0), size: name, weight: .medium) }.max() ?? 0
        let beside = widest / name + nameGap, figures = TextMeasure.width("88%", size: 10, weight: .semibold, isFigure: true) / 10
        let left = ((width - beside * name) / figures * 2).rounded(.down) / 2
        if left >= name { return Texts(name: name, value: min(value, left), bar: bar) }
        let both = max((width / (beside + figures) * 4).rounded(.down) / 4, 1)
        return Texts(name: both, value: both, bar: bar)
    }

    /// Between a name and the value at the other end of its line, to the name's size.
    static let nameGap: CGFloat = 0.5

    private static func meterHeight(_ texts: Texts) -> CGFloat {
        LayoutKit.band(texts.value) + (texts.bar < 4 ? texts.bar : texts.name * (texts.bar < 5 ? 0.4 : 0.5)) + texts.bar
    }

    private static func blockHeight(_ height: CGFloat, count: CGFloat) -> CGFloat { (height - blockGap * (count - 1)) / count }

    /// Over the graph, in a widget whose letters stand `height` tall.
    private static func headerTexts(width: CGFloat, height: CGFloat) -> Texts {
        let value = min(LayoutKit.points(width, 0.4, 12...30), LayoutKit.points(height, 0.17, 12...30))
        return Texts(name: LayoutKit.points(value, 0.6, 9.5...13), value: value)
    }

    /// A block as tall as its texts, a third of the value's size between them and over its bar.
    private static func blockHeight(_ texts: Texts) -> CGFloat {
        LayoutKit.band(texts.name) + LayoutKit.band(texts.value) + texts.value * 0.7 + texts.bar
    }

    // MARK: Rings

    /// A ring with its name inside: as large as all of them fit side by side, as far from the widget's
    /// edges as a round button.
    private static func ringSide(_ room: WidgetRoom, count: CGFloat) -> CGFloat {
        count == 1 ? min(room.width, room.height) : min(room.height, (room.outer.width - (count + 1) * LayoutKit.closest) / count).rounded(.down)
    }

    /// A ring with its name under it: with letters' margins round them, and no taller than the inside.
    private static func namedRingSide(_ room: WidgetRoom, count: CGFloat) -> CGFloat {
        let wide = (room.outer.width - (count + 1) * (LayoutKit.textInset - 1)) / count
        let tall = room.letters.height
        return max(min(wide, tall - nameHeight(min(wide, tall))), 1).rounded(.down)
    }

    /// The type of a ring's name, under it, and the height it and the gap over it take.
    static func ringNameSize(_ side: CGFloat) -> CGFloat { LayoutKit.points(side, 0.19, 9.5...13) }
    static func nameHeight(_ side: CGFloat) -> CGFloat { LayoutKit.band(ringNameSize(side)) + max(side * 0.1, 5) }
}
