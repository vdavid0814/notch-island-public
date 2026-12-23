import SwiftUI

/// A widget's parts as Customize edits them: where each is seen, and what moving or sizing it writes in
/// the widget. The editor outlines and drags them, the inspector shows and takes their numbers, the
/// panel under the editor enlarges one — all through this, and all of it from what the widget itself is
/// drawn from (`WidgetPlacement`), so an outline is never beside its part.
@MainActor struct EditedParts {
    let widget: IslandWidget
    let room: WidgetRoom
    /// What each part shows now, as the editor's drawing told (`ShownWidgetKey`).
    let shown: [ElementID: ShownPart]
    let parts: [ElementID: PlacedPart]
    /// Each part's edges as seen, from the widget's top-leading corner, on whole points: its handles, the
    /// gaps between parts and the inspector's numbers are too.
    let frames: [ElementID: CGRect]
    /// The same, to the last fraction.
    let exact: [ElementID: CGRect]
    /// Each part's outline, what its handles start from and the numbers in the inspector: its edges as seen; a
    /// text's without a box, the box it gets as soon as it is sized — its letters, what hangs under them and the
    /// widest it comes to read. One frame for all three: a number set is the number shown, and nothing leaps
    /// as a handle is taken.
    let outlines: [ElementID: CGRect]

    init(_ widget: IslandWidget, room: WidgetRoom, shown: [ElementID: ShownPart]) {
        // (A song's texts have the room this widget has for them, not the one before a change.)
        let room = SongTexts.refit(room, of: widget)
        self.widget = widget
        self.room = room
        self.shown = shown
        let parts = Dictionary(WidgetPlacement.parts(of: widget, in: room).map { ($0.id, $0) }) { first, _ in first }
        let exact = parts.mapValues { Self.seen($0, of: widget, in: room, as: shown[$0.id]).offsetBy(dx: room.padding, dy: room.padding) }
        self.parts = parts
        self.exact = exact
        frames = exact.mapValues(Self.whole)
        outlines = frames.merging(parts.compactMapValues { Self.box(for: $0, in: room, as: shown[$0.id]) }) { $1 }
    }

    // MARK: What is seen

    /// In the widget's inside: a text's box or, without one, its letters; a button's shape or its symbol; a
    /// shape as it is turned; a picture as far as the widget, which cuts it; any other part's edges.
    private static func seen(_ part: PlacedPart, of widget: IslandWidget, in room: WidgetRoom, as shown: ShownPart?) -> CGRect {
        switch shown {
        case .text(let text, let told, _) where part.text != nil:
            return WidgetText.seen(WidgetText.sized(part, widest: told.text?.widest), text: text)
        case .button(let symbol, _, _) where part.button != nil && !part.look.material.hasShape && part.button?.keepsFrame == false:
            // As large as it is here, not as it was drawn last: while a handle sizes it, the two are not the same.
            return WidgetButton.symbolFrame(symbol, in: part).offsetBy(dx: part.frame.minX, dy: part.frame.minY)
        default:
            if let figure = widget.figure(part.id) { return turned(part.frame, by: figure.rotation) }
            guard widget.kind.spec.images.contains(part.id) else { return part.frame }
            let cut = part.frame.intersection(room.bounds.insetBy(dx: -room.padding, dy: -room.padding))
            return cut.isEmpty ? part.frame : cut
        }
    }

    /// The box a text without one gets, its background round it; nil for any other part.
    private static func box(for part: PlacedPart, in room: WidgetRoom, as shown: ShownPart?) -> CGRect? {
        guard part.text != nil, !part.isBox, case .text(let text, let told, _)? = shown else { return nil }
        let box = WidgetText.box(for: WidgetText.sized(part, widest: told.text?.widest), text: text).offsetBy(dx: room.padding, dy: room.padding)
        let insets = part.style.background?.insets ?? .zero
        return whole(box.insetBy(dx: -insets.width, dy: -insets.height))
    }

