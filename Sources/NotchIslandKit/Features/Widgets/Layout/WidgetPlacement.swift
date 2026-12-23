import SwiftUI

/// One part of a widget where it is drawn: its slot with everything Customize changed applied.
nonisolated struct PlacedPart: Equatable, Sendable, Identifiable {
    var id: ElementID
    var slot: WidgetSlot
    /// In the widget's inside: a text's room (or its box), a button's shape, any other part's edges.
    var frame: CGRect
    /// A text's style, its sizes at this widget's size.
    var style = TextStyle.plain
    /// A button's look (its widget's own where Customize set none).
    var look = ButtonLook.plain
    /// A line's look (a ring's, a dial's) and a ruler's, the places of what is in it at this widget's size.
    var line = ProgressLook.plain
    var ruler = RulerLook.plain
    /// The styles of the texts in a drawing (`IslandWidget.textsWithin`) that Customize set, their boxes
    /// and sizes at this widget's size: what the drawing sets them in (`PlacedPart.innerText`).
    var texts: [ElementID: TextStyle] = [:]
    /// How much larger than laid out it is drawn, for what a frame alone does not say (a symbol alone).
    var scale = ElementScale.one
    var layer = 0
    /// A button or a text drawn inside its part (in a ring, a dial): its frame is in that part's own points.
    var isInner = false

    var text: TextSlot? { slot.text }
    var button: ButtonSlot? { slot.button }
    /// The button inside this part, at `frame` in the part's own points, in the part's look.
    func inner(_ frame: CGRect, _ slot: ButtonSlot) -> PlacedPart {
        PlacedPart(id: id, slot: .button(id, frame, slot), frame: frame, look: look, isInner: true)
    }
    /// The part as the editor is told of it (`ShownPart`): the same wherever it is dragged.
    var told: PlacedPart {
        var part = self
        if !isInner { part.frame.origin = .zero }
        return part
    }

    /// A text in a box: one Customize gave it, or its layout (`TextSlot.box`).
    var isBox: Bool { style.box != nil || text?.box != nil }
    /// What it covers: a text's background with it.
    var plate: CGRect {
        guard text != nil, let round = style.background?.insets else { return frame }
        return frame.insetBy(dx: -round.width, dy: -round.height)
    }
    /// A text in `box`: its letters are of the widget's own size in one as tall as noted in it.
    mutating func setBox(_ box: TextStyle.BoxSize?) {
        style.box = box
        guard let box, var text = slot.text, text.box != nil, box.room != nil || !text.sharesRoom else { return }
        // (One made before its layout had boxes goes by itself.)
        text.box = box.room.map { CGFloat($0) }
        slot.content = .text(text)
    }

    /// A button's own size, which its symbol goes by: its shape made larger keeps its symbol, the
    /// whole button made larger takes it along.
    var unit: CGFloat {
        let own = min(slot.frame.width, slot.frame.height)
        return (look.material.hasShape ? slot.button?.shapeSide ?? own : own) * min(scale.x, scale.y)
    }
}

