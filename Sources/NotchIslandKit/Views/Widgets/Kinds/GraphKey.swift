import AppKit
import SwiftUI

/// How the captions of a graph over time are set (Fan Control's, System's): all in the one style
/// Customize has for them, its type and its colour.
struct GraphType {
    let id: ElementID
    /// The captions' size.
    var points: CGFloat
    private let style: TextStyle

    init(_ id: ElementID, height: CGFloat, style: TextStyle?) {
        self.id = id
        points = CGFloat(min(style?.size ?? Double(FanHeatGraph.textPoints(height: height)), FanHeatGraph.textSizes.upperBound))
        var type = (style ?? .plain).typeOnly
        type.color = style?.color ?? .automatic
        self.style = type
    }

    /// The same, `points` large.
    func sized(_ points: CGFloat) -> GraphType {
        var type = self
        type.points = points
        return type
    }

    /// The height its letters stand in.
    var band: CGFloat { LayoutKit.band(points) }

    func slot(_ weight: NSFont.Weight = .medium, alignment: TextStyle.Alignment = .leading) -> TextSlot {
        TextSlot(size: points, least: 6, weight: weight, design: .rounded, alignment: alignment, hasEvenDigits: true)
    }

    func font(_ weight: NSFont.Weight = .medium) -> NSFont { TextFit.font(style, slot: slot(weight), points: points) }

    /// On whole pixels, so what stands after it does too.
    func width(of text: String, _ weight: NSFont.Weight = .medium) -> CGFloat {
        (TextFit.width(of: text, font: font(weight)) * 2).rounded(.up) / 2
    }

    /// `text` in `room`, from the graph's top-leading corner.
    func text(_ text: String, in room: CGRect, weight: NSFont.Weight = .medium, alignment: TextStyle.Alignment = .leading,
              opacity: Double) -> some View {
        InnerText(part: .innerText(id, room, slot(weight, alignment: alignment), style: style), text: text, isPart: false)
            .opacity(opacity)
    }

    /// `text` as large as its letters, to stand in a row.
    func word(_ text: String, weight: NSFont.Weight = .medium, opacity: Double) -> some View {
        let room = CGRect(x: 0, y: 0, width: width(of: text, weight), height: band)
        return self.text(text, in: room, weight: weight, opacity: opacity).frame(width: room.width, height: room.height, alignment: .topLeading)
    }
}

