import SwiftUI

/// Green where a reading is low, yellow halfway, red at the top — smoothly between them: the fan's
/// dial by its speed, the chip's dial and the heat line by the temperature, each of the fans'
/// strokes by their speed at its moment.
nonisolated struct FanTint: Equatable, Sendable {
    var red: Double
    var green: Double
    var blue: Double

    static let low = FanTint(red: 0.30, green: 0.85, blue: 0.45)
    static let middle = FanTint(red: 1.0, green: 0.82, blue: 0.25)
    static let high = FanTint(red: 1.0, green: 0.30, blue: 0.25)

    /// At `fraction` of the way from low (0) to high (1).
    static func at(_ fraction: Double) -> FanTint {
        let f = min(max(fraction.isFinite ? fraction : 0, 0), 1)
        let (from, to, t) = f < 0.5 ? (low, middle, f * 2) : (middle, high, (f - 0.5) * 2)
        // Weighted so that the ends come out exactly.
        return FanTint(red: from.red * (1 - t) + to.red * t, green: from.green * (1 - t) + to.green * t,
                       blue: from.blue * (1 - t) + to.blue * t)
    }

    /// A colour Customize picked, as a tint.
    init(_ color: Color) {
        let rgb = NSColor(color).usingColorSpace(.sRGB) ?? .white
        self.init(red: rgb.redComponent, green: rgb.greenComponent, blue: rgb.blueComponent)
    }

    init(red: Double, green: Double, blue: Double) {
        self.red = red
        self.green = green
        self.blue = blue
    }

    var color: Color { Color(.sRGB, red: red, green: green, blue: blue) }

    func cgColor(_ alpha: Double = 1) -> CGColor {
        CGColor(srgbRed: red, green: green, blue: blue, alpha: alpha)
    }
}

/// The heat and the fans over the last minutes, in one graph: the chip's temperature as a line
/// over a soft fill, from 30° up to a dotted limit (100°), in the colour of its warmth, its newest
/// reading a dot at the right; a dotted line at the lowest temperature in view; both written in a
/// column at their left, clear of the line. Under it the fans as a row of strokes, one stamped wherever
/// their run passes a step (`FanRhythm`) — the faster they turn, the closer and the redder. Under the
/// row, or over the graph, its key (`GraphKey`): how far back it reaches (a button: the ruler to set
/// that), and slow to fast.
///
/// Live, it slides: each new reading is drawn once, and Core Animation carries the drawing left in
/// a short soft glide on the render server (`FanGraphLayerView`) — one step a reading looked like a
/// jump on a short graph.
///
/// Where the fans stand still the row is empty and says so; a graph whose past is shorter than it
/// reaches says it fills in. Lower than 56 pt, the lines and the row alone; lower than 22, the line.
///
/// Set in Customize as a chart is (`ChartLook`): its corners are the line's joins and the dot at
/// the newest reading, its high colour the heat's, its low colour the fans' (each by its reading
/// while Automatic), its range the line's, what its key says and where; its texts in one style.
struct FanHeatGraph: View {
    let temperatures: [SensorSample]
    let speeds: [SensorSample]
    let now: Date
    /// How far back it reaches, in seconds.
    let window: TimeInterval
    /// The temperatures from the bottom of the line's room to its dotted limit.
    let range: ClosedRange<Double>
    /// The line's colour and the strokes'; nil: by the reading (`FanTint`).
    var heat: Color?
    var fan: Color?
    /// The fans' fastest, for the strokes' colours.
    var fanMaximum: Double = 5800
    var look: ChartLook = .plain
    /// Where the fans stand still, in the row: "Fan resting" (or "Fan off", held there).
    let stopped: String
    let locale: Locale
    let size: CGSize
    /// The texts' type and colour; nil: the graph's own.
    var textStyle: TextStyle?
    /// A click on its time: the ruler setting how far back it reaches; nil: a picture (drawn still).
    var setHistory: (() -> Void)?

    @Environment(AppModel.self) private var model
    @Environment(\.colorScheme) private var scheme

    /// The line's own range: a floor of 30° up to the 100° limit.
    static let temperatureRange = 30.0...100.0
    /// The texts' sizes Customize offers.
    static let textSizes = 6.0...15.0

