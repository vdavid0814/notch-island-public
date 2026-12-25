import CoreGraphics
import Foundation

/// Where everything on a widget is, and how large, as Customize left it at one size — not its colours, its type or
/// what it is made of: those are the widget's at every size.
///
/// A widget keeps one for each size it was arranged at (`IslandWidget.arrangements`): resized and changed there, then
/// back at the size it had, it stands exactly as it was left — as it comes, where nothing was set. At any other size the
/// nearest one is taken along (`WidgetPlacement`).
nonisolated struct WidgetArrangement: Sendable, Codable, Hashable {
    /// The size it was made at, in cells, and in points where that is known (`IslandWidget.designPoints`).
    var size: GridSize
    var points: CGSize?
    /// The parts something was set on.
    var parts: [Part]
    /// Elements off at this size alone (`IslandWidget.leftOut`); nil: none.
    var leftOut: [ElementID]?
    /// What was on it then (`IslandWidget.arrangedLook`).
    var look: Look?

    /// Nothing was arranged.
    var isEmpty: Bool { parts.isEmpty && leftOut == nil }

    /// The most sizes one widget keeps; the longest unused goes first.
    static let limit = 12

    /// What the room of every part goes by, beside the widget's size: what is switched on, and the buttons as they are drawn.
    nonisolated struct Look: Sendable, Codable, Hashable {
        nonisolated struct Button: Sendable, Codable, Hashable {
            var id: ElementID
            var look: ButtonLook
        }

        var shown: [ElementID]
        var buttons: [Button]
    }

    /// What was set on one part; nil: nothing.
    nonisolated struct Part: Sendable, Codable, Hashable {
        var id: ElementID
        var offset: ElementOffset?
        var scale: ElementScale?
        /// Its box is one the editor gave it (`IslandWidget.held`); nil: not.
        var held: Bool?
        var text: Text?
        var line: Line?
        var unit: ElementOffset?
        var button: Button?
        var fit: ImageLook.Fit?
    }

    /// How a text is set in its place (`TextStyle`).
    nonisolated struct Text: Sendable, Codable, Hashable {
        var size: Double?
        var maxLines: Int?
        var alignment: TextStyle.Alignment?
        var vertical: TextStyle.VerticalAlignment?
        var overflow: TextStyle.Overflow?
        var box: TextStyle.BoxSize?

        init(_ style: TextStyle) {
            (size, maxLines, alignment, vertical, overflow, box) = (style.size, style.maxLines, style.alignment, style.verticalAlignment, style.overflow, style.box)
        }

        func applied(to style: TextStyle) -> TextStyle {
            var style = style
            (style.size, style.maxLines, style.alignment, style.verticalAlignment, style.overflow, style.box) = (size, maxLines, alignment, vertical, overflow, box)
            return style
        }
    }

    /// Where a line and its texts are, and how long and thick it is (`ProgressLook`).
    nonisolated struct Line: Sendable, Codable, Hashable {
        var bar: ElementOffset
        var elapsed: ElementOffset
        var remaining: ElementOffset
        var length: Double
        var thickness: Double

        init(_ look: ProgressLook) {
            (bar, elapsed, remaining, length, thickness) = (look.barOffset, look.elapsedOffset, look.remainingOffset, look.barLength, look.barThickness)
        }

        func applied(to look: ProgressLook) -> ProgressLook {
            var look = look
            (look.barOffset, look.elapsedOffset, look.remainingOffset, look.barLength, look.barThickness) = (bar, elapsed, remaining, length, thickness)
            return look
        }
    }

    /// How large a button's shape and its symbol are, and where that is in it (`ButtonLook`).
    nonisolated struct Button: Sendable, Codable, Hashable {
        /// A circle or a capsule: some buttons come as one on a narrow widget and as the other on a wide one.
        var shape: ButtonLook.Shape
        var size: Double
        var iconScale: Double
        var iconOffset: ElementOffset

        init(_ look: ButtonLook) { (shape, size, iconScale, iconOffset) = (look.shape, look.size, look.iconScale, look.iconOffset) }

        func applied(to look: ButtonLook) -> ButtonLook {
            var look = look
            (look.shape, look.size, look.iconScale, look.iconOffset) = (shape, size, iconScale, iconOffset)
            return look
        }
    }
}

