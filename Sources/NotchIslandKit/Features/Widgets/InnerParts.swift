import CoreGraphics

/// Something inside one of a widget's drawings that is placed on its own, in the panel under Customize's
/// editor: the line (or ring) itself, or one of its texts (`WidgetKindSpec.innerTexts`).
nonisolated enum InnerPart: Hashable, Sendable {
    case line
    case text(ElementID)

    var text: ElementID? { if case .text(let id) = self { id } else { nil } }
}

nonisolated extension IslandWidget {
    /// The texts of `part` placed on their own in the panel under the editor, in the order they are read.
    func innerTexts(of part: ElementID) -> [ElementID] {
        if kind.spec.rulers.contains(part) { return shows(.rulerUnit) ? [.rulerUnit] : [] }
        guard kind.spec.progressBars.contains(part) else { return [] }
        return ProgressLook.Part.allCases.compactMap { $0.textID(in: part) }
    }

    /// How far `inner` is from where `part` puts it.
    func offset(of inner: InnerPart, in part: ElementID) -> ElementOffset {
        if inner == .text(.rulerUnit) { return rulerLook(of: part).unitOffset }
        return Self.linePart(inner, of: part).map(progressLook(of: part).offset) ?? .zero
    }

    mutating func setOffset(_ offset: ElementOffset, of inner: InnerPart, in part: ElementID) {
        if inner == .text(.rulerUnit) {
            var look = rulerLook(of: part)
            look.unitOffset = offset
            look.sanitize()
            setRulerLook(look, of: part)
        } else if let line = Self.linePart(inner, of: part) {
            var look = progressLook(of: part)
            look.setOffset(offset, of: line)
            look.sanitize()
            setProgressLook(look, of: part)
        }
    }

    /// `text` in a box seen at `frame`, in the points of its own slot (`PlacedPart.innerText`).
    mutating func setBox(_ frame: CGRect, of text: PlacedPart, in part: ElementID) {
        guard let slot = text.text else { return }
        var style = textStyle(of: text.id)
        style.box = TextStyle.BoxSize(width: Double(max(frame.width, ElementResize.minimum)), height: Double(max(frame.height, ElementResize.minimum)))
        setTextStyle(style, of: text.id)
        let base = WidgetPlacement.boxFrame(frame.size, slot: text.slot.frame, text: slot)
        setOffset(ElementOffset(x: Double(frame.minX - base.minX), y: Double(frame.minY - base.minY)), of: .text(text.id), in: part)
    }

    /// Whether `inner` was moved or sized.
    func isPlaced(_ inner: InnerPart, in part: ElementID) -> Bool {
        if offset(of: inner, in: part) != .zero { return true }
        if let text = inner.text { return textStyles[text]?.isPlaced == true }
        let look = progressLook(of: part)
        return look.barLength != 1 || look.barThickness != 1
    }

    /// `inner` where `part` puts it, at its own size; its colours and its type stay.
    mutating func putBack(_ inner: InnerPart, in part: ElementID) {
        setOffset(.zero, of: inner, in: part)
        if let text = inner.text {
            var style = textStyle(of: text)
            (style.box, style.size) = (nil, nil)
            setTextStyle(style, of: text)
        } else {
            var look = progressLook(of: part)
            (look.barLength, look.barThickness) = (1, 1)
            setProgressLook(look, of: part)
        }
    }

    /// The text `text` of `part` as `part` sets it: its type and colour, its place and its size.
    mutating func resetText(_ text: ElementID, in part: ElementID) {
        putBack(.text(text), in: part)
        setTextStyle(kind.spec.standardText(of: text), of: text)
    }

    private static func linePart(_ inner: InnerPart, of part: ElementID) -> ProgressLook.Part? {
        guard let text = inner.text else { return .bar }
        return ProgressLook.Part.allCases.first { $0.textID(in: part) == text }
    }

    /// The widget as Customize's side panels show it: where a line's parts are and how long and
    /// thick it is (set in the panel under the editor, and shown there) left out — whether each is
    /// set at all is kept, for their Reset buttons. Two widgets alike in this differ only by a part
    /// of a line dragged or sized, which the side panels do not show: they are not gone over for
    /// it (every bar of segments in them was set up again at each step of such a drag, measured).
    var withoutLinePlacement: IslandWidget {
        guard !progressLooks.isEmpty else { return self }
        func mark(_ offset: ElementOffset) -> ElementOffset { offset == .zero ? .zero : ElementOffset(x: 1, y: 0) }
        var widget = self
        widget.progressLooks = progressLooks.mapValues { look in
            var look = look
            look.barOffset = mark(look.barOffset)
            look.elapsedOffset = mark(look.elapsedOffset)
            look.remainingOffset = mark(look.remainingOffset)
            look.barLength = look.barLength == 1 ? 1 : 0.5
            return look
        }
        return widget
    }
}