    /// The texts' own size on a graph `height` tall.
    static func textPoints(height: CGFloat) -> CGFloat { LayoutKit.points(height, 0.09, 8.5...11) }

    /// The line's colour and the strokes' where the look picks one; nil: by the reading.
    @MainActor static func colors(_ look: ChartLook, model: AppModel) -> (heat: Color?, fan: Color?) {
        func resolve(_ color: TextStyle.TextColor) -> Color? {
            switch color {
            case .automatic: nil
            case .custom(let rgb): rgb.color
            case .artwork: model.media.artworkColor.map { Color($0) } ?? .islandAccent
            }
        }
        return (resolve(look.highColor), resolve(look.lowColor))
    }

    /// Where its parts are, at a size: the temperatures' column at the left, the dotted limit (the
    /// range's top) and the line's floor, and the row of strokes under them.
    nonisolated struct Layout: Equatable, Sendable {
        var showsTexts: Bool
        /// The temperatures' column, left of the plot (0 where none are written).
        var column: CGFloat = 0
        var limit: CGFloat
        var floor: CGFloat
        /// The row of strokes; empty where it has no room.
        var row: ClosedRange<CGFloat>?
        var line: CGFloat
        /// The plot's width, right of the column.
        var plot: CGFloat
        /// The newest reading's x in the plot: the dot clear of the right edge.
        var right: CGFloat
    }

    /// Lower or narrower than this, the lines alone.
    nonisolated static let textHeight: CGFloat = 56
    nonisolated static let textWidth: CGFloat = 72
    /// Narrower than this a graph writes no values beside its lines (`LoadGraph` too).
    nonisolated static let leastWritten: CGFloat = 96

    /// `rows`: what its key leaves (nil: no room for texts); `caption`: the height its captions' letters stand
    /// in; `column`: the temperatures'.
    nonisolated static func layout(_ size: CGSize, rows: GraphRows?, caption: CGFloat, column: CGFloat) -> Layout {
        let h = size.height
        let line = max(1.25, h * 0.0125)
        if let rows {
            // The line's room two thirds of what the key leaves, a gap, the strokes the rest.
            let limit = rows.plot.lowerBound + caption / 2, plot = max(size.width - column, 1), room = max(rows.plot.upperBound - limit, 1)
            return Layout(showsTexts: true, column: column, limit: limit, floor: limit + room * 0.68, row: (limit + room * 0.77)...(limit + room),
                          line: line, plot: plot, right: max(plot - line * 3, 1))
        }
        let limit = line * 3, right = max(size.width - line * 3, 1)
        if h >= 22 {
            return Layout(showsTexts: false, limit: limit, floor: h * 0.62, row: (h * 0.72)...h, line: line, plot: size.width, right: right)
        }
        return Layout(showsTexts: false, limit: limit, floor: h - 1, row: nil, line: line, plot: size.width, right: right)
    }

