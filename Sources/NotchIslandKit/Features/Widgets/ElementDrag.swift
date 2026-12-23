import CoreGraphics

/// A part of a widget being dragged in Customize's editor, in the widget's own points.
///
/// It moves a whole point at a time, its leading and top edges on whole points. Its edges
/// stick to the other parts' edges and to the widget's margins, and its centre to
/// their centres and to the widget's — exactly, half points and all: a round button beside a lower one
/// was a point off its middle otherwise, and that is seen. A line is caught when the part reaches it (or jumps over it),
/// and let go only once the pointer is `release` points past it — so it is a little harder to drag
/// away from a line than to drag along. Pure geometry; the editor draws the lines and plays the
/// clicks.
nonisolated struct ElementDrag: Equatable, Sendable {
    /// What happened on a move: the part went a point further, or landed on a line.
    nonisolated enum Step: Equatable, Sendable {
        case none, moved, snapped
    }

    let id: ElementID
    /// Where the layout puts the part, without its offset.
    let base: CGRect
    /// The offset it had when the drag began.
    let start: ElementOffset
    /// The other parts where they are drawn.
    let others: [CGRect]
    /// The middles centres hold to: the other parts' to the last fraction (`others` are on whole points).
    let centres: [CGPoint]
    /// From the part's leading and top edge to its own middle, to the last fraction.
    let middle: CGSize
    /// The whole widget: the part stays inside it.
    let bounds: CGSize
    /// Where the widget's own letters start and end: its texts' distance from its edges, kept by hand too.
    let margins: CGRect?
    /// How far the widget keeps its parts from each other, held to beside each of them; nil: only their edges are.
    let gap: CGFloat?
    /// How far past a line the pointer goes before the part lets go of it.
    let release: CGFloat

    /// Where the part is drawn now.
    private(set) var offset: ElementOffset
    private(set) var stuckX: Stick?
    private(set) var stuckY: Stick?
    private var previous: CGPoint

    /// `size`: the part's own, where `base` is rounded; `centres`: the others' middles, where they are.
    init(id: ElementID, base: CGRect, start: ElementOffset, others: [CGRect], size: CGSize? = nil, centres: [CGPoint]? = nil,
         bounds: CGSize, margins: CGRect? = nil, gap: CGFloat? = nil, release: CGFloat = 4) {
        self.id = id
        self.base = base
        self.start = start
        self.others = others
        self.centres = centres ?? others.map { CGPoint(x: $0.midX, y: $0.midY) }
        middle = CGSize(width: (size ?? base.size).width / 2, height: (size ?? base.size).height / 2)
        self.bounds = bounds
        self.margins = margins
        self.gap = gap
        self.release = release
        offset = start
        previous = CGPoint(x: start.x, y: start.y)
    }

    /// A line the part holds to: which of its own lines (`feature`) lies on `line`.
    nonisolated struct Stick: Equatable, Sendable {
        var line: CGFloat
        var feature: Feature
    }

    nonisolated enum Feature: Equatable, Sendable {
        case min, centre, max
    }

    /// The part where it is drawn now.
    var frame: CGRect { base.offsetBy(dx: offset.x, dy: offset.y) }
    /// Its own middle there, to the last fraction.
    var centre: CGPoint { CGPoint(x: frame.minX + middle.width, y: frame.minY + middle.height) }

    /// To where the pointer has taken it: `translation` in the widget's points since the drag began.
    @discardableResult
    mutating func move(by translation: CGSize) -> Step {
        let raw = CGPoint(x: start.x + translation.width, y: start.y + translation.height)
        let wasStuck = (stuckX, stuckY)
        let even = evenLines(at: raw), edges = others + [margins].compactMap { $0 }
        let x = Self.resolve(raw: raw.x, previous: previous.x, start: start.x, baseMin: base.minX, length: base.width, middle: middle.width,
                             edges: edges.flatMap { [$0.minX, $0.maxX] }, starts: gap.map { gap in others.map { $0.maxX + gap } } ?? [],
                             ends: gap.map { gap in others.map { $0.minX - gap } } ?? [],
                             centres: centres.map(\.x) + [bounds.width / 2] + even.x,
                             limit: bounds.width, release: release, stuck: &stuckX)
        let y = Self.resolve(raw: raw.y, previous: previous.y, start: start.y, baseMin: base.minY, length: base.height, middle: middle.height,
                             edges: edges.flatMap { [$0.minY, $0.maxY] }, starts: gap.map { gap in others.map { $0.maxY + gap } } ?? [],
                             ends: gap.map { gap in others.map { $0.minY - gap } } ?? [],
                             centres: centres.map(\.y) + [bounds.height / 2] + even.y,
                             limit: bounds.height, release: release, stuck: &stuckY)
        previous = raw
        let next = ElementOffset(x: x, y: y)
        guard abs(next.x - offset.x) > 0.001 || abs(next.y - offset.y) > 0.001 else { return .none }
        offset = next
        let caught = (stuckX != nil && stuckX != wasStuck.0) || (stuckY != nil && stuckY != wasStuck.1)
        return caught ? .snapped : .moved
    }

    /// Halfway between the neighbours on both sides (`ElementGap`), where the part's centre makes
    /// the two gaps even: one on each axis that has a neighbour on both sides.
    private func evenLines(at raw: CGPoint) -> (x: [CGFloat], y: [CGFloat]) {
        let gaps = ElementGap.around(base.offsetBy(dx: raw.x, dy: raw.y), among: others)
        func line(_ axis: ElementGap.Axis) -> [CGFloat] {
            let sides = gaps.filter { $0.axis == axis }
            guard sides.count == 2 else { return [] }
            return [(sides[0].start + sides[1].end) / 2]
        }
        return (line(.horizontal), line(.vertical))
    }

    /// One axis: held on its line while the pointer stays within `release` of it; otherwise caught
    /// by the nearest line it reached or jumped over since the last move; otherwise free, on a whole
    /// point. Always inside `0…limit`, or no further out than it was at `start`.
    /// `middle`: from its leading edge to its centre; nil: half its length. `starts`, `ends`: lines for its leading edge
    /// alone, and for its trailing one.
    static func resolve(raw: CGFloat, previous: CGFloat, start: CGFloat = 0, baseMin: CGFloat, length: CGFloat, middle: CGFloat? = nil,
                                edges: [CGFloat], starts: [CGFloat] = [], ends: [CGFloat] = [], centres: [CGFloat], limit: CGFloat, release: CGFloat,
                                stuck: inout Stick?) -> CGFloat {
        func position(_ feature: Feature, at offset: CGFloat) -> CGFloat {
            switch feature {
            case .min: baseMin + offset
            case .centre: baseMin + (middle ?? length / 2) + offset
            case .max: baseMin + length + offset
            }
        }
        func offset(putting feature: Feature, on line: CGFloat) -> CGFloat { line - position(feature, at: 0) }

        // Every position on a whole point: the part's leading (top) edge where it lands.
        func whole(_ offset: CGFloat) -> CGFloat { (baseMin + offset).rounded() - baseMin }
        // On a line: an edge as whole as any other; a centre exactly. A press that slips by a pixel moves nothing.
        func on(_ stick: Stick) -> CGFloat {
            guard abs(raw - start) >= 0.5 else { return start }
            let there = offset(putting: stick.feature, on: stick.line)
            return stick.feature == .centre ? there : whole(there)
        }
        if let held = stuck {
            if abs(position(held.feature, at: raw) - held.line) <= release {
                return clamp(on(held), start: start, baseMin: baseMin, length: length, limit: limit)
            }
            stuck = nil
        }
        var best: (distance: CGFloat, stick: Stick)?
        let candidates = [(Feature.min, edges + starts), (.max, edges + ends), (.centre, centres)]
        for (feature, lines) in candidates {
            let now = position(feature, at: raw), before = position(feature, at: previous)
            for line in lines {
                let distance = abs(now - line)
                // Reached (within half a point) or jumped over since the last move.
                let reached = distance < 0.5 || (before - line) * (now - line) <= 0
                if reached, distance < (best?.distance ?? .infinity) {
                    best = (distance, Stick(line: line, feature: feature))
                }
            }
        }
        if let best {
            let snapped = on(best.stick)
            // A line the part cannot reach inside the widget is not held.
            if clamp(snapped, start: start, baseMin: baseMin, length: length, limit: limit) == snapped {
                stuck = best.stick
                return snapped
            }
        }
        return clamp(whole(raw), start: start, baseMin: baseMin, length: length, limit: limit)
    }

    /// Inside `0…limit`, on whole points — a part that reaches past an edge as far as it did at `start`: picking it
    /// with a click moves nothing.
    private static func clamp(_ offset: CGFloat, start: CGFloat, baseMin: CGFloat, length: CGFloat, limit: CGFloat) -> CGFloat {
        // The leading edge from 0 to the last whole point the part still fits by.
        let lower = -baseMin, upper = (limit - length).rounded(.down) - baseMin
        guard lower <= upper else { return offset }
        return min(max(offset, min(lower, start)), max(upper, start))
    }

    /// The other parts' centre lines the dragged part's centre is on (within `near` points: caught
    /// it is on it exactly, passing it by on whole points under one): vertical ones (x) and horizontal ones (y).
    /// Only when on it, so the line is never there to drag along. The widget's own centre is not among
    /// them (it is always drawn).
    func nearCentres(within near: CGFloat = 0.99) -> (x: [CGFloat], y: [CGFloat]) {
        let x = centres.map(\.x).filter { abs($0 - centre.x) <= near }
        let y = centres.map(\.y).filter { abs($0 - centre.y) <= near }
        return (Array(Set(x)).sorted(), Array(Set(y)).sorted())
    }
}
