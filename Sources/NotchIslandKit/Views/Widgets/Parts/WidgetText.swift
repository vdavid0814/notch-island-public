import SwiftUI

/// A text part of a widget, set in its room as its style says (`TextFit`): the largest letters that
/// fit, standing where its alignment puts them, up and down as well as across.
///
/// Its lines are broken and placed here, not by `Text`: what is measured is what is drawn, in the
/// widget, in Customize's editor and in the pictures.
struct WidgetText: View {
    let part: PlacedPart
    let text: String
    /// The text in parts, some faded (the timer's units not being set); joined, they are `text`.
    var segments: [LabelSegment]?
    /// The widest it comes to read now, where its layout does not know it (a world clock's time).
    var widest: String?
    /// Shorter wordings of it, from the longest: the first that fits at its full size, on the lines it is
    /// written in, is shown — in a box or at a size Customize gave it, the first set about as large as it
    /// is without one (`shown`).
    var shorter: [String] = []
    /// The widget's colour, for a text in it (`TextSlot.Tone.accent`).
    var tint: Color?
    /// A part of the text clicked (its index in `segments`).
    var onPick: ((Int) -> Void)?

    @Environment(\.isElementEditing) private var isEditing
    /// For the cover's colour alone: a dial drawn on its own (a test) has no model.
    @Environment(AppModel.self) private var model: AppModel?

