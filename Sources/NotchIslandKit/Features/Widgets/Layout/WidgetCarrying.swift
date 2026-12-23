import SwiftUI

/// What Customize placed at one size, taken along to another.
///
/// A part keeps what was done to it *to its own place in the layout*: moved three points down it is three points down
/// there, a box over the whole of its room is over the whole of it, a button half as large again is that. Texts go by the
/// side their letters stand at, buttons by their middle, a line by both its ends. So what stood in one line still does.
///
/// Then the whole is looked at: where a part comes over another, or out of the widget, as it did neither as it was made
/// nor as the layout has it, everything goes part of the way back to the layout's own places, together — all of the way
/// where nothing else will do. An arrangement is never half taken apart.
///
/// The same goes for texts that share a room (`SharedTexts`) once something else on their widget is switched on or off or a
/// button made larger: their boxes stay as far from the edges of the rooms they have now (`init(refitting:)`), and off
/// what is there. Everything else is where it was put.
nonisolated struct WidgetCarrying {
    /// The widget as it is in `room`, and the two rooms.
    let widget: IslandWidget
    let design: WidgetRoom
    let room: WidgetRoom
    /// The layout there and here.
    private let before: [ElementID: WidgetSlot]
    private let slots: [WidgetSlot]
    /// Every part as it was made, and as the layout has it here.
    private let made: [ElementID: PlacedPart]
    private let own: [PlacedPart]
    /// How much narrower and lower the room is than the one it was made in: as much nearer a part is to its place. (In a
    /// larger one it is as far from it as it was.)
    private let less: CGSize
    /// The same widget in the same room: only its texts go anywhere.
    private let isRefit: Bool

    /// nil: the two sizes are laid out another way, and what was placed there means nothing here.
    init?(_ widget: IslandWidget, from design: WidgetRoom, to room: WidgetRoom, layout: WidgetPlacement.Layout) {
        let designed = widget.atDesignSize
        let before = layout(designed, design), after = layout(widget, room)
        guard before.arrangement == after.arrangement, !widget.isOneElement else { return nil }
        // Nothing says where a part stands that was not there as the others were placed. (A list's rows do; and on an island
        // of another size it is the same widget still.)
        let there = Set(before.slots.map(\.id)), isSameSize = designed.frame.size == widget.frame.size
        guard isSameSize || after.slots.allSatisfy({ there.contains($0.id) || $0.id.clipRow != nil }) else { return nil }
        self.widget = widget
        self.design = design
        self.room = room
        isRefit = false
        self.before = Dictionary(before.slots.map { ($0.id, $0) }) { first, _ in first }
        made = Dictionary(before.slots.map { ($0.id, WidgetPlacement.place($0, of: designed, in: design)) }) { first, _ in first }
        // On an island a little larger or smaller it is as it was set, whatever that is over.
        let bare = widget.withoutPlacement
        func slots(_ looks: IslandWidget) -> [WidgetSlot] {
            let there = widget.enlarged(as: looks)
            return there == widget ? after.slots : layout(there, room).slots
        }
        let settled = isSameSize ? (widget: bare, parts: []) : Self.settled(bare, in: room, slots: slots)
        let known = Dictionary(settled.parts.map { ($0.id, $0) }) { first, _ in first }, slots = slots(settled.widget)
        self.slots = slots
        own = slots.map { slot in
            var part = known[slot.id] ?? WidgetPlacement.place(slot, of: settled.widget, in: room)
            part.slot = slot
            return part
        }
        less = CGSize(width: min(room.width / max(design.width, 1), 1), height: min(room.height / max(design.height, 1), 1))
    }

    /// `widget` at the size it was arranged at, something else on it since (`IslandWidget.isRelooked`).
    init(refitting widget: IslandWidget, in room: WidgetRoom, layout: WidgetPlacement.Layout) {
        var then = widget, bare = widget
        if let look = widget.arrangedLook { then.look = look }
        // (In the rooms they have with a place of their own, whatever that is.)
        for id in widget.sharingTexts {
            var style = bare.textStyle(of: id)
            style.box = TextStyle.BoxSize(width: 1, height: 1)
            bare.offsets[id] = nil
            bare.setTextStyle(style, of: id)
        }
        let before = layout(then, room).slots
        (self.widget, design, self.room, isRefit, less) = (widget, room, room, true, CGSize(width: 1, height: 1))
        self.before = Dictionary(before.map { ($0.id, $0) }) { first, _ in first }
        made = Dictionary(before.map { ($0.id, WidgetPlacement.place($0, of: then, in: room)) }) { first, _ in first }
        slots = layout(bare, room).slots
        own = slots.map { slot in
            var part = WidgetPlacement.place(slot, of: slot.text == nil ? widget : bare, in: room)
            if slot.text != nil { (part.style.box, part.frame) = (nil, slot.frame) }
            return part
        }
    }

    /// Every part, with nothing taken along the layout's own way where nothing else will do.
    var placed: [PlacedPart] { parts ?? apart(own) }

    /// Every part here; nil: only the layout's own places are any good.
    var parts: [PlacedPart]? {
        guard widget.hasPlacedParts else { return own }
        let taken = zip(slots, own).map { carried($0, own: $1) }
        for share: CGFloat in [1, 0.75, 0.5, 0.25] {
            let parts = apart(zip(own, taken).map { between($0, $1, share) })
            if isSound(parts) { return parts }
        }
        return nil
    }

    /// It is on an island of another scale, or something else on it changed: the size in cells is the one it was arranged at.
    private var isAlike: Bool { widget.frame.size == widget.effectiveDesignSize }

    // MARK: One part

    private func carried(_ slot: WidgetSlot, own: PlacedPart) -> PlacedPart {
        // (One the editor gave its box is no one's setting: here it has the layout's.)
        if isRefit { return slot.text == nil ? own : refitted(slot, own) }
        guard widget.isPlaced(slot.id), !widget.held.contains(slot.id), let from = before[slot.id], let was = made[slot.id] else { return own }
        // Grown to the widget's edges, a picture is where they are.
        if widget.kind.spec.images.contains(slot.id), widget.imageLook(of: slot.id).fit != .own { return own }
        var part = switch slot.content {
        case .text(let text): carried(text, slot, from, was, own)
        case .button: carriedButton(slot, from, was, own)
        case .drawing: carriedDrawing(slot, from, was, own)
        }
        // Moved somewhere else altogether: as far from the widget's nearer edges as it was.
        if isAway(was, from: from) {
            part.frame.origin = CGPoint(x: Self.fromEdge(was.frame.minX, was.frame.width, design.width, to: room.width, part.frame.width),
                                        y: Self.fromEdge(was.frame.minY, was.frame.height, design.height, to: room.height, part.frame.height))
        }
        part.frame = within(part.frame, was: was.frame)
        return part
    }

    private func carried(_ text: TextSlot, _ slot: WidgetSlot, _ from: WidgetSlot, _ was: PlacedPart, _ own: PlacedPart) -> PlacedPart {
        guard let then = from.text else { return own }
        var part = own
        part.style = was.style
        // Its own size goes with the widget's, once that sets it another one: sizes go by half points, and one set by
        // hand stays as set on an island a hair larger. (Two that share a room, one of them set, as much larger as each other.)
        func larger(_ text: TextSlot?, _ then: TextSlot?) -> CGFloat {
            guard let text, let then, then.size > 0, abs(text.size - then.size) > 0.5 else { return 1 }
            return text.size / then.size
        }
        let pair = widget.sharingTexts, isPair = pair.contains(slot.id) && pair.contains { widget.textStyles[$0]?.size != nil }
        let type = isPair ? pair.map { id in larger(slots.first { $0.id == id }?.text, before[id]?.text) }.max() ?? 1 : larger(text, then)
        part.style.size = was.style.size.map { max($0 * Double(type), min($0, Double(TextFit.leastSet))) }
        // (The artist's no larger than the title's, where they were not as it was set.)
        if let limit = text.limit, let size = part.style.size, !isLarger(slot.id, than: pair.first) { part.style.size = min(size, Double(limit)) }
        let old = from.frame, new = slot.frame, frame = was.frame
        guard let box = was.style.box else {
            // Its room here, as far from its place.
            let base = WidgetPlacement.unmoved(from, of: widget.atDesignSize, in: design)
            part.frame = WidgetPlacement.textRoom(new, text, part.style, in: room)
                .offsetBy(dx: (frame.minX - base.minX) * less.width, dy: (frame.minY - base.minY) * less.height)
            return part
        }
        var lead = (frame.minX - old.minX) * less.width, trail = (old.maxX - frame.maxX) * less.width
        // Letters that stand at another side here than there: as far from that as they were from the other.
        let alignment = was.style.alignment ?? text.alignment, side = was.style.alignment ?? then.alignment
        var aside = (frame.midX - old.midX) * less.width
        if side != alignment {
            aside = side == .center ? aside : side == .trailing ? -trail : lead
            (lead, trail) = (max(aside, 0), max(-aside, 0))
        }
        var size = CGSize(width: box.width, height: box.height)
        size.width *= type
        size.height *= type
        if frame.width >= old.width * 0.8 {
            // As wide as its room: as wide as that is here. Letters that fill it by themselves grow with it, though not
            // out of all proportion to what is round them.
            size.width = part.style.size == nil ? min(new.width - lead - trail, size.width * 1.35) : new.width - lead - trail
        }
        // One it still holds is not made narrower than it was.
        size.width = max(size.width, min(box.width, new.width))
        // Nor wider than its room, where it ended in it: pushed back from the widget's edge, it would stand off its side.
        let most: CGFloat = switch alignment {
        case .leading, .justified: new.width - lead - min(trail, 0)
        case .center: new.width - min(lead, 0) - min(trail, 0) - (side == .center ? 1 : 2) * abs(aside)
        case .trailing: new.width - trail - min(lead, 0)
        }
        size.width = max(min(size.width, most), ElementResize.minimum)
        size.height = max(size.height, ElementResize.minimum)
        let x: CGFloat = switch alignment {
        case .leading, .justified: new.minX + lead
        case .center: new.midX + aside - size.width / 2
        case .trailing: new.maxX - trail - size.width
        }
        let y: CGFloat = switch text.vertical {
        case .top: new.minY + (frame.minY - old.minY) * less.height
        case .center: new.midY + (frame.midY - old.midY) * less.height - size.height / 2
        case .bottom: new.maxY + (frame.maxY - old.maxY) * less.height - size.height
        }
        part.setBox(isAlike ? box.sized(size, letters: box.letters.map { $0 * Double(size.height) / box.height }, words: box.words) : box.sized(size))
        part.frame = CGRect(origin: CGPoint(x: x, y: y), size: size)
        return part
    }

    /// The text `id` was set larger than `other`.
    private func isLarger(_ id: ElementID, than other: ElementID?) -> Bool {
        func size(_ id: ElementID) -> CGFloat { made[id]?.style.size.map { CGFloat($0) } ?? before[id]?.text?.size ?? 0 }
        return other.map { size(id) > size($0) } == true
    }

    /// A text of the same widget. Across, each edge of its box is as far from the one of its room as it was; a box a good deal
    /// narrower than that is as wide as it was, by the side its letters stand at. Up and down the two texts have as much of their
    /// room, each to the other, as they had.
    private func refitted(_ slot: WidgetSlot, _ own: PlacedPart) -> PlacedPart {
        guard let text = slot.text, let from = before[slot.id], let was = made[slot.id], let box = was.style.box else { return own }
        var part = own
        // (Nothing else moved, and nothing is there that was not: as it was. So is one put somewhere else altogether.)
        guard !isStill, !isAway(was, from: from) else {
            (part.frame, part.style) = (was.frame, was.style)
            part.setBox(box)
            return part
        }
        var old = from.frame, new = slot.frame, left = was.frame.minX + new.minX - old.minX, right = was.frame.maxX + new.maxX - old.maxX
        if was.frame.width < old.width * 0.8 {
            let side: CGFloat = switch was.style.alignment ?? text.alignment { case .leading, .justified: 0; case .center: 0.5; case .trailing: 1 }
            left = was.frame.minX + (new.minX - old.minX) * (1 - side) + (new.maxX - old.maxX) * side
            right = left + was.frame.width
        }
        let pair = widget.sharingTexts, others = slots.filter { $0.id != slot.id && pair.contains($0.id) }
        if let other = others.first, let then = before[other.id] { (old, new) = (old.union(then.frame), new.union(other.frame)) }
        func there(_ y: CGFloat) -> CGFloat {
            let there = new.minY + (y - old.minY) * new.height / max(old.height, 1)
            // (In its room it stays there.)
            return (y >= old.minY - 0.5 && y <= old.maxY + 0.5 ? min(max(there, new.minY), new.maxY) : there).rounded()
        }
        let top = there(was.frame.minY), bottom = max(there(was.frame.maxY), top + 1)
        part.frame = CGRect(x: left, y: top, width: max(right - left, 1), height: bottom - top)
        part.style = was.style
        part.setBox(box.sized(part.frame.size, letters: box.letters))
        return part
    }

    /// Everything that is there was, and what is no text just where it is.
    private var isStill: Bool {
        slots.allSatisfy { slot in before[slot.id].map { slot.text != nil || $0.frame == slot.frame } == true } && before.values.allSatisfy { was in was.text != nil || slots.contains { $0.id == was.id } }
    }

    private func carriedButton(_ slot: WidgetSlot, _ from: WidgetSlot, _ was: PlacedPart, _ own: PlacedPart) -> PlacedPart {
        let base = WidgetPlacement.unmoved(from, of: widget.atDesignSize, in: design), there = own.frame, frame = was.frame
        guard base.width > 0, base.height > 0 else { return own }
        var part = own
        // (Its symbol was sized for the button as large as that.)
        (part.scale, part.look.iconScale) = (was.scale, was.look.iconScale)
        var size = CGSize(width: there.width * frame.width / base.width, height: there.height * frame.height / base.height)
        // Never wider or taller than the widget, where it was not.
        let most = CGSize(width: max(room.outer.width - 2 * WidgetPlacement.edgeInset, there.width), height: max(room.outer.height - 2 * WidgetPlacement.edgeInset, there.height))
        let shrunk = min(most.width / max(size.width, 1), most.height / max(size.height, 1), 1)
        if shrunk < 1, frame.width <= design.outer.width, frame.height <= design.outer.height {
            size = CGSize(width: size.width * shrunk, height: size.height * shrunk)
            part.scale = ElementScale(x: was.scale.x * Double(shrunk), y: was.scale.y * Double(shrunk))
        }
        part.frame = CGRect(x: there.midX + (frame.midX - base.midX) * less.width - size.width / 2,
                            y: there.midY + (frame.midY - base.midY) * less.height - size.height / 2, width: size.width, height: size.height)
        return part
    }

    private func carriedDrawing(_ slot: WidgetSlot, _ from: WidgetSlot, _ was: PlacedPart, _ own: PlacedPart) -> PlacedPart {
        let old = from.frame, new = slot.frame, frame = was.frame
        guard old.width > 0, old.height > 0 else { return own }
        var part = own
        part.scale = was.scale
        let middle = CGPoint(x: new.midX + (frame.midX - old.midX) * less.width, y: new.midY + (frame.midY - old.midY) * less.height)
        if abs(old.width - old.height) < 1, abs(frame.width - frame.height) < 1 {
            // What is as wide as tall stays so: a cover, a ring.
            let side = min(new.width, new.height) * frame.width / old.width
            part.frame = CGRect(x: middle.x - side / 2, y: middle.y - side / 2, width: side, height: side)
        } else {
            let left = new.minX + (frame.minX - old.minX) * less.width, right = new.maxX + (frame.maxX - old.maxX) * less.width
            let height = new.height * frame.height / old.height
            part.frame = CGRect(x: left, y: middle.y - height / 2, width: max(right - left, ElementResize.minimum), height: height)
        }
        part.line.barOffset = was.line.barOffset.scaled(x: less.width, y: less.height)
        part.line.elapsedOffset = was.line.elapsedOffset.scaled(x: less.width, y: less.height)
        part.line.remainingOffset = was.line.remainingOffset.scaled(x: less.width, y: less.height)
        part.ruler.unitOffset = was.ruler.unitOffset.scaled(x: less.width, y: less.height)
        let down = min(new.height / old.height, 1)
        part.texts = was.texts.mapValues { style in
            // A time under a line is as large as it was though the line is shorter: its box alone goes by that.
            var there = style.scaled(x: less.width, y: down)
            there.size = style.size.map { max($0 * Double(down), min($0, Double(TextFit.leastSet))) }
            return there
        }
        return part
    }

    /// Moved so far from its place that it has none.
    private func isAway(_ part: PlacedPart, from slot: WidgetSlot) -> Bool {
        let place = slot.frame.insetBy(dx: -max(slot.frame.width / 2, 12), dy: -max(slot.frame.height, 16))
        return !place.contains(CGPoint(x: part.frame.midX, y: part.frame.midY))
    }

    /// `length` long at `low` of `limit`: where that is in `there`, from the edge it was nearer, or about the middle.
    private static func fromEdge(_ low: CGFloat, _ length: CGFloat, _ limit: CGFloat, to there: CGFloat, _ size: CGFloat) -> CGFloat {
        let end = limit - low - length, less = min(there / max(limit, 1), 1)
        if abs(low - end) < limit * 0.1 { return there / 2 + (low - end) / 2 * less - size / 2 }
        return low < end ? low * less : there - end * less - size
    }

    /// Never past an edge of the widget it was within.
    private func within(_ frame: CGRect, was: CGRect) -> CGRect {
        let then = CGRect(origin: CGPoint(x: -design.padding, y: -design.padding), size: design.outer).insetBy(dx: -0.5, dy: -0.5)
        let whole = CGRect(origin: CGPoint(x: -room.padding, y: -room.padding), size: room.outer)
        var frame = frame
        if was.maxX <= then.maxX { frame.origin.x = min(frame.minX, whole.maxX - frame.width) }
        if was.minX >= then.minX { frame.origin.x = max(frame.minX, whole.minX) }
        if was.maxY <= then.maxY { frame.origin.y = min(frame.minY, whole.maxY - frame.height) }
        if was.minY >= then.minY { frame.origin.y = max(frame.minY, whole.minY) }
        return frame
    }

    // MARK: The whole

    /// Texts in boxes of their layout's (`TextSlot.box`) end five points before what they were off as they were made, and
    /// before the widget's edge — or as near as they were there: the box gives way, first of all one no one has placed. (A
    /// background ends there, not the box in it.)
    private func apart(_ parts: [PlacedPart]) -> [PlacedPart] {
        // (One in its layout's own box, of its own room, is as its layout has it.)
        let texts = parts.indices.filter { parts[$0].text.map { $0.sharesRoom } == true || parts[$0].text?.box != nil && parts[$0].style.box != nil }
        guard !texts.isEmpty else { return parts }
        var parts = parts
        let gap = NowPlayingLayout.gap
        func isOwn(_ id: ElementID) -> Bool { widget.isPlaced(id) && !widget.held.contains(id) }
        let whole = CGRect(origin: CGPoint(x: -room.padding, y: -room.padding), size: room.outer)
        let then = CGRect(origin: CGPoint(x: -design.padding, y: -design.padding), size: design.outer)
        func most(_ limit: CGFloat, _ off: CGFloat, _ way: CGFloat) -> CGFloat { isAlike && off < -0.5 ? .infinity * way : limit - min(max(off, 0), gap) * way }
        for index in texts.sorted(by: { !isOwn(parts[$0].id) && isOwn(parts[$1].id) }) {
            let plate = parts[index].plate, round = CGSize(width: parts[index].frame.minX - plate.minX, height: parts[index].frame.minY - plate.minY)
            var (left, right, top, bottom) = (plate.minX, plate.maxX, plate.minY, plate.maxY)
            // As the layout has it here, it has its own way to the edges.
            if isOwn(parts[index].id), let was = made[parts[index].id]?.plate {
                // (On an island of another scale, what was put past the edge is past it.)
                left = max(left, most(whole.minX, was.minX - then.minX, -1))
                right = min(right, most(whole.maxX, then.maxX - was.maxX, 1))
                top = max(top, most(whole.minY, was.minY - then.minY, -1))
                bottom = min(bottom, most(whole.maxY, then.maxY - was.maxY, 1))
            }
            for other in parts.indices where other != index {
                // (One that was not there then is off it as the layout has the two.)
                let isNew = made[parts[index].id] == nil || made[parts[other].id] == nil
                guard let was = isNew ? own[index].frame : made[parts[index].id]?.plate, let near = isNew ? own[other].frame : made[parts[other].id]?.plate else { continue }
                let there = parts[other].plate, isPair = parts[other].text?.box != nil, most = isPair ? NowPlayingLayout.textGap(in: room) : gap
                let off = [near.minX - was.maxX, was.minX - near.maxX, near.minY - was.maxY, was.minY - near.maxY]
                guard let far = off.max(), far > -0.5, let way = off.firstIndex(of: far) else { continue }
                // (The letters of two texts one under the other fill their boxes at another size: these never touch.)
                let keep = isPair && !isAlike ? most : min(max(far, 0), most)
                guard max(there.minX - right, left - there.maxX, there.minY - bottom, top - there.maxY) < keep - 0.01 else { continue }
                switch way {
                case 0: right = min(right, there.minX - keep)
                case 1: left = max(left, there.maxX + keep)
                case 2: bottom = min(bottom, there.minY - keep)
                default: top = max(top, there.maxY + keep)
                }
            }
            // (Nothing left of it: as it was, for `isSound` to say.)
            let frame = CGRect(x: left + round.width, y: top + round.height, width: right - left - 2 * round.width, height: bottom - top - 2 * round.height)
            guard right - left > 2 * round.width, bottom - top > 2 * round.height, frame.width >= 20 || frame.width >= parts[index].frame.width,
                  frame.height >= 7 || frame.height >= parts[index].frame.height else { continue }
            guard frame != parts[index].frame else { continue }
            parts[index].frame = frame
            if var box = parts[index].style.box {
                (box.width, box.height) = (Double(frame.width), Double(frame.height))
                parts[index].style.box = box
            }
        }
        return parts
    }

    /// `share` of the way from the layout's own place to where it was taken.
    private func between(_ own: PlacedPart, _ taken: PlacedPart, _ share: CGFloat) -> PlacedPart {
        guard share < 1, own != taken else { return taken }
        func mix(_ a: CGFloat, _ b: CGFloat) -> CGFloat { a + (b - a) * share }
        var part = taken
        part.frame = CGRect(x: mix(own.frame.minX, taken.frame.minX), y: mix(own.frame.minY, taken.frame.minY),
                            width: mix(own.frame.width, taken.frame.width), height: mix(own.frame.height, taken.frame.height))
        part.scale = ElementScale(x: Double(mix(CGFloat(own.scale.x), CGFloat(taken.scale.x))), y: Double(mix(CGFloat(own.scale.y), CGFloat(taken.scale.y))))
        part.look.iconScale = Double(mix(CGFloat(own.look.iconScale), CGFloat(taken.look.iconScale)))
        if let box = part.style.box { part.setBox(box.sized(part.frame.size)) }
        if let size = taken.style.size, let own = own.text?.size { part.style.size = Double(mix(own, CGFloat(size))) }
        if let text = part.text, part.style.box == nil {
            // The room of its letters as large as they are on the way, as much of the way from its place.
            func place(_ style: TextStyle) -> CGRect { WidgetPlacement.textRoom(part.slot.frame, text, style, in: room) }
            let whole = place(taken.style)
            part.frame = place(part.style).offsetBy(dx: (taken.frame.minX - whole.minX) * share, dy: (taken.frame.minY - whole.minY) * share)
        }
        for end in ProgressLook.Part.allCases { part.line.setOffset(taken.line.offset(of: end).scaled(x: share, y: share), of: end) }
        part.ruler.unitOffset = taken.ruler.unitOffset.scaled(x: share, y: share)
        return part
    }

    /// `widget`, on which nothing is placed, at a size it was not arranged at: a button made larger and a text given more
    /// lines are that here where they have the room, one after the other; where they come over something, or out of the
    /// widget, they are as the layout has them.
    static func settled(_ widget: IslandWidget, in room: WidgetRoom, slots: (IslandWidget) -> [WidgetSlot]) -> (widget: IslandWidget, parts: [PlacedPart]) {
        func parts(_ widget: IslandWidget) -> [PlacedPart] { slots(widget).map { WidgetPlacement.place($0, of: widget, in: room) } }
        var widget = widget, own = parts(widget)
        let changed = own.filter { widget.isEnlarged($0) }.map(\.id)
        guard !changed.isEmpty else { return (widget, own) }
        // No larger than the widget holds.
        let most = CGSize(width: room.outer.width - 2 * WidgetPlacement.edgeInset, height: room.outer.height - 2 * WidgetPlacement.edgeInset)
        for part in own where part.slot.button != nil && changed.contains(part.id) && (part.frame.width > most.width || part.frame.height > most.height) {
            var look = widget.buttonLook(of: part.id)
            look.size = max(look.size * min(most.width / part.frame.width, most.height / part.frame.height), widget.standardLook(of: part.id).size)
            widget.setButtonLook(look, of: part.id)
        }
        own = parts(widget)
        var plain = widget
        for id in changed { plain.letEnlarged(id, as: nil) }
        let standard = parts(plain)
        if isClear(own, of: changed, beside: standard, in: room) { return (widget, own) }
        var result = (widget: plain, parts: standard)
        guard changed.count > 1 else { return result }
        for id in changed {
            var next = result.widget
            next.letEnlarged(id, as: widget)
            let there = parts(next)
            if isClear(there, of: changed, beside: standard, in: room) { result = (next, there) }
        }
        return result
    }

    /// None of `changed` further over another part, or out of the widget, than in `standard`.
    private static func isClear(_ parts: [PlacedPart], of changed: [ElementID], beside standard: [PlacedPart], in room: WidgetRoom) -> Bool {
        let before = Dictionary(standard.map { ($0.id, $0.frame) }) { first, _ in first }
        let whole = CGRect(origin: CGPoint(x: -room.padding, y: -room.padding), size: room.outer).insetBy(dx: -1, dy: -1)
        for (index, part) in parts.enumerated() {
            if changed.contains(part.id), !whole.contains(part.frame), before[part.id].map({ whole.contains($0) }) == true { return false }
            for other in parts.dropFirst(index + 1) where changed.contains(part.id) || changed.contains(other.id) {
                let was = before[part.id].flatMap { a in before[other.id].map { depth(a, $0) } } ?? 0
                if depth(part.frame, other.frame) > was + 1.5 { return false }
            }
        }
        return true
    }

    /// Nothing over another, or out of the widget, that neither was as it was made nor is as the layout has it here.
    private func isSound(_ parts: [PlacedPart]) -> Bool {
        func edges(_ room: WidgetRoom, _ slack: CGFloat) -> CGRect {
            CGRect(origin: CGPoint(x: -room.padding, y: -room.padding), size: room.outer).insetBy(dx: -slack, dy: -slack)
        }
        // (What ended at the edge there may end a hair past it here, its letters a little larger.)
        let here = edges(room, 2.5), there = edges(design, 1), margin = room.bounds.insetBy(dx: -1, dy: -1)
        // What was put over another is so there too: by as much more as the widget is larger, and its letters are.
        let larger = max(min(room.outer.width / max(design.outer.width, 1), room.outer.height / max(design.outer.height, 1)), 1) * 1.25
        // (Over all of the widget, a picture is under everything.)
        let parts = parts.enumerated().filter { !(widget.kind.spec.images.contains($1.id) && widget.imageLook(of: $1.id).fit == .fill) }
        for (place, (index, part)) in parts.enumerated() {
            let frame = WidgetPlacement.trimmed(part, in: room).frame
            let first = own[index].frame, wasFirst = made[part.id].map { WidgetPlacement.trimmed($0, in: design).frame }
            let isPlaced = widget.isPlaced(part.id) && (!isRefit || part.text != nil)
            if isPlaced, !here.contains(frame), here.contains(first), wasFirst.map({ there.contains($0) }) ?? true { return false }
            // What is drawn and was off the edge by the widget's margin is so here.
            if isPlaced, part.text == nil, !margin.contains(frame), margin.contains(first), wasFirst.map({ design.bounds.insetBy(dx: -1, dy: -1).contains($0) }) ?? false {
                return false
            }
            for (other, next) in parts.dropFirst(place + 1) where isRefit ? part.text != nil || next.text != nil : isPlaced || widget.isPlaced(next.id) {
                let was = wasFirst.flatMap { first in made[next.id].map { Self.depth(first, WidgetPlacement.trimmed($0, in: design).frame) } } ?? 0
                if Self.depth(frame, WidgetPlacement.trimmed(next, in: room).frame) > max(was * larger, Self.depth(first, own[other].frame)) + 0.75 { return false }
            }
        }
        return true
    }

    /// How far one is over the other.
    private static func depth(_ a: CGRect, _ b: CGRect) -> CGFloat {
        let both = a.intersection(b)
        return both.isNull ? 0 : min(both.width, both.height)
    }
}