/// How a graph's key says what it has to — how far back the graph reaches, and its lines' names — so that it
/// fits: the best way first, the names of lines that cannot be told apart without them before all else.
nonisolated struct GraphKeyWay: Equatable, Sendable {
    /// "Last 10 min", or "10 min".
    nonisolated enum Time: Equatable, Sendable { case whole, short }

    /// Where the names are: on the time's row; on a row of their own at the graph's other edge; or, where the
    /// graph is too low for rows, one under another beside its lines.
    nonisolated enum Names: Equatable, Sendable { case row, apart, beside }

    var time: Time?
    var names: Names?
    /// The names nearer each other.
    var isClose = false
    /// The size of the graph's letters, all of them alike.
    var points: CGFloat

    /// The smallest its letters get on one row; and where they would not fit otherwise at all.
    static func least(_ points: CGFloat) -> CGFloat { min(points, max((points * 1.6).rounded(.down) / 2, 7)) }
    static let leastOfAll: CGFloat = 6

    /// The ways to try for letters `points` large, the best first. `isSet`: a size picked in Customize, kept while
    /// anything fits in it. `needsNames`: more than one line. `areKnown`: said beside the graph too, so they
    /// take no row of their own. `hasRows`: the graph is tall and wide enough for them.
    static func ways(points: CGFloat, isSet: Bool, showsTime: Bool, showsNames: Bool, needsNames: Bool, areKnown: Bool = false, hasRows: Bool) -> [GraphKeyWay] {
        func sizes(to least: CGFloat) -> [CGFloat] { Array(stride(from: points, through: min(points, least), by: -0.5)) }
        func names(_ time: Time?, _ points: CGFloat, _ names: Names = .row) -> [GraphKeyWay] {
            [false, true].map { GraphKeyWay(time: time, names: names, isClose: $0, points: points) }
        }
        func apart(_ points: CGFloat) -> [GraphKeyWay] { names(.whole, points, .apart) + names(.short, points, .apart) }
        if areKnown, showsNames {
            // The names before the time's "Last": the time is said shorter, then they stand closer, before they are left
            // out: no letters get smaller for what the loads beside the graph say already. Left out, the time stays short.
            guard hasRows else { return [] }
            guard showsTime else { return sizes(to: least(points)).flatMap { names(nil, $0) } }
            return Array(names(.whole, points).prefix(1)) + names(.short, points)
                + sizes(to: leastOfAll).map { GraphKeyWay(time: .short, points: $0) }
        }
        guard hasRows else { return showsNames && needsNames ? sizes(to: leastOfAll).map { GraphKeyWay(names: .beside, points: $0) } : [] }
        var ways: [GraphKeyWay] = []
        if showsTime, showsNames {
            ways += names(.whole, points).prefix(1) + names(.short, points)
            if needsNames {
                if isSet { ways += apart(points) }
                ways += sizes(to: least(points)).dropFirst().map { GraphKeyWay(time: .short, names: .row, isClose: true, points: $0) }
                ways += sizes(to: leastOfAll).flatMap(apart)
            }
        }
        if showsNames, needsNames || !showsTime { ways += sizes(to: leastOfAll).flatMap { names(nil, $0) } }
        if showsTime, !(showsNames && needsNames) {
            ways += [GraphKeyWay(time: .whole, points: points)] + sizes(to: leastOfAll).map { GraphKeyWay(time: .short, points: $0) }
        }
        return ways
    }
}

/// Where a graph's key stands in its height, and what it leaves the plot and the letters beside that.
nonisolated struct GraphRows: Equatable, Sendable {
    var key: ClosedRange<CGFloat>?
    /// The names' own row (`GraphKeyWay.Names.apart`).
    var names: ClosedRange<CGFloat>?
    var plot: ClosedRange<CGFloat>

    /// The names go on a row of their own only where the plot keeps this much.
    static let leastPlot: CGFloat = 44

    /// `band`: the height its letters stand in.
    init(height: CGFloat, band: CGFloat, way: GraphKeyWay, look: ChartLook) {
        let row = way.time != nil && look.time == .glass ? Self.capsule(band) : way.time != nil || way.names != nil ? band : 0
        let own = way.names == .apart ? band : 0
        let (over, under) = look.keyPlace == .above ? (row, own) : (own, row)
        // Glass is nearer by itself: its letters stand in from its edge.
        func gap(_ row: CGFloat) -> CGFloat { row > band ? max(band * 0.9, 6) : row > 0 ? max(band * 1.15, 7) : 0 }
        let top = over + gap(over), bottom = height - under - gap(under)
        plot = top...max(bottom, top)
        let rows = (top: 0...over, bottom: (height - under)...height)
        if row > 0 { key = look.keyPlace == .above ? rows.top : rows.bottom }
        if own > 0 { names = look.keyPlace == .above ? rows.bottom : rows.top }
    }

    /// How tall the time's glass is round letters that stand `band` tall: in a widget's corner it is concentric with
    /// that, as far from the side as from the bottom.
    static func capsule(_ band: CGFloat) -> CGFloat { max((band * 2.3).rounded(), 16) }
}

/// What a graph's key names: its lines, or how its strokes are read.
enum GraphNames {
    /// `areKnown`: what stands beside the graph says which is which.
    case lines([Line], areKnown: Bool = false)
    /// Slow to fast, in the look's colour for the strokes (nil: by the speed).
    case rhythm(Color?)

    struct Line {
        var name: String
        var tint: FanTint
    }

