import SwiftUI

/// The measures and the few arrangements every widget is built from, so all of them share one look:
/// the same margins, the same sizes of type for the same kind of text, buttons and symbols in the
/// same places, and every part in a corner as far from the side as from the top or bottom.
nonisolated enum LayoutKit {
    /// Letters stand this far from the widget's edge: a line of text as near it as a round button
    /// looked nearer, and one in a corner ran into its curve.
    static let textInset: CGFloat = 11
    /// Between a button or a symbol and the text beside it.
    static let gap: CGFloat = 8
    /// Between two buttons in a row.
    static let buttonGap: CGFloat = 6
    /// Between a header and what is under it.
    static let sectionGap: CGFloat = 8
    /// A capital's height, as a share of the type size (San Francisco's; the rounded figures' too).
    static let capHeight: CGFloat = 0.705
    /// From one line of a text to the next, as a share of the type size: as close as an accent over a capital
    /// and what hangs under the line before allow. The system's own (1.19) left a title of two lines as far
    /// apart as two texts.
    static let linePitch: CGFloat = 1.12
    /// The least room a text is given; a part of a text narrower is left out.
    static let leastTextWidth: CGFloat = 22
    /// A round part in a corner is never nearer the widget's edge than this.
    static let closest: CGFloat = 7

    /// The height a text of `size` stands in: its capitals', on one line.
    static func band(_ size: CGFloat, lines: Int = 1) -> CGFloat {
        size * capHeight + CGFloat(max(lines, 1) - 1) * size * linePitch
    }

    /// A size of type that grows with the room, within limits.
    static func points(_ room: CGFloat, _ ratio: CGFloat, _ range: ClosedRange<CGFloat>) -> CGFloat {
        (min(max(room * ratio, range.lowerBound), range.upperBound) * 2).rounded() / 2
    }

    // MARK: The scale of type, by the inside's height

    /// Captions: 9.5 on one row to 13.
    static func captionSize(_ height: CGFloat) -> CGFloat { points(height, 0.15, 9.5...13) }
    /// The round buttons: as tall as one row's inside, up to 40.
    static func buttonSize(_ height: CGFloat) -> CGFloat { min(max(height * 0.42, 28), 40).rounded() }

    // MARK: Two texts over each other

    /// A smaller text over (or under) a larger one, both in `rect`, the pair centred in its height:
    /// the frames their letters stand in.
    static func pair(first: CGFloat, second: CGFloat, in rect: CGRect, gap: CGFloat? = nil) -> (CGRect, CGRect) {
        let firstBand = band(first), secondBand = band(second)
        let between = gap ?? max(min(rect.height - firstBand - secondBand, max(first, second) * 0.5), 3)
        let top = rect.minY + max(rect.height - firstBand - secondBand - between, 0) / 2
        return (CGRect(x: rect.minX, y: top, width: rect.width, height: firstBand),
                CGRect(x: rect.minX, y: top + firstBand + between, width: rect.width, height: secondBand))
    }
}