private nonisolated extension IslandWidget {
    /// A button Customize made larger than the widget has it, or a text set on more lines.
    func isEnlarged(_ part: PlacedPart) -> Bool {
        if let text = part.text { return !text.sharesRoom && (textStyle(of: part.id).maxLines ?? 0) > text.lines }
        return part.slot.button != nil && buttonLook(of: part.id).size > standardLook(of: part.id).size + 0.001
    }

    /// Its buttons as large as on `other`, its texts on as many lines.
    func enlarged(as other: IslandWidget) -> IslandWidget {
        var result = self
        for id in buttonLooks.keys { result.letEnlarged(id, as: other) }
        for id in textStyles.keys { result.letEnlarged(id, as: other) }
        return result
    }

    /// `id` as large and on as many lines as it is on `other`; nil: as the widget has it of its own.
    mutating func letEnlarged(_ id: ElementID, as other: IslandWidget?) {
        if kind.spec.texts.contains(id) {
            var style = textStyle(of: id)
            style.maxLines = (other?.textStyle(of: id) ?? kind.spec.standardText(of: id)).maxLines
            setTextStyle(style, of: id)
        } else {
            var look = buttonLook(of: id)
            look.size = (other?.buttonLook(of: id) ?? standardLook(of: id)).size
            setButtonLook(look, of: id)
        }
    }
}

nonisolated extension WidgetCarrying {
    /// A shape added in Customize goes by the widget: as far from its nearer edges, and stretched only where it reaches
    /// across it.
    static func figure(_ part: PlacedPart, slot: WidgetSlot, from: WidgetRoom, to room: WidgetRoom) -> PlacedPart {
        var result = part
        result.slot = slot
        var size = part.frame.size
        let ratio = CGSize(width: room.width / max(from.width, 1), height: room.height / max(from.height, 1)), both = min(ratio.width, ratio.height)
        // A square stays square, a line as thin as it is.
        let spansWidth = size.width > from.width * 0.6, spansHeight = size.height > from.height * 0.6
        size.width *= spansWidth ? ratio.width : spansHeight ? 1 : both
        size.height *= spansHeight ? ratio.height : spansWidth ? 1 : both
        result.frame = CGRect(x: fromEdge(part.frame.minX, part.frame.width, from.width, to: room.width, size.width),
                              y: fromEdge(part.frame.minY, part.frame.height, from.height, to: room.height, size.height), width: size.width, height: size.height)
        return result
    }
}