    /// What is drawn as the outlines: a shape's to the fraction (half a point is two on screen in the editor).
    var edges: [ElementID: CGRect] { exact.merging(outlines.filter { parts[$0.key]?.text != nil && parts[$0.key]?.isBox == false }) { $1 } }

    /// A button as the widget draws it now.
    struct Button {
        var symbol: String
        /// Its look and size; its frame, in the widget's points.
        var part: PlacedPart
        /// Its symbol's edges, in the button's own frame.
        var icon: CGRect
    }

    /// The button `id` shows — in a ring, the one inside it: what the panel under the editor enlarges.
    func button(_ id: ElementID) -> Button? {
        guard let placed = parts[id], case .button(let symbol, let drawn, let icon)? = shown[id] else { return nil }
        var part = placed
        if drawn.isInner {
            part = drawn
            part.frame = drawn.frame.offsetBy(dx: placed.frame.minX, dy: placed.frame.minY)
        }
        part.frame = part.frame.offsetBy(dx: room.padding, dy: room.padding)
        return Button(symbol: symbol, part: part, icon: drawn.isInner ? icon : WidgetButton.symbolFrame(symbol, in: part))
    }

    /// How the widget sets a text before its style, one inside a part too.
    func slot(of id: ElementID) -> TextSlot? { if case .text(_, let part, _)? = shown[id] { part.text } else { nil } }

    func text(_ id: ElementID) -> String? { if case .text(let text, _, _)? = shown[id] { text } else { nil } }

    /// The size a text's letters are set at now: a part's own, or one inside a part (a line's time).
    func points(_ id: ElementID) -> CGFloat? { if case .text(_, _, let points)? = shown[id] { points } else { nil } }

    /// How a text is set now: its letters' size, its lines.
    func fitted(_ id: ElementID) -> FittedText? {
        guard let part = parts[id], case .text(let text, let told, _)? = shown[id] else { return nil }
        return WidgetText.fitted(WidgetText.sized(part, widest: told.text?.widest), text: text)
    }

    /// The sizes a text can be set at, in whole points: to where it is no longer drawn as large as set — the room
    /// it has there is full — or about three times its own.
    func sizes(of id: ElementID) -> ClosedRange<Double> {
        let least = Double(TextFit.leastSet)
        guard let slot = parts[id]?.text, let now = points(id) else { return least...TextStyle.sizes.upperBound }
        func isReached(_ size: Double) -> Bool { (styling(id) { $0.size = size }.fitted(id)?.points ?? 0) > CGFloat(size) - 0.25 }
        var low = max(Double(min(slot.size, now).rounded(.down)), least), high = min(Double(slot.size * 3.5).rounded(.down), TextStyle.sizes.upperBound) + 1
        while high - low > 1 {
            let middle = ((low + high) / 2).rounded(.down)
            if isReached(middle) { low = middle } else { high = middle }
        }
        return least...max(low, Double(now), least + 1)
    }

    /// Sized only as a whole: a picture set to keep its shape, a symbol alone, anything round, a shape turned
    /// askew (what is seen of it does not say how long each of its sides is: the panel under the editor sizes those).
    func keepsShape(_ id: ElementID) -> Bool {
        guard let part = parts[id] else { return false }
        if let figure = widget.figure(id) { return !figure.rotation.truncatingRemainder(dividingBy: 90).isZero }
        if widget.kind.spec.images.contains(id) { return widget.imageLook(of: id).keepsShape }
        if let button = part.button { return !part.look.material.hasShape || button.keepsFrame }
        // A dial with its texts beside it is as wide as they need.
        return part.slot.isRound && part.slot.frame.width < 1.2 * part.slot.frame.height
    }

    /// A line bent round: a dial, a level's ring.
    func isRound(_ id: ElementID) -> Bool { parts[id]?.slot.isRound == true }

