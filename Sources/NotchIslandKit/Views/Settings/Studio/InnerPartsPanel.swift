import SwiftUI

/// Customize's band under the editor while a line, a ring or a ruler is picked: the drawing enlarged
/// (`PartPicture`), what is inside it placed and sized on its own. The line (or the ring) and each text in it
/// — a time, a load's name, the ruler's unit — is picked by a click (the one under the pointer, or the
/// nearest within a few points), moved by dragging it, holding to the others' edges and centres as the
/// editor's parts do, and sized by the eight handles round it: a text gets a box its letters fill, the line
/// its length and thickness. Beside it its size and place in numbers, and putting it back. None of it moves
/// the parts around the drawing.
struct InnerPartsPanel: View {
    let widget: IslandWidget
    let editing: ElementEditing
    let id: ElementID

    @Environment(AppModel.self) private var model
    /// Where each part is seen, in the picture's points, and what it shows there.
    @State private var frames: [InnerPart: CGRect] = [:]
    @State private var shown = ShownWidget()
    /// What a press on the picture began.
    @State private var grip: Grip?
    /// Where the pointer is over the picture: its cursor follows what a press there would take.
    @State private var hover: CGPoint?

    private enum Grip {
        /// A part dragged, from where it was.
        case move(InnerPart, ElementDrag)
        case size(Sizing)
        /// Pressed where there is no part.
        case missed
    }

    /// A part sized by a handle: what it was when that began.
    private struct Sizing {
        let part: InnerPart
        let handle: PanelHandles.Handle
        var geometry: ElementResize
        /// The line's look then.
        let look: ProgressLook
        /// A text as placed then, and how far its own points are from the drawing's.
        let text: PlacedPart?
        let shift: CGSize
    }

    static let controlsWidth: CGFloat = 214
    private static let largestZoom: CGFloat = 6
    /// Off a part, a press this near it (on screen) still picks it.
    private static let reach: CGFloat = 6
    /// As the editor's: lines hold a part lightly.
    private static let release: CGFloat = 2.16

    /// The picture: how large the drawing is in it, and where.
    private struct Stage: Equatable {
        /// The drawing in the widget, in its points.
        var target: CGRect
        var zoom: CGFloat
        var size: CGSize

        /// The drawing in the picture.
        var bounds: CGRect {
            CGRect(x: (size.width - target.width * zoom) / 2, y: (size.height - target.height * zoom) / 2,
                   width: target.width * zoom, height: target.height * zoom)
        }

        /// In the drawing's own points, from its top-left corner.
        func local(_ rect: CGRect) -> CGRect {
            CGRect(x: (rect.minX - bounds.minX) / zoom, y: (rect.minY - bounds.minY) / zoom, width: rect.width / zoom, height: rect.height / zoom)
        }
    }

    var body: some View {
        let edited = editing.edited(widget, in: model)
        if let part = edited.parts[id] {
            let target = part.frame.offsetBy(dx: edited.room.padding, dy: edited.room.padding)
            let isRing = edited.isRound(id)
            GeometryReader { proxy in
                let size = CGSize(width: max(proxy.size.width - Self.controlsWidth - 14, 1), height: proxy.size.height)
                // As large as the room allows, a little in from its edges.
                let zoom = max(0.5, min((size.width - 40) / max(target.width, 1), (size.height - 32) / max(target.height, 1), Self.largestZoom))
                let stage = Stage(target: target, zoom: zoom, size: size)
                HStack(spacing: 14) {
                    canvas(stage, isRing: isRing)
                    controls(stage, isRing: isRing)
                        .frame(width: Self.controlsWidth)
                }
            }
            .padding(16)
        }
    }

    // MARK: The drawing, large

