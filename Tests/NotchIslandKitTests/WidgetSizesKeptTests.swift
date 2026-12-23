import CoreGraphics
import Foundation
import Testing
@testable import NotchIslandKit

/// What Customize sets at one size is that size's: a widget resized, changed there and resized back is as it was left,
/// whichever setting it was; and what was set at one size does no harm at another.
@MainActor struct WidgetSizesKeptTests {
    private typealias Resize = WidgetResizeTests

    /// A widget alone on a board, changed as Customize changes one (`WidgetCustomizeView.anchor`, then a setting).
    private struct Bench {
        var board: WidgetBoard
        let id: WidgetID
        var widget: IslandWidget { board.widget(id)! }

        init(_ kind: IslandWidgetKind, _ width: Int, _ height: Int, _ options: Set<ElementID>? = nil) {
            self.init(IslandWidget(kind: kind, frame: GridRect(column: 0, row: 0, width: width, height: height), options: options ?? kind.defaultOptions))
        }

        init(_ widget: IslandWidget) {
            board = WidgetBoard(widgets: [widget])
            id = widget.id
        }

        mutating func customize(_ change: (inout IslandWidget) -> Void) {
            let widget = widget
            if widget.isLegacy || widget.arrangedSize != nil { board.update(id) { $0 = WidgetPlacement.rebased(widget, in: WidgetLayoutTests.room(widget)) } }
            board.update(id, change)
        }

        /// Its corner dragged to another size (`AppModel.resized`).
        mutating func resize(_ width: Int, _ height: Int) {
            let widget = widget
            if widget.isLegacy { board.update(id) { $0 = WidgetPlacement.rebased(widget, in: WidgetLayoutTests.room(widget)) } }
            let isDone = board.setFrame(GridRect(column: 0, row: 0, width: width, height: height), for: id)
            #expect(isDone, "\(widget.kind.rawValue) to \(width)×\(height)")
        }

        /// The app quit and started again.
        mutating func restart() throws { board = try JSONDecoder().decode(WidgetBoard.self, from: JSONEncoder().encode(board)) }
    }

    private static func button(_ id: ElementID, _ change: @escaping (inout ButtonLook) -> Void) -> (inout IslandWidget) -> Void {
        { widget in
            var look = widget.buttonLook(of: id)
            change(&look)
            widget.setButtonLook(look, of: id)
        }
    }

    /// Settings that are each size's own, one at two sizes.
    private static let settings: [(name: String, kind: IslandWidgetKind, one: (inout IslandWidget) -> Void, other: (inout IslandWidget) -> Void)] = [
        ("button size", .nowPlaying, button(.playbackButtons) { $0.size = 1.4 }, button(.playbackButtons) { $0.size = 0.7 }),
        ("symbol size", .nowPlaying, button(.playbackButtons) { $0.iconScale = 1.3 }, button(.playbackButtons) { $0.iconScale = 0.8 }),
        ("button shape", .timer, button(.timerActions) { $0.shape = .circle }, button(.timerActions) { $0.shape = .capsule }),
        ("cover", .nowPlaying, { $0.imageLooks[.artwork] = { var look = ImageLook.plain; look.fit = .fill; return look }() },
         { $0.imageLooks[.artwork] = { var look = ImageLook.plain; look.fit = .own; return look }() }),
        ("line", .nowPlaying, { widget in widget.setProgressLook({ var look = widget.progressLook(of: .progress); look.barThickness = 1.6; return look }(), of: .progress) },
         { widget in widget.setProgressLook({ var look = widget.progressLook(of: .progress); look.barThickness = 0.7; return look }(), of: .progress) }),
        ("lines", .nowPlaying, { widget in widget.setTextStyle({ var style = widget.textStyle(of: .trackInfo); style.maxLines = 2; return style }(), of: .trackInfo) },
         { widget in widget.setTextStyle({ var style = widget.textStyle(of: .trackInfo); style.maxLines = 1; return style }(), of: .trackInfo) }),
    ]

    @Test func everySettingIsItsSizesOwn() throws {
        for setting in Self.settings { try isItsSizesOwn(setting) }
    }