/// Puts a widget's parts in their places: the layout's slots, moved, sized and boxed as Customize set
/// them — at the size it set them at, or taken along to another.
///
/// The one place that knows what an offset, a scale or a box means. The widget draws `parts`, the
/// editor outlines and drags them, the inspector reads and writes their frames, all through here.
nonisolated enum WidgetPlacement {
    typealias Layout = (IslandWidget, WidgetRoom) -> WidgetLayout

    /// Every part of `widget` in `room`, in the order they are drawn.
    static func parts(of widget: IslandWidget, in room: WidgetRoom, layout: Layout = WidgetLayouts.layout) -> [PlacedPart] {
        let drawn = drawn(widget, in: room, layout: layout)
        return sorted(drawn.parts, drawn.widget).map { part in
            // Too small for the song that plays, a box is as much larger as that needs (`SongTexts`).
            guard let box = room.song?.boxes[part.id] else { return trimmed(part, in: room) }
            var part = part
            part.frame = box
            return part
        }
    }

    /// The widget as its parts are set in `room`, and the parts: placed at this size, as they were; at another, taken
    /// along from the last size laid out alike (`WidgetCarrying`); where there is none, in the layout's own places, in
    /// the looks they have. (A text's room is as large as its layout has it wherever it was moved.)
    private static func drawn(_ widget: IslandWidget, in room: WidgetRoom, layout: Layout) -> (widget: IslandWidget, parts: [PlacedPart]) {
        let widget = current(widget, in: room)
        func own(_ widget: IslandWidget) -> [PlacedPart] {
            (layout(widget, room).slots + figureSlots(widget, room)).map { place($0, of: widget, in: room) }
        }
        guard !isArranged(widget, for: room) else { return (widget, own(widget)) }
        var plain: (IslandWidget, [PlacedPart])?
        for var arranged in widget.inEachArrangement {
            guard let design = designRoom(of: arranged, room: room) else { continue }
            if arranged.isRelooked {
                if design.size == room.size, arranged.arrangedSize == widget.frame.size {
                    return (arranged, WidgetCarrying(refitting: arranged, in: room, layout: layout).placed + figureSlots(arranged, room).map { place($0, of: arranged, in: room) })
                }
                // First as it is at the size it was arranged at, with what is on it now; then from there.
                arranged = rebased(arranged.atDesignSize, in: design, layout: layout)
                arranged.frame = widget.frame
            }
            let figures = zip(figureSlots(arranged.atDesignSize, design), figureSlots(arranged, room))
                .map { WidgetCarrying.figure(place($0, of: arranged, in: design), slot: $1, from: design, to: room) }
            if let parts = WidgetCarrying(arranged, from: design, to: room, layout: layout)?.parts { return (arranged, parts + figures) }
            if plain == nil {
                let settled = WidgetCarrying.settled(arranged.withoutPlacement, in: room) { layout($0, room).slots }
                plain = (settled.widget, settled.parts + figures)
            }
        }
        return plain ?? (widget, own(widget))
    }

    /// What is arranged on it was arranged at this size, or nothing ever was.
    private static func isArranged(_ widget: IslandWidget, for room: WidgetRoom) -> Bool {
        guard widget.hasPlacedParts || !widget.arrangements.isEmpty || widget.arrangedSize != nil && !(widget.buttonLooks.isEmpty && widget.textStyles.isEmpty),
              let design = designRoom(of: widget, room: room) else { return true }
        return design.size == room.size && !widget.isRelooked
    }

    /// A text moved aside without a box: its room ends where the widget does, on the side its letters run to. It ended
    /// as far past that as it was moved, and a longer text ran out over the next widget. (A figure stays about as wide,
    /// and is set for its widest: it keeps its size to the edge.)
    static func trimmed(_ part: PlacedPart, in room: WidgetRoom) -> PlacedPart {
        guard let text = part.text, text.widest == nil, !part.isBox else { return part }
        // (A point past it: a text dragged against the edge is there to the point.)
        let left = -room.padding - 1, right = room.width + room.padding + 1
        var frame = part.frame
        switch part.style.alignment ?? text.alignment {
        case .leading, .justified: frame.size.width = min(frame.width, right - frame.minX)
        case .center: frame = frame.insetBy(dx: max(left - frame.minX, frame.maxX - right, 0), dy: 0)
        case .trailing: frame = CGRect(x: max(frame.minX, left), y: frame.minY, width: frame.maxX - max(frame.minX, left), height: frame.height)
        }
        // Off the widget altogether, it stays as it is.
        guard !frame.isNull, frame.width >= LayoutKit.leastTextWidth else { return part }
        var part = part
        part.frame = frame
        return part
    }

    /// `widget` with its parts placed in today's layouts, where an earlier version placed them.
    static func current(_ widget: IslandWidget, in room: WidgetRoom) -> IslandWidget {
        widget.isLegacy ? LegacyPlacement.current(widget, in: room) : widget
    }

    /// Lower layers first; among equals, the kind's own order.
    private static func sorted(_ parts: [PlacedPart], _ widget: IslandWidget) -> [PlacedPart] {
        let order = Dictionary(widget.movableElements.enumerated().map { ($1, $0) }) { first, _ in first }
        return parts.enumerated().sorted {
            ($0.element.layer, order[$0.element.id] ?? -1, $0.offset) < ($1.element.layer, order[$1.element.id] ?? -1, $1.offset)
        }.map(\.element)
    }

    /// The room its parts were placed in: as large as noted then, or as its design size would be at
    /// this board's cells.
    static func designRoom(of widget: IslandWidget, room: WidgetRoom) -> WidgetRoom? {
        let design = widget.effectiveDesignSize
        guard design.width > 0, design.height > 0, widget.frame.width > 0, widget.frame.height > 0 else { return nil }
        /// So many cells and the gaps between them, where `cells` of them are `length` long.
        func length(_ count: Int, _ length: CGFloat, _ cells: Int) -> CGFloat { (length + room.gap) / CGFloat(cells) * CGFloat(count) - room.gap }
        let outer = widget.designPoints ?? CGSize(width: length(design.width, room.outer.width, widget.frame.width),
                                                  height: length(design.height, room.outer.height, widget.frame.height))
        guard outer.width > 0, outer.height > 0 else { return nil }
        var result = WidgetRoom(outer: outer, padding: room.padding, corners: room.corners, hidden: room.hidden)
        result.gap = room.gap
        result.words = room.words
        result.whole = room.whole
        result.song = room.song?.unfitted
        return result
    }

    // MARK: One part

    /// Where a slot's part is before it is moved or stretched: a text in its box, a button's shape as
    /// large as its look makes it, a picture grown to the widget's edges.
    static func unmoved(_ slot: WidgetSlot, of widget: IslandWidget, in room: WidgetRoom) -> CGRect {
        let frame = slot.frame
        switch slot.content {
        case .text(let text):
            let style = widget.textStyle(of: slot.id)
            guard let box = style.box else { return textRoom(frame, text, style, in: room) }
            return boxFrame(CGSize(width: box.width, height: box.height), slot: frame, text: text)
        case .button(let button):
            let look = widget.buttonLook(of: slot.id)
            guard look.material.hasShape, !button.keepsFrame else { return frame }
            let size = widget.isOneElement ? cellSize(look, side: min(frame.width, frame.height))
                : shapeSize(look, side: button.shapeSide ?? min(frame.width, frame.height), capsule: button.capsule)
            let origin = CGPoint(x: frame.minX + (frame.width - size.width) * button.anchor.x,
                                 y: frame.minY + (frame.height - size.height) * button.anchor.y)
            return inside(CGRect(origin: origin, size: size), room: room)
        case .drawing:
            guard widget.kind.spec.images.contains(slot.id) else { return frame }
            return pictureFrame(widget.imageLook(of: slot.id).fit, slot: slot, room: room)
        }
    }

    static func place(_ slot: WidgetSlot, of widget: IslandWidget, in room: WidgetRoom) -> PlacedPart {
        var part = PlacedPart(id: slot.id, slot: slot, frame: unmoved(slot, of: widget, in: room), layer: widget.layer(of: slot.id))
        if slot.text != nil {
            part.style = widget.textStyle(of: slot.id)
            part.setBox(part.style.box)
        }
        if slot.button != nil { part.look = widget.buttonLook(of: slot.id) }
        if slot.text == nil {
            part.line = widget.progressLook(of: slot.id)
            part.ruler = widget.rulerLook(of: slot.id)
            for text in widget.textsWithin(slot.id) { part.texts[text] = widget.textStyles[text] }
        }
        // Grown to the widget's edges, a picture is where they are.
        if widget.kind.spec.images.contains(slot.id), widget.imageLook(of: slot.id).fit != .own { return part }
        // One cell that is its one part: that part fills it and stays there.
        guard !widget.isFixed(slot.id) else { return part }
        let offset = widget.offset(of: slot.id)
        part.frame.origin.x += offset.x
        part.frame.origin.y += offset.y
        if slot.text == nil {
            part.scale = widget.scale(of: slot.id)
            part.frame.size.width *= part.scale.x
            part.frame.size.height *= part.scale.y
        }
        return part
    }

    /// A button's shape: a circle as large as its room, or as tall and wider; as much larger or smaller
    /// as its look says.
    static func shapeSize(_ look: ButtonLook, side: CGFloat, capsule ratio: CGFloat = capsuleRatio) -> CGSize {
        let height = side * look.size
        return CGSize(width: (look.shape == .capsule ? height * ratio : height).rounded(), height: height.rounded())
    }

    /// The shape of a button that is its one cell: never past it, onto the widgets round it — a capsule as wide
    /// as the cell, and lower.
    static func cellSize(_ look: ButtonLook, side: CGFloat) -> CGSize {
        var look = look
        look.size = min(look.size, 1)
        return shapeSize(look, side: look.shape == .capsule ? side / capsuleRatio : side)
    }

    /// A capsule's width to its height.
    static let capsuleRatio: CGFloat = 1.5

    /// A text's box grows from where its text stands: one at a row's end to the left.
    static func boxFrame(_ size: CGSize, slot frame: CGRect, text: TextSlot) -> CGRect {
        let x: CGFloat = switch text.alignment {
        case .leading, .justified: frame.minX
        case .center: frame.midX - size.width / 2
        case .trailing: frame.maxX - size.width
        }
        let y: CGFloat = switch text.vertical {
        case .top: frame.minY
        case .center: frame.midY - size.height / 2
        case .bottom: frame.maxY - size.height
        }
        return CGRect(origin: CGPoint(x: x, y: y), size: size)
    }

    /// The room of a text without a box: its slot; set larger, or on more lines, as much more as those take,
    /// from where the text stands — inside the widget.
    static func textRoom(_ frame: CGRect, _ text: TextSlot, _ style: TextStyle, in room: WidgetRoom) -> CGRect {
        guard !text.isExact, !text.sharesRoom else { return frame }
        let points = CGFloat(style.size ?? 0), lines = max(style.maxLines ?? 1, text.lines)
        // A little more across: at some sizes the system sets letters wider apart than at others, and a figure's own
        // room may be a little narrow for its widest reading at its full size.
        let wider = text.hasEvenDigits ? points / text.size * 1.1 : points > text.size ? points / text.size * 1.06 : 1
        // (A slot of two lines holds them a little under its size: set at it, they need more.)
        let isTaller = (lines > 1 || text.box != nil) && text.height(points, lines: lines) > frame.height
        guard wider > 1 || lines > text.lines || isTaller else { return frame }
        let size = max(points, text.size)
        // Lines alone, over what the text stands on: up to the widget's edge, smaller there, not down onto that.
        let isOver = style.size == nil && text.vertical == .bottom
        let tallest = isOver ? min(max(frame.maxY, text.height(min(size, 8), lines: lines)), room.height) : room.height
        var result = boxFrame(CGSize(width: max(min(frame.width * max(wider, 1), room.width), frame.width),
                                     height: max(min(text.height(size, lines: lines), tallest), frame.height)), slot: frame, text: text)
        // Across only to the side it is free on: on the other stands what the text is beside.
        switch text.alignment {
        case .leading, .justified:
            result.size.width = max(min(result.width, room.width - frame.minX), frame.width)
        case .trailing:
            result.size.width = max(min(result.width, frame.maxX), frame.width)
            result.origin.x = frame.maxX - result.width
        case .center:
            result.size.width = max(min(result.width, 2 * min(frame.midX, room.width - frame.midX)), frame.width)
            result.origin.x = frame.midX - result.width / 2
        }
        result.origin.y = max(min(result.minY, room.height - result.height), min(0, frame.minY))
        return result
    }

    /// The least room between a button and its widget's edge.
    static let edgeInset: CGFloat = 3

    /// `frame` moved in from an edge of the widget it reaches past; in the middle where it is larger.
    static func inside(_ frame: CGRect, room: WidgetRoom) -> CGRect {
        func axis(_ low: CGFloat, _ length: CGFloat, _ limit: CGFloat) -> CGFloat {
            let least = edgeInset - room.padding, most = limit + room.padding - edgeInset - length
            return least <= most ? min(max(low, least), most) : (limit - length) / 2
        }
        return CGRect(x: axis(frame.minX, frame.width, room.width), y: axis(frame.minY, frame.height, room.height),
                      width: frame.width, height: frame.height)
    }

    /// A picture in its own place, grown to the widget's edges it is by, or over all of it.
    static func pictureFrame(_ fit: ImageLook.Fit, slot: WidgetSlot, room: WidgetRoom) -> CGRect {
        let whole = CGRect(origin: CGPoint(x: -room.padding, y: -room.padding), size: room.outer)
        switch fit {
        case .own: return slot.frame
        case .edges:
            if let edges = slot.edges { return edges }
            let side = min(whole.width, whole.height)
            return CGRect(x: whole.minX, y: whole.midY - side / 2, width: side, height: side)
        case .fill:
            let side = max(whole.width, whole.height)
            return CGRect(x: whole.midX - side / 2, y: whole.midY - side / 2, width: side, height: side)
        }
    }

    /// The shapes added in Customize: each at its own size in the middle.
    static func figureSlots(_ widget: IslandWidget, _ room: WidgetRoom) -> [WidgetSlot] {
        widget.figures.map { figure in
            let size = figure.kind.size
            return .drawing(figure.id, CGRect(x: (room.width - size.width) / 2, y: (room.height - size.height) / 2, width: size.width, height: size.height))
        }
    }

    // MARK: Changing it

    /// `id` put at `frame` in `widget` (as Customize drags, sizes or types it): its offset, and its box
    /// or its scale. A widget placed at another size is taken along to this one first (`rebased`).
    /// `boxed`: a text gets a box though its own room is as large.
    static func set(_ id: ElementID, to frame: CGRect, boxed: Bool = false, in widget: inout IslandWidget, room: WidgetRoom,
                    layout: Layout = WidgetLayouts.layout) {
        widget = rebased(widget, in: room, layout: layout)
        guard let part = parts(of: widget, in: room, layout: layout).first(where: { $0.id == id }) else { return }
        let resized = abs(part.frame.width - frame.width) > 0.01 || abs(part.frame.height - frame.height) > 0.01
        if widget.kind.spec.images.contains(id) {
            // Moved or sized by hand: at its own size from then on.
            var look = widget.imageLook(of: id)
            look.fit = .own
            widget.setImageLook(look, of: id)
        }
        // A box only moved is as large as it was set: with this song it may be drawn larger (`SongTexts`).
        if part.slot.text != nil, !resized, widget.textStyle(of: id).box != nil {
            let offset = widget.offset(of: id)
            widget.setOffset(ElementOffset(x: offset.x + Double(frame.minX - part.frame.minX), y: offset.y + Double(frame.minY - part.frame.minY)), of: id)
            widget.noteArranged(in: room)
            return
        }
        // (One that has a box of its layout's is placed with it: where that is goes by the song.)
        let boxed = boxed || part.slot.text?.box != nil
        if part.slot.text != nil {
            if resized || boxed {
                var style = widget.textStyle(of: id)
                style.box = TextStyle.BoxSize(width: Double(max(frame.width, ElementResize.minimum)), height: Double(max(frame.height, ElementResize.minimum)),
                                              room: part.text?.box.map { Double($0) })
                widget.setTextStyle(style, of: id)
            }
        } else {
            let base = unmoved(part.slot, of: widget, in: room)
            if base.width > 0, base.height > 0 {
                let range = ElementScale.range
                func within(_ value: CGFloat) -> Double { min(max(Double(value), range.lowerBound), range.upperBound) }
                let scale = ElementScale(x: within(frame.width / base.width), y: within(frame.height / base.height))
                widget.scales[id] = abs(scale.x - 1) < 0.0005 && abs(scale.y - 1) < 0.0005 ? nil : scale
            }
        }
        // A text only moved, by as much as the room it is seen in (`trimmed`); in a box now, from where one stands.
        let base = part.slot.text != nil && !resized && !boxed
            ? part.frame.offsetBy(dx: -widget.offset(of: id).x, dy: -widget.offset(of: id).y)
            : unmoved(layout(widget, room)[id] ?? part.slot, of: widget, in: room)
        var offset = ElementOffset(x: Double(frame.minX - base.minX), y: Double(frame.minY - base.minY))
        if abs(offset.x) < 0.01 { offset.x = 0 }
        if abs(offset.y) < 0.01 { offset.y = 0 }
        widget.setOffset(offset, of: id)
        widget.noteArranged(in: room)
    }

    /// `widget` with its placed parts written down at this size, exactly where they are drawn at it: what was taken along
    /// from another size is from then on this size's own. How it was arranged there is kept for that size
    /// (`IslandWidget.arrangements`).
    static func rebased(_ widget: IslandWidget, in room: WidgetRoom, layout: Layout = WidgetLayouts.layout) -> IslandWidget {
        guard !widget.isLegacy else { return rebasedLegacy(widget, in: room) }
        var kept = widget
        if widget.arrangedSize != widget.frame.size { kept.keepArrangement() }
        let isArranged = isArranged(widget, for: room), drawn = drawn(widget, in: room, layout: layout)
        var result = drawn.widget
        // (What another size had no room for is not left out here.)
        if widget.arrangedSize != widget.frame.size { result.leftOut = [] }
        result.arrangements = kept.arrangements.filter { $0.size != widget.frame.size }
        result.noteArranged(in: room)
        guard !isArranged else { return result }
        let isApart = result.sharingTexts.contains(where: result.isSetApart), isSized = result.sharingTexts.contains { result.textStyles[$0]?.size != nil }
        result.offsets = [:]
        result.scales = [:]
        let own = isApart ? nil : layout(result, room)
        for part in drawn.parts {
            if part.text != nil { result.setTextStyle(part.style, of: part.id) }
            // (Two that share a room, one placed: where either starts goes by both having a box. So does one kept off
            // what was put beside it, and both where one has a size that was set elsewhere.)
            if result.sharingTexts.contains(part.id), part.style.box == nil, isApart || isSized || own?[part.id]?.frame.size != part.frame.size {
                var style = part.style
                style.box = TextStyle.BoxSize(width: Double(part.frame.width), height: Double(part.frame.height), room: part.text?.box.map { Double($0) })
                result.setTextStyle(style, of: part.id)
                result.held.insert(part.id)
            }
            // (As large and in the shape it is here: one that has no room for the size it was set to is standard.)
            if part.slot.button != nil { result.setButtonLook(part.look, of: part.id) }
            if part.text == nil {
                if result.progressLooks[part.id] != nil { result.setProgressLook(part.line, of: part.id) }
                if result.rulerLooks[part.id] != nil { result.setRulerLook(part.ruler, of: part.id) }
                for (text, style) in part.texts { result.setTextStyle(style, of: text) }
            }
        }
        let written = result.sharingTexts.isEmpty ? nil : layout(result, room)
        for part in drawn.parts {
            let base = unmoved(written?[part.id] ?? part.slot, of: result, in: room)
            if part.text == nil, base.width > 0, base.height > 0 {
                let scale = ElementScale(x: Double(part.frame.width / base.width), y: Double(part.frame.height / base.height))
                result.scales[part.id] = abs(scale.x - 1) < 0.0005 && abs(scale.y - 1) < 0.0005 ? nil : scale
            }
            var offset = ElementOffset(x: Double(part.frame.minX - base.minX), y: Double(part.frame.minY - base.minY))
            if abs(offset.x) < 0.0005 { offset.x = 0 }
            if abs(offset.y) < 0.0005 { offset.y = 0 }
            result.setOffset(offset, of: part.id)
        }
        result.held = result.held.filter { result.textStyles[$0]?.box != nil }
        result.noteArranged(in: room)
        return result
    }

    /// One of version 5: every part where it was drawn in that one's layouts, at the size it has now — and at the one it
    /// was arranged at, for when it has that again.
    private static func rebasedLegacy(_ widget: IslandWidget, in room: WidgetRoom) -> IslandWidget {
        var result = current(widget, in: room)
        if widget.hasPlacedParts, widget.effectiveDesignSize != widget.frame.size, let design = designRoom(of: widget, room: room) {
            result.arrangements = [current(widget.atDesignSize, in: design).arrangement]
        }
        return result
    }
}