    /// Round several parts; nil: none of them is drawn.
    func frames(of ids: Set<ElementID>) -> CGRect? {
        let frames = ids.compactMap { frames[$0] }
        return frames.dropFirst().reduce(frames.first) { $0?.union($1) }
    }

    /// The same, to the last fraction.
    func exact(of ids: Set<ElementID>) -> CGRect? {
        let frames = ids.compactMap { exact[$0] }
        return frames.dropFirst().reduce(frames.first) { $0?.union($1) }
    }

    // MARK: Changing it

    /// The widget written down at the size it has here, as it is seen: a text of a size set at another one is as large as that got it
    /// here from then on.
    private var written: IslandWidget {
        var result = WidgetPlacement.rebased(widget, in: room)
        guard widget.arrangedSize != widget.frame.size else { return result }
        for id in widget.sharingTexts {
            guard let size = result.textStyles[id]?.size, let points = fitted(id)?.points, Double(points) < size else { continue }
            result.textStyles[id]?.size = Double(points)
        }
        return SongTexts.made(Set(widget.sharingTexts.filter { widget.textStyle(of: $0).box == nil && result.textStyle(of: $0).box != nil }), in: result, room, isSized: false).widget
    }

    /// The widget as `change` leaves it, written down at the size it has here.
    func changing(_ change: (inout IslandWidget) -> Void) -> EditedParts {
        var result = written
        func isPlaced(_ widget: IslandWidget) -> Bool { widget.sharingTexts.contains { !widget.held.contains($0) && widget.isSetApart($0) } }
        let wasPlaced = isPlaced(result)
        change(&result)
        // (Taken along from another size, texts of a size set there keep the boxes that holds them in until neither is.)
        if wasPlaced || !result.sharingTexts.contains(where: { result.textStyle(of: $0).size != nil }) { result.rejoin() }
        return with(result)
    }

    /// `ids` about to be moved or sized. Texts that share their room by how long they are (`SharedTexts`) get boxes of their
    /// own then, all of them just where they are seen: what is taken is what is seen from the first point on.
    func taking(_ ids: Set<ElementID>) -> EditedParts {
        let sharing = widget.sharingTexts.filter { parts[$0]?.text != nil }, taken = sharing.filter(ids.contains)
        guard !taken.isEmpty else { return self }
        var result = written
        let isFirst = !sharing.contains(where: result.isSetApart)
        if isFirst {
            for id in sharing {
                var style = result.textStyle(of: id)
                style.box = TextStyle.BoxSize(width: 1, height: 1)
                result.setTextStyle(style, of: id)
            }
            for id in sharing {
                if let part = parts[id] { WidgetPlacement.set(id, to: part.frame, boxed: true, in: &result, room: room) }
            }
            result.held = Set(sharing)
        }
        result.held.subtract(taken)
        return isFirst ? made(Set(sharing), in: result, isSized: false) : with(result)
    }

    /// With `id` seen at `frame`: moved there and, where that is larger or smaller, sized to it.
    /// `isSized`: by a handle or a number: a text has a box then, though it be as large as its letters.
    func putting(_ id: ElementID, at frame: CGRect, isSized: Bool = false) -> EditedParts { taking([id]).put(id, at: frame, isSized: isSized) }

    private func put(_ id: ElementID, at frame: CGRect, isSized: Bool = false) -> EditedParts {
        guard !widget.isFixed(id), let part = parts[id], let whole = frames[id], let now = exact[id] else { return self }
        let isLarger = abs(frame.width - whole.width) > 0.01 || abs(frame.height - whole.height) > 0.01, isResized = isSized || isLarger
        var frame = placed(part, from: now, whole: whole, to: frame, isResized: isResized)
        // (No smaller than its text is whole in: the box set is the box seen.)
        if isLarger, let text = text(id) { frame = SongTexts.holding(text, frame, instead: part) }
        var result = isLarger && part.text != nil ? SongTexts.noted(widget, in: room) : widget
        WidgetPlacement.set(id, to: frame, boxed: isResized, in: &result, room: room)
        return isResized ? made([id], in: result, isSized: isLarger) : with(result)
    }

