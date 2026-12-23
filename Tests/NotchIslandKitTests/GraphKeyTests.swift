import CoreGraphics
import Foundation
import Testing
@testable import NotchIslandKit

/// A graph's key (`GraphKey`): what it says at every size a graph has, where it stands, and how Customize sets it.
@MainActor @Suite struct GraphKeyTests {
    private static let loads: [ElementID] = [.cpuLoad, .gpuLoad, .memoryLoad]

    private static func lines(_ count: Int, areKnown: Bool = false) -> GraphNames {
        .lines(loads.prefix(count).map { GraphNames.Line(name: SystemStatsWidget.title($0), tint: LoadGraph.cpuTint) }, areKnown: areKnown)
    }

    private static func captions(_ size: CGSize, lines count: Int = 3, areKnown: Bool = false, seconds: Double = 600, look: ChartLook = .plain,
                                 style: TextStyle? = nil) -> GraphCaptions {
        GraphCaptions(.statsGraphText, size: size, style: style, look: look, window: seconds, names: lines(count, areKnown: areKnown))
    }

    /// The way taken for a key `width` wide whose widths, in letters of 10 points, are these.
    private static func way(_ width: CGFloat, whole: CGFloat = 60, short: CGFloat = 40, names: CGFloat = 100, close: CGFloat = 90,
                            isTall: Bool = true, isSet: Bool = false, needsNames: Bool = true, showsTime: Bool = true,
                            showsNames: Bool = true, areKnown: Bool = false) -> GraphKeyWay? {
        GraphKeyWay.ways(points: 10, isSet: isSet, showsTime: showsTime, showsNames: showsNames, needsNames: needsNames, areKnown: areKnown,
                         hasRows: true).first { way in
            let time = way.time.map { $0 == .whole ? whole : short } ?? 0, name = way.names == nil ? 0 : way.isClose ? close : names
            return (way.names == .apart ? isTall ? max(time, name) : .infinity : time + name) * way.points / 10 <= width
        }
    }

    // MARK: What it says

    @Test func theBestWayThatFits() {
        #expect(Self.way(160) == GraphKeyWay(time: .whole, names: .row, points: 10))
        #expect(Self.way(159) == GraphKeyWay(time: .short, names: .row, points: 10))
        #expect(Self.way(139) == GraphKeyWay(time: .short, names: .row, isClose: true, points: 10))
        // Smaller letters, down to four fifths of theirs.
        #expect(Self.way(129) == GraphKeyWay(time: .short, names: .row, isClose: true, points: 9.5))
        #expect(Self.way(104) == GraphKeyWay(time: .short, names: .row, isClose: true, points: 8))
        // The names on a row of their own, as large as they were; where that leaves the plot no room, alone.
        #expect(Self.way(103) == GraphKeyWay(time: .whole, names: .apart, points: 10))
        #expect(Self.way(103, isTall: false) == GraphKeyWay(names: .row, points: 10))
        #expect(Self.way(62, isTall: false) == GraphKeyWay(names: .row, isClose: true, points: 6.5))
        #expect(Self.way(20) == nil)
    }

    /// A size picked in Customize is kept while anything fits in it: its slider does something all the way.
    @Test func aSetSizeIsKept() {
        #expect(Self.way(130, isSet: true) == GraphKeyWay(time: .short, names: .row, isClose: true, points: 10))
        #expect(Self.way(129, isSet: true) == GraphKeyWay(time: .whole, names: .apart, points: 10))
        #expect(Self.way(129, isTall: false, isSet: true) == GraphKeyWay(time: .short, names: .row, isClose: true, points: 9.5))
        #expect(Self.way(89, isSet: true) == GraphKeyWay(time: .whole, names: .apart, isClose: true, points: 9.5))
    }