    private func canvas(_ stage: Stage, isRing: Bool) -> some View {
        let seen = seen(stage)
        return ZStack(alignment: .topLeading) {
            // A part being dragged is drawn by itself over the picture, which is drawn without it: each is a
            // picture made on the CPU, so neither is made again while the drag goes on — the part's own is
            // only moved, by its layer. The widget is set once, when the drag ends.
            if case .move(let part, let drag)? = grip, drag.offset != .zero {
                picture(stage, .hiding(part)).equatable()
                picture(stage, .only(part)).equatable()
                    .offset(x: drag.offset.x * stage.zoom, y: drag.offset.y * stage.zoom)
            } else {
                picture(stage, .all).equatable()
            }
            guides(stage)
            ForEach(Array(seen.keys), id: \.self) { part in
                if let frame = seen[part] {
                    let isPicked = editing.innerPart == part
                    Rectangle()
                        .strokeBorder(Color.white.opacity(isPicked ? 0.85 : 0.18), style: StrokeStyle(lineWidth: 1, dash: isPicked ? [] : [3, 3]))
                        .frame(width: frame.width + 4, height: frame.height + 4)
                        .position(x: frame.midX, y: frame.midY)
                }
            }
            if let part = editing.innerPart, let frame = seen[part] { PanelHandles.drawn(round: frame) }
        }
        .frame(width: stage.size.width, height: stage.size.height)
        .allowsHitTesting(false)
        .overlay {
            // One gesture for all of it: a handle first, then a part, then nothing.
            Color.clear
                .contentShape(Rectangle())
                .gesture(press(stage, isRing: isRing))
                .onContinuousHover { phase in
                    if case .active(let point) = phase { hover = point } else { hover = nil }
                }
                .pointerStyle(pointer(stage))
        }
        .coordinateSpace(.named(InnerPartFramesKey.space))
        .onPreferenceChange(InnerPartFramesKey.self) { frames = $0 }
        .onPreferenceChange(ShownWidgetKey.self) { shown = $0 }
        .background(Color.white.opacity(0.03), in: .rect(cornerRadius: 12, style: .continuous))
        .clipShape(.rect(cornerRadius: 12, style: .continuous))
        .accessibilityHidden(true)
    }

    private func picture(_ stage: Stage, _ filter: InnerPartFilter) -> PartPicture {
        PartPicture(widget: widget, id: id, target: stage.target, zoom: stage.zoom, size: stage.size, inner: filter)
    }

    /// The parts it has, in the order they are listed.
    private var parts: [InnerPart] {
        (widget.kind.spec.rulers.contains(id) ? [] : [.line]) + widget.innerTexts(of: id).map { .text($0) }
    }

    /// Each part where it is seen in the picture: a text without a box where its box would be, the one being
    /// dragged where its own picture has been moved to.
    private func seen(_ stage: Stage) -> [InnerPart: CGRect] {
        parts.reduce(into: [:]) { result, part in
            guard var frame = frames[part] else { return }
            if case .move(part, let drag)? = grip { frame = frame.offsetBy(dx: drag.offset.x * stage.zoom, dy: drag.offset.y * stage.zoom) }
            result[part] = frame
        }
    }

    /// `part` in the drawing's own points, on whole ones.
    private func local(_ part: InnerPart, _ stage: Stage) -> CGRect? {
        seen(stage)[part].map { EditedParts.whole(stage.local($0)) }
    }

    /// While a part is dragged or sized: the lines it holds to (yellow), the others' edges near it, the
    /// centres it is on (blue), and the drawing's own middle (red).
    private func guides(_ stage: Stage) -> some View {
        Canvas { context, size in
            guard let guide = guide else { return }
            let bounds = stage.bounds, zoom = stage.zoom
            func across(_ value: CGFloat, _ color: Color) {
                let x = (bounds.minX + value * zoom).rounded() + 0.5
                context.stroke(Path { $0.move(to: CGPoint(x: x, y: 0)); $0.addLine(to: CGPoint(x: x, y: size.height)) }, with: .color(color), lineWidth: 1)
            }
            func down(_ value: CGFloat, _ color: Color) {
                let y = (bounds.minY + value * zoom).rounded() + 0.5
                context.stroke(Path { $0.move(to: CGPoint(x: 0, y: y)); $0.addLine(to: CGPoint(x: size.width, y: y)) }, with: .color(color), lineWidth: 1)
            }
            let frame = guide.frame
            func isNear(_ edge: CGFloat, _ own: [CGFloat]) -> Bool { own.contains { abs($0 - edge) <= ElementGuides.edgeReach } }
            for edge in Set(guide.others.flatMap { [$0.minX, $0.maxX] })
            where edge == guide.heldX || isNear(edge, [frame.minX, frame.midX, frame.maxX]) {
                across(edge, .yellow.opacity(edge == guide.heldX ? 0.9 : 0.3))
            }
            for edge in Set(guide.others.flatMap { [$0.minY, $0.maxY] })
            where edge == guide.heldY || isNear(edge, [frame.minY, frame.midY, frame.maxY]) {
                down(edge, .yellow.opacity(edge == guide.heldY ? 0.9 : 0.3))
            }
            for centre in guide.nearCentresX { across(centre, .blue) }
            for centre in guide.nearCentresY { down(centre, .blue) }
            let middle = CGPoint(x: stage.target.width / 2, y: stage.target.height / 2)
            across(middle.x, .red.opacity(abs(frame.midX - middle.x) < 0.6 ? 1 : 0.35))
            down(middle.y, .red.opacity(abs(frame.midY - middle.y) < 0.6 ? 1 : 0.35))
        }
    }

