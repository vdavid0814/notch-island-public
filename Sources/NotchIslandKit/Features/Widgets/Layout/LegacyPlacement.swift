import SwiftUI
import Synchronization

/// Widgets customized before version 6, whose moves, sizes and boxes were counted from layouts this
/// version no longer has: each part is kept where it was.
///
/// Reading a board notes them (`adopt`); drawing one works out where its parts stood in the old layout
/// (`LegacyLayout`) and puts them there in today's (`current`), at the size it has now. Nothing of
/// it is written down until Customize changes the widget (`WidgetPlacement.rebased`): a board read, shown
/// and saved keeps what version 5 stored.
///
/// **What is kept.** A part is *placed* where it was moved, stretched or set in a box of its own. A widget
/// with a placed part was arranged by hand, and **every** part of it keeps its old place and size: those
/// never touched are what the others were lined up with, and one layout's parts among another's look like
/// neither. An element switched on that had no room then stays off. A colour, a typeface, a button's look
/// are looks: with nothing else set, the widget is laid out as today's are, in those looks.
nonisolated enum LegacyPlacement {
    /// A widget just read from a board of version 5 or before: its looks as today's say them, and noted
    /// where something on it was counted from the old layouts. Read again, it changes nothing more.
    static func adopt(_ widget: inout IslandWidget) {
        widget.textStyles = widget.textStyles.mapValues { style in
            var style = style
            guard style.box == nil else { return style }
            // Stored with every style, set or not: every text was cut at its end, and stood at its start.
            if style.overflow == .truncate, style.size == nil, style.maxLines == nil { style.overflow = nil }
            if style.alignment == .leading { style.alignment = nil }
            return style
        }.filter { $0.value != .plain }
        widget.isLegacy = widget.hasPlacedParts || !widget.buttonLooks.isEmpty
        guard widget.isLegacy else { return }
        // Its parts as version 5 drew them on its own, where today's are drawn another way.
        if widget.hasPlacedParts {
            let spec = widget.kind.spec
            for id in spec.standardTexts.keys where widget.textStyles[id] == nil { widget.textStyles[id] = .plain }
            for id in spec.standardLines.keys where widget.progressLooks[id] == nil { widget.progressLooks[id] = .plain }
            for id in spec.standardImages.keys where widget.imageLooks[id] == nil { widget.imageLooks[id] = .plain }
        }
        // As many rows and files as there were, and a symbol on the first clip, where none was set.
        switch widget.kind {
        case .clipboard:
            widget.config.count = widget.config.count ?? (widget.frame.height <= 1 ? 1 : 3)
            widget.config.symbolRows = widget.config.symbolRows ?? [1]
        case .appUsage where widget.hasPlacedParts: widget.config.count = widget.config.count ?? (widget.frame.height <= 2 ? 3 : 5)
        case .shelf where widget.hasPlacedParts: widget.config.count = min(max(widget.config.count ?? 3, 2), 4)
        default: break
        }
    }

    /// `widget`, placed in the old layouts, placed in today's in `room`: every part where it stood there.
    static func current(_ widget: IslandWidget, in room: WidgetRoom) -> IslandWidget {
        // Where a part is does not go by what has something to show now.
        var room = room
        (room.hidden, room.words, room.whole, room.song) = ([], [:], [:], nil)
        if let known = known.withLock({ $0[widget.id]?.first { $0.room == room && $0.widget == widget } }) { return known.result }
        let result = Conversion(adapted(widget, to: room), room).result
        known.withLock {
            // The island's and the ones Settings shows.
            $0[widget.id] = [Known(widget: widget, room: room, result: result)] + ($0[widget.id] ?? []).prefix(3)
        }
        return result
    }

    private struct Known {
        var widget: IslandWidget
        var room: WidgetRoom
        var result: IslandWidget
    }

    /// Asked at every drawing of a widget, worked out once.
    private static let known = Mutex<[WidgetID: [Known]]>([:])

    /// `widget` as version 5 took it to another size than its parts were placed at: laid out alike at both, its
    /// moves and boxes as much further and larger as it is, its letters by the lesser of the two; else as laid out.
    private static func adapted(_ widget: IslandWidget, to room: WidgetRoom) -> IslandWidget {
        let design = widget.effectiveDesignSize
        guard widget.hasPlacedParts, design != widget.frame.size, let before = WidgetPlacement.designRoom(of: widget, room: room) else { return widget }
        var designed = widget
        (designed.frame.width, designed.frame.height) = (design.width, design.height)
        let then = LegacyLayout.layout(designed, before), now = LegacyLayout.layout(widget, room)
        guard then.arrangement == now.arrangement else { return widget.withoutPlacement }
        let x = Double(widget.frame.width) / Double(design.width), y = Double(widget.frame.height) / Double(design.height)
        var titleX = x
        if let then = then.titleWidth, let now = now.titleWidth, then > 0 { titleX = Double(now / then) }
        let texts = Set(widget.kind.spec.texts)
        var result = widget
        for (id, offset) in widget.offsets { result.offsets[id] = offset.scaled(x: texts.contains(id) ? titleX : x, y: y) }
        result.textStyles = widget.textStyles.mapValues { $0.scaled(x: titleX, y: y) }
        result.progressLooks = widget.progressLooks.mapValues { look in
            var look = look
            for part in ProgressLook.Part.allCases { look.setOffset(look.offset(of: part).scaled(x: x, y: y), of: part) }
            return look
        }
        return result
    }
}

