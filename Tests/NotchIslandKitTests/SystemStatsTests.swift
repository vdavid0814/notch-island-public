import Foundation
import Testing
@testable import NotchIslandKit

/// System: the graphics processor's share, which layout a size gets (lines, rings, the graph with
/// dials), the dials' texts, the graph's drawing, and widgets saved before the graph.
@MainActor @Suite struct SystemStatsTests {
    private func layout(_ widget: IslandWidget) -> WidgetLayout { SystemStatsLayout.layout(widget, WidgetLayoutTests.room(widget)) }

    private func widget(_ width: Int, _ height: Int, _ options: Set<ElementID> = IslandWidgetKind.systemStats.defaultOptions) -> IslandWidget {
        IslandWidget(kind: .systemStats, frame: GridRect(column: 0, row: 0, width: width, height: height), options: options)
    }

    @Test func graphicsShareFromTheAcceleratorsStatistics() {
        #expect(GPUStats.utilization(in: ["Device Utilization %": 35, "Renderer Utilization %": 20]) == 0.35)
        // The renderer's where the device's is missing; held within 0…1.
        #expect(GPUStats.utilization(in: ["Renderer Utilization %": 20]) == 0.2)
        #expect(GPUStats.utilization(in: ["Device Utilization %": 140]) == 1)
        #expect(GPUStats.utilization(in: ["Alloc system memory": 2_120_646_656]) == nil)
    }

