import SwiftUI

/// Customize's band under the editor, while a button is picked: the button drawn large (`PartPicture`), its
/// symbol moved by dragging it (it holds to the middle lines) and sized by the eight handles round it, as
/// the editor's are (from its middle: a symbol keeps its proportions); beside it the symbol's size, its
/// edges, and putting it back in the middle.
struct ButtonSymbolPanel: View {
    let widget: IslandWidget
    let editing: ElementEditing

    @Environment(AppModel.self) private var model
    /// What a press on the button began.
    @State private var grip: Grip?
    /// Where the pointer is over the button: its cursor follows what a press there would take.
    @State private var hover: CGPoint?
    /// Held to the middle lines while dragged: drawn stronger.
    @State private var heldX = false
    @State private var heldY = false
    /// The zoom while a handle sizes the symbol: kept, so it grows under the pointer (a symbol alone, grown
    /// past its button, is shown smaller to fit).
    @State private var heldZoom: CGFloat?

    private enum Grip {
        /// The symbol moved, from this offset.
        case move(ElementOffset)
        /// The symbol sized by this handle, from this scale and half its box on screen.
        case size(PanelHandles.Handle, Double, CGSize)
    }

    /// The middle lines hold the symbol this near them, as a share of the button.
    static let snap = 0.04
    static let controlsWidth: CGFloat = 210
    private static let largestZoom: CGFloat = 7

    var body: some View {
        if let id = editing.selected, let button = editing.edited(widget, in: model).button(id) {
            HStack(spacing: 18) {
                canvas(id, button)
                controls(id, button)
                    .frame(width: Self.controlsWidth)
            }
            .padding(16)
        }
    }

    // MARK: The button, large