    private var guide: EditGuide? {
        switch grip {
        case .move(_, let drag):
            let near = drag.nearCentres()
            return EditGuide(frame: drag.frame, others: drag.others, heldX: drag.stuckX?.line, heldY: drag.stuckY?.line,
                             nearCentresX: near.x, nearCentresY: near.y)
        case .size(let sizing):
            let frame = sizing.geometry.frame, others = sizing.geometry.others
            return EditGuide(frame: frame, others: others, heldX: sizing.geometry.stuckX?.line, heldY: sizing.geometry.stuckY?.line,
                             nearCentresX: others.map(\.midX).filter { abs($0 - frame.midX) < 0.99 },
                             nearCentresY: others.map(\.midY).filter { abs($0 - frame.midY) < 0.99 })
        case .missed, nil: return nil
        }
    }

    // MARK: Under the pointer

    /// The handle a press at `point` takes, round the picked part.
    private func handle(at point: CGPoint, _ stage: Stage) -> (InnerPart, PanelHandles.Handle)? {
        guard let part = editing.innerPart, let frame = seen(stage)[part], let handle = PanelHandles.hit(point, round: frame) else { return nil }
        return (part, handle)
    }

    /// The part under `point`: the smallest whose box holds it, or the nearest within reach.
    private func part(at point: CGPoint, _ stage: Stage) -> InnerPart? {
        let seen = seen(stage)
        let holding = seen.filter { $0.value.insetBy(dx: -3, dy: -3).contains(point) }
        if let smallest = holding.min(by: { $0.value.width * $0.value.height < $1.value.width * $1.value.height }) { return smallest.key }
        func distance(_ rect: CGRect) -> CGFloat {
            hypot(max(rect.minX - point.x, 0, point.x - rect.maxX), max(rect.minY - point.y, 0, point.y - rect.maxY))
        }
        return seen.filter { distance($0.value) <= Self.reach }.min { distance($0.value) < distance($1.value) }?.key
    }

    /// A handle's resize arrows, a part's open hand, a held one's closed.
    private func pointer(_ stage: Stage) -> PointerStyle? {
        switch grip {
        case .size(let sizing): return .frameResize(position: sizing.handle.position)
        case .move: return .grabActive
        case .missed: return nil
        case nil:
            guard let hover else { return nil }
            if let (_, handle) = handle(at: hover, stage) { return .frameResize(position: handle.position) }
            return part(at: hover, stage) == nil ? nil : .grabIdle
        }
    }