    private func isItsSizesOwn(_ setting: (name: String, kind: IslandWidgetKind, one: (inout IslandWidget) -> Void, other: (inout IslandWidget) -> Void)) throws {
        var bench = Bench(setting.kind, 7, 3)
        bench.customize(setting.one)
        let made = bench.widget.arrangement, drawn = Resize.parts(bench.widget)
        bench.resize(5, 2)
        bench.customize(setting.other)
        let there = bench.widget.arrangement
        try bench.restart()
        bench.resize(7, 3)
        #expect(bench.widget.arrangement == made, "\(setting.name)")
        #expect(Resize.parts(bench.widget) == drawn, "\(setting.name)")
        bench.resize(5, 2)
        #expect(bench.widget.arrangement == there, "\(setting.name), there once more")
    }

    /// A main button is a circle on a narrow widget and a capsule on a wide one, until one of them is picked: that is it
    /// at every size, whatever else is changed on the way.
    @Test(arguments: [IslandWidgetKind.timer, .stopwatch]) func aPickedShapeStays(_ kind: IslandWidgetKind) throws {
        let id: ElementID = kind == .timer ? .timerActions : .stopwatchButton
        for (from, to, shape) in [((6, 2), (4, 2), ButtonLook.Shape.circle), ((4, 2), (6, 2), .capsule)] {
            var bench = Bench(kind, from.0, from.1)
            #expect(bench.widget.buttonLook(of: id).shape != shape)
            bench.customize(Self.button(id) { $0.shape = shape })
            bench.resize(to.0, to.1)
            #expect(bench.widget.buttonLook(of: id).shape == shape)
            bench.customize { $0.background = .none }
            try bench.restart()
            bench.resize(from.0, from.1)
            #expect(bench.widget.buttonLook(of: id).shape == shape, "\(kind.rawValue) \(from) by \(to)")
        }
        // Only its size set, it still is what a widget that wide has.
        var bench = Bench(kind, 6, 2)
        bench.customize(Self.button(id) { $0.size = 0.9 })
        bench.resize(4, 2)
        #expect(bench.widget.buttonLook(of: id).shape == .circle)
        bench.resize(6, 2)
        #expect(bench.widget.buttonLook(of: id).shape == .capsule)
    }

    /// A button made larger and a text given more lines are that at another size only where there is room for it.
    @Test(arguments: IslandWidgetKind.allCases) func whatWasMadeLargerComesOverNothingElsewhere(_ kind: IslandWidgetKind) {
        let size = kind.defaultSize, spec = kind.spec
        let made = Resize.parts(Bench(kind, size.width, size.height).widget)
        for part in made.values where part.slot.button != nil || part.text.map({ !$0.isExact }) == true {
            var bench = Bench(kind, size.width, size.height)
            guard !bench.widget.isFixed(part.id), part.slot.button == nil || spec.buttons.contains(part.id) else { continue }
            bench.customize { widget in
                if part.slot.button != nil {
                    Self.button(part.id) { $0.size = 1.6 }(&widget)
                } else {
                    var style = widget.textStyle(of: part.id)
                    style.maxLines = 3
                    widget.setTextStyle(style, of: part.id)
                }
            }
            for other in Resize.sizes(kind) where other != size {
                let there = Resize.at(bench.widget, other.width, other.height), room = WidgetLayoutTests.room(there)
                let now = Resize.parts(there), comes = Resize.parts(Resize.at(Bench(kind, size.width, size.height).widget, other.width, other.height))
                guard let frame = now[part.id]?.frame, let own = comes[part.id]?.frame else { continue }
                let what = "\(kind.rawValue) \(part.id.rawValue), to \(other.width)×\(other.height)"
                let whole = room.bounds.insetBy(dx: -room.padding - 1.1, dy: -room.padding - 1.1)
                #expect(whole.contains(frame) || !whole.contains(own), "\(what): \(frame)")
                for next in now.values where next.id != part.id {
                    let both = frame.intersection(next.frame), was = comes[next.id].map { own.intersection($0.frame) } ?? .null
                    let far = both.isNull ? 0 : min(both.width, both.height), before = was.isNull ? 0 : min(was.width, was.height)
                    #expect(far <= before + 2, "\(what): \(far) over \(next.id.rawValue)")
                }
            }
        }
    }