    private func canvas(_ id: ElementID, _ button: EditedParts.Button) -> some View {
        GeometryReader { proxy in
            let look = button.part.look, hasShape = look.material.hasShape
            let icon = button.icon.offsetBy(dx: button.part.frame.minX, dy: button.part.frame.minY)
            // A symbol alone: with the room to make it larger in.
            let target = hasShape ? button.part.frame : button.part.frame.union(icon).insetBy(dx: -4, dy: -4)
            // As large as the room allows, with room around it.
            let zoom = heldZoom ?? max(1, min((proxy.size.width - 40) / target.width, (proxy.size.height - 40) / target.height, Self.largestZoom))
            let centre = CGPoint(x: proxy.size.width / 2, y: proxy.size.height / 2)
            // The symbol's box, in the panel.
            let box = CGRect(x: centre.x + (icon.minX - target.midX) * zoom, y: centre.y + (icon.minY - target.midY) * zoom,
                             width: icon.width * zoom, height: icon.height * zoom)
            let shape = CGSize(width: button.part.frame.width * zoom, height: button.part.frame.height * zoom)
            ZStack {
                // The middle lines, stronger while the symbol holds to them.
                middleLine(from: CGPoint(x: centre.x, y: 0), to: CGPoint(x: centre.x, y: proxy.size.height), isHeld: heldX)
                middleLine(from: CGPoint(x: 0, y: centre.y), to: CGPoint(x: proxy.size.width, y: centre.y), isHeld: heldY)
                PartPicture(widget: widget, id: id, target: target, zoom: zoom, size: proxy.size)
                // The symbol's box and the handles that size it (drawn only: the one gesture below
                // finds which a press is on).
                Rectangle()
                    .strokeBorder(Color.white.opacity(0.7), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                    .frame(width: box.width + 2 * PanelHandles.pad, height: box.height + 2 * PanelHandles.pad)
                    .position(x: box.midX, y: box.midY)
                    .allowsHitTesting(false)
                PanelHandles.drawn(round: box)
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
            .contentShape(Rectangle())
            .gesture(press(id, look, scales: scales(button), shape: shape, box: box, zoom: zoom))
            .onContinuousHover { phase in
                if case .active(let point) = phase { hover = point } else { hover = nil }
            }
            .pointerStyle(pointer(box: box, canMove: hasShape))
        }
        .background(Color.white.opacity(0.03), in: .rect(cornerRadius: 12, style: .continuous))
        .clipShape(.rect(cornerRadius: 12, style: .continuous))
        .accessibilityHidden(true)
    }

    private func middleLine(from start: CGPoint, to end: CGPoint, isHeld: Bool) -> some View {
        Path { path in
            path.move(to: start)
            path.addLine(to: end)
        }
        .stroke(Color.red.opacity(isHeld ? 0.8 : 0.22), lineWidth: 1)
    }

    /// Under the pointer: a handle's resize arrows, otherwise the open hand where the symbol moves.
    private func pointer(box: CGRect, canMove: Bool) -> PointerStyle? {
        switch grip {
        case .size(let handle, _, _): return .frameResize(position: handle.position)
        case .move: return .grabActive
        case nil:
            guard let hover else { return nil }
            if let handle = PanelHandles.hit(hover, round: box) { return .frameResize(position: handle.position) }
            return canMove ? .grabIdle : nil
        }
    }

    /// One gesture for the button: a press on a handle sizes the symbol; anywhere else it moves it
    /// (with a shape to move in).
    private func press(_ id: ElementID, _ look: ButtonLook, scales: ClosedRange<Double>, shape: CGSize, box: CGRect, zoom: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                if grip == nil {
                    if let handle = PanelHandles.hit(value.startLocation, round: box) {
                        grip = .size(handle, min(look.iconScale, scales.upperBound),
                                     CGSize(width: box.width / 2 + PanelHandles.pad, height: box.height / 2 + PanelHandles.pad))
                        heldZoom = zoom
                    } else if look.material.hasShape, hypot(value.translation.width, value.translation.height) >= 1 {
                        grip = .move(look.iconOffset)
                    }
                }
                switch grip {
                case .size(let handle, let scale, let half): resize(id, by: handle, from: scale, in: scales, half: half, translation: value.translation)
                case .move(let start): move(id, from: start, in: shape, translation: value.translation)
                case nil: break
                }
            }
            .onEnded { _ in
                grip = nil
                heldZoom = nil
                heldX = false
                heldY = false
            }
    }

    /// The symbol moved by `translation` from where the press began, held to the middle lines.
    private func move(_ id: ElementID, from start: ElementOffset, in shape: CGSize, translation: CGSize) {
        var x = start.x + translation.width / max(shape.width, 1)
        var y = start.y + translation.height / max(shape.height, 1)
        heldX = abs(x) < Self.snap
        heldY = abs(y) < Self.snap
        if heldX { x = 0 }
        if heldY { y = 0 }
        updateLook(id) { $0.iconOffset = ElementOffset(x: x, y: y) }
    }

    /// A handle away from the symbol's middle makes it larger, towards it smaller — about its
    /// middle, both ways alike: a side by its own axis, a corner by both — from the handles'
    /// distance when the press began.
    private func resize(_ id: ElementID, by handle: PanelHandles.Handle, from start: Double, in scales: ClosedRange<Double>, half: CGSize,
                        translation: CGSize) {
        let width = max(half.width, 1), height = max(half.height, 1)
        var factors: [CGFloat] = []
        if handle.x != 0 { factors.append((width + CGFloat(handle.x) * translation.width) / width) }
        if handle.y != 0 { factors.append((height + CGFloat(handle.y) * translation.height) / height) }
        let factor = factors.reduce(0, +) / CGFloat(max(factors.count, 1))
        updateLook(id) { $0.iconScale = min(max((start * Double(factor) * 20).rounded() / 20, scales.lowerBound), scales.upperBound) }
    }

    /// How large its symbol may be: a dial fills its shape as it is, and is only drawn smaller in it.
    private func scales(_ button: EditedParts.Button) -> ClosedRange<Double> {
        let look = button.part.look, own = look.iconScaleRange
        return look.material.hasShape && button.part.button?.keepsFrame == true ? own.lowerBound...1 : own
    }

    // MARK: Beside it

    @ViewBuilder private func controls(_ id: ElementID, _ button: EditedParts.Button) -> some View {
        let look = button.part.look, standard = widget.standardLook(of: id), scales = scales(button), scale = min(look.iconScale, scales.upperBound)
        // The clock's dial has edges of its own: the ends of its hands and ticks.
        let hasEdges = WidgetSymbol.hasEdges(button.symbol) || widget.kind == .analogClock
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Symbol").font(.subheadline.weight(.semibold))
                Text(look.material.hasShape ? "Drag it to place it in the button; its handles size it."
                     : "The symbol alone is the button. Its handles size it.")
                    .font(.caption)
                    .foregroundStyle(SettingsPalette.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: 8) {
                Text("Size").font(.callout)
                StepSlider(Binding(get: { scale }, set: { new in
                    let snapped = (new * 20).rounded() / 20
                    if snapped != scale { updateLook(id) { $0.iconScale = snapped } }
                }), in: scales, step: 0.05) { Text("Size") }
                .labelsHidden()
                .tint(Color.islandAccent)
                ReservedWidthText(scale.formatted(.percent.precision(.fractionLength(0))),
                                  fitting: [Double(6).formatted(.percent.precision(.fractionLength(0)))])
                    .foregroundStyle(SettingsPalette.secondary)
                    .monospacedDigit()
            }
            .tourAnchor(spot: .row(id, .symbolSize))
            Text("Edges").font(.callout)
            Picker("Edges", selection: Binding(get: { look.iconEdges }, set: { edges in
                withAnimation(.spring(duration: 0.35, bounce: 0.12)) { updateLook(id) { $0.iconEdges = edges } }
            })) {
                ForEach(ButtonLook.IconEdges.allCases) { Text($0.title).tag($0) }
            }
            .choiceBar(width: Self.controlsWidth)
            .labelsHidden()
            .fixedSize()
            .help(hasEdges ? "Rounded or sharp corners on the symbol" : "This symbol keeps its own edges")
            .disabled(!hasEdges)
            Button {
                withAnimation(.spring(duration: 0.4, bounce: 0.18)) {
                    updateLook(id) {
                        $0.iconOffset = standard.iconOffset
                        $0.iconScale = standard.iconScale
                    }
                }
            } label: {
                Label("Centre", systemImage: "scope").frame(maxWidth: .infinity)
            }
            .buttonBorderShape(.capsule)
            .disabled(look.iconOffset == standard.iconOffset && look.iconScale == standard.iconScale)
            .help("The symbol back in the middle, at its own size")
        }
        .frame(maxHeight: .infinity, alignment: .center)
    }

    private func updateLook(_ id: ElementID, _ change: (inout ButtonLook) -> Void) {
        model.editedWidgets.update(widget.id) { widget in
            var look = widget.buttonLook(of: id)
            change(&look)
            look.sanitize()
            widget.setButtonLook(look, of: id)
        }
    }
}