    /// `ids` moved: one to whole points; several together, or `isExact`, by just `move`, so they stay as they are to
    /// each other.
    func moving(_ ids: Set<ElementID>, by move: CGSize, isExact: Bool = false) -> EditedParts {
        ids.sorted { $0.rawValue < $1.rawValue }.reduce(taking(ids)) { edited, id in
            if ids.count > 1 || isExact { return edited.shifted(id, by: move) }
            return edited.frames[id].map { edited.put(id, at: $0.offsetBy(dx: move.width, dy: move.height)) } ?? edited
        }
    }

    /// The corner of `id`'s outline at `x`, `y`; either left as it is where nil.
    func placing(_ id: ElementID, x: CGFloat? = nil, y: CGFloat? = nil) -> EditedParts {
        var edited = taking([id])
        guard let start = edited.outlines[id] else { return self }
        let corner = CGPoint(x: x ?? start.minX, y: y ?? start.minY)
        // (With its letters on a whole point, a text's outline can be nearer the next one: then half a point back.)
        for share: CGFloat in [1, 0.5, 0.5] {
            guard let now = edited.outlines[id], now.origin != corner else { break }
            edited = edited.moving([id], by: CGSize(width: (corner.x - now.minX) * share, height: (corner.y - now.minY) * share), isExact: share < 1)
        }
        return edited
    }

    /// `id` moved by just `move`.
    private func shifted(_ id: ElementID, by move: CGSize) -> EditedParts {
        guard !widget.isFixed(id), let part = parts[id] else { return self }
        var result = widget
        WidgetPlacement.set(id, to: part.frame.offsetBy(dx: move.width, dy: move.height), in: &result, room: room)
        return with(result)
    }

    /// The part's own frame once it is seen at `new`. An edge left where it was seen (`whole`) stays to the
    /// fraction; one moved is on whole points.
    private func placed(_ part: PlacedPart, from old: CGRect, whole: CGRect, to new: CGRect, isResized: Bool) -> CGRect {
        guard isResized, old.width > 0, old.height > 0 else {
            return part.frame.offsetBy(dx: new.minX == whole.minX ? 0 : new.minX - old.minX, dy: new.minY == whole.minY ? 0 : new.minY - old.minY)
        }
        if part.text != nil { return box(of: part, seen: new.offsetBy(dx: -room.padding, dy: -room.padding)) }
        // Across or up and down, whichever was not sized, it is as it was to the fraction.
        var new = new
        if new.minX == whole.minX, new.width == whole.width { (new.origin.x, new.size.width) = (old.minX, old.width) }
        if new.minY == whole.minY, new.height == whole.height { (new.origin.y, new.size.height) = (old.minY, old.height) }
        let seen = new.offsetBy(dx: -room.padding, dy: -room.padding)
        var scale = CGSize(width: new.width / old.width, height: new.height / old.height)
        if let figure = widget.figure(part.id) {
            // Lying on its side, its width is what is seen as its height.
            let turn = abs(figure.rotation).truncatingRemainder(dividingBy: 180)
            if turn > 45, turn < 135 { scale = CGSize(width: scale.height, height: scale.width) }
            // A slanting line only longer, not thicker.
            if figure.kind == .line, keepsShape(part.id) { scale.height = 1 }
            let size = CGSize(width: part.frame.width * scale.width, height: part.frame.height * scale.height)
            return CGRect(x: seen.midX - size.width / 2, y: seen.midY - size.height / 2, width: size.width, height: size.height)
        }
        // A symbol's edges, inside its button's frame.
        let inset = CGPoint(x: part.frame.minX - (old.minX - room.padding), y: part.frame.minY - (old.minY - room.padding))
        var frame = CGRect(x: seen.minX + inset.x * scale.width, y: seen.minY + inset.y * scale.height,
                           width: part.frame.width * scale.width, height: part.frame.height * scale.height)
        if widget.kind.spec.images.contains(part.id), old.size != part.frame.size {
            // A picture the widget cuts: over as much of the widget as it can be, never half outside it.
            func axis(_ low: CGFloat, _ length: CGFloat, _ limit: CGFloat) -> CGFloat {
                let end = limit - room.padding - length
                return min(max(low, min(-room.padding, end)), max(-room.padding, end))
            }
            frame.origin = CGPoint(x: axis(frame.minX, frame.width, room.outer.width), y: axis(frame.minY, frame.height, room.outer.height))
        }
        return frame
    }