    /// Taken to another size as it comes and changed there, it is as it comes again back at the size it had.
    @Test(arguments: IslandWidgetKind.allCases) func backWhereNothingWasSetItIsAsItComes(_ kind: IslandWidgetKind) throws {
        let size = kind.defaultSize
        for other in Resize.sizes(kind) where other != size {
            var bench = Bench(kind, size.width, size.height)
            let comes = Resize.parts(bench.widget)
            bench.resize(other.width, other.height)
            guard let part = Resize.parts(bench.widget).values.sorted(by: { $0.id.rawValue < $1.id.rawValue }).first(where: { !bench.widget.isFixed($0.id) }) else { continue }
            bench.customize { widget in WidgetPlacement.set(part.id, to: part.frame.offsetBy(dx: 4, dy: -3), in: &widget, room: WidgetLayoutTests.room(widget)) }
            let there = Resize.parts(bench.widget)
            try bench.restart()
            bench.resize(size.width, size.height)
            #expect(Resize.parts(bench.widget) == comes, "\(kind.rawValue) by \(other.width)×\(other.height)")
            bench.resize(other.width, other.height)
            #expect(Resize.parts(bench.widget) == there, "\(kind.rawValue) at \(other.width)×\(other.height) again")
        }
    }

    /// Its colour alone set, a main button has the shape of the width it is on.
    @Test func aColouredButtonHasTheShapeOfItsSize() {
        var bench = Bench(.timer, 6, 2)
        bench.customize(Self.button(.timerActions) { ($0.fill, $0.fillColor) = (.colour, .init(red: 1, green: 0.5, blue: 0)) })
        for (width, shape) in [(4, ButtonLook.Shape.circle), (3, .circle), (7, .capsule), (4, .circle), (6, .capsule)] {
            bench.resize(width, 2)
            #expect(bench.widget.buttonLook(of: .timerActions).shape == shape, "\(width) wide")
            #expect(bench.widget.buttonLook(of: .timerActions).fill == .colour)
        }
    }

    /// At a size nothing was set at, it is the same whichever size it comes from.
    @Test func theWayThereMakesNoDifference() {
        var bench = Bench(.nowPlaying, 7, 3)
        func move(_ y: CGFloat) -> (inout IslandWidget) -> Void {
            { widget in
                let room = WidgetLayoutTests.room(widget), frame = Resize.parts(widget)[.trackInfo]!.frame
                WidgetPlacement.set(.trackInfo, to: frame.offsetBy(dx: 0, dy: y), in: &widget, room: room)
            }
        }
        bench.customize(move(-5))
        bench.resize(4, 3)
        bench.customize(move(6))
        for size in Resize.sizes(.nowPlaying) where size != GridSize(width: 7, height: 3) && size != GridSize(width: 4, height: 3) {
            let fromFour = Resize.at(bench.widget, size.width, size.height), fromSeven = Resize.at(Resize.at(bench.widget, 7, 3), size.width, size.height)
            #expect(Resize.parts(fromFour).mapValues(\.frame) == Resize.parts(fromSeven).mapValues(\.frame), "\(size.width)×\(size.height)")
        }
    }

    /// The same widget on a larger or smaller island: a button made larger stays that, whatever it is over.
    @Test func aLargerButtonIsLargerOnEveryIsland() {
        var bench = Bench(.nowPlaying, 7, 3)
        bench.customize(Self.button(.playbackButtons) { $0.size = 1.4 })
        bench.customize { widget in WidgetPlacement.set(.trackInfo, to: Resize.parts(widget)[.trackInfo]!.frame.offsetBy(dx: 1, dy: 0), in: &widget, room: WidgetLayoutTests.room(widget)) }
        let plain = Bench(.nowPlaying, 7, 3).widget
        for scale in IslandScale.allCases {
            func side(_ widget: IslandWidget) -> CGFloat {
                WidgetPlacement.parts(of: widget, in: WidgetLayoutTests.room(widget, scale: scale)).first { $0.id == .playbackButtons }?.frame.width ?? 0
            }
            #expect(abs(side(bench.widget) / side(plain) - 1.4) < 0.06, "\(scale): \(side(bench.widget)) for \(side(plain))")
        }
    }