    /// One line needs no name: the time comes first, and stays. What is switched off is left out.
    @Test func whatGivesWay() {
        #expect(Self.way(159, needsNames: false) == GraphKeyWay(time: .short, names: .row, points: 10))
        #expect(Self.way(129, needsNames: false) == GraphKeyWay(time: .whole, points: 10))
        #expect(Self.way(59, needsNames: false) == GraphKeyWay(time: .short, points: 10))
        #expect(Self.way(24, needsNames: false) == GraphKeyWay(time: .short, points: 6))
        #expect(Self.way(500, showsNames: false) == GraphKeyWay(time: .whole, points: 10))
        #expect(Self.way(500, showsTime: false) == GraphKeyWay(names: .row, points: 10))
        #expect(Self.way(500, showsTime: false, showsNames: false) == nil)
    }

    /// Lines the loads beside the graph name already are named in its key all the same: the time gives up its "Last" for
    /// them. They get no row of their own, and no letters get smaller for them.
    @Test func theTimeIsShortBeforeKnownNamesGo() {
        #expect(Self.way(160, areKnown: true) == GraphKeyWay(time: .whole, names: .row, points: 10))
        #expect(Self.way(159, areKnown: true) == GraphKeyWay(time: .short, names: .row, points: 10))
        #expect(Self.way(139, areKnown: true) == GraphKeyWay(time: .short, names: .row, isClose: true, points: 10))
        #expect(Self.way(130, areKnown: true) == GraphKeyWay(time: .short, names: .row, isClose: true, points: 10))
        #expect(Self.way(129, areKnown: true) == GraphKeyWay(time: .short, points: 10))
        #expect(Self.way(99, showsTime: false, areKnown: true) == GraphKeyWay(names: .row, isClose: true, points: 10))
        #expect(GraphKeyWay.ways(points: 10, isSet: false, showsTime: true, showsNames: true, needsNames: false, areKnown: true, hasRows: false).isEmpty)
    }

    /// Two and three lines are named wherever a graph shows texts: at any size of it, any reach, any type.
    @Test func theLinesAreAlwaysNamed() {
        var mono = TextStyle(), large = TextStyle()
        (mono.design, mono.isBold) = (.monospaced, true)
        large.size = FanHeatGraph.textSizes.upperBound
        for height in stride(from: FanHeatGraph.textHeight, through: 180, by: 13) {
            for width in stride(from: FanHeatGraph.textWidth, through: 420, by: 7) {
                for (lines, style) in [(2, nil), (3, nil), (3, mono), (3, large)] as [(Int, TextStyle?)] {
                    for seconds in [10.0, 45, 150, 600] {
                        let captions = Self.captions(CGSize(width: width, height: height), lines: lines, seconds: seconds, style: style)
                        #expect(captions.way.names != nil, "\(width)×\(height), \(lines) lines, \(seconds) s")
                        #expect(captions.names.size(captions.type, captions.way).width <= width && captions.side == 0)
                    }
                }
            }
        }
    }

    /// Too low for a row of them, the names stand beside the lines, inside the graph and in letters that read.
    @Test func aLowGraphNamesItsLinesToo() {
        for (lines, least) in [(2, 24), (3, 27)] {
            for height in least..<Int(FanHeatGraph.textHeight) {
                let size = CGSize(width: 162, height: CGFloat(height)), captions = Self.captions(size, lines: lines)
                #expect(captions.way.names == .beside && captions.way.time == nil && captions.rows == nil, "\(lines) at \(height)")
                #expect(captions.type.points >= 7, "\(lines) at \(height)")
                let names = captions.names.size(captions.type, captions.way)
                #expect(names.height <= size.height && names.width < captions.side && captions.side < 45)
            }
        }
        // One line needs none; nor do lines whose names are switched off.
        var look = ChartLook()
        look.showsNames = false
        let low = CGSize(width: 162, height: 40)
        #expect(Self.captions(low, lines: 1).side == 0 && Self.captions(low, look: look).side == 0)
    }