    /// The least `id` is sized to: round a text's box, its background too.
    func least(of id: ElementID) -> CGSize {
        let insets = parts[id]?.style.background?.insets ?? .zero
        return CGSize(width: ElementResize.minimum + 2 * insets.width, height: ElementResize.minimum + 2 * insets.height)
    }

    /// A text's box inside its background's edges, `seen` large, or as small as a box gets (a rectangle inset
    /// by more than it is wide is none: the text was gone, and the board could not be saved any more).
    private func box(of part: PlacedPart, seen: CGRect) -> CGRect {
        let insets = part.style.background?.insets ?? .zero, least = least(of: part.id)
        return CGRect(x: seen.minX + insets.width, y: seen.minY + insets.height,
                      width: max(seen.width, least.width) - 2 * insets.width, height: max(seen.height, least.height) - 2 * insets.height)
    }

    /// A text's style changed: with room for its letters at the size and on the lines set, though its box had less.
    func styling(_ id: ElementID, _ change: (inout TextStyle) -> Void) -> EditedParts {
        guard parts[id]?.text != nil else { return self }
        var style = TextStyle.plain, lines: Int?
        var insets = CGSize.zero
        let edited = with(SongTexts.noted(widget, in: room)).changing { widget in
            style = widget.textStyle(of: id)
            (lines, insets) = (style.maxLines, style.background?.insets ?? .zero)
            change(&style)
            style.sanitize()
            widget.setTextStyle(style, of: id)
        }
        var result = edited.widget
        guard style.box != nil, let part = edited.parts[id], let slot = part.text, case .text(let text, let told, _)? = shown[id] else { return edited }
        if slot.box != nil, let round = style.background?.insets ?? .some(.zero), round != insets { return edited.backed(id, round, instead: insets) }
        // No further than the widget's inside, where it was in it — a song's than to what is beside it.
        let around = slot.box == nil ? nil : SongTexts.around(id, edited.parts, in: room, held: result.held)
        let most = around?.size ?? CGSize(width: max(room.width, part.frame.width), height: max(room.height, part.frame.height))
        var size = part.frame.size
        if let points = style.size, edited.fitted(id).map({ $0.isCut || Double($0.points) < points - 0.01 }) ?? true {
            size = [text, told.text?.widest].compactMap { $0 }.reduce(size) { TextFit.box(for: $1, at: CGFloat(points), style: style, slot: slot, from: $0, most: most) }
        }
        let free = edited.free(round: id)
        if style.size == nil, style.maxLines != lines, let count = style.maxLines {
            let now = fitted(id)?.points ?? slot.size
            size.height = min(Self.height(of: text, on: count, instead: lines, style: style, slot: slot, box: size.height, now: now,
                                          free: free.upperBound - free.lowerBound), most.height)
        }
        guard size != part.frame.size else { return edited }
        // From where its letters stand.
        var stands = slot
        stands.alignment = style.alignment ?? slot.alignment
        stands.vertical = style.verticalAlignment ?? slot.vertical
        var frame = WidgetPlacement.boxFrame(size, slot: part.frame, text: stands)
        // (To the point: a box is on whole ones, a slot is not.) One in the room round it stays in the widget.
        let whole = room.bounds.insetBy(dx: -room.padding, dy: -room.padding)
        if let area = [around, room.bounds, whole].compactMap({ $0 }).first(where: { $0.insetBy(dx: -1, dy: -1).contains(part.frame) }) {
            frame.origin.x = min(max(frame.minX, area.minX), area.maxX - frame.width)
            frame.origin.y = min(max(frame.minY, area.minY), area.maxY - frame.height)
        }
        // On more lines, up or down to where there is room for them, not over what is beside it.
        if style.size == nil, frame.height <= free.upperBound - free.lowerBound { frame.origin.y = min(max(frame.minY, free.lowerBound), free.upperBound - frame.height) }
        WidgetPlacement.set(id, to: frame, in: &result, room: room)
        guard let other = widget.sharingTexts.first(where: { $0 != id && result.held.contains($0) }), let beside = edited.parts[other]?.frame else { return made([id], in: result) }
        let less = SongTexts.givingWay(beside, to: frame, gap: NowPlayingLayout.textGap(in: room))
        guard less != beside else { return made([id], in: result) }
        WidgetPlacement.set(other, to: less, in: &result, room: room)
        return made([id, other], in: result)
    }