    /// Written down where a larger button had to be standard, its symbol is as large as it was seen; not smaller at each
    /// size it is written down at.
    @Test func aButtonWrittenDownIsAsItWasSeen() {
        for (kind, id, size) in [(IslandWidgetKind.nowPlaying, ElementID.playbackButtons, (7, 3)), (.stopwatch, .stopwatchButton, (5, 1)), (.timer, .timerActions, (5, 2)), (.wifi, .controlButton, (4, 2))] {
            var bench = Bench(kind, size.0, size.1)
            bench.customize(Self.button(id) { $0.size = 1.6 })
            for size in Resize.sizes(kind) { isWrittenDownAsSeen(bench, size) }
        }
    }

    private func isWrittenDownAsSeen(_ from: Bench, _ size: GridSize) {
        var bench = from
        bench.resize(size.width, size.height)
        let seen = Resize.parts(bench.widget)
        bench.customize { $0.background = .plate }
        let now = Resize.parts(bench.widget)
        for (id, part) in seen where part.slot.button != nil {
            #expect(abs(part.unit - (now[id]?.unit ?? 0)) < 0.6, "\(bench.widget.kind.rawValue) \(size) \(id.rawValue): \(part.unit), then \(now[id]?.unit ?? 0)")
        }
    }

    // MARK: Version 5

    /// One arranged in version 5 where that had no room for some of its elements: they are off there, as they were seen,
    /// and there at the sizes that have the room.
    @Test func whatHadNoRoomInVersion5IsThereWithRoom() throws {
        let json = #"{"version":5,"kind":"nowPlaying","frame":{"column":0,"row":0,"width":4,"height":2},"options":["artist","artwork","playbackButtons","progress","skipButtons","trackInfo"],"designSize":{"width":4,"height":2},"offsets":{"trackInfo":{"x":2,"y":1}}}"#
        var bench = Bench(try JSONDecoder().decode(IslandWidget.self, from: Data(json.utf8)))
        let seen = Resize.parts(bench.widget)
        #expect(seen[.artwork] == nil)
        bench.resize(7, 3)
        #expect(Resize.parts(bench.widget)[.artwork] != nil)
        try bench.restart()
        bench.resize(4, 2)
        #expect(Resize.parts(bench.widget).mapValues(\.frame) == seen.mapValues(\.frame))
        // Switched off by hand elsewhere, it is off; switched on here, it is on.
        var off = bench
        off.resize(7, 3)
        off.board.setOption(.artwork, false, for: off.id)
        off.resize(4, 2)
        off.resize(7, 3)
        #expect(!off.widget.shows(.artwork))
        bench.board.setOption(.artwork, true, for: bench.id)
        bench.resize(7, 3)
        bench.resize(4, 2)
        #expect(bench.widget.shows(.artwork))
    }

    /// One arranged in version 5 that stood at another size as the app was updated: back at its own, as it was there.
    @Test(arguments: [
        #"{"version":5,"kind":"timer","frame":{"column":0,"row":0,"width":5,"height":1},"designSize":{"width":5,"height":2},"options":["readout","ruler","timerSeconds"],"offsets":{"readout":{"x":0,"y":-6},"timerActions":{"x":3,"y":0}},"textStyles":{"readout":{"alignment":"trailing","box":{"width":87,"height":36},"overflow":"truncate","size":27}}}"#,
        #"{"version":5,"kind":"nowPlaying","frame":{"column":0,"row":0,"width":6,"height":1},"designSize":{"width":7,"height":3},"options":["artist","artwork","playbackButtons","progress","skipButtons","trackInfo"],"offsets":{"artist":{"x":0,"y":16},"trackInfo":{"x":0,"y":13}},"textStyles":{"artist":{"box":{"width":178,"height":17},"isBold":true,"overflow":"shrink"},"trackInfo":{"box":{"width":179,"height":24},"maxLines":2,"overflow":"shrink","size":10}}}"#,
    ]) func aVersion5WidgetStandingElsewhereIsItselfAgain(_ json: String) throws {
        let widget = try JSONDecoder().decode(IslandWidget.self, from: Data(json.utf8)), size = try #require(widget.designSize)
        var there = widget
        (there.frame.width, there.frame.height) = (size.width, size.height)
        let should = Resize.parts(there), back = Resize.parts(Resize.at(WidgetPlacement.rebased(widget, in: WidgetLayoutTests.room(widget)), size.width, size.height))
        #expect(Set(back.keys) == Set(should.keys))
        for (id, part) in should {
            let now = try #require(back[id])
            #expect(abs(part.frame.minX - now.frame.minX) < 0.1 && abs(part.frame.minY - now.frame.minY) < 0.1 && abs(part.frame.width - now.frame.width) < 0.1, "\(id.rawValue): \(part.frame), then \(now.frame)")
            #expect(part.style == now.style, "\(id.rawValue)")
        }
    }