nonisolated extension IslandWidget {
    /// What Customize arranged on it, as it stands now.
    var arrangement: WidgetArrangement {
        get {
            let ids = Set(offsets.keys).union(scales.keys).union(textStyles.keys).union(progressLooks.keys).union(rulerLooks.keys)
                .union(buttonLooks.keys).union(imageLooks.keys)
            func set<Value: Equatable>(_ value: Value?, _ own: Value) -> Value? { value == own ? nil : value }
            let parts = ids.sorted { $0.rawValue < $1.rawValue }.map { id in
                WidgetArrangement.Part(id: id, offset: offsets[id], scale: scales[id], held: held.contains(id) ? true : nil,
                                       text: set(textStyles[id].map(WidgetArrangement.Text.init), .init(kind.spec.standardText(of: id))),
                                       line: set(progressLooks[id].map(WidgetArrangement.Line.init), .init(kind.spec.standardLine(of: id))),
                                       unit: set(rulerLooks[id].map(\.unitOffset), .zero),
                                       button: set(buttonLooks[id].map(WidgetArrangement.Button.init), .init(standardLook(of: id, at: lookWidth))),
                                       fit: set(imageLooks[id].map(\.fit), kind.spec.standardImage(of: id).fit))
            }.filter { $0 != WidgetArrangement.Part(id: $0.id) }
            return WidgetArrangement(size: designSize ?? (hasPlacedParts ? kind.defaultSize : frame.size), points: designPoints, parts: parts,
                                     leftOut: leftOut.isEmpty ? nil : leftOut.sorted { $0.rawValue < $1.rawValue }, look: arrangedLook)
        }
        set {
            let parts = Dictionary(newValue.parts.map { ($0.id, $0) }) { first, _ in first }, movable = Set(movableElements)
            // (A shape taken away since is gone at every size.)
            offsets = parts.compactMapValues(\.offset).filter { movable.contains($0.key) }
            scales = parts.compactMapValues(\.scale).filter { movable.contains($0.key) }
            held = Set(parts.values.filter { $0.held == true }.map(\.id))
            // (One switched off since is off at every size.)
            leftOut = Set(newValue.leftOut ?? []).intersection(options)
            let width = lookWidth
            (designSize, designPoints, arrangedLook) = (newValue.size, newValue.points, newValue.look)
            // Its looks stay as they are now; what was not set on a part then is as the widget has it of its own.
            func ids<Look, Value>(_ looks: [ElementID: Look], _ value: KeyPath<WidgetArrangement.Part, Value?>) -> Set<ElementID> {
                Set(looks.keys).union(parts.values.filter { $0[keyPath: value] != nil }.map(\.id))
            }
            for id in ids(textStyles, \.text) {
                let style = (parts[id]?.text ?? .init(kind.spec.standardText(of: id))).applied(to: textStyle(of: id))
                textStyles[id] = style == kind.spec.standardText(of: id) ? nil : style
            }
            for id in ids(progressLooks, \.line) {
                setProgressLook((parts[id]?.line ?? .init(kind.spec.standardLine(of: id))).applied(to: progressLook(of: id)), of: id)
            }
            for id in ids(buttonLooks, \.button) {
                let look = buttonLooks[id] ?? standardLook(of: id, at: width)
                setButtonLook((parts[id]?.button ?? .init(standardLook(of: id, at: lookWidth))).applied(to: look), of: id)
            }
            for id in ids(rulerLooks, \.unit) {
                var look = rulerLook(of: id)
                look.unitOffset = parts[id]?.unit ?? .zero
                setRulerLook(look, of: id)
            }
            for id in ids(imageLooks, \.fit) {
                var look = imageLook(of: id)
                look.fit = parts[id]?.fit ?? kind.spec.standardImage(of: id).fit
                setImageLook(look, of: id)
            }
        }
    }

    /// What is on it now.
    var look: WidgetArrangement.Look {
        get {
            WidgetArrangement.Look(shown: options.sorted { $0.rawValue < $1.rawValue },
                                   buttons: buttonLooks.sorted { $0.key.rawValue < $1.key.rawValue }.map { .init(id: $0.key, look: $0.value) })
        }
        set {
            options = Set(newValue.shown).intersection(kind.options)
            buttonLooks = newValue.buttons.filter { kind.spec.buttons.contains($0.id) }.reduce(into: [:]) { looks, button in
                var look = button.look
                look.sanitize()
                looks[button.id] = look
            }
        }
    }

    /// Something was switched on or off, or a button is drawn another way, since its texts were placed by hand: they are fitted
    /// into the rooms they have now (`WidgetCarrying`).
    var isRelooked: Bool { arrangedLook.map { $0 != look } == true && sharingTexts.contains(where: isSetApart) }

    /// What is placed on it is that at the size it has, in `room`, with what is on it now.
    mutating func noteArranged(in room: WidgetRoom) {
        (designSize, designPoints) = (frame.size, room.outer)
        arrangedLook = sharingTexts.contains(where: isSetApart) ? look : nil
    }

    /// The size what is arranged on it now was arranged at; nil: nothing is, and nothing was elsewhere.
    var arrangedSize: GridSize? { designSize ?? (hasPlacedParts ? kind.defaultSize : nil) }

    /// Nothing was arranged on it, at any size.
    var isUnarranged: Bool { arrangements.isEmpty && arrangement.isEmpty }

    /// Changed from what it was: the first thing arranged on it, whatever did that, is for the size it has now. With
    /// nothing arranged there is no such size: a change taken back leaves the widget as it was.
    mutating func noteArrangedSize(from before: IslandWidget) {
        guard !isLegacy, designSize == before.designSize else { return }
        if isUnarranged {
            if designSize == frame.size { (designSize, designPoints) = (nil, nil) }
            arrangedLook = nil
        } else if before.isUnarranged, designSize != frame.size {
            // (At the size it had before this one it was as it comes.)
            if let size = designSize { arrangements = [WidgetArrangement(size: size, parts: [])] }
            (designSize, designPoints, arrangedLook) = (frame.size, nil, nil)
        }
    }

    /// What is arranged on it now kept for the size that was done at: from here on it is another size's.
    mutating func keepArrangement() {
        guard let size = arrangedSize else { return }
        let now = arrangement
        arrangements.removeAll { $0.size == size }
        // (With nothing set there, too: that is how it is at that size, nothing taken along from another.)
        arrangements = Array(([now] + arrangements).prefix(WidgetArrangement.limit))
    }

    /// Arranged as it was at `size`, what is arranged now kept for its own; false: it never was at that size.
    @discardableResult
    mutating func recall(_ size: GridSize) -> Bool {
        guard arrangedSize != size, let kept = arrangements.first(where: { $0.size == size }) else { return false }
        keepArrangement()
        arrangements.removeAll { $0.size == size }
        arrangement = kept
        return true
    }

    /// On `frame` of the board: at a size it was arranged at before, exactly as it was left there.
    func landed(on frame: GridRect) -> IslandWidget {
        var widget = self
        widget.frame = frame
        guard frame.size != self.frame.size else { return widget }
        if widget.hasSongWords != hasSongWords { return landedWithOrWithoutSongWords(on: frame) }
        if !isLegacy, isUnarranged {
            // As it comes at the size it leaves: arranged at another one, it is that again once it is back.
            for id in buttonLooks.keys { widget.buttonLooks[id] = buttonLook(of: id) }
            (widget.designSize, widget.designPoints) = (self.frame.size, nil)
            return widget
        }
        // What was left out at the size it had is on again; at one it comes back to, off.
        if arrangedSize == self.frame.size { widget.options.formUnion(leftOut) }
        widget.recall(frame.size)
        if widget.arrangedSize == frame.size { widget.options.subtract(widget.leftOut) }
        return widget
    }

    /// The same widget in each arrangement it has, the one made nearest to its present size first: whichever way it
    /// came to that. (Another height is another layout sooner than another width is; of two as near, the larger.)
    var inEachArrangement: some Sequence<IslandWidget> {
        func distance(_ size: GridSize) -> (Int, Int) {
            (abs(size.width - frame.width) + 3 * abs(size.height - frame.height), -size.width * size.height)
        }
        let sizes = [arrangedSize ?? frame.size] + arrangements.map(\.size)
        return sizes.sorted { distance($0) < distance($1) }.lazy.map { size in
            var widget = self
            widget.recall(size)
            return widget
        }
    }
}
