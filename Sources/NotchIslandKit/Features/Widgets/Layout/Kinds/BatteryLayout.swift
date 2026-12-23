import SwiftUI

/// The battery: about square, a ring filled to the charge with the percentage in it, the time left in it too where it is
/// large enough or under it where the widget is taller; one cell wide, a small ring over the percentage. Wide, the
/// battery itself with the percentage cut out of it: the time a figure at the other end of the row, larger in a longer
/// one, a caption under the middle of the battery in a taller widget, and a figure beside it again, large, in a wide one.
/// The battery alone is as large as the widget holds it. Without it, the percentage as a large figure.
nonisolated enum BatteryLayout {
    enum Arrangement: Int { case ring, tall, row, column, inRing, beside, longRow }

    static func arrangement(_ widget: IslandWidget, _ room: WidgetRoom) -> Arrangement {
        if room.width < room.height * 1.3 {
            if room.width < leastRing, room.height > room.width * 1.5 { return .column }
            // About square and large, the ring has room for the time as well.
            let least = widget.shows(.percentage) ? leastFullRing : leastRing
            return widget.shows(.timeRemaining) && room.height < room.width * 1.2 && room.width >= least ? .inRing : .ring
        }
        guard room.height >= leastTall else { return widget.shows(.timeRemaining) && room.outer.width > room.outer.height * 3.45 ? .longRow : .row }
        return widget.shows(.timeRemaining) && room.width >= room.height * 2.5 ? .beside : .tall
    }

    /// More than one row.
    private static let leastTall: CGFloat = 56
    /// Three rows.
    private static let leastCaptioned: CGFloat = 100
    /// In a ring narrower than this there is no reading a figure.
    private static let leastRing: CGFloat = 44
    /// A ring at least this wide has room for the percentage and the time under it.
    private static let leastFullRing: CGFloat = 110
    /// Narrower than this (one cell) there is no room for a word ("Charging").
    static let leastWord: CGFloat = 60
    /// How wide "3h 12m" is to its size, its units small (`time`), and the least it is given beside the battery.
    private static let timeShare: CGFloat = 2.95
    private static let leastTime: CGFloat = 44

    static func ringLine(_ diameter: CGFloat) -> CGFloat { max(3, diameter * 0.09) }

    /// The battery's width at a height (`BatteryGlyph`: its body, a gap and the terminal).
    static func glyphWidth(_ height: CGFloat) -> CGFloat { height * 2.42 }

    static func layout(_ widget: IslandWidget, _ room: WidgetRoom) -> WidgetLayout {
        let arrangement = arrangement(widget, room)
        guard widget.shows(.batteryGlyph) else { return figures(widget, room) }
        let slots = switch arrangement {
        case .ring: ring(widget, room)
        case .inRing: inRing(widget, room)
        case .column: column(widget, room)
        case .row, .longRow: row(widget, room)
        case .tall: tall(widget, room)
        case .beside: beside(widget, room)
        }
        return WidgetLayout(arrangement: arrangement.rawValue, slots: slots)
    }

    /// A percentage, its sign a unit's size.
    private static func percentage(_ size: CGFloat, alignment: TextStyle.Alignment = .leading, tone: TextSlot.Tone = .primary) -> TextSlot {
        .value(size, alignment: alignment, tone: tone, widest: "100%", unit: "%")
    }

    /// The time left as a figure at the widget's other end, its units small as Battery Time's are.
    private static func time(_ size: CGFloat, alignment: TextStyle.Alignment = .trailing) -> TextSlot {
        var slot = TextSlot.value(size, alignment: alignment)
        slot.hasSmallUnits = true
        return slot
    }

    /// A word in that figure's place ("Charging"): a name's size beside it, no headline.
    static func word(_ slot: TextSlot) -> TextSlot {
        var word = slot
        word.size = max((slot.size * 1.4).rounded() / 2, slot.least)
        return word
    }

    // MARK: The ring

    /// What is in the ring: the percentage a little under its middle, the symbol small over it, and the time under it
    /// where it goes in as well. Without the percentage the symbol is as large as the ring has room for.
    static func inside(_ ring: CGRect, showsPercentage: Bool, showsTime: Bool = false) -> (symbol: CGRect, percentage: CGRect?, time: CGRect?) {
        let line = ringLine(ring.width), room = max(ring.width - 2 * line, 1)
        guard showsPercentage, ring.width >= leastRing else {
            guard showsTime else {
                let side = (room * 0.6).rounded()
                return (CGRect(x: ring.midX - side / 2, y: ring.midY - side / 2, width: side, height: side), nil, nil)
            }
            let side = (room * 0.4).rounded(), band = LayoutKit.band(LayoutKit.points(room, 0.175, 10.5...18)), gap = room * 0.06
            let top = ring.midY - (side + gap + band) / 2
            return (CGRect(x: ring.midX - side / 2, y: top, width: side, height: side), nil,
                    CGRect(x: ring.midX - room * 0.32, y: top + side + gap, width: room * 0.64, height: band))
        }
        let band = LayoutKit.band((room * 0.34).rounded()), side = (room * (showsTime ? 0.2 : 0.27)).rounded(), gap = room * (showsTime ? 0.06 : 0.075)
        let small = LayoutKit.band(LayoutKit.points(room, 0.12, 11...15)), under = room * 0.1
        let whole = side + gap + band + (showsTime ? under + small : 0)
        // The two or three stand a little high: the figure is what is to be in the middle, and the ring is wider there.
        let top = ring.midY - whole / 2 - side * 0.16
        let percentage = CGRect(x: ring.midX - room * 0.44, y: top + side + gap, width: room * 0.88, height: band)
        let time = CGRect(x: ring.midX - room * 0.38, y: percentage.maxY + under, width: room * 0.76, height: small)
        return (CGRect(x: ring.midX - side / 2, y: top, width: side, height: side), percentage, showsTime ? time : nil)
    }

    private static func ring(_ widget: IslandWidget, _ room: WidgetRoom) -> [WidgetSlot] {
        // The time under the ring only where there is more than the ring's square: the ring as far from the top as from
        // the sides, the time in the middle of what is left.
        let isOver = widget.shows(.timeRemaining) && room.height - room.width >= 16
        let ring = isOver ? CGRect(x: 0, y: 0, width: room.width, height: room.width) : room.ring()
        var slots: [WidgetSlot] = [.button(.batteryRing, ring, ButtonSlot(keepsFrame: true))]
        if let percentage = inside(ring, showsPercentage: widget.shows(.percentage)).percentage {
            slots.append(.text(.percentage, percentage, self.percentage(percentage.height / LayoutKit.capHeight, alignment: .center)))
        }
        if isOver {
            let size = LayoutKit.points(room.width, 0.17, 11...16), band = LayoutKit.band(size)
            let y = ring.maxY + (room.height + room.padding - ring.maxY - band) / 2 - 1
            slots.append(.text(.timeRemaining, CGRect(x: 1, y: y, width: room.width - 2, height: band), .caption(size, alignment: .center)))
        }
        return slots
    }

    private static func inRing(_ widget: IslandWidget, _ room: WidgetRoom) -> [WidgetSlot] {
        let ring = room.ring(), showsPercentage = widget.shows(.percentage)
        let inside = inside(ring, showsPercentage: showsPercentage, showsTime: true)
        var slots: [WidgetSlot] = [.button(.batteryRing, ring, ButtonSlot(keepsFrame: true))]
        if let percentage = inside.percentage {
            slots.append(.text(.percentage, percentage, self.percentage(percentage.height / LayoutKit.capHeight, alignment: .center)))
        }
        if let time = inside.time {
            slots.append(.text(.timeRemaining, time, .caption(time.height / LayoutKit.capHeight, alignment: .center)))
        }
        return slots
    }

    /// One cell wide: the ring in the round end, the percentage under it, and in a taller one the time on two lines, spread
    /// over the rest.
    private static func column(_ widget: IslandWidget, _ room: WidgetRoom) -> [WidgetSlot] {
        let showsPercentage = widget.shows(.percentage), showsTime = room.shows(.timeRemaining, of: widget)
        let isLong = room.height > room.width * 3.4
        let size = LayoutKit.points(room.width, 0.45, 12...17), small = LayoutKit.points(room.width, 0.38, 10.5...13)
        var texts: [(ElementID, TextSlot, CGFloat)] = []
        if showsPercentage { texts.append((.percentage, percentage(size, alignment: .center), LayoutKit.band(size))) }
        if showsTime, isLong || !showsPercentage {
            var slot = TextSlot.caption(small, alignment: .center, lines: 2)
            slot.least = min(small, 9)
            texts.append((.timeRemaining, slot, LayoutKit.band(small, lines: 2)))
        }
        let ring = room.width, edge = room.height + room.padding, words = texts.reduce(0) { $0 + $1.2 }
        var slots: [WidgetSlot] = [.button(.batteryRing, CGRect(x: 0, y: texts.isEmpty ? (room.height - ring) / 2 : 0, width: ring, height: ring),
                                           ButtonSlot(keepsFrame: true))]
        // As much over, between and under them: a little more under them, in the round end.
        let gap = (edge - ring - words) / (CGFloat(texts.count) + (isLong ? 1.35 : 1))
        var y = ring + gap
        // Letters come nearer the sides than elsewhere: there is no other room.
        let reach = room.padding - 4.5
        for (id, slot, height) in texts {
            slots.append(.text(id, CGRect(x: -reach, y: y, width: room.width + 2 * reach, height: height), slot))
            y += height + gap
        }
        return slots
    }

    // MARK: The battery

    private static func glyph(_ height: CGFloat, x: CGFloat, middle: CGFloat) -> WidgetSlot {
        .drawing(.batteryGlyph, CGRect(x: x, y: middle - height / 2, width: glyphWidth(height), height: height))
    }

    /// The battery alone on its line: its body, with the figure in it, in the widget's middle, the terminal past that.
    private static func glyph(_ height: CGFloat, middle: CGFloat, in room: WidgetRoom) -> WidgetSlot {
        glyph(height, x: room.width / 2 - height * bodyShare / 2, middle: middle)
    }

    /// Its body's width to its height, and the tallest it is there: its terminal `inset` from the widget's inside, as far as
    /// letters are, or, the battery the only thing there is, a little less.
    private static let bodyShare: CGFloat = 2.2
    private static func tallest(_ room: WidgetRoom, inset: CGFloat) -> CGFloat { (room.width / 2 - inset) / (2.42 - bodyShare / 2) }

    /// Between the battery and the time beside it.
    private static let gap: CGFloat = 9

    /// On one row: the battery alone in the middle, large; with room, the time at its other end, the battery as much
    /// smaller as that takes in a short one. The time is as large as a readout's value there, larger in a longer row, and in
    /// the longest says what it is ("3h 12m left", `BatteryWidget`).
    private static func row(_ widget: IslandWidget, _ room: WidgetRoom) -> [WidgetSlot] {
        let margin = room.textMargin, width = room.width - 2 * margin, middle = room.height / 2, most = room.outer.height * 0.66
        let height = min(most, (width - gap - room.outer.height * 1.32) / 2.42).rounded(.down)
        guard widget.shows(.timeRemaining), height >= most * 0.7, width - glyphWidth(height) - gap >= leastTime else {
            return [glyph(min(most, tallest(room, inset: margin - 1)).rounded(), middle: middle, in: room)]
        }
        let x = margin + glyphWidth(height) + gap, rest = room.width - margin - x
        return [glyph(height, x: margin, middle: middle),
                .text(.timeRemaining, CGRect(x: x, y: 0, width: rest, height: room.height),
                      time(min(rowFigure(room), LayoutKit.points(rest, 1 / timeShare, 12...32))))]
    }

    /// A figure on one row: as large as a readout's value there, larger in a longer one.
    private static func rowFigure(_ room: WidgetRoom) -> CGFloat {
        (room.outer.height * min(max(0.41 + room.outer.width / room.outer.height * 0.04, 0.54), 0.69) * 2).rounded() / 2
    }

    /// The battery as wide as the widget, the time under its middle; the two in the middle of the height.
    private static func tall(_ widget: IslandWidget, _ room: WidgetRoom) -> [WidgetSlot] {
        let margin = room.textMargin, width = room.width - 2 * margin
        guard widget.shows(.timeRemaining) else {
            return [glyph(min(tallest(room, inset: margin - 3), room.height * 0.72).rounded(.down), middle: room.height / 2, in: room)]
        }
        let size = LayoutKit.points(room.height, 0.18, 13...20), gap = (size * 0.7).rounded(), band = LayoutKit.band(size)
        let height = min(tallest(room, inset: margin - 1), room.height - 2 * margin - gap - band + 2, room.height * 0.62).rounded(.down)
        let top = (room.height - height - gap - band) / 2
        return [glyph(height, middle: top + height / 2, in: room),
                .text(.timeRemaining, CGRect(x: margin, y: top + height + gap, width: width, height: band), .caption(size, alignment: .center))]
    }

    /// Wide: the battery over half the width, the time as large as the rest of it and the widget's height hold.
    private static func beside(_ widget: IslandWidget, _ room: WidgetRoom) -> [WidgetSlot] {
        let margin = room.textMargin, width = room.width - 2 * margin, gap = gap + 3
        let height = min(room.height * 0.62, (width - gap) * 0.53 / 2.42).rounded()
        let x = margin + glyphWidth(height) + gap, rest = room.width - margin - x
        return [glyph(height, x: margin, middle: room.height / 2),
                .text(.timeRemaining, CGRect(x: x, y: 0, width: rest, height: room.height),
                      time(min(LayoutKit.points(room.height, 0.5, 18...48), LayoutKit.points(rest, 1 / timeShare, 14...48))))]
    }

    // MARK: Without the battery

    /// The percentage, in the colour the battery would be, with the time left over it as a readout has its caption, at the
    /// other end where the widget is wide, or either alone.
    private static func figures(_ widget: IslandWidget, _ room: WidgetRoom) -> WidgetLayout {
        enum Way: Int { case alone = 10, pair, captioned, ends }
        // One cell wide, a figure alone needs nearly all of it.
        let isNarrow = room.width < leastWord, margin = isNarrow ? 4.5 - room.padding : room.textMargin
        let rect = CGRect(x: margin, y: 0, width: room.width - 2 * margin, height: room.height), isRow = room.height < leastTall
        let showsPercentage = widget.shows(.percentage), showsTime = widget.shows(.timeRemaining)
        func layout(_ way: Way, _ slots: [WidgetSlot]) -> WidgetLayout { WidgetLayout(arrangement: way.rawValue, slots: slots) }
        if showsPercentage, showsTime, !isNarrow {
            // (Three rows tall the figure stands under its caption at every width, as a readout's does.)
            if room.width >= room.height * (isRow ? 3.4 : 2.1), room.height < leastCaptioned {
                // The figure no wider than half of it, so the time beside it is whole.
                let size = isRow ? rowFigure(room)
                    : min(LayoutKit.points(room.height, 0.6, 18...64), LayoutKit.points(rect.width, 0.21, 18...64))
                let small = LayoutKit.points(room.height, isRow ? 0.5 : 0.21, 12...24)
                let wide = (TextMeasure.width("100", size: size, weight: .semibold, isFigure: true)
                    + TextMeasure.width("%", size: size * TextSlot.unitShare, weight: .semibold)).rounded(.up) + 1, x = rect.minX + wide + LayoutKit.gap
                let time = CGRect(x: x, y: 0, width: rect.maxX - x, height: room.height)
                return layout(.ends, [.text(.percentage, CGRect(x: rect.minX, y: 0, width: wide, height: room.height), percentage(size, tone: .accent)),
                                      .text(.timeRemaining, time, .caption(small, alignment: .trailing))])
            }
            guard isRow else {
                let slots = room.captioned(caption: .timeRemaining, value: .percentage, size: LayoutKit.points(room.height, 0.46, 24...64),
                                           tone: .accent, widest: "100%")
                return layout(.captioned, slots.map { slot in
                    // Its sign a unit's size, as it is everywhere else.
                    guard slot.id == .percentage, var figure = slot.text else { return slot }
                    figure.unit = "%"
                    return .text(slot.id, slot.frame, figure)
                })
            }
            let small = LayoutKit.points(room.height, 0.37, 9...12), size = LayoutKit.points(room.height, 0.62, 14...24)
            let (first, second) = LayoutKit.pair(first: small, second: size, in: rect)
            return layout(.pair, [.text(.timeRemaining, first, .caption(small)), .text(.percentage, second, percentage(size, tone: .accent))])
        }
        if showsPercentage {
            let size = isRow ? rowFigure(room) : LayoutKit.points(room.height, 0.6, 16...72)
            return layout(.alone, [.text(.percentage, rect, percentage(size, alignment: .center, tone: .accent))])
        }
        guard showsTime else { return WidgetLayout(arrangement: Way.alone.rawValue) }
        // Alone it is the figure the widget is about; one cell wide, on two lines.
        guard !isNarrow else {
            let name = TextSlot.name(LayoutKit.points(room.height, 0.42, 12...24), alignment: .center, lines: 2)
            return layout(.alone, [.text(.timeRemaining, rect, name)])
        }
        return layout(.alone, [.text(.timeRemaining, rect, time(isRow ? rowFigure(room) : LayoutKit.points(room.height, 0.55, 16...64), alignment: .center))])
    }
}