    var body: some View {
        let (part, text) = Self.shown(part, text, shorter: shorter, widest: widest)
        if let slot = part.text {
            let fitted = Self.fitted(part, text: text)
            let font = TextFit.font(part.style, slot: slot, points: fitted.points)
            let pieces = Self.pieces(fitted, font: font)
            let alignment = part.style.alignment ?? slot.alignment
            PlacedLines(pieces: pieces, alignment: alignment) {
                ForEach(pieces) { piece in
                    decorated(piece, slot: slot, font: font, isLast: piece.id == pieces.count - 1)
                }
            }
            .frame(width: part.frame.width, height: part.frame.height, alignment: .topLeading)
            .background { background(fitted) }
            .overlay { picks(fitted, font: font) }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: text))
            .shows(.text(text, part: part.told, points: fitted.points), as: part.id, isEditing: isEditing)
        }
    }

    /// The part with its widest reading, and the wording that fits it.
    static func shown(_ part: PlacedPart, _ text: String, shorter: [String], widest: String? = nil) -> (PlacedPart, String) {
        let part = sized(part, widest: widest)
        guard !shorter.isEmpty, let slot = part.text else { return (part, text) }
        let style = part.style
        // On more lines than it is written in only where Customize gave it those.
        let wraps = style.maxLines != nil || part.isBox && !slot.hasEvenDigits
        let wordings = ([text] + shorter).filter { slot.lines > 1 || !$0.contains("\n") }
        /// The size `wording` is set at where it is whole and on its own lines.
        func points(_ wording: String) -> CGFloat {
            let fitted = fitted(part, text: wording)
            return !fitted.isCut && (wraps || fitted.lines.count == wording.split(separator: "\n").count) ? fitted.points : 0
        }
        guard style.isPlaced else { return (part, wordings.first { points($0) >= slot.size * 0.88 } ?? wordings.last ?? text) }
        // Its longest wording as long as that is about as large: in the box "Free" fills, "Free of 494 GB" was half
        // as large. At a size that was set, the longest whole at it.
        let largest = wordings.map(points).max() ?? 0
        let least = style.size.map { min(CGFloat($0), largest) } ?? min(slot.size, largest) * 0.8
        return (part, largest > 0 ? wordings.first { points($0) >= least - 0.01 } ?? text : text)
    }

    static func sized(_ part: PlacedPart, widest: String?) -> PlacedPart {
        guard let widest, var slot = part.text else { return part }
        var part = part
        slot.widest = widest
        part.slot.content = .text(slot)
        return part
    }

    /// How a text part is set: its letters' size and lines in its room.
    static func fitted(_ part: PlacedPart, text: String) -> FittedText {
        guard let slot = part.text else { return FittedText(points: 0, lines: [], pitch: 0, letters: .zero, capacity: 0) }
        return TextFit.fit(text, in: part.frame.size, style: part.style, slot: slot, isBox: part.isBox)
    }

    /// What the text is seen to take, in the widget's inside: its box or, without one, its letters —
    /// with its background, that. The editor's outline.
    static func seen(_ part: PlacedPart, text: String) -> CGRect {
        let frame = part.isBox ? part.frame : fitted(part, text: text).letters.offsetBy(dx: part.frame.minX, dy: part.frame.minY)
        guard let insets = part.style.background?.insets else { return frame }
        return frame.insetBy(dx: -insets.width, dy: -insets.height)
    }

    /// The box a text without one is given: its letters', what hangs under them and the widest it comes to
    /// read in it, on whole points — so it reads the same in it.
    static func box(for part: PlacedPart, text: String) -> CGRect {
        guard let slot = part.text else { return part.frame }
        let points = fitted(part, text: text).points
        let letters = [text, slot.widest].compactMap { $0 }.reduce(CGRect.null) { letters, reading in
            var own = fitted(part, text: reading).letters
            let reach = TextFit.reach(of: reading, style: part.style, slot: slot, points: points)
            own.origin.y -= reach.up
            own.size.height += reach.up + reach.down
            // (In its box it leans to the same side again.)
            own.origin.x -= TextFit.lean(of: reading, style: part.style, slot: slot, points: points)
            return letters.union(own)
        }
        return letters.offsetBy(dx: part.frame.minX, dy: part.frame.minY).integral
    }

    // MARK: The lines

    /// What is set as one `Text`: a line, or, where its words are spread, one of them.
    fileprivate struct Piece: Identifiable, Equatable {
        var id: Int
        var text: String
        var x: CGFloat
        var width: CGFloat
        var baseline: CGFloat
        var isCut: Bool
        /// Where it starts in the whole text, for its faded parts; nil where that is not known.
        var isWhole: Bool
    }

    private static func pieces(_ fitted: FittedText, font: NSFont) -> [Piece] {
        var pieces: [Piece] = []
        for line in fitted.lines {
            if line.isSpread {
                let words = line.text.split(separator: " ").map(String.init)
                let widths = words.map { TextFit.width(of: $0, font: font) }
                let gap = words.count > 1 ? (line.width - widths.reduce(0, +)) / CGFloat(words.count - 1) : 0
                var x = line.x
                for (word, width) in zip(words, widths) {
                    pieces.append(Piece(id: pieces.count, text: word, x: x, width: width, baseline: line.baseline, isCut: false, isWhole: false))
                    x += width + gap
                }
            } else {
                pieces.append(Piece(id: pieces.count, text: line.text, x: line.x, width: line.width, baseline: line.baseline, isCut: line.isCut,
                                    isWhole: fitted.lines.count == 1))
            }
        }
        return pieces
    }

    private func decorated(_ piece: Piece, slot: TextSlot, font: NSFont, isLast: Bool) -> some View {
        let style = part.style
        let color = color(style.color, slot: slot)
        let units = !piece.isCut && (isLast || slot.hasSmallUnits) ? slot.units(in: piece.text) : []
        return content(piece, color: color, units: units, unitFont: units.isEmpty ? nil : TextFit.unitFont(style, slot: slot, points: font.pointSize))
            .font(Font(font))
            .underline(style.isUnderlined)
            .strikethrough(style.isStruckThrough)
            .foregroundStyle(color)
            .lineLimit(1)
            .truncationMode(.tail)
            .fixedSize(horizontal: !piece.isCut, vertical: true)
    }

    private func content(_ piece: Piece, color: AnyShapeStyle, units: [Range<String.Index>], unitFont: NSFont?) -> Text {
        if let unitFont {
            var text = Text(verbatim: ""), end = piece.text.startIndex
            for range in units {
                let unit = Text(verbatim: String(piece.text[range])).font(Font(unitFont)).foregroundStyle(color.opacity(0.6))
                text = Text("\(text)\(Text(verbatim: String(piece.text[end..<range.lowerBound])))\(unit)")
                end = range.upperBound
            }
            return Text("\(text)\(Text(verbatim: String(piece.text[end...])))")
        }
        guard piece.isWhole, let segments, segments.contains(where: \.isFaded) else { return Text(verbatim: piece.text) }
        let faded = color.opacity(LabelSegment.fadedOpacity)
        return segments.reduce(Text(verbatim: "")) { joined, segment in
            let part = segment.isFaded ? Text(verbatim: segment.text).foregroundStyle(faded) : Text(verbatim: segment.text)
            return Text("\(joined)\(part)")
        }
    }

    private func color(_ color: TextStyle.TextColor, slot: TextSlot) -> AnyShapeStyle {
        // (Without a cover there is no colour of it: as the widget has it, not in the system's.)
        let color = color == .artwork && model?.media.coverColor == nil ? .automatic : color
        return switch color {
        case .automatic:
            switch slot.tone {
            case .primary: AnyShapeStyle(.primary)
            case .secondary: AnyShapeStyle(.secondary)
            case .accent: tint.map { AnyShapeStyle($0) } ?? AnyShapeStyle(.primary)
            }
        case .custom(let rgb): AnyShapeStyle(rgb.color)
        case .artwork: AnyShapeStyle(model?.media.coverColor.map { Color($0) } ?? .primary)
        }
    }

    // MARK: Clicks on its parts

    @ViewBuilder private func picks(_ fitted: FittedText, font: NSFont) -> some View {
        if let onPick, let segments, let line = fitted.lines.first, fitted.lines.count == 1, !line.isCut {
            GeometryReader { proxy in
                ForEach(Array(Self.spans(of: segments, in: line, font: font).enumerated()), id: \.offset) { index, span in
                    Color.clear
                        .contentShape(.rect)
                        .frame(width: max(span.upperBound - span.lowerBound, 1), height: proxy.size.height + 8)
                        .offset(x: span.lowerBound, y: -4)
                        .onTapGesture { onPick(index) }
                }
            }
        }
    }

    private static func spans(of segments: [LabelSegment], in line: FittedText.Line, font: NSFont) -> [ClosedRange<CGFloat>] {
        var start = 0
        return segments.map { segment in
            let length = (segment.text as NSString).length
            let span = TextFit.span(of: NSRange(location: start, length: length), in: line.text, font: font)
            start += length
            return (line.x + span.lowerBound)...(line.x + span.upperBound)
        }
    }

    // MARK: Behind it

    /// Its own background: round its box, or round its letters where it has any.
    @ViewBuilder private func background(_ fitted: FittedText) -> some View {
        if let background = part.style.background, part.isBox || fitted.lines.contains(where: { !$0.text.isEmpty }) {
            let frame = part.isBox ? CGRect(origin: .zero, size: part.frame.size) : fitted.letters
            ElementPlate(background: background)
                .frame(width: frame.width + 2 * background.insets.width, height: frame.height + 2 * background.insets.height)
                .position(x: frame.midX, y: frame.midY)
        }
    }
}

