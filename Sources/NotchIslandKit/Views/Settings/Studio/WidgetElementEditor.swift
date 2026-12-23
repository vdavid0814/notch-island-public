import SwiftUI

/// Customize's editor: the widget as large as the room allows, its parts picked with a click and
/// dragged a point at a time (`ElementDrag`), a click of the trackpad for each point; the picked one
/// also moves with the arrow keys, a point a press (ten with Shift). Parts picked together (⌘-click)
/// move together. Over a part, eight handles — its corners and the middle of its sides — resize it
/// (`ElementResize`): a side's handle along its axis only, a corner's the two sides that meet there
/// (with Shift, keeping its proportions; a symbol, a ring or a picture set to keep its shape always
/// keeps them).
///
/// A part is where it is seen — its letters or their box, its shape, its symbol, its picture
/// (`EditedParts`): the outline, the lines and the snapping all hug that.
///
/// Its guides (`ElementGuides`): the widget's centre lines always, in red at half strength. While a
/// part is dragged, every other part's edges in yellow at half strength, across the whole widget (full
/// strength the one the part holds to), and in blue the other parts' centre lines the part's centre is
/// on or near.
struct WidgetElementEditor: View {
    /// As it is stored, its parts placed at this size.
    let widget: IslandWidget
    /// The widget's own size; it is drawn `scale` times larger.
    let natural: CGSize
    let scale: CGFloat
    /// Settled in place: the guides and clicks only then (not while it grows in).
    let isIn: Bool
    /// The picked part and where the parts are, shared with the bar over the editor and its panels.
    let editing: ElementEditing

    @Environment(AppModel.self) private var model
    @Environment(\.displayScale) private var displayScale
    @Environment(\.self) private var environment
    @FocusState private var isFocused: Bool
    @State private var hovered: ElementID?
    @State private var drag: Drag?
    @State private var resize: ElementResize?
    /// The handle under the pointer, and whose.
    @State private var hoveredHandle: HandleHit?
    /// The press began off every part: the drag moves nothing.
    @State private var pressMissed = false
    @GestureState private var isDragging = false
    /// While Customize grows in or out (a scale around the editor and the widget), the zoomed
    /// picture drawn once: drawn live, a changing scale had it drawn again on the CPU in every frame
    /// (`SharpZoom.still`) — as long as it is the widget: one changed meanwhile is drawn as it is.
    @State private var still: (widget: IslandWidget, image: CGImage)?
    @State private var stillGeneration = 0
    /// The widget as the editor draws it while a part of a line is placed in the panel under it:
    /// the enlarged widget is one picture drawn on the CPU and put on screen dot by dot (~40 ms for
    /// a widget across the panel, measured) — at every step of that drag it left the panel, the
    /// thing being dragged, six steps a second. It follows now and then instead, and at the end.
    @State private var held: IslandWidget?

    /// The parts being moved, one or several together, and how.
    private struct Drag {
        var ids: Set<ElementID>
        var geometry: ElementDrag

        var move: CGSize { CGSize(width: geometry.offset.x, height: geometry.offset.y) }
    }

    struct HandleHit: Equatable {
        var id: ElementID
        var handle: ResizeHandle
    }

    /// A handle answers this far from its middle, on screen.
    private static let handleReach: CGFloat = 6
    /// Off a small part (a button), a press this near it still picks it, in the widget's points.
    private static let reach: CGFloat = 3
    /// How far past a line the pointer goes before the part lets go of it, on screen.
    /// 64 % less than the 6 points it was (60 %, then 10 % less again): lines hold a part only
    /// lightly.
    private static let release: CGFloat = 2.16
    static let pictureInterval: Duration = .milliseconds(160)
    static let pictureMargin: CGFloat = 48

