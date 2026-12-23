import SwiftUI

/// The editor's lines (`WidgetElementEditor`), drawn on screen over the enlarged widget, one point
/// thick however large it is.
///
/// Equatable, and used so: a canvas is drawn on the CPU, all of the editor's area, each time its
/// view is gone over — at every change to the widget, though its lines only move with the parts.
struct ElementGuides: View, Equatable {
    /// Each part where it is seen, in the widget's points: on whole ones for the lines and the gaps' lengths,
    /// to the fraction for its outline and handles (half a point is two on screen here).
    let frames: [ElementID: CGRect]
    let edges: [ElementID: CGRect]
    /// The part dragged or resized.
    let active: EditGuide?
    let selected: ElementID?
    /// Parts picked together (⌘-click): each outlined as the picked one is.
    var grouped: Set<ElementID> = []
    let hovered: ElementID?
    /// The parts showing their eight handles.
    let handles: [ElementID]
    let natural: CGSize
    let scale: CGFloat
    /// The widget's top-leading corner on screen.
    let origin: CGPoint

    var body: some View {
        let frames = frames, edges = edges, drag = active, selected = selected, hovered = hovered, handles = handles, grouped = grouped
        let natural = natural, scale = scale, origin = origin
        Canvas { context, size in
            func x(_ value: CGFloat) -> CGFloat { Self.crisp(origin.x + value * scale) }
            func y(_ value: CGFloat) -> CGFloat { Self.crisp(origin.y + value * scale) }
            let widgetX = x(0)...x(natural.width), widgetY = y(0)...y(natural.height)
            func vertical(_ at: CGFloat, _ span: ClosedRange<CGFloat>, _ color: Color) {
                var path = Path()
                path.move(to: CGPoint(x: at, y: span.lowerBound))
                path.addLine(to: CGPoint(x: at, y: span.upperBound))
                context.stroke(path, with: .color(color), lineWidth: 1)
            }
            func horizontal(_ at: CGFloat, _ span: ClosedRange<CGFloat>, _ color: Color) {
                var path = Path()
                path.move(to: CGPoint(x: span.lowerBound, y: at))
                path.addLine(to: CGPoint(x: span.upperBound, y: at))
                context.stroke(path, with: .color(color), lineWidth: 1)
            }

            if let drag {
                // The other parts' edges near the dragged part's edges or centre (the ones it can
                // land on now), across the widget: each line once — edges that meet on screen (two
                // buttons' tops) as one. Every other part's edges at once were a thicket of lines.
                let frame = drag.frame
                func near(_ edge: CGFloat, _ own: [CGFloat], held: CGFloat?) -> Bool {
                    edge == held || own.contains { abs($0 - edge) <= Self.edgeReach }
                }
                let columns = Self.merged(drag.others.flatMap { [$0.minX, $0.maxX] }
                    .filter { near($0, [frame.minX, frame.midX, frame.maxX], held: drag.heldX) }
                    .map { edge in (x(edge), drag.heldX == edge) })
                let rows = Self.merged(drag.others.flatMap { [$0.minY, $0.maxY] }
                    .filter { near($0, [frame.minY, frame.midY, frame.maxY], held: drag.heldY) }
                    .map { edge in (y(edge), drag.heldY == edge) })
                for (at, held) in columns { vertical(at, widgetY, .yellow.opacity(held ? 0.9 : 0.3)) }
                for (at, held) in rows { horizontal(at, widgetX, .yellow.opacity(held ? 0.9 : 0.3)) }
                // The widget's margin, while it holds to it: no other part's edge.
                if let held = drag.heldX, !drag.others.contains(where: { $0.minX == held || $0.maxX == held }) {
                    vertical(x(held), widgetY, .yellow.opacity(0.9))
                }
                if let held = drag.heldY, !drag.others.contains(where: { $0.minY == held || $0.maxY == held }) {
                    horizontal(y(held), widgetX, .yellow.opacity(0.9))
                }
                // The centre lines its centre is on or near.
                for centre in drag.nearCentresX { vertical(x(centre), widgetY, .blue) }
                for centre in drag.nearCentresY { horizontal(y(centre), widgetX, .blue) }
            }

            // The widget's centre lines, across the editor; full strength while the dragged part's
            // centre is on them.
            let centre = drag.map { $0.centre ?? CGPoint(x: $0.frame.midX, y: $0.frame.midY) }
            let onCentreX = centre.map { abs($0.x - natural.width / 2) < 0.01 } ?? false
            let onCentreY = centre.map { abs($0.y - natural.height / 2) < 0.01 } ?? false
            vertical(x(natural.width / 2), 0...size.height, .red.opacity(onCentreX ? 1 : 0.5))
            horizontal(y(natural.height / 2), 0...size.width, .red.opacity(onCentreY ? 1 : 0.5))

            // The picked part, and the one under the pointer: a line just outside its ink.
            let together = grouped.filter { $0 != selected }.map { (Optional($0), 0.9) }
            for (id, opacity) in [(hovered == selected ? nil : hovered, 0.35), (selected, 0.9)] + together {
                guard let id, let frame = edges[id] else { continue }
                let rect = CGRect(x: x(frame.minX), y: y(frame.minY),
                                  width: x(frame.maxX) - x(frame.minX), height: y(frame.maxY) - y(frame.minY))
                context.stroke(Path(rect.insetBy(dx: -0.5, dy: -0.5)), with: .color(.white.opacity(opacity)), lineWidth: 1)
            }

            // The eight handles: small white squares on the corners and the middles of the sides.
            for id in handles {
                guard let frame = edges[id] else { continue }
                let rect = CGRect(x: x(frame.minX), y: y(frame.minY),
                                  width: x(frame.maxX) - x(frame.minX), height: y(frame.maxY) - y(frame.minY))
                    .insetBy(dx: -0.5, dy: -0.5)
                let strength = id == selected ? 1.0 : 0.6
                let outline = ResizeHandle.outline(round: rect, size: Self.handleSize)
                for handle in ResizeHandle.shown(on: rect, size: Self.handleSize) {
                    let centre = handle.position(on: outline)
                    let half = Self.handleSize / 2
                    let square = Path(roundedRect: CGRect(x: centre.x - half, y: centre.y - half, width: Self.handleSize, height: Self.handleSize),
                                      cornerRadius: 1.5)
                    context.fill(square, with: .color(.white.opacity(strength)))
                    context.stroke(square, with: .color(.black.opacity(0.6 * strength)), lineWidth: 1)
                }
            }

            // The room to its nearest neighbours (parts dragged together: round all of them), as green
            // arrows with their length; brighter where the two sides are even.
            if let subject = drag?.frame ?? selected.flatMap({ frames[$0] }) {
                let others = drag?.others ?? frames.filter { $0.key != selected }.map(\.value)
                var tags: [(frame: CGRect, text: GraphicsContext.ResolvedText, color: Color, away: CGVector)] = []
                for gap in ElementGap.around(subject, among: others) {
                    let color = Color.green.opacity(gap.isEven ? 1 : 0.75)
                    let horizontal = gap.axis == .horizontal
                    let start = horizontal ? CGPoint(x: x(gap.start), y: y(gap.across)) : CGPoint(x: x(gap.across), y: y(gap.start))
                    let end = horizontal ? CGPoint(x: x(gap.end), y: y(gap.across)) : CGPoint(x: x(gap.across), y: y(gap.end))
                    var path = Path()
                    path.move(to: start)
                    path.addLine(to: end)
                    // Heads where there is room for them.
                    if (horizontal ? end.x - start.x : end.y - start.y) > 12 {
                        for (tip, sign) in [(start, CGFloat(1)), (end, -1)] {
                            let head: CGFloat = 4
                            path.move(to: horizontal ? CGPoint(x: tip.x + sign * head, y: tip.y - head)
                                                     : CGPoint(x: tip.x - head, y: tip.y + sign * head))
                            path.addLine(to: tip)
                            path.addLine(to: horizontal ? CGPoint(x: tip.x + sign * head, y: tip.y + head)
                                                        : CGPoint(x: tip.x + head, y: tip.y + sign * head))
                        }
                    }
                    context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: gap.isEven ? 1.5 : 1, lineCap: .round))
                    // The length on a green tag beside the arrow: over it, or right of it.
                    let text = context.resolve(Text(Self.length(gap.length))
                        .font(.system(size: 10, weight: .semibold).monospacedDigit())
                        .foregroundStyle(.black))
                    let size = text.measure(in: CGSize(width: 200, height: 40))
                    let tag = CGSize(width: size.width + 8, height: size.height + 2)
                    // Wider than the gap: over the part, not over the symbols beside it.
                    let narrow = horizontal ? tag.width > end.x - start.x : tag.height > end.y - start.y
                    let centre = horizontal
                        ? CGPoint(x: (start.x + end.x) / 2,
                                  y: narrow ? y(subject.minY) - 3 - tag.height / 2 : start.y - tag.height / 2 - 4)
                        : CGPoint(x: narrow ? x(subject.maxX) + 3 + tag.width / 2 : start.x + tag.width / 2 + 5,
                                  y: (start.y + end.y) / 2)
                    tags.append((CGRect(x: centre.x - tag.width / 2, y: centre.y - tag.height / 2, width: tag.width, height: tag.height),
                                 text, color, Self.away(gap, from: subject)))
                }
                // No tag covers another: each that would moves on, away from the part (a left one
                // further left, one above further up…), until it is clear of those already placed.
                var placed: [CGRect] = []
                for index in tags.indices {
                    var frame = tags[index].frame
                    let away = tags[index].away
                    for _ in 0..<12 {
                        guard let other = placed.first(where: { $0.insetBy(dx: -3, dy: -3).intersects(frame) }) else { break }
                        let shift = away.dx < 0 ? frame.maxX + 3 - other.minX
                            : away.dx > 0 ? other.maxX + 3 - frame.minX
                            : away.dy < 0 ? frame.maxY + 3 - other.minY
                            : other.maxY + 3 - frame.minY
                        frame = frame.offsetBy(dx: away.dx * max(shift, 1), dy: away.dy * max(shift, 1))
                    }
                    tags[index].frame = frame
                    placed.append(frame)
                }
                for tag in tags {
                    context.fill(Path(roundedRect: tag.frame, cornerRadius: tag.frame.height / 2), with: .color(tag.color))
                    context.draw(tag.text, at: CGPoint(x: tag.frame.midX, y: tag.frame.midY))
                }
            }
        }
    }

    /// Lines on screen, sorted, those closer than a point and a half drawn as one (the held one where
    /// one of them is held).
    private static func merged(_ lines: [(CGFloat, Bool)]) -> [(CGFloat, Bool)] {
        var result: [(CGFloat, Bool)] = []
        for (at, held) in lines.sorted(by: { $0.0 < $1.0 }) {
            if let last = result.last, at - last.0 < 1.5 {
                if held { result[result.count - 1] = (at, true) }
            } else {
                result.append((at, held))
            }
        }
        return result
    }

    /// The way a gap's tag gives way: out on the gap's side of the part.
    private static func away(_ gap: ElementGap, from part: CGRect) -> CGVector {
        switch gap.axis {
        case .horizontal: gap.end <= part.minX ? CGVector(dx: -1, dy: 0) : CGVector(dx: 1, dy: 0)
        case .vertical: gap.end <= part.minY ? CGVector(dx: 0, dy: -1) : CGVector(dx: 0, dy: 1)
        }
    }

    /// How near (in the widget's points) another part's edge is to the dragged part's for its line
    /// to be drawn.
    static let edgeReach: CGFloat = 8
    /// A handle's side on screen.
    static let handleSize: CGFloat = 7

    /// A gap's length, in the steps a part moves by (the widget's points): whole, as the parts'
    /// frames are (to the widget's own edge it may be a fraction: it is rounded too).
    private static func length(_ value: CGFloat) -> String {
        "\(Int(value.rounded()))"
    }

    /// On the middle of a pixel row, so a one-point line is sharp.
    private static func crisp(_ value: CGFloat) -> CGFloat { (value * 2).rounded() / 2 }
}