    /// Dials made as large as the widget holds inside its margin are inside that at every other size too.
    @Test func dialsMadeLargerKeepTheMargin() {
        var bench = Bench(.systemStats, 12, 3)
        bench.customize { widget in
            widget.options.formUnion([.statsDials, .cpuLoad, .gpuLoad, .memoryLoad])
            let room = WidgetLayoutTests.room(widget)
            for part in WidgetPlacement.parts(of: widget, in: room) where SystemStatsLayout.loads.contains(part.id) {
                let larger = min(1.24, (room.height - 1) / part.frame.height)
                let size = CGSize(width: part.frame.width * larger, height: part.frame.height * larger)
                WidgetPlacement.set(part.id, to: CGRect(x: part.frame.minX * larger, y: (room.height - size.height) / 2, width: size.width, height: size.height), in: &widget, room: room)
            }
        }
        for size in Resize.sizes(.systemStats) where size.width >= 6 {
            bench.resize(size.width, size.height)
            let inside = WidgetLayoutTests.room(bench.widget).bounds.insetBy(dx: -1.05, dy: -1.05)
            for (id, part) in Resize.parts(bench.widget) where SystemStatsLayout.loads.contains(id) {
                #expect(inside.contains(part.frame), "\(size.width)×\(size.height) \(id.rawValue): \(part.frame)")
            }
        }
    }

    // MARK: Versions, Put Back

    /// A saved version opened at a size it was arranged at too is as it was there.
    @Test func aVersionIsAsItWasAtThisSize() {
        var bench = Bench(.nowPlaying, 5, 3)
        bench.customize { widget in WidgetPlacement.set(.trackInfo, to: Resize.parts(widget)[.trackInfo]!.frame.offsetBy(dx: 0, dy: 9), in: &widget, room: WidgetLayoutTests.room(widget)) }
        let there = Resize.parts(bench.widget)[.trackInfo]?.frame
        bench.resize(7, 3)
        bench.customize { widget in WidgetPlacement.set(.trackInfo, to: Resize.parts(widget)[.trackInfo]!.frame.offsetBy(dx: 0, dy: -4), in: &widget, room: WidgetLayoutTests.room(widget)) }
        let opened = WidgetVersion(name: "One", widget: bench.widget).applied(to: Bench(.nowPlaying, 5, 3).widget)
        #expect(Resize.parts(opened)[.trackInfo]?.frame == there)
    }

    /// Moved and put back, the cover is out to the widget's edges again.
    @Test func putBackACoverIsAtTheEdges() {
        var bench = Bench(.nowPlaying, 7, 3)
        let own = Resize.parts(bench.widget)[.artwork]?.frame
        bench.customize { widget in WidgetPlacement.set(.artwork, to: own!.offsetBy(dx: 4, dy: 0), in: &widget, room: WidgetLayoutTests.room(widget)) }
        #expect(Resize.parts(bench.widget)[.artwork]?.frame != own)
        bench.customize { $0.putBack(.artwork) }
        #expect(Resize.parts(bench.widget)[.artwork]?.frame == own)
        #expect(bench.widget == Bench(bench.widget).widget && bench.widget.arrangedSize == nil)
    }
}