nonisolated extension WidgetRoom {
    /// One row of a board: everything on one line.
    var isRow: Bool { height < WidgetMetrics.singleRowHeight }

    /// How much further in than the padding letters start: nothing to keep off without a background.
    var textMargin: CGFloat { padding <= 2 ? 2 : max(0, LayoutKit.textInset - padding) }

    /// Where letters start and end: the inside less the margin letters keep.
    var letters: CGRect {
        let across = textMargin, down = isRow ? 2 : textMargin
        return CGRect(x: across, y: down, width: max(0, width - 2 * across), height: max(0, height - 2 * down))
    }

    nonisolated enum Corner { case topLeading, topTrailing, bottomLeading, bottomTrailing }

    func radius(_ corner: Corner) -> CGFloat {
        switch corner {
        case .topLeading: corners.topLeading
        case .topTrailing: corners.topTrailing
        case .bottomLeading: corners.bottomLeading
        case .bottomTrailing: corners.bottomTrailing
        }
    }

    /// How far a round part `height` tall stands from the inside's side and from its top or bottom, in
    /// one of its corners: the same from both, concentric with the widget's corner where it is small
    /// enough to be (`ConcentricGeometry.cornerInset`).
    func inset(_ corner: Corner, part height: CGFloat) -> CGFloat {
        ConcentricGeometry.cornerInset(radius: radius(corner), part: height, padding: padding, closest: LayoutKit.closest)
    }

    /// A round part `size` large in a corner.
    func rect(_ size: CGSize, in corner: Corner) -> CGRect {
        let inset = inset(corner, part: size.height)
        let x = corner == .topLeading || corner == .bottomLeading ? inset : width - inset - size.width
        let y = corner == .topLeading || corner == .topTrailing ? inset : height - inset - size.height
        return CGRect(origin: CGPoint(x: x, y: y), size: size)
    }

    /// How far letters in a corner stand from the inside's bottom (or top): further where the corner is
    /// rounder than a widget's own. Without a background there is no corner to keep off.
    func letterInset(_ corner: Corner) -> CGFloat {
        padding <= 2 ? textMargin : max(textMargin, (radius(corner) * 0.46 - padding).rounded())
    }

    /// From the inside's side to a round part on one row: as far from the widget's side as from its top
    /// and bottom.
    var rowInset: CGFloat { max(0, ((outer.height - rowSide) / 2 - padding).rounded()) }

    private var rowSide: CGFloat { min(outer.height - 12, 44).rounded() }

    /// A round button at the start of a row: as far from the widget's side as from its top and bottom,
    /// in the curve of its corner.
    func rowButton() -> CGRect {
        CGRect(x: rowInset, y: (height - rowSide) / 2, width: rowSide, height: rowSide)
    }

    /// A ring as large as the inside, in its middle; `under`, less that much at the bottom.
    func ring(under: CGFloat = 0) -> CGRect {
        // One cell is a circle: its ring keeps the same gap all round.
        let side = max(min(width, height - under), 1)
        return CGRect(x: (width - side) / 2, y: (height - under - side) / 2, width: side, height: side)
    }

    /// A symbol and a caption at the top: their frames, the caption's size and where they end.
    struct Header {
        var symbol: CGRect?
        var button = ButtonSlot()
        var caption: CGRect?
        var size: CGFloat
        /// The lower of the two's bottoms; nil: neither is shown.
        var bottom: CGFloat?
    }

    func header(symbol: Bool, caption: Bool) -> Header {
        // By the shorter side: a narrow widget's caption is no larger as it gets taller, and still fits.
        var header = Header(size: LayoutKit.captionSize(min(width, height)) + 0.5)
        guard symbol || caption else { return header }
        let band = LayoutKit.band(header.size)
        var x = textMargin
        let middle = textMargin + band / 2 + 1
        if symbol {
            let side = (header.size * 1.4).rounded()
            let frame = CGRect(x: x - 1, y: middle - side / 2, width: side, height: side)
            header.symbol = frame
            header.button = ButtonSlot(symbolShare: 0.86, shapeSide: (side * 1.5).rounded())
            x = frame.maxX + 5
        }
        if caption { header.caption = CGRect(x: x, y: middle - band / 2, width: max(width - textMargin - x, 1), height: band) }
        header.bottom = middle + band / 2
        return header
    }

    /// A caption, with its symbol before it, at the top and a value large in the bottom corner; the value
    /// alone in the middle of the height, as every text alone is.
    func captioned(symbol: ElementID? = nil, caption: ElementID?, value: ElementID, size: CGFloat, tone: TextSlot.Tone = .primary,
                   widest: String? = nil) -> [WidgetSlot] {
        let header = header(symbol: symbol != nil, caption: caption != nil)
        var top = header.bottom.map { $0 + LayoutKit.sectionGap } ?? textMargin
        let bottom = height - letterInset(.bottomLeading)
        var slots: [WidgetSlot] = []
        if let symbol, let frame = header.symbol { slots.append(.button(symbol, frame, header.button)) }
        if let caption, var frame = header.caption {
            var text = TextSlot.caption(header.size)
            // Two cells wide, on a second line rather than small: a city's name beside its globe.
            if width < 100 {
                (text.lines, text.vertical) = (2, .top)
                frame.size.height = LayoutKit.band(header.size, lines: 2)
                top = frame.maxY + LayoutKit.sectionGap
            }
            slots.append(.text(caption, frame, text))
        }
        return slots + [.text(value, CGRect(x: textMargin, y: top, width: max(width - 2 * textMargin, 1), height: max(bottom - top, 1)),
                              .value(size, vertical: header.bottom == nil ? .center : .bottom, tone: tone, widest: widest))]
    }

    /// Buttons with nothing beside or over them: in the middle, and growing from their own.
    func centered(_ widget: IslandWidget, _ buttons: [WidgetSlot]) -> [WidgetSlot] {
        let widths = buttons.map { buttonWidth(widget, $0.id, side: $0.frame.height) }
        var x = (width - widths.reduce(0, +) - LayoutKit.buttonGap * CGFloat(buttons.count - 1)) / 2
        return zip(buttons, widths).map { button, wide in
            let side = button.frame.height
            defer { x += wide + LayoutKit.buttonGap }
            return .button(button.id, CGRect(x: x + (wide - side) / 2, y: (height - side) / 2, width: side, height: side))
        }
    }

    /// How wide a button is where its room is `side` tall, in the look it has: what is beside it makes way for it.
    /// `capsule`: a capsule's width to its height.
    func buttonWidth(_ widget: IslandWidget, _ id: ElementID, side: CGFloat, capsule: CGFloat = WidgetPlacement.capsuleRatio) -> CGFloat {
        let look = widget.buttonLook(of: id)
        guard look.material.hasShape else { return side }
        return side * look.size * (look.shape == .capsule ? capsule : 1)
    }
}
