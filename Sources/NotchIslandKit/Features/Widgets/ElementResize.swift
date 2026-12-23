import CoreGraphics

/// A part of a widget being resized by one of its eight handles in Customize's editor, in the
/// widget's own points.
///
/// A handle on a side moves that edge alone (its axis only); one in a corner moves the two edges
/// that meet there. The opposite edges stay put. A moved edge goes a whole point at a time and
/// sticks to the other parts' edges, the widget's margins and its centre lines like a dragged part does
/// (`ElementDrag.resolve`). With `keepsRatio` the part keeps its proportions: from a corner the
/// larger change wins, from a side the other axis follows, centred on where it was — never past the
/// widget's edges.
nonisolated struct ElementResize: Equatable, Sendable {
    let id: ElementID
    /// The vertical edge moved: -1 the leading one, 1 the trailing one, 0 neither; `vertical` the
    /// same for the horizontal edges (-1 the top).
    let horizontal: Int
    let vertical: Int
    /// Where the part was drawn when the resize began.
    let start: CGRect
    let others: [CGRect]
    let bounds: CGSize
    /// Where the widget's own letters start and end.
    let margins: CGRect?
    /// How far the widget keeps its parts from each other (`ElementDrag.gap`).
    let gap: CGFloat?
    let release: CGFloat
    /// Never smaller than this on either axis, unless it was when the resize began (a thin line); a text with a
    /// background, that round its box (`EditedParts.least`).
    static let minimum: CGFloat = 4
    let least: CGSize

    private(set) var frame: CGRect
    private(set) var stuckX: ElementDrag.Stick?
    private(set) var stuckY: ElementDrag.Stick?
    private var previous: CGSize = .zero

    init(id: ElementID, horizontal: Int, vertical: Int, start: CGRect, others: [CGRect], bounds: CGSize, margins: CGRect? = nil, gap: CGFloat? = nil,
         release: CGFloat = 4, least: CGSize = CGSize(width: minimum, height: minimum)) {
        self.id = id
        self.horizontal = horizontal
        self.vertical = vertical
        self.start = start
        self.others = others
        self.bounds = bounds
        self.margins = margins
        self.gap = gap
        self.release = release
        self.least = CGSize(width: min(start.width, least.width), height: min(start.height, least.height))
        frame = start
    }

    /// The pointer `translation` (widget points) from where it was pressed.
    @discardableResult
    mutating func move(by translation: CGSize, keepsRatio: Bool = false) -> ElementDrag.Step {
        let wasStuck = (stuckX, stuckY)
        var minX = start.minX, maxX = start.maxX, minY = start.minY, maxY = start.maxY
        let lines = others + [margins].compactMap { $0 }
        var edgesX = lines.flatMap { [$0.minX, $0.maxX] } + [bounds.width / 2]
        var edgesY = lines.flatMap { [$0.minY, $0.maxY] } + [bounds.height / 2]
        if let gap {
            edgesX += others.map { horizontal < 0 ? $0.maxX + gap : $0.minX - gap }
            edgesY += others.map { vertical < 0 ? $0.maxY + gap : $0.minY - gap }
        }
        if horizontal != 0 {
            let edge = horizontal < 0 ? start.minX : start.maxX
            // The edge as a line of no width, kept inside the widget (no further out than it was) and off the
            // opposite edge.
            let lower = horizontal < 0 ? min(start.minX, 0) : start.minX + least.width
            let upper = horizontal < 0 ? start.maxX - least.width : max(start.maxX, bounds.width)
            let moved = Self.edge(edge, raw: translation.width, previous: previous.width, lines: edgesX,
                                  within: lower...max(lower, upper), release: release, stuck: &stuckX)
            if horizontal < 0 { minX = moved } else { maxX = moved }
        }
        if vertical != 0 {
            let edge = vertical < 0 ? start.minY : start.maxY
            let lower = vertical < 0 ? min(start.minY, 0) : start.minY + least.height
            let upper = vertical < 0 ? start.maxY - least.height : max(start.maxY, bounds.height)
            let moved = Self.edge(edge, raw: translation.height, previous: previous.height, lines: edgesY,
                                  within: lower...max(lower, upper), release: release, stuck: &stuckY)
            if vertical < 0 { minY = moved } else { maxY = moved }
        }
        previous = translation
        var next = CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
        if keepsRatio, horizontal != 0, vertical != 0, start.width > 0, start.height > 0 {
            // The larger change wins; the other side follows, from the fixed corner.
            let most = min((horizontal < 0 ? start.maxX : bounds.width - start.minX) / start.width,
                           (vertical < 0 ? start.maxY : bounds.height - start.minY) / start.height)
            let ratio = min(max(next.width / start.width, next.height / start.height), max(most, 1))
            let size = CGSize(width: start.width * ratio, height: start.height * ratio)
            next = CGRect(x: horizontal < 0 ? start.maxX - size.width : start.minX,
                          y: vertical < 0 ? start.maxY - size.height : start.minY, width: size.width, height: size.height)
            stuckX = nil
            stuckY = nil
        } else if keepsRatio, horizontal != 0 || vertical != 0, start.width > 0, start.height > 0 {
            // A side: the other axis grows with it, about its middle.
            let most = horizontal != 0 ? 2 * min(start.midY, bounds.height - start.midY) / start.height
                : 2 * min(start.midX, bounds.width - start.midX) / start.width
            let ratio = min(horizontal != 0 ? next.width / start.width : next.height / start.height, max(most, 1))
            let width = start.width * ratio, height = start.height * ratio
            next = CGRect(x: horizontal < 0 ? start.maxX - width : horizontal > 0 ? start.minX : start.midX - width / 2,
                          y: vertical < 0 ? start.maxY - height : vertical > 0 ? start.minY : start.midY - height / 2,
                          width: width, height: height)
            if horizontal != 0 { stuckY = nil } else { stuckX = nil }
        }
        // On whole points, edges and size alike (the edges left in place too).
        let left = next.minX.rounded(), top = next.minY.rounded()
        next = CGRect(x: left, y: top, width: max(next.maxX.rounded() - left, least.width),
                      height: max(next.maxY.rounded() - top, least.height))
        guard next != frame else { return .none }
        frame = next
        let caught = (stuckX != nil && stuckX != wasStuck.0) || (stuckY != nil && stuckY != wasStuck.1)
        return caught ? .snapped : .moved
    }

    /// One edge at `edge`, moved by `raw`: sticky on the lines, a whole point at a time, inside
    /// `range`.
    private static func edge(_ edge: CGFloat, raw: CGFloat, previous: CGFloat, lines: [CGFloat],
                             within range: ClosedRange<CGFloat>, release: CGFloat, stuck: inout ElementDrag.Stick?) -> CGFloat {
        // An edge is a part of no width: `resolve` keeps it in 0…limit and snaps it as an edge.
        let offset = ElementDrag.resolve(raw: raw, previous: previous, baseMin: edge, length: 0, edges: lines, centres: [],
                                         limit: .greatestFiniteMagnitude, release: release, stuck: &stuck)
        let moved = edge + offset
        let clamped = min(max(moved, range.lowerBound), range.upperBound)
        if clamped != moved { stuck = nil }
        return clamped
    }
}

/// What the editor's guides follow while a part is dragged or resized: where it is, the other
/// parts, the edge lines it holds to, and the centre lines its centre is on or near.
nonisolated struct EditGuide: Equatable, Sendable {
    var frame: CGRect
    /// Its own middle, where that is not its rounded frame's.
    var centre: CGPoint?
    var others: [CGRect]
    var heldX: CGFloat?
    var heldY: CGFloat?
    var nearCentresX: [CGFloat]
    var nearCentresY: [CGFloat]
}
