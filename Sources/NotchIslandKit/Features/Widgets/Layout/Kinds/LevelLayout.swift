import SwiftUI

/// A level (the volume, a brightness): about square, a ring with its symbol and value inside, as the battery's has them;
/// wide, its symbol, a thin line and the value after one another. Two rows tall, a slider as thick as Control Center's
/// across the widget, and over it, on one middle, the symbol, the level's name where that has the room, and the value large
/// at the end. Alone, a slider is as thick as the widget has room for, in its middle.
nonisolated enum LevelLayout {
    enum Arrangement: Int { case ring, row, tall }
    /// The thick slider by itself: its number.
    private static let alone = 3

    static func arrangement(_ room: WidgetRoom) -> Arrangement {
        if room.width < room.height * 1.6 { return .ring }
        return room.height >= 56 ? .tall : .row
    }

    /// The ring's line, in a ring `diameter` wide.
    static func ringLine(_ diameter: CGFloat) -> CGFloat { max(3, diameter * 0.09) }

    static func layout(_ widget: IslandWidget, _ room: WidgetRoom) -> WidgetLayout {
        let arrangement = arrangement(room)
        switch arrangement {
        case .ring: return WidgetLayout(arrangement: arrangement.rawValue, slots: ring(widget, room))
        case .row:
            guard !isAlone(widget, room) else {
                // As far from the widget's sides as from its top and bottom, its ends concentric with the widget's.
                let slider = room.bounds.insetBy(dx: 6 - room.padding, dy: 6 - room.padding)
                return WidgetLayout(arrangement: alone, slots: [.drawing(.levelSlider, slider)])
            }
            return WidgetLayout(arrangement: arrangement.rawValue, slots: row(widget, room))
        case .tall:
            // As far from the bottom as from the sides, its ends about concentric with the widget's corners.
            let slider = slider(LayoutKit.points(room.height, 0.37, 24...38), in: room)
            let header = header(widget, room, over: slider.minY)
            guard !header.isEmpty else {
                let whole = Self.slider(LayoutKit.points(room.height, 0.46, 28...48), in: room)
                let middle = whole.offsetBy(dx: 0, dy: (room.height - whole.height) / 2 - whole.minY)
                return WidgetLayout(arrangement: alone, slots: [.drawing(.levelSlider, middle)])
            }
            return WidgetLayout(arrangement: arrangement.rawValue, slots: header + [.drawing(.levelSlider, slider)])
        }
    }

    /// The slider is drawn as thick as its frame: over two rows, and on one where nothing is beside it.
    static func isThick(_ widget: IslandWidget, _ room: WidgetRoom) -> Bool {
        switch arrangement(room) {
        case .ring: false
        case .row: isAlone(widget, room)
        case .tall: true
        }
    }

    /// Neither its symbol nor its value is there on one row.
    private static func isAlone(_ widget: IslandWidget, _ room: WidgetRoom) -> Bool {
        !widget.shows(.levelIcon) && !(widget.shows(.levelValue) && hasValue(room))
    }

    // MARK: The ring

    /// The symbol over the value, as in the battery's ring; one of them alone in the middle.
    private static func ring(_ widget: IslandWidget, _ room: WidgetRoom) -> [WidgetSlot] {
        let ring = room.ring(), showsSymbol = widget.shows(.levelIcon)
        let inside = BatteryLayout.inside(ring, showsPercentage: widget.shows(.levelValue))
        var slots = [WidgetSlot.drawing(.levelSlider, ring, isRound: true)]
        if showsSymbol {
            let shapeSide = inside.percentage == nil ? ((ring.width - 2 * ringLine(ring.width)) * 0.86).rounded() : inside.symbol.width
            slots.append(.button(.levelIcon, inside.symbol, ButtonSlot(symbolShare: 0.8, shapeSide: shapeSide)))
        }
        if var value = inside.percentage {
            if !showsSymbol { value.origin.y = ring.midY - value.height / 2 }
            slots.append(.text(.levelValue, value, .value(value.height / LayoutKit.capHeight, alignment: .center, widest: "100%", unit: "%")))
        }
        return slots
    }

    // MARK: One row

    /// How thick the slider's line is there, in the middle of its room.
    static let lineHeight: CGFloat = 6
    /// Three cells and more have room for the value beside a line that is still longer than it.
    private static func hasValue(_ room: WidgetRoom) -> Bool { room.width >= room.height * 3.3 }
    /// Three cells.
    private static func isShort(_ room: WidgetRoom) -> Bool { room.width < room.height * 5 }

    private static func row(_ widget: IslandWidget, _ room: WidgetRoom) -> [WidgetSlot] {
        var slots: [WidgetSlot] = []
        var x = room.textMargin, end = room.width - room.textMargin
        if widget.shows(.levelIcon), room.width >= 70 {
            let button = room.rowButton()
            let side = min(button.height, 20)
            let frame = CGRect(x: max(x - 1, 0), y: button.midY - side / 2, width: side, height: side)
            slots.append(.button(.levelIcon, frame, ButtonSlot(symbolShare: 0.78, shapeSide: button.height)))
            x = frame.maxX + LayoutKit.gap
        }
        if widget.shows(.levelValue), hasValue(room) {
            let size = LayoutKit.points(room.height, isShort(room) ? 0.45 : 0.48, 13...17)
            // Just its widest: at any other the line would end further from the figures than it starts from the symbol.
            let width = TextMeasure.width("100%", size: size, weight: .semibold, isFigure: true).rounded(.up) + 1
            slots.append(.text(.levelValue, CGRect(x: end - width, y: 0, width: width, height: room.height),
                               .value(size, alignment: .trailing, tone: .secondary, widest: "100%")))
            end -= width + LayoutKit.buttonGap
        }
        slots.append(.drawing(.levelSlider, CGRect(x: x, y: room.height / 2 - 8, width: max(end - x, 1), height: 16)))
        return slots
    }

    // MARK: Two rows and more

    /// What the name leaves the value, to the size of its figures: "100%", the "%" set as a unit (`TextSlot.unitShare`), and in a
    /// longer widget "Muted" as large.
    private static func valueWidth(_ room: WidgetRoom) -> CGFloat { room.width >= room.height * 2.7 ? 2.96 : 2.45 }
    /// A name narrower than this says nothing: "Volume" at its size, with a little to spare.
    private static let leastName: CGFloat = 50

    private static func slider(_ thickness: CGFloat, in room: WidgetRoom) -> CGRect {
        let margin = room.textMargin, height = thickness.rounded()
        return CGRect(x: margin, y: room.height - margin - height, width: room.width - 2 * margin, height: height)
    }

    /// What is over the slider, in the middle of what it leaves up to the widget's edge.
    private static func header(_ widget: IslandWidget, _ room: WidgetRoom, over slider: CGFloat) -> [WidgetSlot] {
        let margin = room.textMargin, end = room.width - margin, middle = (slider - room.padding) / 2
        let value = LayoutKit.points(room.height, 0.37, 22...38)
        var slots: [WidgetSlot] = [], x = margin
        if widget.shows(.levelIcon) {
            let side = value.rounded()
            // The symbol itself starts where the slider does: its room reaches past it.
            slots.append(.button(.levelIcon, CGRect(x: margin - 1, y: middle - side / 2, width: side, height: side), ButtonSlot(symbolShare: 0.82)))
            x = margin - 1 + side + LayoutKit.gap - 3
        }
        if widget.shows(.levelName) {
            // Without the value beside it the name is what the line says.
            let size = widget.shows(.levelValue) ? LayoutKit.points(room.height, 0.155, 11...14) : LayoutKit.points(room.height, 0.2, 14...19)
            let band = LayoutKit.band(size)
            let most = end - x - (widget.shows(.levelValue) ? value * valueWidth(room) + LayoutKit.gap : 0)
            if most >= leastName {
                slots.append(.text(.levelName, CGRect(x: x, y: middle - band / 2, width: most, height: band), .caption(size)))
                x += most + LayoutKit.gap
            }
        }
        if widget.shows(.levelValue) {
            let band = LayoutKit.band(value)
            slots.append(.text(.levelValue, CGRect(x: x, y: middle - band / 2, width: end - x, height: band),
                               .value(value, alignment: .trailing, widest: "100%", unit: "%")))
        }
        return slots
    }

    /// `look` for the thick slider in `room`: made thicker in Customize, it still leaves the texts over it their room.
    static func tallLook(_ look: ProgressLook, thickness: CGFloat, in room: WidgetRoom) -> ProgressLook {
        var look = look
        look.barThickness = min(look.barThickness, max(Double(room.height * 0.55 / max(thickness, 1)), 1))
        return look
    }
}