    /// Bars side by side a row tall, under their texts, those on one line from where it has room for them; rings two rows tall
    /// but narrow, the graph from four columns, always with the loads; the dials beside or over it where switched on.
    @Test func theLayoutFollowsTheSize() {
        func style(_ widget: IslandWidget) -> SystemStatsLayout.Style { SystemStatsLayout.style(widget, WidgetLayoutTests.room(widget)) }
        #expect(style(widget(2, 1)) == .meter && style(widget(3, 1)) == .block && style(widget(5, 1)) == .meter && style(widget(12, 1)) == .meter)
        let far = layout(widget(12, 1))
        #expect(far[.cpuLoad]?.frame.midY == far[.memoryLoad]?.frame.midY, "side by side")
        // One alone in two cells: its bar under its texts.
        #expect(style(widget(2, 1, [.cpuLoad])) == .meter)
        #expect([.ring, .namedRing].contains(style(widget(3, 2))))
        // The loads before the graph, or over it; their values switched off, it is alone.
        for (width, height) in [(5, 2), (12, 2), (4, 3), (12, 3)] {
            let whole = IslandWidgetKind.systemStats.defaultOptions
            #expect(layout(widget(width, height)).slots.map(\.id) == [.cpuLoad, .memoryLoad, .statsGraph], "\(width)×\(height)")
            #expect(layout(widget(width, height, whole.subtracting([.statsValues]))).slots.map(\.id) == [.statsGraph], "\(width)×\(height)")
        }
        // Graph off: rings again.
        #expect(style(widget(5, 2, [.cpuLoad, .memoryLoad])) == .ring)
        // Dials: all three loads, and the graph from where it has room on.
        let all: Set<ElementID> = [.cpuLoad, .gpuLoad, .memoryLoad, .statsGraph, .statsDials]
        #expect(layout(widget(6, 2, all)).slots.map(\.id) == [.cpuLoad, .gpuLoad, .memoryLoad])
        for width in 7...12 {
            let wide = layout(widget(width, 3, all))
            #expect(wide.slots.map(\.id) == [.cpuLoad, .gpuLoad, .memoryLoad, .statsGraph] && wide[.statsGraph]!.frame.width >= wide[.statsGraph]!.frame.height, "\(width)×3")
        }
        // Customize: the graph has no room in a row, the dials none under two rows.
        let row = widget(3, 1), room = WidgetLayoutTests.room(row)
        #expect(!WidgetLayouts.hasRoom(for: .statsGraph, in: row, room: room) && !WidgetLayouts.hasRoom(for: .statsDials, in: row, room: room))
        let dials = widget(6, 2)
        #expect(WidgetLayouts.hasRoom(for: .statsDials, in: dials, room: WidgetLayoutTests.room(dials)))
        // The values are the graph's: without it, or with dials, their switch would do nothing.
        #expect(WidgetLayouts.hasRoom(for: .statsValues, in: dials, room: WidgetLayoutTests.room(dials)))
        #expect(!WidgetLayouts.hasRoom(for: .statsValues, in: row, room: room))
        // The graph alone: each load is a line of it, so its switch has something to show.
        let alone = widget(6, 2, [.cpuLoad, .statsGraph])
        for load in SystemStatsLayout.loads { #expect(WidgetLayouts.hasRoom(for: load, in: alone, room: WidgetLayoutTests.room(alone)), "\(load.rawValue)") }
        // The values too, where the graph has room with them alone, or without them alone.
        for scale in [IslandScale.compact, .large] {
            for size in [widget(3, 2), widget(3, 3)] {
                var bare = size
                bare.options.remove(.statsValues)
                let room = WidgetLayoutTests.room(size, scale: scale), changes = SystemStatsLayout.layout(size, room) != SystemStatsLayout.layout(bare, room)
                #expect(WidgetLayouts.hasRoom(for: .statsValues, in: size, room: room) == changes, "\(scale) \(size.frame)")
            }
        }
    }

    /// A load's value stands clear of its name: two figures at their full size, 100 % whole too, a little smaller.
    @Test func aFullLoadIsClearOfItsName() {
        for scale in [IslandScale.extraSmall, .compact, .standard, .large] {
            for (width, height) in CoreKindsTests.sizes(.systemStats) {
                for options in [IslandWidgetKind.systemStats.defaultOptions, [.cpuLoad, .gpuLoad, .memoryLoad], [.cpuLoad, .gpuLoad, .memoryLoad, .statsGraph, .statsValues]] {
                    let widget = widget(width, height, options), room = WidgetLayoutTests.room(widget, scale: scale)
                    let style = SystemStatsLayout.style(widget, room)
                    guard style == .meter || style == .line else { continue }
                    let texts = SystemStatsLayout.texts(widget, room), value = TextMeasure.width("88%", size: texts.value, weight: .semibold, isFigure: true)
                    #expect(texts.name >= 7 && texts.value >= texts.name, "\(scale) \(width)×\(height)")
                    for slot in SystemStatsLayout.layout(widget, room).slots where slot.id != .statsGraph {
                        let name = TextMeasure.width(SystemStatsWidget.title(slot.id), size: texts.name, weight: .medium)
                        #expect(name + value + texts.name * 0.3 <= slot.frame.width, "\(scale) \(width)×\(height) \(slot.id.rawValue) in \(slot.frame.width)")
                        let places = StatBar(line: slot.id, value: 1, size: slot.frame.size, tint: LoadGraph.cpuTint, style: style, textSize: texts.name,
                                             valueSize: texts.value, barHeight: texts.bar, look: .plain).places
                        let full = WidgetText.fitted(.innerText(slot.id, places.value, places.valueSlot, style: nil), text: "100%")
                        #expect(places.title.minX + name + texts.name * 0.3 <= places.value.minX + full.letters.minX, "\(scale) \(width)×\(height) \(slot.id.rawValue)")
                        #expect(full.lines.allSatisfy { !$0.isCut } && full.points >= texts.value * 0.65 && full.points >= 8, "\(scale) \(width)×\(height) \(full.points) of \(texts.value)")
                    }
                }
            }
        }
    }

    /// The loads name the graph's lines where they stand with it; dials switched on that have no room name none.
    @Test func theLinesHaveTheirNames() {
        let dials: Set<ElementID> = [.cpuLoad, .memoryLoad, .statsGraph, .statsDials]
        for scale in [IslandScale.extraSmall, .compact, .standard, .large] {
            for (width, height) in CoreKindsTests.sizes(.systemStats) where height > 1 {
                let widget = widget(width, height, dials), room = WidgetLayoutTests.room(widget, scale: scale), layout = SystemStatsLayout.layout(widget, room)
                guard layout[.statsGraph] != nil else { continue }
                #expect(SystemStatsLayout.namesLines(widget, room) == (layout[.cpuLoad] != nil), "\(scale) \(width)×\(height)")
            }
        }
    }

    @Test func theDialsTexts() {
        #expect(SystemStatsWidget.percentNumber(0.234) == "23")
        #expect(SystemStatsWidget.percentNumber(1.4) == "100")
        // Gigabytes as Activity Monitor counts them, two decimals in the locale's way.
        let bytes = UInt64(16.12 * 1_073_741_824)
        #expect(SystemStatsWidget.gigabytes(bytes, locale: Locale(identifier: "en_US")) == "16.12")
        #expect(SystemStatsWidget.gigabytes(bytes, locale: Locale(identifier: "hu_HU")) == "16,12")
        #expect(SystemStatsWidget.memoryWord(physical: 17_179_869_184).contains("16"))
        #expect(!SystemStatsWidget.memoryWord(physical: 17_179_869_184, short: true).contains("GB"))
        #expect(SystemStatsWidget.word(0.05) != SystemStatsWidget.word(0.9))
    }

    /// The graph: 100 % at its top, 0 % at its floor, texts from 56 pt; the processor's line drawn
    /// last (on top).
    @Test func theGraphsDrawing() {
        let rows = GraphRows(height: 80, band: 6, way: GraphKeyWay(time: .whole, names: .row, points: 8.5), look: .plain)
        let layout = LoadGraph.layout(CGSize(width: 240, height: 80), rows: rows, caption: 6, column: 30)
        #expect(layout.showsTexts && layout.plot == 210 && layout.top < layout.floor)
        #expect(!LoadGraph.layout(CGSize(width: 240, height: 40), rows: nil, caption: 6, column: 30).showsTexts)
        let now = Date(timeIntervalSinceReferenceDate: 800_000_000)
        let history = SystemStatsWidget.sampleHistory(now: now)
        let series = [ElementID.cpuLoad, .memoryLoad].map {
            LoadGraph.Series(id: $0, name: SystemStatsWidget.title($0), samples: history[$0] ?? [], tint: LoadGraph.cpuTint)
        }
        let graph = LoadGraph(series: series, now: now, window: 600, size: CGSize(width: 240, height: 80))
        #expect(graph.y(1, layout: layout) == layout.top && graph.y(0, layout: layout) == layout.floor)
        #expect(graph.y(2, layout: layout) == layout.top)
        #expect(ChartLook.plain.percentages == [0, 50, 100])
    }

    /// Read while a graph is on a board and somebody at the Mac.
    @Test func theHistoryRestsAndEnds() {
        let stats = SystemStatsMonitor()
        stats.setSuspended(false)
        #expect(!stats.isReadingHistory)
        stats.keepHistory(gpu: false)
        #expect(stats.isReadingHistory)
        stats.setSuspended(true)
        stats.keepHistory(gpu: true)
        #expect(!stats.isReadingHistory && stats.keepsHistory)
        stats.setSuspended(false)
        #expect(stats.isReadingHistory)
        stats.stopHistory()
        #expect(!stats.isReadingHistory && !stats.keepsHistory)
        stats.setSuspended(true)
        stats.setSuspended(false)
        #expect(!stats.isReadingHistory)
    }

    @Test func historyKeepsTenMinutes() {
        var series: [SensorSample] = []
        let start = Date(timeIntervalSinceReferenceDate: 0)
        for second in stride(from: 0, through: 900, by: 15) {
            SensorSample.append(SensorSample(date: start.addingTimeInterval(TimeInterval(second)), value: 0.5), to: &series, window: 600)
        }
        #expect(series.first.map { start.addingTimeInterval(900).timeIntervalSince($0.date) <= 605 } == true)
        // At most one a second.
        let count = series.count
        SensorSample.append(SensorSample(date: start.addingTimeInterval(900.3), value: 0.5), to: &series, window: 600)
        #expect(series.count == count)
    }

    /// A System widget saved before the graph shows it as a new one does, its values with it; Graphics and Dials stay off.
    @Test func aWidgetSavedBeforeTheGraphGetsIt() throws {
        let json = #"{"version":4,"kind":"systemStats","frame":{"column":0,"row":0,"width":5,"height":2},"options":["cpuLoad","memoryLoad"]}"#
        let old = try JSONDecoder().decode(IslandWidget.self, from: Data(json.utf8))
        #expect(old.options == [.cpuLoad, .memoryLoad, .statsGraph, .statsValues])
        // One arranged by hand while the graph was alone stays so.
        let placed = #"{"version":5,"kind":"systemStats","frame":{"column":0,"row":0,"width":5,"height":2},"options":["cpuLoad","memoryLoad","statsGraph"],"offsets":{"statsGraph":{"x":4,"y":0}}}"#
        let own = try JSONDecoder().decode(IslandWidget.self, from: Data(placed.utf8))
        #expect(own.options == [.cpuLoad, .memoryLoad, .statsGraph] && layout(own).slots.map(\.id) == [.statsGraph])
        let saved = try JSONDecoder().decode(IslandWidget.self, from: JSONEncoder().encode(widget(5, 2, [.cpuLoad])))
        #expect(saved.options == [.cpuLoad])
        #expect(!IslandWidgetKind.systemStats.defaultOptions.contains(.gpuLoad))
        #expect(!IslandWidgetKind.systemStats.defaultOptions.contains(.statsDials))
    }
}