    /// A press on a handle of the picked part sizes it; elsewhere it picks the part under it (or the
    /// nearest within reach) and a drag moves it; a press on none picks none.
    private func press(_ stage: Stage, isRing: Bool) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                if grip == nil { begin(at: value.startLocation, stage) }
                let move = CGSize(width: value.translation.width / stage.zoom, height: value.translation.height / stage.zoom)
                switch grip {
                case .size(var sizing):
                    if !editing.isPlacingInnerPart { editing.isPlacingInnerPart = true }
                    let step = sizing.geometry.move(by: move)
                    grip = .size(sizing)
                    // A press alone sizes nothing: it gave a text a box of its own.
                    if step != .none { apply(sizing, isRing: isRing) }
                case .move(let part, var drag) where hypot(value.translation.width, value.translation.height) >= 2:
                    drag.move(by: move)
                    grip = .move(part, drag)
                    DragPace.shared.step()
                default: break
                }
            }
            .onEnded { _ in
                switch grip {
                case .move(let part, let drag) where drag.offset != .zero:
                    // Where the drag left it, set once.
                    DragPace.shared.end("inner part")
                    change { move(part, by: CGSize(width: drag.offset.x, height: drag.offset.y), in: &$0) }
                case .missed: pick(nil)
                default: break
                }
                grip = nil
                if editing.isPlacingInnerPart { editing.isPlacingInnerPart = false }
            }
    }

    private func begin(at point: CGPoint, _ stage: Stage) {
        if let (part, handle) = handle(at: point, stage), let sizing = sizing(part, handle, stage) {
            grip = .size(sizing)
            return
        }
        guard let part = part(at: point, stage), let frame = local(part, stage) else {
            grip = .missed
            return
        }
        pick(part)
        grip = .move(part, ElementDrag(id: id, base: frame, start: .zero, others: others(than: part, stage), bounds: stage.target.size,
                                       release: max(Self.release / stage.zoom, 0.6)))
    }

    private func others(than part: InnerPart, _ stage: Stage) -> [CGRect] { parts.filter { $0 != part }.compactMap { local($0, stage) } }

    private func pick(_ part: InnerPart?) {
        withAnimation(.spring(duration: 0.25)) { editing.innerPart = part }
    }

    // MARK: Changing it

    private func change(_ change: (inout IslandWidget) -> Void) { model.editInPoints(widget, change) }

    private func move(_ part: InnerPart, by move: CGSize, in widget: inout IslandWidget) {
        let offset = widget.offset(of: part, in: id)
        // (As it was shown: on a centre, that is to the half point.)
        widget.setOffset(ElementOffset(x: offset.x + move.width, y: offset.y + move.height), of: part, in: id)
    }

    /// Everything a resize starts from: a text without a box from the one its letters fill, what hangs under
    /// them too.
    private func sizing(_ part: InnerPart, _ handle: PanelHandles.Handle, _ stage: Stage) -> Sizing? {
        let edited = editing.edited(widget, in: model)
        guard let seen = frames[part].map(stage.local), let placed = edited.parts[id] else { return nil }
        var start = seen, text: PlacedPart?, shift = CGSize.zero
        if let id = part.text {
            guard case .text(let words, let inner, _)? = shown.parts[id] else { return nil }
            let own = WidgetText.seen(inner, text: words)
            shift = CGSize(width: seen.minX - own.minX, height: seen.minY - own.minY)
            if !inner.isBox { start = WidgetText.box(for: inner, text: words).offsetBy(dx: shift.width, dy: shift.height) }
            text = inner
        }
        let whole = EditedParts.whole(start)
        // A line as thin as the Thickness slider makes it; anything else as small as in the editor.
        let least = part == .line && !edited.isRound(id) ? (whole.height * ProgressLook.barThicknesses.lowerBound / placed.line.barThickness).rounded(.up)
            : ElementResize.minimum
        let geometry = ElementResize(id: id, horizontal: handle.x, vertical: handle.y, start: whole, others: others(than: part, stage),
                                     bounds: stage.target.size, release: max(Self.release / stage.zoom, 0.6),
                                     least: CGSize(width: ElementResize.minimum, height: least))
        return Sizing(part: part, handle: handle, geometry: geometry, look: placed.line, text: text, shift: shift)
    }

    /// The part as `sizing` has it now: a text in a box there; the line that long and thick; a ring as large,
    /// the handle's opposite side where it was.
    private func apply(_ sizing: Sizing, isRing: Bool) {
        let frame = sizing.geometry.frame, start = sizing.geometry.start
        guard start.width > 0, start.height > 0 else { return }
        change { widget in
            if let text = sizing.text {
                widget.setBox(frame.offsetBy(dx: -sizing.shift.width, dy: -sizing.shift.height), of: text, in: id)
                return
            }
            let old = sizing.look
            var look = widget.progressLook(of: id)
            if isRing {
                let factor = sizing.handle.x != 0 ? frame.width / start.width : frame.height / start.height
                let lengths = ProgressLook.barLengths
                look.barLength = min(max(old.barLength * Double(factor), lengths.lowerBound), lengths.upperBound)
                let grown = start.width * CGFloat(look.barLength / old.barLength - 1) / 2
                look.barOffset = ElementOffset(x: Self.halves(old.barOffset.x + CGFloat(sizing.handle.x) * grown),
                                               y: Self.halves(old.barOffset.y + CGFloat(sizing.handle.y) * grown))
            } else {
                look.barLength = old.barLength * Double(frame.width / start.width)
                look.barThickness = old.barThickness * Double(frame.height / start.height)
                // The line is laid out from its leading end and thickened about its middle.
                look.barOffset = ElementOffset(x: (old.barOffset.x + frame.minX - start.minX).rounded(),
                                               y: Self.halves(old.barOffset.y + frame.midY - start.midY))
            }
            look.sanitize()
            widget.setProgressLook(look, of: id)
        }
    }

    /// On half points: a middle, of what is a whole point larger or smaller at a step — on whole ones, the side
    /// left in place went back and forth.
    private static func halves(_ value: Double) -> Double { (value * 2).rounded() / 2 }

    /// The part this wide or tall, its top-left corner kept.
    private func size(_ part: InnerPart, width: CGFloat? = nil, height: CGFloat? = nil, _ stage: Stage, isRing: Bool) {
        guard var sizing = sizing(part, PanelHandles.Handle(x: width == nil ? 0 : 1, y: height == nil ? 0 : 1), stage) else { return }
        let start = sizing.geometry.start
        sizing.geometry = ElementResize(id: id, horizontal: 1, vertical: 1,
                                        start: CGRect(origin: start.origin, size: CGSize(width: max(width ?? start.width, 1), height: max(height ?? start.height, 1))),
                                        others: [], bounds: stage.target.size)
        guard sizing.text == nil else { return apply(sizing, isRing: isRing) }
        change { widget in
            var look = widget.progressLook(of: id)
            if let width { look.barLength *= Double(width / max(start.width, 1)) }
            // A ring is as tall as it is wide.
            if let height { if isRing { look.barLength *= Double(height / max(start.height, 1)) } else { look.barThickness *= Double(height / max(start.height, 1)) } }
            look.sanitize()
            widget.setProgressLook(look, of: id)
        }
    }

    // MARK: Beside it

    @ViewBuilder private func controls(_ stage: Stage, isRing: Bool) -> some View {
        let isRuler = widget.kind.spec.rulers.contains(id)
        VStack(alignment: .leading, spacing: 8) {
            if isRuler { unitSwitch }
            if let part = editing.innerPart, parts.contains(part) {
                let frame = local(part, stage)
                HStack(spacing: 2) {
                    Text(title(of: part, isRing: isRing)).font(.subheadline.weight(.semibold))
                    Spacer(minLength: 8)
                    if widget.isPlaced(part, in: id) {
                        InspectorAction("Put Back", "arrow.uturn.backward", help: "Put it back where the widget has it, at its own size") {
                            change { $0.putBack(part, in: id) }
                        }
                        .padding(.vertical, -6)
                    }
                }
                Group {
                    FrameNumbers(part: part, values: [("W", frame?.width, { size(part, width: $0, stage, isRing: isRing) }),
                                                      ("H", frame?.height, { size(part, height: $0, stage, isRing: isRing) })])
                    FrameNumbers(part: part, values: [("X", frame?.minX, { x in frame.map { old in change { move(part, by: CGSize(width: x - old.minX, height: 0), in: &$0) } } }),
                                                      ("Y", frame?.minY, { y in frame.map { old in change { move(part, by: CGSize(width: 0, height: y - old.minY), in: &$0) } } })])
                }
                .disabled(frame == nil)
                sizes(of: part, isRing: isRing)
            } else if !isRuler || widget.shows(.rulerUnit) {
                // A level's line or ring has no texts in it.
                let isAlone = parts == [.line]
                if !isRuler { Text(isAlone ? (isRing ? "Ring" : "Line") : isRing ? "Ring and texts" : "Line and texts").font(.subheadline.weight(.semibold)) }
                InspectorCaption(isRuler ? "Click the name to pick it: then drag it, or size it by its handles."
                                 : isAlone ? (isRing ? "Click the ring to pick it: then drag it, or size it by its handles."
                                              : "Click the line to pick it: then drag it, or size it by its handles.")
                                 : isRing ? "Click the ring or a text in it to pick it: then drag it, or size it by its handles."
                                 : "Click the line or a text to pick it: then drag it, or size it by its handles.")
            } else {
                InspectorCaption("The unit beside the marker: min, or hr and sec where the timer sets them too.")
            }
        }
        .frame(maxHeight: .infinity, alignment: .center)
    }

    private var unitSwitch: some View {
        HStack {
            Text("Unit name").font(.subheadline.weight(.semibold))
            Spacer(minLength: 8)
            Toggle("Unit name", isOn: Binding(get: { widget.shows(.rulerUnit) }, set: { on in
                change { if on { $0.options.insert(.rulerUnit) } else { $0.options.remove(.rulerUnit) } }
                if !on { pick(nil) }
            }))
            .toggleStyle(.switch)
            .tint(Color.islandControlAccent)
            .labelsHidden()
            .controlSize(.small)
        }
    }

    /// The line's length and thickness, or a text's letters: as large as set, or as its room lets them be.
    @ViewBuilder private func sizes(of part: InnerPart, isRing: Bool) -> some View {
        if let text = part.text {
            if let told = shown.parts[text], case .text(_, _, let points) = told {
                let size = widget.textStyle(of: text).size, drawn = min(size ?? .infinity, Double(points)), least = Double(TextFit.lowest)
                InspectorSize(size: size.map { min($0, drawn) }, now: drawn, in: least...max(told.most ?? 0, drawn, least + 1), auto: "Auto: as large as the widget has it") { size in
                    change { widget in
                        var style = widget.textStyle(of: text)
                        style.size = size
                        widget.setTextStyle(style, of: text)
                    }
                }
            }
        } else {
            let look = widget.progressLook(of: id)
            InspectorRows {
                InspectorSlider.share(isRing ? "Size" : "Length", look.barLength, in: ProgressLook.barLengths) { length in
                    set { $0.barLength = length }
                }
                InspectorSlider.share("Thickness", look.barThickness, in: ProgressLook.barThicknesses) { thickness in
                    set { $0.barThickness = thickness }
                }
            }
        }
    }

    private func set(_ change: (inout ProgressLook) -> Void) {
        self.change { widget in
            var look = widget.progressLook(of: id)
            change(&look)
            widget.setProgressLook(look, of: id)
        }
    }

    private func title(of part: InnerPart, isRing: Bool) -> String {
        guard let text = part.text else { return isRing ? String(localized: "Ring") : String(localized: "Line") }
        return ProgressLook.Part.allCases.first { $0.textID(in: id) == text }?.title(in: id) ?? widget.title(of: text)
    }
}

/// How fast a drag's steps are taken, for the log: "inner part drag: 212 steps in 4.9 s (43 a second)".
/// A drag that stutters is one whose steps each take longer than a frame; this says how many there were.
@MainActor final class DragPace {
    static let shared = DragPace()

    private var steps = 0
    private var began: TimeInterval = 0
    private var last: TimeInterval = 0

    func step() {
        let now = ProcessInfo.processInfo.systemUptime
        if steps == 0 { began = now }
        steps += 1
        last = now
    }

    func end(_ what: String) {
        defer { steps = 0 }
        guard steps >= 10, last > began else { return }
        let seconds = last - began
        Log.app.notice("\(what, privacy: .public) drag: \(self.steps) steps in \(seconds, format: .fixed(precision: 1)) s (\(Int(Double(self.steps - 1) / seconds)) a second)")
    }
}