    /// `id`, whose background reaches `round` its box now, `before` so far: it goes into the box as that was seen, not round it over
    /// what is beside it. Where the box is too low for that, the other text gives way, if no one put it where it is.
    private func backed(_ id: ElementID, _ round: CGSize, instead before: CGSize) -> EditedParts {
        guard let part = parts[id] else { return self }
        var result = widget, frame = part.frame
        let more = CGSize(width: round.width - before.width, height: round.height - before.height)
        let whole = CGRect(origin: CGPoint(x: -room.padding, y: -room.padding), size: room.outer), others = parts.values.filter { $0.id != id }.map(\.frame)
        // (No smaller than to be read in; and let go of, back into the room there is.)
        for step in [CGSize(width: min(more.width, max((frame.width - 20) / 2, 0)), height: 0), CGSize(width: 0, height: min(more.height, max((frame.height - 7) / 2, 0)))] where step != .zero {
            let next = frame.insetBy(dx: step.width, dy: step.height)
            if step.width + step.height > 0 || whole.contains(next) && !others.contains(where: { $0.intersects(next) && !$0.intersects(frame) }) { frame = next }
        }
        WidgetPlacement.set(id, to: frame, in: &result, room: room)
        guard let other = widget.sharingTexts.first(where: { $0 != id && result.held.contains($0) }), let beside = parts[other]?.frame else { return made([id], in: result) }
        let less = SongTexts.givingWay(beside, to: frame.insetBy(dx: -round.width, dy: -round.height), gap: NowPlayingLayout.textGap(in: room))
        guard less != beside else { return made([id], in: result) }
        WidgetPlacement.set(other, to: less, in: &result, room: room)
        return made([id, other], in: result)
    }

    /// From where to where `id` may reach, up and down in the widget's inside: to the parts over and under it.
    private func free(round id: ElementID) -> ClosedRange<CGFloat> {
        guard let own = parts[id]?.frame else { return 0...room.height }
        let gap: CGFloat = 3
        var low = min(0, own.minY), high = max(room.height, own.maxY)
        for (other, frame) in exact where other != id {
            let frame = frame.offsetBy(dx: -room.padding, dy: -room.padding)
            guard frame.minX < own.maxX, frame.maxX > own.minX else { continue }
            if frame.midY < own.midY { low = max(low, min(frame.maxY + gap, own.minY)) }
            if frame.midY > own.midY { high = min(high, max(frame.minY - gap, own.maxY)) }
        }
        return low...max(high, low)
    }