/// A background of a part's own: the plate, a colour or the cover's. Where it reaches two of the
/// widget's edges at a corner, it takes the widget's corner there.
struct ElementPlate: View {
    let background: ElementBackground

    @Environment(\.widgetShape) private var widgetShape
    /// For the cover's colour alone: a dial drawn on its own (a test) has no model.
    @Environment(AppModel.self) private var model: AppModel?

    var body: some View {
        GeometryReader { proxy in
            let rect = proxy.frame(in: .named(WidgetShape.space))
            UnevenRoundedRectangle(cornerRadii: Self.radii(of: rect, own: background.radius(height: rect.height), in: widgetShape), style: .continuous)
                .fill(fill)
        }
    }

    private var fill: AnyShapeStyle {
        let opacity = background.effectiveOpacity
        return switch background.kind {
        case .plate: AnyShapeStyle(.white.opacity(0.28 * opacity))
        case .colour: AnyShapeStyle((background.color?.color ?? .islandAccent).opacity(opacity))
        case .artwork: AnyShapeStyle((model?.media.artworkColor.map { Color($0) } ?? .islandAccent).opacity(opacity))
        }
    }

    /// Its own radius at every corner, but the widget's at a corner of the widget it fills.
    static func radii(of rect: CGRect, own: CGFloat, in widget: WidgetShape?) -> RectangleCornerRadii {
        guard let widget else { return .uniform(own) }
        let tolerance: CGFloat = 0.5
        let left = rect.minX <= tolerance, top = rect.minY <= tolerance
        let right = rect.maxX >= widget.size.width - tolerance, bottom = rect.maxY >= widget.size.height - tolerance
        return RectangleCornerRadii(topLeading: left && top ? widget.corners.topLeading : own,
                                    bottomLeading: left && bottom ? widget.corners.bottomLeading : own,
                                    bottomTrailing: right && bottom ? widget.corners.bottomTrailing : own,
                                    topTrailing: right && top ? widget.corners.topTrailing : own)
    }
}

/// A part of a text, faded or not (`WidgetText.segments`).
nonisolated struct LabelSegment: Equatable, Sendable {
    var text: String
    var isFaded = false

    /// How strongly a faded part is drawn.
    static let fadedOpacity = 0.45
}

/// Puts each line's text at its place: by its baseline, and by the edge its alignment holds.
private struct PlacedLines: Layout {
    let pieces: [WidgetText.Piece]
    let alignment: TextStyle.Alignment

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        proposal.replacingUnspecifiedDimensions(by: .zero)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (piece, subview) in zip(pieces, subviews) {
            let own = ProposedViewSize(width: piece.isCut ? piece.width : nil, height: nil)
            let size = subview.dimensions(in: own)
            let x: CGFloat = switch alignment {
            case .leading, .justified: piece.x
            case .center: piece.x + (piece.width - size.width) / 2
            case .trailing: piece.x + piece.width - size.width
            }
            let place = CGPoint(x: bounds.minX + x, y: bounds.minY + piece.baseline - size[VerticalAlignment.firstTextBaseline])
            // (In no room at all a line has no place, and SwiftUI stops the app at one that is not a number.)
            subview.place(at: place.x.isFinite && place.y.isFinite ? place : bounds.origin, anchor: .topLeading, proposal: own)
        }
    }

    // Nothing lines up with its lines: asked, SwiftUI would place (and measure) them all once more.
    func explicitAlignment(of guide: HorizontalAlignment, in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews,
                           cache: inout ()) -> CGFloat? { nil }
    func explicitAlignment(of guide: VerticalAlignment, in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews,
                           cache: inout ()) -> CGFloat? { nil }
}