    /// Its lines cannot be told apart without them.
    var isNeeded: Bool { if case .lines(let lines, false) = self { lines.count > 1 } else { false } }
    var areKnown: Bool { if case .lines(_, true) = self { true } else { false } }

    /// Said in `way`, in letters of its size.
    func size(_ type: GraphType, _ way: GraphKeyWay) -> CGSize {
        switch self {
        case .lines(let lines, _): LineNames(lines: lines, type: type, way: way).size
        case .rhythm: CGSize(width: RhythmKey.width(type), height: type.band)
        }
    }
}

/// A graph's captions as they fit its size: their type, what its key says and where.
struct GraphCaptions {
    let type: GraphType
    let look: ChartLook
    let names: GraphNames
    let way: GraphKeyWay
    /// nil: the graph is too low or too narrow for texts over one another.
    let rows: GraphRows?
    /// How far back the graph reaches, as the key says it.
    let time: String?
    /// What the names beside the lines take of the graph's width (`GraphKeyWay.Names.beside`).
    let side: CGFloat

    init(_ id: ElementID, size: CGSize, style: TextStyle?, look: ChartLook, window: TimeInterval, names: GraphNames) {
        let own = GraphType(id, height: size.height, style: style), reach = FanControlWidget.span(Int(window.rounded()))
        func text(_ time: GraphKeyWay.Time) -> String { time == .whole ? String(localized: "Last \(reach)") : reach }
        func fits(_ way: GraphKeyWay) -> Bool {
            let type = own.sized(way.points)
            let time = way.time.map { Self.width(ofTime: text($0), type, look) } ?? 0
            let names = way.names == nil ? .zero : names.size(type, way)
            switch way.names {
            case .beside: return names.height <= size.height && names.width + Self.gap(type) <= size.width * 0.35
            case .apart:
                let plot = GraphRows(height: size.height, band: type.band, way: way, look: look).plot
                return max(time, names.width) <= size.width && plot.upperBound - plot.lowerBound >= GraphRows.leastPlot
            case .row, nil:
                // Clear of each other: the glass's edge does some of that.
                let between = way.time != nil && way.names != nil ? way.points * (look.time == .glass ? 0.7 : 1.2) : 0
                return time + between + names.width <= size.width
            }
        }
        let hasRows = size.height >= FanHeatGraph.textHeight && size.width >= FanHeatGraph.textWidth
        // Where nothing fits, no key.
        way = GraphKeyWay.ways(points: own.points, isSet: style?.size != nil, showsTime: look.time != .none, showsNames: look.showsNames,
                               needsNames: names.isNeeded, areKnown: names.areKnown, hasRows: hasRows).first(where: fits) ?? GraphKeyWay(points: own.points)
        type = own.sized(way.points)
        rows = hasRows ? GraphRows(height: size.height, band: type.band, way: way, look: look) : nil
        time = way.time.map(text)
        side = way.names == .beside ? names.size(type, way).width + Self.gap(type) : 0
        self.look = look
        self.names = names
    }

    /// Between the lines and the names beside them.
    private static func gap(_ type: GraphType) -> CGFloat { (type.points * 0.9).rounded() }

    /// The time's button: its letters, with the glass round them.
    static func width(ofTime text: String, _ type: GraphType, _ look: ChartLook) -> CGFloat {
        let letters = type.width(of: text, .semibold)
        return look.time == .glass ? (letters + GraphRows.capsule(type.band) * 0.9).rounded(.up) : letters
    }

    /// The size `widget`'s `graph` sets its texts at until Customize sets one, as large as it is (in `room`, where that
    /// is known).
    static func ownPoints(of graph: ElementID, in widget: IslandWidget, size: CGSize, room: WidgetRoom? = nil) -> CGFloat {
        let texts: ElementID = graph == .tempGraph ? .tempGraphText : .statsGraphText
        var style = widget.textStyle(of: texts)
        style.size = nil
        let names: GraphNames = graph == .tempGraph ? .rhythm(nil)
            : .lines(SystemStatsLayout.shown(widget).map { GraphNames.Line(name: SystemStatsWidget.title($0), tint: LoadGraph.cpuTint) },
                     areKnown: SystemStatsLayout.namesLines(widget, room))
        return GraphCaptions(texts, size: size, style: style, look: widget.chartLook(of: graph),
                             window: TimeInterval(FanControlWidget.seconds(widget)), names: names).type.points
    }
}