/// One widget taken over from the old layouts.
nonisolated private struct Conversion {
    private(set) var result: IslandWidget
    private let widget: IslandWidget
    private let room: WidgetRoom
    /// Its parts in version 5's layout.
    private let parts: [ElementID: LegacyPart]
    private var slots: [WidgetSlot] = []
    /// Where each part was put.
    private var places: [ElementID: CGRect] = [:]

    init(_ widget: IslandWidget, _ room: WidgetRoom) {
        self.widget = widget
        self.room = room
        let old = LegacyLayout.layout(widget, room)
        parts = Dictionary(old.parts.map { ($0.id, $0) }) { first, _ in first }
        // Drawn in a way there is no more: nothing that was placed means anything.
        result = parts.isEmpty ? widget.withoutPlacement : widget
        result.isLegacy = false
        // At this size from now on.
        (result.designSize, result.designPoints) = (widget.frame.size, room.outer)
        // Counted from the old layout: worked out anew below. A figure's never was.
        result.offsets = widget.offsets.filter { widget.figure($0.key) != nil }
        result.scales = widget.scales.filter { widget.figure($0.key) != nil }
        result.textStyles = result.textStyles.mapValues { style in
            var style = style
            style.modernize()
            style.box = nil
            return style
        }
        if parts.keys.contains(where: isPlaced) {
            // What is in its parts as it was drawn, and every part it had, those too that give way at this size today
            // (`NowPlayingLayout.keeps`, `ControlLayout.names`).
            if widget.kind.isDrawnAnotherWay { result.config.drawsAsBefore = true }
            slots = WidgetLayouts.layout(result, room).slots
            let missing = parts.keys.filter { id in !slots.contains { $0.id == id } }
            for id in missing { result.offsets[id] = .zero }
            slots = WidgetLayouts.layout(result, room).slots
            for id in missing where !slots.contains(where: { $0.id == id }) { result.offsets[id] = nil }
        } else {
            slots = WidgetLayouts.layout(result, room).slots
        }
        let isArranged = !widget.isOneElement && slots.contains { parts[$0.id] != nil && isPlaced($0.id) }
        // (One off, another may take its room.)
        while isArranged, switchOff(where: { old[$0] == nil }) { slots = WidgetLayouts.layout(result, room).slots }
        for slot in slots {
            guard let part = parts[slot.id] else { continue }
            if isArranged { keep(part, slot) } else { restyle(part, slot) }
        }
        if isArranged, widget.kind == .nowPlaying { settle() }
        if !isArranged { result.config.drawsAsBefore = nil }
        result.noteArranged(in: room)
    }

    /// Now Playing's places go by how large its buttons are set: each part where it is, counted from those there are now.
    private mutating func settle() {
        let drawn = slots.map { WidgetPlacement.place($0, of: result, in: room) }, there = WidgetLayouts.layout(result, room), places = places
        for part in drawn {
            guard let slot = there[part.id], let place = places[part.id] else { continue }
            guard part.text == nil else { move(slot, to: place); continue }
            stretch(slot, to: place)
            guard part.slot.button != nil else { continue }
            var look = result.buttonLook(of: part.id)
            look.iconScale *= Double(part.unit / max(WidgetPlacement.place(slot, of: result, in: room).unit, 1))
            result.setButtonLook(tidy(look), of: part.id)
        }
    }

    /// Moved, stretched, in a box of its own, or something in it moved.
    private func isPlaced(_ id: ElementID) -> Bool {
        widget.offsets[id] != nil || widget.scales[id] != nil || widget.textStyles[id]?.box != nil
            || widget.progressLook(of: id).isPlaced || widget.rulerLook(of: id).unitOffset != .zero
    }

    /// Elements none of whose parts were drawn, off at this size (`IslandWidget.leftOut`). Whether there were any.
    private mutating func switchOff(where isMissing: (ElementID) -> Bool) -> Bool {
        let shown = Set(slots.filter { !isMissing($0.id) }.compactMap { widget.switchElement(for: $0.id) })
        let missing = Set(slots.filter { isMissing($0.id) }.compactMap { widget.switchElement(for: $0.id) }).subtracting(shown)
        result.options.subtract(missing)
        result.leftOut.formUnion(missing)
        return !missing.isEmpty
    }

    // MARK: Where a part was

    /// `part`'s room, and what is in it, stretched and moved with the ring it was in.
    private func unfolded(_ part: LegacyPart) -> LegacyPart {
        guard let ring = part.ring.flatMap({ parts[$0] }) else { return part }
        let scale = widget.scale(of: ring.id), offset = widget.offset(of: ring.id), size = (scale.x * scale.y).squareRoot()
        var part = part
        part.frame = scale.stretched(part.frame, in: ring.frame).offsetBy(dx: offset.x, dy: offset.y)
        switch part.content {
        case .text(var text):
            text.size *= size
            part.content = .text(text)
        case .button(var button):
            button.points *= size
            button.icon *= size
            part.content = .button(button)
        default: break
        }
        return part
    }

    /// Where a drawing was, stretched and moved; `reach` past its room on every side.
    private func oldFrame(_ part: LegacyPart, reach: CGFloat = 0) -> CGRect {
        let offset = widget.offset(of: part.id)
        return widget.scale(of: part.id).stretched(part.frame.insetBy(dx: -reach, dy: -reach), in: part.frame).offsetBy(dx: offset.x, dy: offset.y)
    }

    /// A text's box: from where the text itself started, its top the line's.
    private func textRoom(_ part: LegacyPart, _ text: LegacyText) -> CGRect {
        let offset = widget.offset(of: part.id)
        guard let box = widget.textStyle(of: part.id).box else {
            // Room for the widest it comes to read, to the side it grew to.
            let widest = text.widest.map { LegacyType.width($0, size: text.size, weight: text.weight, hasEvenDigits: true).rounded(.up) } ?? 0
            let more = max(widest - part.frame.width, 0), before = text.alignment == .center ? more / 2 : text.alignment == .trailing ? more : 0
            return CGRect(x: part.frame.minX - before + offset.x, y: part.frame.minY + offset.y, width: part.frame.width + more, height: part.frame.height)
        }
        var x = part.frame.minX
        let width = LegacyType.width(text.readings[0], size: text.size, weight: text.weight, hasEvenDigits: true)
        switch text.alignment {
        case .leading, .justified: break
        case .center: x = part.frame.midX - width / 2
        case .trailing: x = part.frame.maxX - (text.hangsFromTrailing ? CGFloat(box.width) : width)
        }
        return CGRect(x: x + offset.x, y: part.frame.minY + offset.y, width: box.width, height: box.height)
    }

    // MARK: Putting it there

    /// `part` in `slot`, drawn where and as large as it was.
    private mutating func keep(_ part: LegacyPart, _ slot: WidgetSlot) {
        let id = slot.id, part = unfolded(part)
        for (text, points) in part.texts { setSize(points, of: text) }
        switch (part.content, slot.content) {
        case (.text(let text), .text(let own)):
            var box = LegacyBox(widget.textStyle(of: id), text, in: textRoom(part, text))
            if box.style.alignment == own.alignment { box.style.alignment = nil }
            result.setTextStyle(box.style, of: id)
            move(slot, to: box.frame)
        case (.button(let button), .button) where id == .face:
            keepDial(button, part, slot)
        case (.button, .button(let own)) where own.keepsFrame:
            // A ring: its line's middle was on its room's edge.
            stretch(slot, to: oldFrame(part, reach: LegacyLayout.ringLine(part.frame.width) / 2))
            restyle(part, slot)
        case (.button(let button), .button(let own)):
            keep(button, part, slot, own)
        case (.drawing(let reach), .drawing):
            // Grown to the widget's edges, a picture is where they are.
            guard widget.imageLook(of: id).fit == .own else { return }
            stretch(slot, to: oldFrame(part, reach: reach))
        case (.line, .drawing):
            keepLine(oldFrame(part), slot)
            // (Alone on a row a level's line is as thick as its room now.)
            let isThick = widget.kind.level != nil && room.isRow && LevelLayout.isThick(result, room)
            if isThick { stretch(slot, to: oldFrame(part)) }
            thicken(slot, by: isThick ? Double(LevelLayout.lineHeight / max(part.frame.height, 1)) : widget.scale(of: id).y)
        case (.graph, .drawing): keepGraph(oldFrame(part), slot)
        case (.days(let rows), .drawing): keepDays(oldFrame(part), rows: CGFloat(rows), slot)
        case (.load, .drawing):
            keepLine(oldFrame(part), slot)
            keepBar(slot)
        case (.scrubber, .drawing):
            keepScrubber(oldFrame(part), scale: widget.scale(of: id), slot)
        case (.ruler(let pointer), .drawing):
            // Its marks as tall as they were, over the pointer a ruler that tall has now (`TimerWidget`).
            let ruler = oldFrame(part), stretched = widget.scale(of: id).y, marks = (part.frame.height - pointer) * stretched
            // The figures over them were stretched along; now they keep their size, just over the marks.
            let lower = slot.frame.height >= 44 ? (Tick.labelHeight + Tick.labelGap) * (stretched - 1) : 0
            let height = marks - lower + 11.5 >= 40 ? marks - lower + 11.5 : min(marks - lower + 7, 39.5)
            stretch(slot, to: CGRect(x: ruler.minX, y: ruler.minY + lower, width: ruler.width, height: height))
        default:
            restyle(part, slot)
        }
    }

    /// A line in the middle of its room, as thick as it was stretched.
    private mutating func keepLine(_ frame: CGRect, _ slot: WidgetSlot) {
        let height = slot.frame.height * widget.scale(of: slot.id).y
        stretch(slot, to: CGRect(x: frame.minX, y: frame.midY - height / 2, width: frame.width, height: height))
    }

    /// A graph's lines and the key under them where they were: today the key is taller, a button at its end, and the
    /// highest line half its caption's height under the top.
    private mutating func keepGraph(_ frame: CGRect, _ slot: WidgetSlot) {
        guard frame.height >= 56, let size = result.textStyle(of: slot.id == .tempGraph ? .tempGraphText : .statsGraphText).size else {
            return stretch(slot, to: frame)
        }
        let caption = (CGFloat(size) * 1.25).rounded(.up), band = LayoutKit.band(CGFloat(size))
        let over = (slot.id == .tempGraph ? caption + 2 : caption / 2) - band / 2, under = (GraphRows.capsule(band) - caption) / 2
        stretch(slot, to: CGRect(x: frame.minX, y: frame.minY + over, width: frame.width, height: frame.height - over + under))
    }

    /// A month's days: each in the middle of a cell then; now what stands at the sides — the numbers, or the
    /// backgrounds behind them — reaches to the frame's (`MonthGridView`).
    private mutating func keepDays(_ frame: CGRect, rows: CGFloat, _ slot: WidgetSlot) {
        let size = CGFloat(result.textStyle(of: .monthDays).size ?? 10), look = widget.dayGridLook(of: slot.id)
        let cell = CGSize(width: frame.width / 7, height: frame.height / rows), cap = size * LayoutKit.capHeight
        var edge = CGSize(width: LegacyType.width("28", size: size, weight: .medium), height: 0), top = cap * MonthCalendarLayout.weekdayShare
        edge.height = max(cap, size * 1.68 - (look.grid.isShown ? 6 : 8))
        if look.day.isShown {
            let mark = min(cell.width, cell.height) - 1
            edge = CGSize(width: mark, height: mark)
        }
        if !widget.shows(.monthWeekdays) { top = edge.height }
        stretch(slot, to: CGRect(x: frame.minX + (cell.width - edge.width) / 2, y: frame.minY + (cell.height - top) / 2,
                                 width: frame.width - cell.width + edge.width, height: frame.height - cell.height + (top + edge.height) / 2))
    }

    /// The clock's dial: alone as large as it was; on a shape, that shape's width.
    private mutating func keepDial(_ button: LegacyButton, _ part: LegacyPart, _ slot: WidgetSlot) {
        let id = slot.id
        restyle(part, slot)
        var look = result.buttonLook(of: id)
        guard look.material.hasShape else { return stretch(slot, to: oldFrame(part)) }
        let old = button.drawn(widget.buttonLooks[id], in: part.frame, scale: widget.scale(of: id), offset: widget.offset(of: id), widget: room).frame
        let side = old.width
        stretch(slot, to: CGRect(x: old.midX - side / 2, y: old.midY - side / 2, width: side, height: side))
        look.size = 1
        result.setButtonLook(look, of: id)
    }

    /// A load's bar as thick as it was: 6 points, whatever the type beside it.
    private mutating func keepBar(_ slot: WidgetSlot) {
        let scale = result.scale(of: slot.id), bar = SystemStatsLayout.texts(result, room).bar * min(scale.x, scale.y)
        thicken(slot, by: 6 * widget.scale(of: slot.id).y / Double(max(bar, 1)))
    }

    /// The line in `slot`, drawn as thick whatever its frame, as much thicker.
    private mutating func thicken(_ slot: WidgetSlot, by factor: Double) {
        var look = result.progressLook(of: slot.id)
        look.barThickness *= factor
        look.sanitize()
        result.setProgressLook(look, of: slot.id)
    }

    /// `points`, where Customize set no size.
    private mutating func setSize(_ points: CGFloat, of text: ElementID) {
        var style = result.textStyle(of: text)
        style.size = style.size ?? (Double(points) * 100).rounded() / 100
        result.setTextStyle(style, of: text)
    }

    /// The playback line where it was, and its times: smaller then, and further under it.
    private mutating func keepScrubber(_ frame: CGRect, scale: ElementScale, _ slot: WidgetSlot) {
        // The line's middle and the figures' top under the frame's, then and now (`PlaybackScrubber`).
        let places = ScrubberPlaces(height: slot.frame.height)
        let line = (old: 7 * scale.y, now: places.line), times = (old: 20.95 * scale.y, now: places.times), points = 10 * min(scale.x, scale.y)
        let top = frame.minY + line.old - line.now, lower = Double(line.now - line.old + times.old - times.now)
        stretch(slot, to: CGRect(x: frame.minX, y: top, width: frame.width, height: slot.frame.height))
        var look = result.progressLook(of: slot.id)
        for part in [ProgressLook.Part.elapsed, .remaining] {
            let offset = look.offset(of: part)
            look.setOffset(ElementOffset(x: offset.x, y: ((offset.y + lower) * 100).rounded() / 100), of: part)
            part.textID(in: slot.id).map { setSize(points, of: $0) }
        }
        result.setProgressLook(look, of: slot.id)
        thicken(slot, by: scale.y)
    }

    /// A button where it was: in a look of its own as large as that drew it, else as today draws one.
    private mutating func keep(_ button: LegacyButton, _ part: LegacyPart, _ slot: WidgetSlot, _ own: ButtonSlot) {
        let id = slot.id
        let old = button.drawn(widget.buttonLooks[id], in: part.frame, scale: widget.scale(of: id), offset: widget.offset(of: id), widget: room)
        if widget.buttonLooks[id] != nil {
            restyle(part, slot)
            stretch(slot, to: old.frame)
            // As large as before on the button as it is now.
            fitIcon(of: slot, own, button, to: old.icon)
            return
        }
        // Never styled: as today draws it, a circle where it was on one (a symbol alone was as large as
        // one's 1.35 share), its symbol as large where it is still alone.
        var target = old.frame
        if result.standardLook(of: id).material.hasShape {
            let side = button.circle.map { _ in min(old.frame.width, old.frame.height) } ?? button.points * 1.35
            target = CGRect(x: old.frame.midX - side / 2, y: old.frame.midY - side / 2, width: side, height: side)
            // A capsule had no room beside the others.
            if result.standardLook(of: id).shape == .capsule { result.buttonLooks[id] = .glass }
        } else {
            let symbol = own.icon(button.symbol, hasShape: false, unit: min(slot.frame.width, slot.frame.height))
            let scale = old.icon / max(symbol, 1), size = CGSize(width: slot.frame.width * scale, height: slot.frame.height * scale)
            target = CGRect(x: old.frame.midX - size.width / 2, y: old.frame.midY - size.height / 2, width: size.width, height: size.height)
        }
        stretch(slot, to: target)
    }

    /// A look set on a button, as large as it was, in today's terms: a shape is a share of the button's own
    /// circle now, its symbol one of that.
    private mutating func restyle(_ part: LegacyPart, _ slot: WidgetSlot) {
        guard case .button(let button) = part.content, case .button(let own) = slot.content, var look = widget.buttonLooks[slot.id] else { return }
        if own.keepsFrame, slot.id != .face { return restyleInside(button, look, part, slot) }
        let old = button.drawn(look, in: part.frame, scale: .one, offset: .zero, widget: room), hasShape = look.material.hasShape
        if own.keepsFrame {
            // The clock's dial, on its shape a share of that.
            if hasShape { look.iconScale = Double(old.icon / max(old.frame.height, 1)) }
            result.setButtonLook(tidy(look), of: slot.id)
        } else {
            if hasShape { look.size = Double(old.frame.height / max(own.shapeSide ?? min(slot.frame.width, slot.frame.height), 1)) }
            result.setButtonLook(tidy(look), of: slot.id)
            fitIcon(of: slot, own, button, to: old.icon)
        }
    }

    /// The button inside a ring, as large as it was, in the ring as that is drawn now (`BatteryRing`).
    private mutating func restyleInside(_ button: LegacyButton, _ look: ButtonLook, _ part: LegacyPart, _ slot: WidgetSlot) {
        let old = button.drawn(look, in: part.frame, scale: widget.scale(of: slot.id), offset: .zero, widget: room)
        let drawn = WidgetPlacement.place(slot, of: result, in: room).frame, ring = min(drawn.width, drawn.height)
        let line = BatteryLayout.ringLine(ring), hasShape = look.material.hasShape
        let symbol = BatteryLayout.inside(CGRect(x: 0, y: 0, width: ring, height: ring), showsPercentage: result.shows(.percentage),
                                          showsTime: BatteryLayout.arrangement(result, room) == .inRing).symbol.width
        let inside = max(ring - 2 * line - 4, 1), size = min(old.frame.height / inside, 1)
        let inner = ButtonSlot(symbolShare: 0.72, shapedShare: symbol * 0.72 / max(inside * size, 1))
        var look = look
        if hasShape { look.size = Double(size) }
        look.iconScale = Double(old.icon / max(inner.icon(button.symbol, hasShape: hasShape, unit: hasShape ? inside * size : symbol), 1))
        result.setButtonLook(tidy(look), of: slot.id)
    }

    /// Its symbol `points` large on the button as `result` draws it.
    private mutating func fitIcon(of slot: WidgetSlot, _ own: ButtonSlot, _ button: LegacyButton, to points: CGFloat) {
        var look = result.buttonLook(of: slot.id)
        let unit = WidgetPlacement.place(slot, of: result, in: room).unit
        look.iconScale = Double(points / max(own.icon(button.symbol, hasShape: look.material.hasShape, unit: unit), 1))
        result.setButtonLook(tidy(look), of: slot.id)
    }

    /// Within what Customize offers, to a thousandth.
    private func tidy(_ look: ButtonLook) -> ButtonLook {
        var look = look
        look.sanitize()
        look.size = (look.size * 1000).rounded() / 1000
        look.iconScale = (look.iconScale * 1000).rounded() / 1000
        return look
    }

    /// `slot`'s part as large as `frame`, there.
    private mutating func stretch(_ slot: WidgetSlot, to frame: CGRect) {
        let own = WidgetPlacement.unmoved(slot, of: result, in: room)
        guard own.width > 0, own.height > 0 else { return }
        func within(_ value: CGFloat) -> Double {
            let value = min(max(Double(value), ElementScale.range.lowerBound), ElementScale.range.upperBound)
            return abs(value - 1) < 0.005 ? 1 : value
        }
        let scale = ElementScale(x: within(frame.width / own.width), y: within(frame.height / own.height))
        result.scales[slot.id] = scale == .one ? nil : scale
        move(slot, to: frame)
    }

    private mutating func move(_ slot: WidgetSlot, to frame: CGRect) {
        places[slot.id] = frame
        // (Its slot as it is now: a text's can be another once it is in its box.)
        let own = WidgetPlacement.unmoved(WidgetLayouts.layout(result, room)[slot.id] ?? slot, of: result, in: room)
        func tidy(_ value: CGFloat) -> Double { abs(value) < 0.05 ? 0 : (Double(value) * 100).rounded() / 100 }
        result.setOffset(ElementOffset(x: tidy(frame.minX - own.minX), y: tidy(frame.minY - own.minY)), of: slot.id)
    }
}