    /// How tall the box of a text sized by it is once its letters go on `count` lines: as many of the letters it has
    /// (`now` large), and of its widget's own size where they are smaller only for want of room. No less than it was on
    /// more lines, and no more than is `free` there, unless they could not be read. As wide as it was drawn: a longer
    /// text gets smaller.
    private static func height(of text: String, on count: Int, instead lines: Int?, style: TextStyle, slot: TextSlot, box: CGFloat, now: CGFloat,
                               free: CGFloat) -> CGFloat {
        func height(_ points: CGFloat) -> CGFloat { TextFit.height(of: text, lines: count, at: points, style: style, slot: slot) }
        let most = TextFit.tallest(text, lines: lines ?? 1, style: style, slot: slot, height: box, isBox: true)
        let points = min(most, lines == nil ? slot.size : max(slot.size, now))
        let wanted = min(height(points), max(free, height(min(points, TextFit.lowest))))
        return lines.map { count > $0 } ?? true ? max(wanted, box) : wanted
    }

    /// `id` as wide or as tall as given, its top-leading corner kept: a text in a box that large, a part
    /// that keeps its shape as a whole.
    func sizing(_ id: ElementID, width: CGFloat? = nil, height: CGFloat? = nil) -> EditedParts {
        let edited = taking([id])
        guard let frame = edited.outlines[id], frame.width > 0, frame.height > 0 else { return self }
        // A line thinner than that stays as thin.
        let least = CGSize(width: min(frame.width, least(of: id).width), height: min(frame.height, least(of: id).height))
        var size = CGSize(width: max(width ?? frame.width, least.width), height: max(height ?? frame.height, least.height))
        if keepsShape(id) {
            let factor = width != nil ? size.width / frame.width : size.height / frame.height
            size = CGSize(width: frame.width * factor, height: frame.height * factor)
        }
        return edited.put(id, at: CGRect(origin: frame.origin, size: size), isSized: true)
    }

    /// Where parts are lined up.
    enum Edge: CaseIterable {
        case left, centre, right, top, middle, bottom
    }

    /// `ids` lined up: one part with the widget — as far from its edge as the layout keeps such a part, a
    /// button in a corner as far from the side as from the bottom — and several with each other. Edges on whole
    /// points, middles exactly on each other.
    func aligning(_ ids: Set<ElementID>, to edge: Edge) -> EditedParts { taking(ids).aligned(ids, to: edge) }

    private func aligned(_ ids: Set<ElementID>, to edge: Edge) -> EditedParts {
        guard let together = frames(of: ids), let exactly = exact(of: ids) else { return self }
        if edge == .centre || edge == .middle {
            let area = ids.count > 1 ? exactly : CGRect(origin: .zero, size: room.outer)
            return ids.sorted { $0.rawValue < $1.rawValue }.reduce(self) { edited, id in
                var edited = edited
                // (A figure moved towards the edge has less room for its widest reading, and is a little smaller there.)
                for _ in 0..<8 {
                    guard let now = edited.exact[id] else { break }
                    let move = edge == .centre ? CGSize(width: area.midX - now.midX, height: 0) : CGSize(width: 0, height: area.midY - now.midY)
                    guard abs(move.width) > 0.01 || abs(move.height) > 0.01 else { break }
                    edited = edited.shifted(id, by: move)
                }
                return edited
            }
        }
        return ids.reduce(self) { edited, id in
            guard let frame = frames[id] else { return edited }
            let margin = margin(of: id)
            let area = ids.count > 1 ? together : CGRect(origin: .zero, size: room.outer).insetBy(dx: margin, dy: margin)
            let move: CGSize = switch edge {
            case .left: CGSize(width: area.minX - frame.minX, height: 0)
            case .right: CGSize(width: area.maxX - frame.maxX, height: 0)
            case .top: CGSize(width: 0, height: area.minY - frame.minY)
            case .bottom: CGSize(width: 0, height: area.maxY - frame.maxY)
            case .centre, .middle: .zero
            }
            return edited.moving([id], by: CGSize(width: move.width.rounded(), height: move.height.rounded()))
        }
    }