/// A graph's key: at the leading end how far back it reaches — a button: the ruler to set that — and at the
/// trailing one its lines' names.
struct GraphKey: View {
    let captions: GraphCaptions
    let size: CGSize
    /// nil: a picture.
    let setHistory: (() -> Void)?

    /// As far round the time a click on it is taken: easier to hit than it is large.
    private static let reach: CGFloat = 6

    var body: some View {
        let way = captions.way, type = captions.type
        ZStack(alignment: .topLeading) {
            if let time = captions.time, let row = captions.rows?.key {
                button(time, height: row.upperBound - row.lowerBound).offset(y: row.lowerBound)
            }
            if way.names != nil {
                let row = captions.rows?.names ?? captions.rows?.key ?? 0...size.height
                Group {
                    switch captions.names {
                    case .lines(let lines, _): LineNames(lines: lines, type: type, way: way, corners: captions.look.corners)
                    case .rhythm(let tint): RhythmKey(type: type, tint: tint)
                    }
                }
                .frame(width: size.width, height: row.upperBound - row.lowerBound, alignment: .trailing)
                .offset(y: row.lowerBound)
                .allowsHitTesting(false)
            }
        }
    }

    private func button(_ time: String, height: CGFloat) -> some View {
        Button(action: setHistory ?? {}) {
            captions.type.word(time, weight: .semibold, opacity: 0.9)
                .frame(width: GraphCaptions.width(ofTime: time, captions.type, captions.look), height: height)
                .background {
                    if captions.look.time == .glass {
                        LookSurface(material: .glass, fill: .automatic, fillColor: nil,
                                    shape: RoundedRectangle(cornerRadius: height / 2, style: .continuous))
                            // In a picture glass draws nothing: drawn still.
                            .environment(\.drawsWidgetSurface, setHistory != nil)
                    }
                }
                .padding(Self.reach)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(-Self.reach)
        .help("How far back the graph reaches: click to set it")
    }
}

/// The lines' names, each after the dot its line has at the newest reading: on one row, or one under another.
private struct LineNames: View {
    let lines: [GraphNames.Line]
    let type: GraphType
    let way: GraphKeyWay
    var corners = ChartLook.Corners.rounded

    private var isColumn: Bool { way.names == .beside }
    private var dot: CGFloat { share(0.56) }
    private var gap: CGFloat { share(way.isClose ? 0.3 : 0.34) }
    private var spacing: CGFloat { share(isColumn || way.isClose ? 0.6 : 1) }

    /// Of the letters' size, on whole pixels.
    private func share(_ share: CGFloat) -> CGFloat { (type.points * share * 2).rounded() / 2 }

    var size: CGSize {
        let widths = lines.map { dot + gap + type.width(of: $0.name) }, between = spacing * CGFloat(max(lines.count - 1, 0))
        return isColumn ? CGSize(width: widths.max() ?? 0, height: type.band * CGFloat(lines.count) + between)
            : CGSize(width: widths.reduce(0, +) + between, height: type.band)
    }

    var body: some View {
        let stack = isColumn ? AnyLayout(VStackLayout(alignment: .leading, spacing: spacing)) : AnyLayout(HStackLayout(spacing: spacing))
        stack {
            ForEach(lines, id: \.name) { line in
                HStack(spacing: gap) {
                    Path(FanGraphDrawing.dotPath(CGPoint(x: dot / 2, y: dot / 2), radius: dot / 2, corners: corners))
                        .fill(line.tint.color)
                        .frame(width: dot, height: dot)
                    type.word(line.name, opacity: 0.85)
                }
            }
        }
    }
}