    var body: some View {
        let captions = GraphCaptions(.tempGraphText, size: size, style: textStyle, look: look, window: window, names: .rhythm(fan))
        let type = captions.type
        // Drawn from the newest reading (at the right edge), not from the moment the body is made.
        let newest = temperatures.last?.date ?? now
        let start = newest.addingTimeInterval(-window)
        // Live, the drawing reaches a slide's length further left, under the edge: a slide starts
        // with the picture a step to the right, and without it that strip flashed empty.
        let lead = setHistory == nil ? 0 : min(Self.leadSeconds, window)
        let shown = Self.within(temperatures, from: start.addingTimeInterval(-lead))
        let lowest = shown.filter { $0.date >= start }.map(\.value).min()
        // Narrow, the line and the strokes have the temperatures' room: how it went is seen without them.
        let limit = size.width < Self.leastWritten ? nil : FanControlWidget.degrees(range.upperBound, locale: locale)
        let layout = Self.layout(size, rows: captions.rows, caption: type.band, column: limit.map { type.width(of: $0) + Self.columnGap } ?? 0)
        let drawing = drawing(layout: layout, newest: newest, shown: shown, lead: lead)
        ZStack(alignment: .topLeading) {
            level(layout.limit, limit, layout: layout, type: type)
            if setHistory == nil {
                // A picture: drawn still, its newest dot with it. (The live graph's lowest is a layer of
                // its own, gliding on the render server.)
                if let lowest { level(y(lowest, layout: layout), lowestText(lowest, layout: layout, type: type), layout: layout, type: type) }
                Canvas { context, _ in
                    context.withCGContext { drawing.draw(in: $0, fade: fadesIn, dot: true) }
                }
                .frame(width: layout.plot, height: size.height)
                .offset(x: layout.column)
                .allowsHitTesting(false)
            } else {
                FanGraphLayers(drawing: drawing, newest: newest, window: window, fadesIn: fadesIn,
                               dots: shown.last.map { y($0.value, layout: layout) }.map { [FanGraphLayers.Dot(y: $0, tint: drawing.heatTint(at: $0))] } ?? [],
                               column: layout.column,
                               lowest: lowest.map { celsius in
                                   FanGraphLayers.Lowest(y: y(celsius, layout: layout), text: lowestText(celsius, layout: layout, type: type),
                                                         font: type.font(), ink: FanTint(inkColor), line: FanTint(FanDialGeometry.ink(scheme)),
                                                         width: size.width)
                               })
                    .frame(width: size.width, height: size.height)
            }
            if layout.showsTexts {
                texts(layout: layout, type: type, drawing: drawing, lowest: lowest)
                GraphKey(captions: captions, size: size, setHistory: setHistory)
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Chip \(temperatures.last.map { FanControlWidget.degrees($0.value, locale: locale) } ?? "—")"))
    }

    /// Between the temperatures' column and the plot.
    static let columnGap: CGFloat = 5

    /// The lowest's own reading, where it is clear of the limit's.
    private func lowestText(_ celsius: Double, layout: Layout, type: GraphType) -> String? {
        guard layout.showsTexts, layout.column > 0, y(celsius, layout: layout) - layout.limit >= type.band + 3 else { return nil }
        return FanControlWidget.degrees(celsius, locale: locale)
    }

    /// A full past fades in at the left: it goes on beyond the edge.
    private var fadesIn: Bool {
        guard let first = temperatures.first, let last = temperatures.last else { return false }
        return first.date <= last.date.addingTimeInterval(-window + 5)
    }

    /// How far left of the edge the live drawing reaches: the longest slide (`FanGraphLayerView`).
    static let leadSeconds: TimeInterval = 3

    /// What is drawn, from the newest reading: the line's points and colours, the strokes and theirs
    /// — `lead` seconds of them left of the graph's edge.
    private func drawing(layout: Layout, newest: Date, shown: [SensorSample], lead: TimeInterval) -> FanGraphDrawing {
        let room = layout.right * CGFloat(lead / window)
        func x(_ date: Date) -> CGFloat {
            room + layout.right * CGFloat(1 - min(max(newest.timeIntervalSince(date) / window, -1), 1 + lead / window))
        }
        let strokes = FanRhythm.strokes(speeds, window: window, after: newest.addingTimeInterval(-window - lead))
        let strokeTints: [FanTint] = strokes.map { date in
            if let fan { return FanTint(fan) }
            return FanTint.at((Self.value(speeds, at: date) ?? 0) / max(fanMaximum, 1))
        }
        // The line coloured by its height: nine stops from the floor to the limit, each the
        // warmth there (as the chip's dial), or the look's one colour.
        let heatStops: [FanGraphDrawing.Stop] = if let heat {
            [FanGraphDrawing.Stop(y: layout.floor, tint: FanTint(heat)), FanGraphDrawing.Stop(y: layout.limit, tint: FanTint(heat))]
        } else {
            (0...8).map { step in
                let celsius = range.lowerBound + (range.upperBound - range.lowerBound) * Double(step) / 8
                return FanGraphDrawing.Stop(y: y(celsius, layout: layout), tint: FanTint.at(TemperatureDial.fraction(celsius)))
            }
        }
        return FanGraphDrawing(size: CGSize(width: layout.right + room, height: size.height), lead: room, layout: layout,
                               points: shown.map { CGPoint(x: x($0.date), y: y($0.value, layout: layout)) },
                               breaks: Self.breaks(shown), strokes: strokes.map(x), strokeTints: strokeTints,
                               heatStops: heatStops, corners: look.corners)
    }

    /// The readings from `start` on, with the one before it (the line comes in from the left edge).
    static func within(_ samples: [SensorSample], from start: Date) -> [SensorSample] {
        guard let first = samples.firstIndex(where: { $0.date >= start }) else { return [] }
        return Array(samples[max(first - 1, 0)...])
    }

    /// Where the line breaks: the readings that come after a gap.
    static func breaks(_ samples: [SensorSample]) -> Set<Int> {
        Set(zip(samples, samples.dropFirst()).enumerated()
            .filter { $0.element.1.date.timeIntervalSince($0.element.0.date) > FanRhythm.gap }.map { $0.offset + 1 })
    }

    /// The value at `date` in readings oldest first, as the line draws it: between the two readings
    /// round it, in proportion; nil across a gap or beyond the ends.
    static func value(_ samples: [SensorSample], at date: Date) -> Double? {
        guard let first = samples.first, let last = samples.last else { return nil }
        var low = 0, high = samples.count
        while low < high {
            let middle = (low + high) / 2
            if samples[middle].date < date { low = middle + 1 } else { high = middle }
        }
        if low == 0 { return abs(first.date.timeIntervalSince(date)) < 2 ? first.value : nil }
        if low == samples.count { return date.timeIntervalSince(last.date) < FanRhythm.gap ? last.value : nil }
        let before = samples[low - 1], after = samples[low]
        let span = after.date.timeIntervalSince(before.date)
        guard span <= FanRhythm.gap else { return nil }
        guard span > 0 else { return after.value }
        return before.value + (after.value - before.value) * date.timeIntervalSince(before.date) / span
    }

    func y(_ value: Double, layout: Layout) -> CGFloat {
        let span = max(range.upperBound - range.lowerBound, 0.001)
        let share = min(max((value - range.lowerBound) / span, 0), 1)
        return layout.floor - (layout.floor - layout.limit) * CGFloat(share)
    }

    // MARK: Lines and texts

    /// A dotted line across the plot at `y`, its value in the column at its left.
    @ViewBuilder private func level(_ y: CGFloat, _ text: String?, layout: Layout, type: GraphType) -> some View {
        FanDottedLine.view(scheme)
            .frame(width: layout.plot, height: 1)
            .offset(x: layout.column, y: y - 0.5)
        if layout.showsTexts, let text {
            type.text(text, in: CGRect(x: 0, y: y - type.band / 2, width: layout.column - Self.columnGap, height: type.band), alignment: .trailing,
                      opacity: 0.55)
        }
    }

    /// What a short past is missing, and where the fans stand still.
    @ViewBuilder private func texts(layout: Layout, type: GraphType, drawing: FanGraphDrawing, lowest: Double?) -> some View {
        // A past shorter than the graph: what is missing says it fills in.
        if let first = temperatures.first, let last = temperatures.last {
            let reach = last.date.timeIntervalSince(first.date)
            let left = drawing.points.first.map { $0.x - drawing.lead } ?? layout.right
            if reach < window * 0.6, left > layout.plot * 0.3,
               let middle = Self.clear(of: lowest.map { [y($0, layout: layout)] } ?? [], from: layout.limit, to: layout.floor, band: type.band) {
                type.text(Self.fillsIn(window), in: CGRect(x: layout.column, y: middle - type.band / 2, width: left - 8, height: type.band),
                          alignment: .center, opacity: 0.4)
            }
        }
        // The fans standing still: the row says so after its last stroke.
        if let row = layout.row, let rpm = speeds.last?.value, rpm < 1 {
            let after = max(drawing.strokes.last.map { $0 - drawing.lead + 8 } ?? 0, 0), width = type.width(of: stopped)
            if after + width <= layout.plot {
                type.text(stopped, in: CGRect(x: layout.column + after, y: (row.lowerBound + row.upperBound - type.band) / 2, width: width, height: type.band),
                          opacity: 0.55)
            }
        }
    }

    /// The middle of the most room between a graph's dotted lines (their heights), for a line of letters
    /// `band` tall; nil where it would touch them.
    nonisolated static func clear(of lines: [CGFloat], from top: CGFloat, to floor: CGFloat, band: CGFloat) -> CGFloat? {
        let edges = ([top, floor] + lines).sorted()
        let rooms = zip(edges, edges.dropFirst()).filter { $1 - $0 >= band + 4 }
        return rooms.max { $0.1 - $0.0 < $1.1 - $1.0 - 0.5 }.map { ($0.0 + $0.1) / 2 }
    }

    static func fillsIn(_ window: TimeInterval) -> String {
        String(localized: "Fills in over \(FanControlWidget.span(Int(window.rounded())))")
    }

    /// The lowest's layer in the captions' colour: the style's, else the graph's own.
    private var inkColor: Color {
        switch textStyle?.color ?? .automatic {
        case .automatic: FanDialGeometry.ink(scheme)
        case .custom(let rgb): rgb.color
        case .artwork: model.media.artworkColor.map { Color($0) } ?? .islandAccent
        }
    }
}

/// "slow ||| ||||fast": seven strokes closing up between the two words, green to red (or in the one
/// colour the look has for the fans).
struct RhythmKey: View {
    let type: GraphType
    let tint: Color?

    private static let offsets: [CGFloat] = [0, 24, 44, 60, 72, 82, 90]
    private static var slow: String { String(localized: "slow") }
    private static var fast: String { String(localized: "fast") }

    /// Its strokes' measures are drawn for captions of 24 points.
    private static func scale(_ type: GraphType) -> CGFloat { type.points / 24 }

    static func width(_ type: GraphType) -> CGFloat { type.width(of: slow) + type.width(of: fast) + 126 * scale(type) }

    var body: some View {
        let scale = Self.scale(type), width = max((3.5 * scale * 2).rounded() / 2, 1)
        HStack(spacing: 16 * scale) {
            type.word(Self.slow, opacity: 0.85)
            ZStack(alignment: .leading) {
                ForEach(Array(Self.offsets.enumerated()), id: \.offset) { index, offset in
                    RoundedRectangle(cornerRadius: width / 2)
                        .fill(tint ?? FanTint.at(Double(index) / Double(Self.offsets.count - 1)).color)
                        .frame(width: width, height: 20 * scale)
                        // On whole pixels: one between two looked wider than the others.
                        .offset(x: (offset * scale * 2).rounded() / 2)
                }
            }
            .frame(width: 90 * scale + width, alignment: .leading)
            type.word(Self.fast, opacity: 0.85)
        }
    }
}

/// The graph's drawing in Core Graphics — the strokes, the line over its fill, the newest dot — so
/// that the live graph's layer and a picture's Canvas draw the same pixels. `size` is the room up to
/// the newest reading's x.
nonisolated struct FanGraphDrawing: SlidingGraphDrawing {
    struct Stop: Equatable, Sendable {
        var y: CGFloat
        var tint: FanTint
    }

    var size: CGSize
    /// The room left of the graph's edge the drawing reaches into (live: under the edge).
    var lead: CGFloat = 0
    var layout: FanHeatGraph.Layout
    var points: [CGPoint]
    var breaks: Set<Int>
    var strokes: [CGFloat]
    var strokeTints: [FanTint]
    /// The line's colour by its height, from the floor up.
    var heatStops: [Stop]
    var corners: ChartLook.Corners

    var right: CGFloat { layout.right }
    var line: CGFloat { layout.line }

    /// The line's colour at a height.
    func heatTint(at y: CGFloat) -> FanTint {
        guard let first = heatStops.first, let last = heatStops.last else { return .middle }
        if y >= first.y { return first.tint }
        if y <= last.y { return last.tint }
        for (below, above) in zip(heatStops, heatStops.dropFirst()) where y <= below.y && y >= above.y {
            let t = Double((below.y - y) / max(below.y - above.y, 0.001))
            return FanTint(red: below.tint.red + (above.tint.red - below.tint.red) * t,
                           green: below.tint.green + (above.tint.green - below.tint.green) * t,
                           blue: below.tint.blue + (above.tint.blue - below.tint.blue) * t)
        }
        return last.tint
    }

    /// The heat's gradient from the floor to the limit, each stop at `alpha(y)`.
    private func heatGradient(_ alpha: (CGFloat) -> Double) -> CGGradient? {
        let span = max(layout.floor - layout.limit, 0.001)
        let stops = heatStops.isEmpty ? [Stop(y: layout.floor, tint: .middle)] : heatStops
        return CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                          colors: stops.map { $0.tint.cgColor(alpha($0.y)) } as CFArray,
                          locations: stops.map { min(max((layout.floor - $0.y) / span, 0), 1) })
    }

    func draw(in cg: CGContext, fade: Bool, dot: Bool) {
        if fade { cg.beginTransparencyLayer(auxiliaryInfo: nil) }
        let floorPoint = CGPoint(x: 0, y: layout.floor), limitPoint = CGPoint(x: 0, y: layout.limit)

        // The fans: a stroke at each of their moments, in their colour then, fading downwards.
        if let row = layout.row {
            let width = max(1, (row.upperBound - row.lowerBound) * 0.08)
            for (x, tint) in zip(strokes, strokeTints) where x >= -width && x <= size.width + width {
                cg.saveGState()
                cg.addPath(CGPath(roundedRect: CGRect(x: x - width / 2, y: row.lowerBound, width: width, height: row.upperBound - row.lowerBound),
                                  cornerWidth: width / 2, cornerHeight: width / 2, transform: nil))
                cg.clip()
                if let gradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                                             colors: [tint.cgColor(0.95), tint.cgColor(0.35)] as CFArray, locations: [0, 1]) {
                    cg.drawLinearGradient(gradient, start: CGPoint(x: 0, y: row.lowerBound), end: CGPoint(x: 0, y: row.upperBound), options: [])
                }
                cg.restoreGState()
            }
        }

        // The heat: each run of readings a line over its fill (a gap breaks it).
        var runs: [[CGPoint]] = [[]]
        for (index, point) in points.enumerated() {
            if breaks.contains(index) { runs.append([]) }
            runs[runs.count - 1].append(point)
        }
        let span = max(layout.floor - layout.limit, 0.001)
        let fill = heatGradient { 0.15 * Double(min(max((layout.floor - $0) / span, 0), 1)) }
        let line = heatGradient { _ in 1 }
        for run in runs where run.count >= 2 {
            let path = CGMutablePath()
            path.addLines(between: run)
            let area = CGMutablePath()
            area.addPath(path)
            area.addLine(to: CGPoint(x: run[run.count - 1].x, y: layout.floor))
            area.addLine(to: CGPoint(x: run[0].x, y: layout.floor))
            area.closeSubpath()
            if let fill {
                cg.saveGState()
                cg.addPath(area)
                cg.clip()
                cg.drawLinearGradient(fill, start: floorPoint, end: limitPoint, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
                cg.restoreGState()
            }
            if let line {
                cg.saveGState()
                cg.addPath(path)
                cg.setLineWidth(layout.line)
                switch corners {
                case .rounded: cg.setLineCap(.round); cg.setLineJoin(.round)
                case .slight: cg.setLineCap(.butt); cg.setLineJoin(.bevel)
                case .square: cg.setLineCap(.square); cg.setLineJoin(.miter)
                }
                cg.replacePathWithStrokedPath()
                cg.clip()
                cg.drawLinearGradient(line, start: floorPoint, end: limitPoint, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
                cg.restoreGState()
            }
        }

        // The newest reading: a dot cut out of what is behind it.
        if dot, let last = points.last {
            Self.dot(in: cg, at: last, radius: layout.line * 2, ring: layout.line, tint: heatTint(at: last.y), corners: corners)
        }

        if fade {
            cg.setBlendMode(.destinationOut)
            if let gradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                                         colors: [CGColor(gray: 0, alpha: 1), CGColor(gray: 0, alpha: 0)] as CFArray, locations: [0, 1]) {
                cg.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: size.width * 0.12, y: 0), options: .drawsBeforeStartLocation)
            }
            cg.endTransparencyLayer()
        }
    }

    static func dotPath(_ center: CGPoint, radius: CGFloat, corners: ChartLook.Corners) -> CGPath {
        let rect = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
        return switch corners {
        case .rounded: CGPath(ellipseIn: rect, transform: nil)
        case .slight: CGPath(roundedRect: rect, cornerWidth: radius / 2, cornerHeight: radius / 2, transform: nil)
        case .square: CGPath(rect: rect, transform: nil)
        }
    }

    static func dot(in cg: CGContext, at point: CGPoint, radius: CGFloat, ring: CGFloat, tint: FanTint, corners: ChartLook.Corners) {
        cg.addPath(dotPath(point, radius: radius + ring, corners: corners))
        cg.setFillColor(CGColor(gray: 0, alpha: 0.85))
        cg.fillPath()
        cg.addPath(dotPath(point, radius: radius, corners: corners))
        cg.setFillColor(tint.cgColor())
        cg.fillPath()
    }
}