    var body: some View {
        let edited = shown
        GeometryReader { proxy in
            let origin = origin(in: proxy.size)
            // As sharp as it is shown, its glass buttons' glass drawn as it is (`SharpZoom`); while
            // it grows in or out, the picture drawn once (`still`).
            let picture = still.flatMap { $0.widget == edited.widget ? $0.image : nil }
            SharpZoom(widget: edited.widget, still: picture,
                      drawn: Self.pictured(natural: natural, scale: scale, in: proxy.size, displayScale: displayScale)) { pass in
                zoomed(pass, edited, in: proxy.size)
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
            // (Over a still only the glass is drawn, which knows a part of it: `holdStill` told all of it.)
            .onPreferenceChange(ShownWidgetKey.self) { if picture == nil { editing.shown = $0 } }
            .onChange(of: isIn, initial: true) { _, isIn in holdStill(edited, isIn: isIn, size: proxy.size) }
            // Growing into place outside the sharp picture: inside it, every frame of the spring drew
            // the whole enlarged widget again on the CPU (~10 ms a frame for ~30 frames, measured).
            // The picture is drawn once at its final size and scaled about the same centre.
            .scaleEffect(isIn ? 1 : 0.9)
            .allowsHitTesting(false)
            .overlay {
                ElementGuides(frames: edited.frames, edges: edited.edges, active: activeGuide(edited), selected: editing.selected,
                              grouped: editing.group,
                              hovered: hovered, handles: handleTargets, natural: natural, scale: scale, origin: origin)
                    .equatable()
                    .opacity(isIn ? 1 : 0)
                    .allowsHitTesting(false)
            }
            .overlay { tour(edited, origin: origin) }
            .contentShape(Rectangle())
            .gesture(dragGesture(origin: origin))
            .finishingCancelledDrag(isDragging) { finish() }
            .onContinuousHover { phase in
                switch phase {
                case .active(let location):
                    hoveredHandle = handle(at: location, origin: origin)
                    hovered = hoveredHandle?.id ?? part(at: location, origin: origin)
                case .ended:
                    hovered = nil
                    hoveredHandle = nil
                }
            }
            .pointerStyle(pointer)
        }
        .onChange(of: editing.isPlacingInnerPart) { _, placing in held = placing ? edited.widget : nil }
        .task(id: editing.isPlacingInnerPart) {
            guard editing.isPlacingInnerPart else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: Self.pictureInterval)
                guard !Task.isCancelled, editing.isPlacingInnerPart else { return }
                let now = shown.widget
                if held != now { held = now }
            }
        }
        .focusable()
        .focused($isFocused)
        .focusEffectDisabled()
        .onKeyPress(keys: [.upArrow, .downArrow, .leftArrow, .rightArrow], phases: [.down, .repeat]) { press in
            nudge(press) ? .handled : .ignored
        }
        // ⌘C ⌘V: the picked part copied, then pasted (`IslandWidget.paste`).
        .onKeyPress(phases: .down) { press in
            guard press.modifiers == .command else { return .ignored }
            switch press.characters.lowercased() {
            case "c": return copyPicked() ? .handled : .ignored
            case "v": return pasteCopied() ? .handled : .ignored
            default: return .ignored
            }
        }
        // Delete: picked shapes go, a Clipboard symbol alone, other picked parts are switched off.
        .onKeyPress(phases: .down) { press in
            let deletes = press.key == .delete || press.key == .deleteForward || press.characters == "\u{7F}" || press.characters == "\u{8}"
            return deletes && deletePicked() ? .handled : .ignored
        }
        .onDeleteCommand { _ = deletePicked() }
        // As drawn, a drag or a resize included: the inspector's frame follows it live.
        .onChange(of: edited.outlines, initial: true) { _, outlines in
            editing.parts = outlines
            // A part switched off (or gone at this size) is no longer picked.
            if let selected = editing.selected, outlines[selected] == nil { editing.selected = nil }
            if !editing.group.isSubset(of: outlines.keys) { editing.group = [] }
        }
    }

    // MARK: The widget

    /// The widget as it is stored.
    private var stored: EditedParts { editing.edited(widget, in: model) }

    /// The widget as drawn: the dragged or resized part where the gesture has it.
    private var shown: EditedParts { moved(stored) }

    private func moved(_ edited: EditedParts) -> EditedParts {
        if let drag, drag.move != .zero { return edited.moving(drag.ids, by: drag.move) }
        if let resize, resize.frame != resize.start { return edited.putting(resize.id, at: resize.frame, isSized: true) }
        return edited
    }

    /// The widget for a pass, zoomed and framed as the editor shows it.
    private func zoomed(_ pass: WidgetLayerPass, _ edited: EditedParts, in size: CGSize) -> some View {
        let widget = editing.isPlacingInnerPart ? held ?? edited.widget : edited.widget
        return IslandWidgetView(widget: widget, size: natural)
            .environment(\.widgetBoard, model.editedBoard)
            .environment(\.widgetRenderMode, .canvas)
            .environment(\.isElementEditing, true)
            .environment(\.elementOverlaps, overlaps(edited))
            // Its pictures (an app's icon) made at the resolution they are shown at.
            .environment(\.displayScale, displayScale * max(scale, 1))
            .frame(width: natural.width, height: natural.height)
            .overlay {
                // Without a background the widget has no edge of its own: a faint line shows
                // where it ends (one point thick however large it is drawn).
                if widget.background == .none, pass != .underlay {
                    let round = min(natural.width, natural.height)
                    UnevenRoundedRectangle(cornerRadii: IslandWidgetView.outerCorners(widget, size: natural, board: model.editedBoard),
                                           style: .continuous)
                        .strokeBorder(.white.opacity(0.18), lineWidth: 1 / max(scale, 0.01))
                        .frame(width: WidgetMetrics.isRound(widget) ? round : natural.width,
                               height: WidgetMetrics.isRound(widget) ? round : natural.height)
                }
            }
            .scaleEffect(scale)
            .frame(width: size.width, height: size.height)
    }

    /// The part of the editor the widget's picture is made of: the widget as large as shown and
    /// this much round it (a part dragged past its edge), no more than the editor — and in from the
    /// editor's edges by whole dots of the screen, so the picture lands on them: one between dots is
    /// put on screen by reading every dot of it from its neighbours (three times the work, measured).
    static func pictured(natural: CGSize, scale: CGFloat, in size: CGSize, displayScale: CGFloat) -> CGSize {
        func side(_ wanted: CGFloat, in room: CGFloat) -> CGFloat {
            let dots = max(displayScale, 1)
            let inset = max(((room - wanted) / 2 * dots).rounded(.down) / dots, 0)
            return room - 2 * inset
        }
        return CGSize(width: side(natural.width * scale + 2 * pictureMargin, in: size.width),
                      height: side(natural.height * scale + 2 * pictureMargin, in: size.height))
    }

    /// Customize grows in (or goes out): the picture drawn once, then live again once the scale has
    /// settled — the in's spring (`WidgetCustomizeView.animate`) with its delay; going out, it goes.
    private func holdStill(_ edited: EditedParts, isIn: Bool, size: CGSize) {
        guard size.width > 0, size.height > 0 else { return }
        still = SharpZoom<AnyView>.still(widget: edited.widget, size: size, environment: environment) { pass in
            // What it shows, told as it is drawn: the outlines are round the letters from the first frame.
            AnyView(zoomed(pass, edited, in: size).onPreferenceChange(ShownWidgetKey.self) { editing.shown = $0 })
        }.map { (edited.widget, $0) }
        stillGeneration &+= 1
        let generation = stillGeneration
        guard isIn else { return }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(WidgetCustomizeView.editorSettles))
            guard generation == stillGeneration else { return }
            still = nil
        }
    }

    /// The widget's top-leading corner in the editor.
    private func origin(in size: CGSize) -> CGPoint {
        CGPoint(x: (size.width - natural.width * scale) / 2, y: (size.height - natural.height * scale) / 2)
    }

    /// Where the parts overlap as drawn now: the one on top lifted, what of the other is under it
    /// faded (in that part's own frame).
    private func overlaps(_ edited: EditedParts) -> ElementOverlaps {
        var overlaps = ElementOverlaps()
        let ids = edited.frames.keys.sorted { $0.rawValue < $1.rawValue }
        for (index, first) in ids.enumerated() {
            for second in ids[(index + 1)...] {
                guard let a = edited.frames[first], let b = edited.frames[second] else { continue }
                let shared = a.intersection(b)
                guard !shared.isNull, shared.width > 0, shared.height > 0 else { continue }
                let (upper, lower) = edited.widget.isDrawn(first, over: second) ? (first, second) : (second, first)
                guard let frame = edited.parts[lower]?.frame else { continue }
                overlaps.lifted.insert(upper)
                overlaps.covered[lower, default: []].append(shared.offsetBy(dx: -edited.room.padding - frame.minX,
                                                                            dy: -edited.room.padding - frame.minY))
            }
        }
        return overlaps
    }

    // MARK: Lines and handles

    /// What the guides follow: the parts dragged or the one resized (as large as it is drawn: a shape grows ten
    /// times at most, however far its handle is taken).
    private func activeGuide(_ edited: EditedParts) -> EditGuide? {
        if let geometry = drag?.geometry {
            let near = geometry.nearCentres()
            return EditGuide(frame: geometry.frame, centre: geometry.centre, others: geometry.others,
                             heldX: geometry.stuckX?.feature == .centre ? nil : geometry.stuckX?.line,
                             heldY: geometry.stuckY?.feature == .centre ? nil : geometry.stuckY?.line,
                             nearCentresX: near.x, nearCentresY: near.y)
        }
        if let resize {
            return EditGuide(frame: edited.frames[resize.id] ?? resize.frame, others: resize.others,
                             heldX: resize.stuckX?.line, heldY: resize.stuckY?.line, nearCentresX: [], nearCentresY: [])
        }
        return nil
    }

    /// The parts whose handles are drawn: the one being resized, or the picked one and the one under
    /// the pointer (not while one is dragged).
    private var handleTargets: [ElementID] {
        if let resize { return [resize.id] }
        guard drag == nil else { return [] }
        // One cell that is its one part: nothing to size.
        return [editing.selected, hovered].compactMap { $0 }.reduce(into: []) { if !$0.contains($1), !widget.isFixed($1) { $0.append($1) } }
    }

    private var pointer: PointerStyle? {
        if let resize { return ResizeHandle.allCases.first { $0.horizontal == resize.horizontal && $0.vertical == resize.vertical }?.pointer }
        if drag != nil { return .grabActive }
        if let hoveredHandle { return hoveredHandle.handle.pointer }
        return hovered != nil ? .grabIdle : nil
    }

    /// The handle under `location` (in the editor), of the parts that show them: the nearest within
    /// reach, of those shown (the picked part's first) — unless the part's middle is nearer: a small one is
    /// moved by that.
    private func handle(at location: CGPoint, origin: CGPoint) -> HandleHit? {
        guard isIn, drag == nil, resize == nil else { return nil }
        for id in handleTargets {
            guard let frame = editing.parts[id] else { continue }
            let screen = CGRect(x: origin.x + frame.minX * scale, y: origin.y + frame.minY * scale,
                                width: frame.width * scale, height: frame.height * scale)
            let outline = ResizeHandle.outline(round: screen, size: ElementGuides.handleSize)
            func distance(_ point: CGPoint) -> CGFloat { hypot(point.x - location.x, point.y - location.y) }
            let middle = distance(CGPoint(x: screen.midX, y: screen.midY))
            let nearest = ResizeHandle.shown(on: screen, size: ElementGuides.handleSize)
                .map { ($0, distance($0.position(on: outline))) }
                .filter { $0.1 <= Self.handleReach && $0.1 < middle }
                .min { $0.1 < $1.1 }
            if let nearest { return HandleHit(id: id, handle: nearest.0) }
        }
        return nil
    }

    /// The part under `location` (in the editor): the smallest one there.
    private func part(at location: CGPoint, origin: CGPoint) -> ElementID? {
        let point = CGPoint(x: (location.x - origin.x) / scale, y: (location.y - origin.y) / scale)
        return editing.parts
            .filter { $0.value.insetBy(dx: -Self.reach, dy: -Self.reach).contains(point) }
            .min { $0.value.width * $0.value.height < $1.value.width * $1.value.height }?
            .key
    }

    /// The part a step of the tour wants picked: ringed here until it is; one to move or size, where it
    /// goes outlined.
    @ViewBuilder private func tour(_ edited: EditedParts, origin: CGPoint) -> some View {
        if let look = model.tour.focus?.lookPart, let frame = edited.frames[look.part] {
            Color.clear
                .frame(width: frame.width * scale, height: frame.height * scale)
                .tourAnchor(spot: .editorPart(look.part))
                .position(x: origin.x + frame.midX * scale, y: origin.y + frame.midY * scale)
                .allowsHitTesting(false)
            if look.row == .place, !model.tour.hasChosen, let goal = TourBlueprint.goal(look.part, in: edited) {
                TourPartOutline(size: CGSize(width: goal.width * scale, height: goal.height * scale))
                    .position(x: origin.x + goal.midX * scale, y: origin.y + goal.midY * scale)
                    .allowsHitTesting(false)
            }
        }
    }

    // MARK: Moving and sizing

    private func dragGesture(origin: CGPoint) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .tracking($isDragging)
            .onChanged { value in
                if drag == nil, resize == nil, !pressMissed { press(value.startLocation, origin: origin) }
                let translation = CGSize(width: value.translation.width / scale, height: value.translation.height / scale)
                if var sizing = resize {
                    let step = sizing.move(by: translation, keepsRatio: NSEvent.modifierFlags.contains(.shift) || stored.keepsShape(sizing.id))
                    resize = sizing
                    play(step)
                } else if var moving = drag {
                    let step = moving.geometry.move(by: translation)
                    drag = moving
                    play(step)
                }
            }
            .onEnded { _ in finish() }
    }

    /// What a press at `location` takes: a handle, a part (picked), or nothing.
    private func press(_ location: CGPoint, origin: CGPoint) {
        let edited = stored
        let release = max(Self.release / scale, 0.6)
        if let hit = handle(at: location, origin: origin), let start = edited.taking([hit.id]).outlines[hit.id] {
            // One not of those picked together: picked alone.
            if !editing.group.contains(hit.id) { editing.group = [] }
            editing.selected = hit.id
            isFocused = true
            resize = ElementResize(id: hit.id, horizontal: hit.handle.horizontal, vertical: hit.handle.vertical, start: start,
                                   others: edited.frames.filter { $0.key != hit.id }.map(\.value), bounds: natural, margins: margins(edited), gap: gap,
                                   release: release, least: edited.least(of: hit.id))
            hoveredHandle = nil
            return
        }
        guard isIn, let id = part(at: location, origin: origin), edited.frames[id] != nil else {
            pressMissed = true
            editing.selected = nil
            editing.group = []
            return
        }
        isFocused = true
        // ⌘-click: into the parts picked together, or out of them; nothing moves.
        if NSEvent.modifierFlags.contains(.command) {
            editing.toggle(id)
            pressMissed = true
            return
        }
        if !editing.group.contains(id) { editing.group = [] }
        editing.selected = id
        // One cell that is its one part: picked to be styled, never moved out of it.
        let ids = editing.picked.filter { !widget.isFixed($0) }
        // As they are once taken: what the guides and the snapping go by.
        let taken = edited.taking(ids)
        guard !widget.isFixed(id), let base = taken.frames(of: ids) else {
            pressMissed = true
            return
        }
        let others = taken.frames.filter { !ids.contains($0.key) }
        drag = Drag(ids: ids, geometry: ElementDrag(id: id, base: base, start: .zero, others: others.map(\.value),
                                                    size: ids.count == 1 ? taken.exact[id]?.size : nil,
                                                    centres: others.keys.compactMap { taken.exact[$0] }.map { CGPoint(x: $0.midX, y: $0.midY) },
                                                    bounds: natural, margins: margins(edited), gap: gap, release: release))
    }

    /// Where the widget's own letters start and end.
    private func margins(_ edited: EditedParts) -> CGRect {
        if let gap { return CGRect(origin: .zero, size: edited.room.outer).insetBy(dx: gap, dy: gap) }
        return edited.room.letters.offsetBy(dx: edited.room.padding, dy: edited.room.padding)
    }

    /// How far its layout keeps its parts from each other, where that is one number.
    private var gap: CGFloat? { widget.kind == .nowPlaying ? NowPlayingLayout.gap : nil }

    /// The drag over: the part stays where it was let go (stored with the widget).
    private func finish() {
        pressMissed = false
        let result = shown.widget
        if result != widget { model.editedWidgets.update(widget.id) { $0 = result } }
        resize = nil
        drag = nil
    }

    /// The picked parts a point further (ten with Shift), kept inside the widget.
    private func nudge(_ press: KeyPress) -> Bool {
        let ids = editing.picked.filter { !widget.isFixed($0) }, edited = stored.taking(ids)
        guard drag == nil, resize == nil, let frame = edited.frames(of: ids) else { return false }
        let (dx, dy): (CGFloat, CGFloat) = switch press.key {
        case .leftArrow: (-1, 0)
        case .rightArrow: (1, 0)
        case .upArrow: (0, -1)
        case .downArrow: (0, 1)
        default: (0, 0)
        }
        guard dx != 0 || dy != 0 else { return false }
        let step: CGFloat
        if press.modifiers.contains(.shift) {
            step = 10
        } else if press.modifiers.contains(.option) {
            step = 1
        } else {
            // To the next line that way (another part's edge or centre, the widget's centre), so
            // a part among close lines can be put on the one meant; a point where none is near.
            let others = edited.frames.filter { !ids.contains($0.key) }.map(\.value), exact = edited.exact.filter { !ids.contains($0.key) }.map(\.value)
            let own = edited.exact(of: ids) ?? frame
            step = dx != 0
                ? Self.nextLine(from: frame.minX, length: frame.width, direction: dx, lines: others.flatMap { [$0.minX, $0.maxX] },
                                middle: own.midX, centres: exact.map(\.midX) + [natural.width / 2])
                : Self.nextLine(from: frame.minY, length: frame.height, direction: dy, lines: others.flatMap { [$0.minY, $0.maxY] },
                                middle: own.midY, centres: exact.map(\.midY) + [natural.height / 2])
        }
        /// Inside the widget (one that reaches past an edge already comes back in by its own steps).
        func within(_ low: CGFloat, _ length: CGFloat, by move: CGFloat, _ limit: CGFloat) -> CGFloat {
            let least = min(-low, 0), most = max((limit - length).rounded(.down) - low, 0)
            return min(max(move, least), most)
        }
        let move = CGSize(width: within(frame.minX, frame.width, by: dx * step, natural.width),
                          height: within(frame.minY, frame.height, by: dy * step, natural.height))
        guard move != .zero else { return true }
        // (Onto a centre: to the last fraction.)
        let result = edited.moving(ids, by: move, isExact: step != step.rounded()).widget
        model.editedWidgets.update(widget.id) { $0 = result }
        return true
    }

    /// How far a part at `start`, `length` long, goes `direction` (±1) to put its leading edge, its
    /// centre or its trailing edge on the nearest of `lines` a whole point or more that way (within
    /// `ElementGuides.edgeReach`), or its own `middle` exactly on one of `centres`; 1 where there is none.
    static func nextLine(from start: CGFloat, length: CGFloat, direction: CGFloat, lines: [CGFloat], middle: CGFloat = 0, centres: [CGFloat] = []) -> CGFloat {
        var best: CGFloat? = centres.map { ($0 - middle) * direction }.filter { $0 >= 0.49 && $0 <= ElementGuides.edgeReach }.min()
        for line in lines {
            for feature: CGFloat in [start, start + length / 2, start + length] {
                // The leading edge where the feature lands on the line, on a whole point.
                let landed: CGFloat = (start + line - feature).rounded()
                let step: CGFloat = (landed - start) * direction
                if step >= 1, step <= ElementGuides.edgeReach, step < (best ?? .infinity) { best = step }
            }
        }
        return best ?? 1
    }

    /// A click of the trackpad for each point, a firmer one landing on a line.
    private func play(_ step: ElementDrag.Step) {
        switch step {
        case .moved: model.haptics.play(.tick)
        case .snapped: model.haptics.play(.snap)
        case .none: break
        }
    }

    // MARK: Copy, paste, delete

    /// The picked part copied (one: the one picked last).
    private func copyPicked() -> Bool {
        guard let id = editing.selected else { return false }
        // As placed at the size it has now, in whose points it is pasted.
        editing.copied = (id, WidgetPlacement.rebased(widget, in: model.editedRoom(of: widget)))
        return true
    }

    /// The part copied pasted here: a new one picked, or its look set on the parts picked; a beep
    /// where it goes nowhere.
    private func pasteCopied() -> Bool {
        guard let copied = editing.copied else { return false }
        var pasted = IslandWidget.Pasted.nothing
        withAnimation(.spring(duration: 0.35, bounce: 0.12)) {
            let after = stored.changing { pasted = $0.paste(copied.id, from: copied.widget, onto: editing.picked) }
            // A text's size with the room for it, as the inspector's slider gives it.
            let result = pasted == .styled ? editing.picked.reduce(after) { $0.styling($1) { _ in } } : after
            model.editedWidgets.update(widget.id) { $0 = result.widget }
        }
        switch pasted {
        case .added(let id):
            editing.group = []
            editing.selected = id
        case .styled: break
        case .nothing: NSSound.beep()
        }
        return true
    }

    /// Delete on the picked parts (`IslandWidget.delete`); false where nothing is picked.
    private func deletePicked() -> Bool {
        let picked = editing.picked
        guard !picked.isEmpty else { return false }
        withAnimation(.spring(duration: 0.35, bounce: 0.12)) {
            model.editedWidgets.update(widget.id) { $0.delete(picked) }
        }
        editing.selected = nil
        editing.group = []
        return true
    }
}