    /// System at every size it takes, on every size of the island, its lines are named in letters that read: by the loads
    /// with the graph, as bars, rings or dials, or in its key. The time is there wherever the graph has rows.
    @Test func systemNamesItsLinesAtEverySize() throws {
        var graphs = 0
        for scale in IslandScale.allCases {
            for width in 1...12 {
                for height in 1...6 {
                    for options in [[], [.gpuLoad], [.statsDials], [.gpuLoad, .statsDials], [.statsValues], [.gpuLoad, .statsValues]] as [Set<ElementID>] {
                        // The values are on as it comes: switched off in the last two.
                        let widget = IslandWidget(kind: .systemStats, frame: GridRect(column: 0, row: 0, width: width, height: height),
                                                  options: IslandWidgetKind.systemStats.defaultOptions.symmetricDifference(options))
                        let layout = SystemStatsLayout.layout(widget, WidgetLayoutTests.room(widget, scale: scale))
                        guard let size = layout[.statsGraph]?.frame.size else { continue }
                        graphs += 1
                        let areKnown = SystemStatsLayout.namesLines(widget), loads = SystemStatsLayout.shown(widget)
                        #expect(areKnown == loads.contains { layout[$0] != nil }, "\(scale) \(width)×\(height) \(options)")
                        for seconds in [10.0, 45, 600] {
                            let captions = Self.captions(size, lines: loads.count, areKnown: areKnown, seconds: seconds)
                            #expect((areKnown || captions.way.names != nil) && (captions.way.time != nil) == (captions.rows != nil) && captions.type.points >= 7,
                                    "\(scale) \(width)×\(height) \(options) \(size) \(seconds) s")
                        }
                    }
                }
            }
        }
        #expect(graphs > 500)
    }

    /// Three dials and the graph in what they leave: all of the key on one row.
    @Test func theGraphBesideThreeDials() throws {
        let widget = IslandWidget(kind: .systemStats, frame: GridRect(column: 0, row: 0, width: 12, height: 3),
                                  options: [.cpuLoad, .gpuLoad, .memoryLoad, .statsDials, .statsGraph])
        let size = try #require(SystemStatsLayout.layout(widget, WidgetLayoutTests.room(widget))[.statsGraph]).frame.size
        for (seconds, time) in [(10.0, "Last 10 s"), (600, "Last 10 min")] {
            let captions = Self.captions(size, areKnown: true, seconds: seconds)
            #expect(captions.way.names == .row && captions.time == time, "\(size) \(captions.way)")
        }
        #expect(Self.captions(CGSize(width: 300, height: 110), seconds: 10).time == "Last 10 s")
    }

    /// Customize's slider starts from the size drawn: letters made smaller to fit are called as large as they are.
    @Test func customizeKnowsTheSizeDrawn() {
        var widget = IslandWidget(kind: .systemStats, frame: GridRect(column: 0, row: 0, width: 12, height: 3),
                                  options: [.cpuLoad, .gpuLoad, .memoryLoad, .statsGraph])
        widget.config.seconds = 10
        let narrow = CGSize(width: 145, height: 114), wide = CGSize(width: 300, height: 114)
        func own(_ size: CGSize) -> CGFloat { GraphCaptions.ownPoints(of: .statsGraph, in: widget, size: size) }
        #expect(own(narrow) == Self.captions(narrow, seconds: 10).type.points && own(narrow) < own(wide))
        #expect(own(wide) == FanHeatGraph.textPoints(height: 114))
        var style = TextStyle()
        style.size = 15
        widget.setTextStyle(style, of: .statsGraphText)
        #expect(own(wide) == FanHeatGraph.textPoints(height: 114))
    }

    /// Fan Control's strokes are explained where that fits, never in place of the time.
    @Test func theRhythmGivesWayToTheTime() {
        for width in stride(from: FanHeatGraph.textWidth, through: 300, by: 9) {
            let captions = GraphCaptions(.tempGraphText, size: CGSize(width: width, height: 80), style: nil, look: .plain, window: 600,
                                         names: .rhythm(nil))
            #expect(captions.way.time != nil && captions.way.names != .apart && captions.type.points == 8.5)
            #expect((captions.way.names == .row) == (width >= 135))
        }
    }

    // MARK: Where it is

    /// The key, under the graph or over it, and the names' own row never touch the percentages or the plot, and
    /// everything is inside the graph.
    @Test func theRowsKeepClear() throws {
        for place in ChartLook.KeyPlace.allCases {
            for time in ChartLook.Time.allCases {
                for (showsNames, width) in [(true, 400), (true, 110), (false, 400)] as [(Bool, CGFloat)] {
                    var look = ChartLook()
                    (look.keyPlace, look.time, look.showsNames) = (place, time, showsNames)
                    let size = CGSize(width: width, height: 126), captions = Self.captions(size, look: look), rows = try #require(captions.rows)
                    let band = captions.type.band, layout = LoadGraph.layout(size, rows: rows, caption: band, column: 30)
                    #expect((rows.names != nil) == (showsNames && width < 200 && time != .none))
                    #expect((rows.key != nil) == look.hasKey)
                    // The percentages' letters, over the highest line and under the lowest.
                    let texts = (layout.top - band / 2)...(layout.floor + band / 2)
                    #expect(texts.lowerBound >= -0.01 && texts.upperBound <= size.height + 0.01 && layout.floor - layout.top >= 30)
                    for row in [rows.key, rows.names].compactMap({ $0 }) {
                        #expect(row.lowerBound >= 0 && row.upperBound <= size.height)
                        #expect(row.lowerBound - texts.upperBound >= 5.99 || texts.lowerBound - row.upperBound >= 5.99, "\(place) \(time) \(width)")
                    }
                    if let key = rows.key { #expect(place == .above ? key.lowerBound == 0 : key.upperBound == size.height) }
                    // Without a key the plot has all of it.
                    if !look.hasKey { #expect(layout.floor + band / 2 == size.height && layout.top == band / 2) }
                    // Fan Control's strokes as much.
                    let strokes = try #require(FanHeatGraph.layout(size, rows: rows, caption: band, column: 30).row)
                    #expect(abs(strokes.upperBound - rows.plot.upperBound) < 0.01 && strokes.lowerBound > rows.plot.lowerBound)
                }
            }
        }
    }

    // MARK: Its look

    @Test func aLookSavedBeforeTheKeyKeepsIt() throws {
        let old = #"{"corners":"square","lowColor":{"automatic":{}},"percentStep":25}"#
        let look = try JSONDecoder().decode(ChartLook.self, from: Data(old.utf8))
        #expect(look.corners == .square && look.percentStep == 25 && look.showsNames && look.time == .glass && look.keyPlace == .below)
        #expect(try JSONDecoder().decode(ChartLook.self, from: Data("{}".utf8)) == .plain)
        // What this build does not know is its own.
        let other = try JSONDecoder().decode(ChartLook.self, from: Data(#"{"time":"neon","keyPlace":3,"showsNames":false}"#.utf8))
        #expect(other.time == .glass && other.keyPlace == .below && !other.showsNames)
    }

    @Test func aKeysLookIsKept() throws {
        var look = ChartLook()
        (look.showsNames, look.time, look.keyPlace) = (false, .plain, .above)
        look.sanitize()
        #expect(look != .plain && look.hasKey)
        var widget = IslandWidget(kind: .systemStats, frame: GridRect(column: 0, row: 0, width: 6, height: 3),
                                  options: IslandWidgetKind.systemStats.defaultOptions)
        widget.setChartLook(look, of: .statsGraph)
        let stored = try JSONDecoder().decode(IslandWidget.self, from: JSONEncoder().encode(widget))
        #expect(stored.chartLook(of: .statsGraph) == look)
        look.time = .none
        #expect(!look.hasKey)
    }
}