    /// How far the layout keeps such a part from the widget's edge.
    private func margin(of id: ElementID) -> CGFloat {
        guard let part = parts[id] else { return room.padding }
        if part.text?.sharesRoom == true { return NowPlayingLayout.gap }
        if part.text != nil { return part.style.background == nil ? room.padding + room.textMargin : room.padding }
        guard part.button != nil, let frame = frames[id] else { return room.padding }
        let isLeft = frame.midX < room.outer.width / 2
        return room.padding + room.inset(isLeft ? .bottomLeading : .bottomTrailing, part: min(frame.height, room.height))
    }

    /// `result`, the boxes of `ids` just set in it: with the song shown, each is as it was set, however small.
    private func made(_ ids: Set<ElementID>, in result: IslandWidget, isSized: Bool = true) -> EditedParts {
        let made = SongTexts.made(ids, in: result, room, isSized: isSized)
        var shown = shown
        for (id, words) in [(ElementID.trackInfo, made.room.song?.title), (.artist, made.room.song?.artist)] {
            guard ids.contains(id), let words, case .text(_, let part, let points)? = shown[id] else { continue }
            shown[id] = .text(words, part: part, points: points)
        }
        return EditedParts(made.widget, room: made.room, shown: shown)
    }

    /// Another state of the widget in the same room.
    func with(_ widget: IslandWidget) -> EditedParts { EditedParts(widget, room: room, shown: shown) }

    // MARK: Pieces

    /// `rect` with its corner and its size on whole points (never empty).
    static func whole(_ rect: CGRect) -> CGRect {
        CGRect(x: rect.minX.rounded(), y: rect.minY.rounded(), width: max(rect.width.rounded(), 1), height: max(rect.height.rounded(), 1))
    }

    /// What `rect` turned about its middle takes.
    private static func turned(_ rect: CGRect, by degrees: Double) -> CGRect {
        let angle = degrees * .pi / 180
        let across = abs(CGFloat(cos(angle))), down = abs(CGFloat(sin(angle)))
        let size = CGSize(width: rect.width * across + rect.height * down, height: rect.width * down + rect.height * across)
        return CGRect(x: rect.midX - size.width / 2, y: rect.midY - size.height / 2, width: size.width, height: size.height)
    }
}

extension AppModel {
    /// How large `widget` is on the island's board: Customize lays it out at exactly that. (The panel's
    /// grid, which every board follows, not the board's own: read from the board, every panel was gone
    /// over again at any change to any widget on it.)
    func editedSize(of widget: IslandWidget) -> CGSize {
        WidgetBoardGeometry(size: WidgetsSettingsPage.boardSize(studioLayout), grid: panel(for: studio.page).grid).laidSize(for: widget.frame)
    }

    /// The corners it has there, rounder in the island's own.
    var editedBoard: WidgetBoardShape {
        WidgetBoardShape(grid: panel(for: studio.page).grid, cornerRadius: ConcentricGeometry.boardCornerRadius(studioLayout))
    }

    /// The inside its parts are laid out in there.
    func editedRoom(of widget: IslandWidget) -> WidgetRoom {
        IslandWidgetView.room(widget, size: editedSize(of: widget), board: editedBoard)
    }

    /// `widget` about to be resized: one arranged in an earlier version is written down where it stands first, so it has
    /// its places back when it is this size again.
    func resized(_ widget: IslandWidget) -> IslandWidget {
        widget.isLegacy ? WidgetPlacement.rebased(widget, in: editedRoom(of: widget)) : widget
    }

    /// `change` made to `widget` with everything set in points (a text's size, what is moved inside a
    /// drawing) in the ones of the size it has now: placed at another, it is taken along first.
    func editInPoints(_ widget: IslandWidget, _ change: (inout IslandWidget) -> Void) {
        let room = editedRoom(of: widget)
        editedWidgets.update(widget.id) {
            $0 = WidgetPlacement.rebased($0, in: room)
            change(&$0)
        }
    }
}