nonisolated extension IslandWidget {
    /// The size its parts were placed at: the one set, or the kind's own.
    var effectiveDesignSize: GridSize { designSize ?? kind.defaultSize }

    /// It at that size.
    var atDesignSize: IslandWidget {
        var widget = self
        (widget.frame.width, widget.frame.height) = (effectiveDesignSize.width, effectiveDesignSize.height)
        return widget
    }

    /// One cell, where the widget is its one part — a control's button, the battery's ring, the
    /// clock's dial: that part fills it and stays there (`isFixed`), only styled.
    var isOneElement: Bool {
        frame.width == 1 && frame.height == 1 && (kind.control != nil || kind == .battery || kind == .analogClock)
    }

    /// The whole of its widget (`isOneElement`): not moved or sized, in Customize or as drawn. A shape added
    /// over it is.
    func isFixed(_ part: ElementID) -> Bool { isOneElement && figure(part) == nil }

    /// Customize placed or sized something on it, in points of one size.
    var hasPlacedParts: Bool {
        !offsets.isEmpty || !scales.isEmpty || textStyles.values.contains { $0.isPlaced }
            || progressLooks.values.contains { $0.isPlaced } || rulerLooks.values.contains { $0.unitOffset != .zero }
    }

    /// `part`, or something in it, moved, sized or set in points.
    func isPlaced(_ part: ElementID) -> Bool {
        offsets[part] != nil || scales[part] != nil || textStyles[part]?.isPlaced == true || progressLooks[part]?.isPlaced == true
            || rulerLooks[part].map { $0.unitOffset != .zero } == true || textsWithin(part).contains { textStyles[$0]?.isPlaced == true }
    }

    /// Its parts where the layout puts them, their looks (colours, type, buttons) kept: at a size laid
    /// out another way than the one they were placed at.
    var withoutPlacement: IslandWidget {
        var widget = self
        widget.held = []
        widget.offsets = [:]
        widget.scales = [:]
        // (A symbol sized in a button made larger or smaller by hand was sized for that.)
        for id in scales.keys where buttonLooks[id]?.material.hasShape == true {
            var look = buttonLook(of: id)
            look.iconScale = standardLook(of: id).iconScale
            widget.setButtonLook(look, of: id)
        }
        widget.textStyles = widget.textStyles.mapValues { style in
            var style = style
            // (Up and down it stood in that box.)
            if style.box != nil { style.verticalAlignment = nil }
            style.box = nil
            style.size = nil
            return style
        }
        widget.progressLooks = progressLooks.mapValues { look in
            var look = look
            look.barOffset = .zero
            look.elapsedOffset = .zero
            look.remainingOffset = .zero
            return look
        }
        widget.rulerLooks = rulerLooks.mapValues { look in
            var look = look
            look.unitOffset = .zero
            return look
        }
        return widget
    }
}

nonisolated extension TextStyle {
    /// Set in points: a box, or sizes of its own.
    var isPlaced: Bool { box != nil || size != nil || legacy != nil }

    /// Its box as much wider and taller, its letters by the lesser of the two.
    func scaled(x: CGFloat, y: CGFloat) -> TextStyle {
        let letters = Double(min(x, y))
        var style = self
        style.box = box.map { TextStyle.BoxSize(width: $0.width * Double(x), height: $0.height * Double(y)) }
        style.size = size.map { $0 * letters }
        style.legacy = legacy?.scaled(letters)
        return style
    }
}

nonisolated extension ProgressLook {
    /// A part of the line moved, in points.
    var isPlaced: Bool { barOffset != .zero || elapsedOffset != .zero || remainingOffset != .zero }
}

nonisolated extension ElementOffset {
    func scaled(x: Double, y: Double) -> ElementOffset { ElementOffset(x: self.x * x, y: self.y * y) }
}
