import Foundation
import SwiftUI
import Testing
@testable import NotchIslandKit

/// Widgets customized before version 6: today's engine draws every part of them where version 5 did.
/// The places are those of a Home with cells of 38 points, 5 apart, measured from the widget's inside.
@MainActor struct LegacyPlacementTests {
    // MARK: The old layouts

    /// What version 5 laid out, recorded from its own code.
    private static let recorded: [(widget: String, parts: [ElementID: [CGFloat]])] = [
        (#"""
         {"kind":"nowPlaying","frame":{"column":0,"row":0,"width":7,"height":3},
          "options":["artwork","trackInfo","artist","progress","skipButtons","playbackButtons"]}
         """#,
         [.artwork: [0, 0, 125.41, 125.41], .trackInfo: [137.31, 0, 178.59, 19], .artist: [137.31, 21, 178.59, 16],
          .progress: [137.41, 70.91, 178.59, 31], .previousButton: [167.7, 106.66, 30, 18], .playbackButtons: [217.7, 105.91, 18, 19.5],
          .nextButton: [255.7, 106.66, 30, 18]]),
        (#"""
         {"kind":"nowPlaying","frame":{"column":0,"row":0,"width":5,"height":2},
          "options":["artwork","trackInfo","artist","progress","skipButtons","playbackButtons"]}
         """#,
         [.artwork: [0, 0, 77.49, 77.49], .trackInfo: [85.47, 0, 134.51, 15], .artist: [85.47, 17, 134.51, 14],
          .previousButton: [93.74, 58.74, 30, 18], .playbackButtons: [143.74, 57.99, 18, 19.5], .nextButton: [181.74, 58.74, 30, 18]]),
        (#"{"kind":"timer","frame":{"column":0,"row":0,"width":6,"height":3},"options":["ruler","addMinute"]}"#,
         [.ruler: [0, 0, 268, 58], .timerActions: [-3, 88.23, 40, 40], .addMinute: [45, 88.23, 40, 40], .timerCancel: [93, 88.23, 40, 40]]),
        (#"{"kind":"stopwatch","frame":{"column":0,"row":0,"width":4,"height":1},"options":["readout","resetButton"]}"#,
         [.readout: [0, 5.37, 115, 19], .resetButton: [123, 2.93, 21.5, 24], .stopwatchButton: [152.5, 4.43, 19.5, 21]]),
        (#"{"kind":"dateTime","frame":{"column":0,"row":0,"width":3,"height":2},"options":["readout","dateLine"]}"#,
         [.dateLine: [4, 14.68, 116, 17], .readout: [4, 31.68, 116, 45]]),
        (#"{"kind":"worldClock","frame":{"column":0,"row":0,"width":3,"height":2},"options":["symbol","value","label"]}"#,
         [.symbol: [4, 24.34, 16.5, 16.5], .label: [24.5, 25.18, 95.5, 15], .value: [4, 42.68, 116, 34]]),
        (#"{"kind":"camera","frame":{"column":0,"row":0,"width":2,"height":1},"options":["controlName","controlStatus"]}"#,
         [.controlButton: [0, 0.14, 33, 33], .controlName: [39.7, 4.78, 40.5, 14], .controlStatus: [39.7, 17.78, 40.5, 11]]),
        (#"{"kind":"battery","frame":{"column":0,"row":0,"width":4,"height":2},"options":["batteryGlyph","percentage","timeRemaining"]}"#,
         [.batteryGlyph: [0, 15.62, 56.06, 23], .timeRemaining: [0, 44.75, 172, 17]]),
        (#"{"kind":"shelf","frame":{"column":0,"row":0,"width":6,"height":2},"options":["previews","shelfCount","shelfActions"]}"#,
         [.previews: [0, 0, 268, 43], .shelfTray: [0, 57.32, 17, 12.5], .shelfCount: [23, 55.64, 190, 15],
          .shelfAirDrop: [219.5, 53.32, 21, 20], .shelfClear: [246.5, 53.07, 21.5, 20.5]]),
        (#"{"kind":"monthCalendar","frame":{"column":0,"row":0,"width":4,"height":3},"options":["label","monthGrid"]}"#,
         [.label: [4, 0, 168, 15], .monthGrid: [0, 19, 172, 105.62]]),
        (#"{"kind":"analogClock","frame":{"column":0,"row":0,"width":3,"height":3},"options":["label"]}"#,
         [.face: [9.5, 0.5, 105, 105], .label: [0, 107.5, 124, 16]]),
    ]

    @Test func theOldLayoutsAreAsTheyWere() throws {
        for (json, parts) in Self.recorded {
            let widget = try Self.widget(json), layout = LegacyLayout.layout(widget, Self.room(widget))
            #expect(Set(layout.parts.map(\.id)) == Set(parts.keys), "\(widget.kind)")
            for part in layout.parts { Self.expect(part.frame, parts[part.id], within: 1, "\(widget.kind) \(part.id.rawValue)") }
        }
    }

    // MARK: Boards made by hand

    /// Four widgets arranged by hand in version 5, and where each part was drawn: a text from where its
    /// letters started, a button by its shape, a graph lower by what its key grew. Looked at beside pictures of version 5.
    private static let arranged: [(widget: String, parts: [ElementID: [CGFloat]])] = [
        (#"""
         {"version":5,"kind":"nowPlaying","frame":{"column":0,"row":0,"width":7,"height":3},"designSize":{"width":7,"height":3},
          "options":["artist","artwork","playbackButtons","progress","skipButtons","trackInfo"],
          "offsets":{"artist":{"x":0,"y":16},"nextButton":{"x":0,"y":2},"previousButton":{"x":0,"y":2},"trackInfo":{"x":0,"y":13}},
          "scales":{"nextButton":{"x":1,"y":0.8333},"previousButton":{"x":1,"y":0.8333}},
          "imageLooks":{"artwork":{"fit":"edges","keepsShape":false,"opacity":0.69}},
          "buttonLooks":{
           "nextButton":{"material":"glass","shape":"capsule","corners":"round","fill":"plate","size":1,"iconScale":1},
           "playbackButtons":{"material":"glass","shape":"circle","corners":"round","fill":"plate","size":1,"iconScale":1},
           "previousButton":{"material":"glass","shape":"capsule","corners":"round","fill":"plate","size":1,"iconScale":1}},
          "progressLooks":{"progress":{"knob":"base","fillColor":{"artwork":{}}}},
          "textStyles":{
           "artist":{"alignment":"leading","box":{"width":178.59,"height":17.17},"isBold":true,"linesFillBox":true,"overflow":"shrink"},
           "trackInfo":{"alignment":"leading","box":{"width":179.67,"height":24.37},"color":{"artwork":{}},"linesFillBox":true,
            "maxLines":2,"maximumSize":15,"minimumSize":8,"overflow":"shrink","size":10}}}
         """#,
         [.artwork: [-6, -6, 137.41, 137.41], .trackInfo: [137.41, 16.51, 179.67, 21.84], .artist: [137.41, 41.14, 178.59, 15.45],
          .progress: [137.41, 68.8, 178.59, 31], .previousButton: [165.7, 105.91, 34, 20], .playbackButtons: [213.2, 101.41, 27, 27],
          .nextButton: [253.7, 105.91, 34, 20]]),
        (#"""
         {"version":5,"kind":"timer","frame":{"column":7,"row":0,"width":5,"height":2},"designSize":{"width":5,"height":2},
          "options":["readout","ruler","timerSeconds"],
          "offsets":{"readout":{"x":0,"y":-6},"ruler":{"x":0,"y":0.24},"timerActions":{"x":3,"y":0},"timerActions.cancel":{"x":2,"y":2}},
          "scales":{"ruler":{"x":1,"y":1.3056}},
          "buttonLooks":{
           "timerActions":{"material":"glass","shape":"capsule","corners":"round","fill":"colour",
            "fillColor":{"red":1,"green":0.5725,"blue":0.1882},"size":1,"iconScale":1},
           "timerActions.cancel":{"material":"glass","shape":"circle","corners":"round","fill":"plate","size":0.8,"iconScale":1.05}},
          "textStyles":{"readout":{"alignment":"trailing","box":{"width":87.61,"height":36.06},"linesFillBox":false,"overflow":"truncate","size":27}}}
         """#,
         [.readout: [133.39, 54.47, 87.61, 29.21], .ruler: [0, 0.24, 220, 43.49], .timerActions: [0, 51.49, 36, 25], .timerCancel: [41, 54.49, 23, 23]]),
        (#"""
         {"version":5,"kind":"screenRecording","frame":{"column":7,"row":2,"width":2,"height":1},"designSize":{"width":2,"height":1},
          "options":["controlName","controlStatus"],
          "offsets":{"controlButton":{"x":-1,"y":0},"controlName":{"x":-1,"y":-5}},
          "buttonLooks":{"controlButton":{"material":"glass","shape":"circle","corners":"round","fill":"plate","size":1.9,"iconScale":2.3}},
          "textStyles":{"controlName":{"alignment":"leading","box":{"width":40.4,"height":20},"linesFillBox":false,
           "maxLines":2,"minimumSize":4,"overflow":"shrink"}}}
         """#,
         [.controlButton: [-2, -1.36, 36, 36], .controlName: [38.6, 8.35, 40.4, 18.28]]),
        (#"""
         {"version":5,"kind":"systemStats","frame":{"column":0,"row":0,"width":12,"height":3},"designSize":{"width":12,"height":3},
          "options":["cpuLoad","gpuLoad","memoryLoad","statsDials","statsGraph"],"config":{"seconds":60},
          "offsets":{"cpuLoad":{"x":0,"y":-1},"gpuLoad":{"x":-9,"y":-1},"memoryLoad":{"x":-19,"y":-1},"statsGraph":{"x":-32.73,"y":0.25}},
          "scales":{"statsGraph":{"x":1.224,"y":1}}}
         """#,
         [.cpuLoad: [0, 2.78, 118.28, 118.28], .gpuLoad: [123.28, 2.78, 118.28, 118.28], .memoryLoad: [245.56, 2.78, 118.28, 118.28],
          .statsGraph: [364.12, 3.08, 194.8, 125]]),
    ]

    @Test func partsAreDrawnWhereTheyWere() throws {
        for (json, parts) in Self.arranged {
            let widget = try Self.widget(json), drawn = WidgetPlacement.parts(of: widget, in: Self.room(widget))
            #expect(Set(drawn.map(\.id)) == Set(parts.keys), "\(widget.kind)")
            // (A playback line's room is not where it was: the line in it is, `LegacyPlacement`.)
            for part in drawn {
                var frame = part.frame
                // (By where its line is: its times have less room of their own today.)
                if part.id == .progress { frame = CGRect(x: frame.minX, y: frame.minY + ScrubberPlaces(height: frame.height).line - ScrubberPlaces(height: 31).line, width: frame.width, height: 31) }
                Self.expect(frame, parts[part.id], within: part.id == .progress ? 2 : 0.6, "\(widget.kind) \(part.id.rawValue)")
            }
        }
    }

    /// A text in a box where it was at every size, though today's layout has its artist another place without one.
    @Test func boxesAreWhereTheyWere() throws {
        let sets = [["artwork", "trackInfo", "artist"], ["artwork", "trackInfo", "artist", "playbackButtons"], ["artwork", "trackInfo", "artist", "progress"]]
        for (width, height) in [(4, 2), (5, 2), (4, 3), (5, 3), (7, 3)] {
            for options in sets {
                let list = options.map { "\"\($0)\"" }.joined(separator: ",")
                let widget = try Self.widget("""
                    {"version":5,"kind":"nowPlaying","frame":{"column":0,"row":0,"width":\(width),"height":\(height)},"designSize":{"width":\(width),"height":\(height)},
                     "options":[\(list)],"offsets":{"trackInfo":{"x":2,"y":1}},"textStyles":{"artist":{"alignment":"leading","box":{"width":80,"height":22},"overflow":"shrink"}}}
                    """)
                for scale in [IslandScale.compact, .standard, .large] {
                    let room = WidgetLayoutTests.room(widget, scale: scale)
                    guard let part = LegacyLayout.layout(widget, room)[.artist], case .text(let text) = part.content else { continue }
                    let was = LegacyBox(widget.textStyle(of: .artist), text, in: CGRect(origin: part.frame.origin, size: CGSize(width: 80, height: 22))).frame
                    let now = try #require(WidgetPlacement.parts(of: widget, in: room).first { $0.id == .artist }?.frame)
                    Self.expect(now, [was.minX, was.minY, was.width, was.height], within: 0.1, "\(width)×\(height) \(scale.rawValue) \(options)")
                }
            }
        }
    }

    /// A button's symbol as large as before, on whatever its size is a share of now.
    @Test func symbolsAreAsLarge() throws {
        for (json, _) in Self.arranged {
            let widget = try Self.widget(json), room = Self.room(widget), old = LegacyLayout.layout(widget, room)
            for part in WidgetPlacement.parts(of: widget, in: room) where part.button != nil {
                guard case .button(let button) = old[part.id]?.content, let frame = old[part.id]?.frame else { continue }
                let was = button.drawn(widget.buttonLooks[part.id], in: frame, scale: widget.scale(of: part.id), offset: .zero, widget: room).icon
                #expect(abs(WidgetButton.symbolPoints(button.symbol, in: part) - was) < 0.5, "\(widget.kind) \(part.id.rawValue)")
            }
        }
    }

    // MARK: Read and written

    /// Shown and saved, a board keeps what version 5 stored; read again, it is the same one.
    @Test func aBoardOnlyShownStaysAsItWas() throws {
        for (json, _) in Self.arranged {
            let widget = try Self.widget(json), data = try JSONEncoder().encode(widget)
            #expect(widget.isLegacy)
            #expect(try JSONDecoder().decode(Version.self, from: data).version == 5)
            #expect(try JSONDecoder().decode(IslandWidget.self, from: data) == widget)
        }
    }

    /// A look set by hand that is the kind's own today: kept as it was set, however often the board is saved.
    @Test func aLookLikeTodaysStays() throws {
        let widget = try Self.widget(#"""
            {"version":5,"kind":"nowPlaying","frame":{"column":0,"row":0,"width":7,"height":3},"options":["artist","trackInfo","progress"],
             "offsets":{"trackInfo":{"x":4,"y":2}},"textStyles":{"trackInfo":{"color":{"artwork":{}},"overflow":"truncate"}},"progressLooks":{"progress":{"fillColor":{"artwork":{}}}}}
            """#)
        var read = widget
        for _ in 0..<3 { read = try JSONDecoder().decode(IslandWidget.self, from: JSONEncoder().encode(read)) }
        #expect(read == widget && read.isLegacy)
        // The title's colour was set, the artist's weight was not.
        #expect(read.textStyle(of: .trackInfo).color == .artwork && !read.textStyle(of: .artist).isBold && read.progressLook(of: .progress).fillColor == .artwork)
    }

    /// Changed in Customize, it is written down in today's layout, and nothing on it moves.
    @Test func writtenDownItLooksTheSame() throws {
        for (json, _) in Self.arranged {
            let widget = try Self.widget(json), room = Self.room(widget), rebased = WidgetPlacement.rebased(widget, in: room)
            #expect(!rebased.isLegacy)
            let data = try JSONEncoder().encode(rebased)
            #expect(try JSONDecoder().decode(Version.self, from: data).version == IslandWidget.version)
            let read = try JSONDecoder().decode(IslandWidget.self, from: data)
            #expect(!read.isLegacy)
            let before = WidgetPlacement.parts(of: widget, in: room), after = WidgetPlacement.parts(of: read, in: room)
            #expect(before.map(\.id) == after.map(\.id))
            for (old, new) in zip(before, after) {
                Self.expect(new.frame, [old.frame.minX, old.frame.minY, old.frame.width, old.frame.height], within: 0.05, "\(widget.kind) \(old.id.rawValue)")
            }
        }
    }

    // MARK: What is kept

    private static let nowPlaying = #""version":5,"kind":"nowPlaying","frame":{"column":0,"row":0,"width":7,"height":3},"designSize":{"width":7,"height":3},"#
        + #""options":["artist","artwork","playbackButtons","progress","skipButtons","trackInfo"]"#

    /// Nothing customized: a widget of today's.
    @Test func aPlainWidgetIsTodays() throws {
        let widget = try Self.widget("{\(Self.nowPlaying)}")
        #expect(!widget.isLegacy)
        // What was stored with every style, whatever was set, is no look of its own.
        let stored = try Self.widget(#"{\#(Self.nowPlaying),"textStyles":{"artist":{"alignment":"leading","overflow":"truncate"}}}"#)
        #expect(!stored.isLegacy && stored.textStyles.isEmpty)
    }

    /// Only looks: today's layout in them.
    @Test func looksAloneTakeTodaysLayout() throws {
        let looks = #""buttonLooks":{"nextButton":{"material":"solid","shape":"capsule","fill":"plate","size":1.2}},"textStyles":{"artist":{"isBold":true}}"#
        let widget = try Self.widget("{\(Self.nowPlaying),\(looks)}"), plain = try Self.widget("{\(Self.nowPlaying)}")
        #expect(widget.isLegacy)
        let styled = Self.drawn(widget), own = Self.drawn(plain)
        for id in [ElementID.artwork, .trackInfo, .artist, .progress, .playbackButtons, .previousButton] { #expect(styled[id]?.frame == own[id]?.frame) }
        #expect(styled[.nextButton]?.look.material == .solid && styled[.nextButton]?.look.shape == .capsule)
        #expect(styled[.artist]?.style.isBold == true)
    }

    /// One part moved: the others stay what it was lined up with.
    @Test func onePlacedPartKeepsTheWidget() throws {
        let widget = try Self.widget(#"{\#(Self.nowPlaying),"offsets":{"playbackButtons":{"x":10,"y":-4}}}"#), drawn = Self.drawn(widget)
        Self.expect(drawn[.artwork]?.frame, [0, 0, 125.41, 125.41], within: 0.1, "cover")
        for (id, x, y) in [(ElementID.previousButton, 182.7, 115.66), (.playbackButtons, 236.7, 111.66), (.nextButton, 270.7, 115.66)] {
            let frame = try #require(drawn[id]?.frame)
            #expect(abs(frame.midX - x) < 0.6 && abs(frame.midY - y) < 0.6, "\(id.rawValue) \(frame)")
        }
    }

    /// On one row the artist had no place of its own: off as drawn, not as stored.
    @Test func whatHadNoRoomStaysOff() throws {
        let widget = try Self.widget(#"""
            {"version":5,"kind":"nowPlaying","frame":{"column":0,"row":0,"width":6,"height":1},"designSize":{"width":6,"height":1},
             "options":["artist","artwork","playbackButtons","skipButtons","trackInfo"],"offsets":{"nextButton":{"x":-2,"y":0}}}
            """#)
        #expect(widget.shows(.artist))
        #expect(Self.drawn(widget)[.artist] == nil && Self.drawn(widget)[.trackInfo] != nil)
    }

    /// A figure's box holds the widest it comes to read: it is not set smaller at 100 %.
    @Test func figuresKeepTheirSize() throws {
        let widget = try Self.widget(#"""
            {"version":5,"kind":"volume","frame":{"column":0,"row":0,"width":5,"height":1},"designSize":{"width":5,"height":1},
             "options":["levelIcon","levelValue"],"offsets":{"levelValue":{"x":-3,"y":0}}}
            """#)
        let value = try #require(Self.drawn(widget)[.levelValue])
        for reading in ["0%", "88%", "100%"] {
            let text = WidgetText.fitted(value, text: reading)
            #expect(!text.isCut && abs(text.points - 11) < 0.5, "\(reading) \(text.points)")
        }
    }

    /// As many rows as the widget had, a symbol on the first, where neither was set.
    @Test func clipboardKeepsItsRows() throws {
        let widget = try Self.widget(#"""
            {"version":5,"kind":"clipboard","frame":{"column":0,"row":0,"width":3,"height":3},"designSize":{"width":3,"height":3},
             "options":["clipSymbols"],"offsets":{"clipSymbol1":{"x":2,"y":0}}}
            """#)
        #expect(widget.clipRowCount == 3 && widget.clipSymbolRows == [1])
    }

    /// Drawn at another size, laid out alike: placed as much further, as version 5 took it there.
    @Test func takenToAnotherSizeItsPlacesGrow() throws {
        let widget = try Self.widget(#"{"version":5,"kind":"worldClock","frame":{"column":0,"row":0,"width":6,"height":2},"designSize":{"width":3,"height":2},"#
            + #""options":["symbol","label"],"offsets":{"symbol":{"x":40,"y":0},"value":{"x":10,"y":-8}}}"#), drawn = Self.drawn(widget)
        // From x 4 and y 42.68 in the old layout at either width; the letters a quarter of their size under that.
        let value = try #require(drawn[.value]?.frame), symbol = try #require(drawn[.symbol]?.frame)
        #expect(abs(value.minX - 24) < 0.6 && value.minY > 34.68 && value.minY < 44)
        #expect(abs(symbol.midX - 92.25) < 1)
    }

    /// A box too small even for the least size squeezed the text into it, however small it got: now it is cut where
    /// it still reads, its shorter ones whole.
    @Test func whatWasSqueezedStillReads() throws {
        let widget = try Self.widget(#"{\#(Self.nowPlaying),"textStyles":{"trackInfo":{"overflow":"shrink","minimumSize":9,"box":{"width":90,"height":20}}}}"#)
        let title = try #require(Self.drawn(widget)[.trackInfo])
        #expect(!WidgetText.fitted(title, text: "Weightless").isCut)
        #expect(WidgetText.fitted(title, text: "Morning in the Harbour").points >= 8)
    }

    /// Only the playback times moved: arranged by hand as much as with a part moved.
    @Test func movedTimesKeepTheWidget() throws {
        let widget = try Self.widget(#"{\#(Self.nowPlaying),"progressLooks":{"progress":{"elapsedOffset":{"x":0,"y":-14}}}}"#), drawn = Self.drawn(widget)
        Self.expect(drawn[.artwork]?.frame, [0, 0, 125.41, 125.41], within: 0.1, "cover")
        #expect(abs((drawn[.playbackButtons]?.frame.midX ?? 0) - 226.7) < 0.6)
    }

    // MARK: Drawn another way today

    /// `kind` as version 5 stored it, `part` moved half a point.
    private static func moved(_ kind: String, _ width: Int, _ height: Int, _ options: [String], _ part: String) throws -> IslandWidget {
        try widget("""
            {"version":5,"kind":"\(kind)","frame":{"column":0,"row":0,"width":\(width),"height":\(height)},"designSize":{"width":\(width),"height":\(height)},
             "options":[\(options.map { "\"\($0)\"" }.joined(separator: ","))],"offsets":{"\(part)":{"x":0.5,"y":0}}}
            """)
    }

    /// The system's loads on one row were a line each, one over another or side by side, whatever they are now.
    @Test func loadsOnARowStayLines() throws {
        for (width, options) in (2...12).flatMap({ width in [["cpuLoad"], ["cpuLoad", "memoryLoad"], ["cpuLoad", "gpuLoad", "memoryLoad"]].map { (width, $0) } }) {
            let widget = try Self.moved("systemStats", width, 1, options + ["statsGraph"], options[0]), room = Self.room(widget)
            let shown = WidgetPlacement.current(widget, in: room), old = LegacyLayout.layout(widget, room)
            #expect(SystemStatsLayout.style(shown, room) == .line, "\(width) \(options.count)")
            for part in WidgetPlacement.parts(of: widget, in: room) {
                let was = try #require(old[part.id]?.frame), moved: CGFloat = part.id.rawValue == options[0] ? 0.5 : 0
                #expect(abs(part.frame.minX - was.minX - moved) < 0.6 && abs(part.frame.width - was.width) < was.width * 0.006 + 0.1 && abs(part.frame.midY - was.midY) < 0.6,
                        "\(width) \(part.id.rawValue) \(part.frame) \(was)")
                #expect(part.frame.height < 24, "\(width) \(part.frame)")
            }
        }
    }

    /// The shelf's files stood on one row from its first edge to its last, without names.
    @Test func filesStayOnTheirRow() throws {
        for width in 4...12 {
            for height in 2...3 {
                let widget = try Self.moved("shelf", width, height, ["previews", "shelfCount", "shelfActions"], ElementID.shelfTray.rawValue), room = Self.room(widget)
                let shown = WidgetPlacement.current(widget, in: room)
                #expect(shown.drawsAsBefore)
                let frame = try #require(Self.drawn(widget)[.previews]?.frame), grid = ShelfGrid.before(shown.config.count ?? 0, in: frame.size)
                #expect(grid.names == .none && grid.columns == 3 && grid.rows == 1)
                #expect(abs(grid.size(of: 3).width - frame.width) < 1, "\(width)×\(height)")
            }
        }
    }

    /// Two cells wide a level was a thin line alone, now it is a slider as thick as the widget.
    @Test func aLevelsLineStaysThin() throws {
        for kind in ["volume", "brightness"] {
            let widget = try Self.moved(kind, 2, 1, ["levelIcon", "levelValue"], "levelSlider"), slider = try #require(Self.drawn(widget)[.levelSlider])
            #expect(abs(slider.frame.height * slider.line.barThickness - LevelLayout.lineHeight) < 0.3, "\(slider.frame) \(slider.line.barThickness)")
        }
    }

    /// A control one cell wide keeps the name it had there, and its button is as large as it was.
    @Test func narrowControlsKeepTheirNames() throws {
        for kind in ["airDrop", "screenRecording", "screenshot", "bluetooth", "showDesktop", "wifi"] {
            let widget = try Self.moved(kind, 1, 2, ["controlName", "controlStatus"], "controlButton"), room = Self.room(widget)
            let drawn = Self.drawn(widget), old = LegacyLayout.layout(widget, room)
            #expect((drawn[.controlName] != nil) == (old[.controlName] != nil), "\(kind)")
            #expect((drawn[.controlButton]?.frame.width ?? 0) > 15, "\(kind) \(drawn[.controlButton]?.frame ?? .zero)")
        }
    }

    /// What was not drawn at a size is not there today because something else gave it its room.
    @Test func nothingComesInByItself() throws {
        for kind in IslandWidgetKind.allCases where kind.isOffered {
            for width in kind.spec.minimumSize.width...kind.spec.maximumSize.width {
                for height in kind.spec.minimumSize.height...min(kind.spec.maximumSize.height, 3) {
                    let options = kind.defaultOptions.subtracting(WidgetMigration.elementsAddedInVersion6(kind, showing: kind.defaultOptions)).map(\.rawValue).sorted()
                    let plain = try Self.moved(kind.rawValue, width, height, options, "none"), room = Self.room(plain)
                    // (A control's options are the same everywhere, a level's symbol alone is no arrangement.)
                    guard let first = LegacyLayout.layout(plain, room).parts.first?.id else { continue }
                    let widget = try Self.moved(kind.rawValue, width, height, options, first.rawValue), old = LegacyLayout.layout(widget, room)
                    let drawn = WidgetPlacement.parts(of: widget, in: room)
                    guard !widget.isOneElement, drawn.contains(where: { $0.id == first }) else { continue }
                    for part in drawn where !SystemStatsLayout.loads.contains(part.id) {
                        #expect(old[part.id] != nil, "\(kind) \(width)×\(height) \(part.id.rawValue)")
                    }
                }
            }
        }
    }

    /// "94%" and "3h 12m left" had their units as large as their figures.
    @Test func unitsStayAsLarge() throws {
        for (kind, options, part) in [("batteryHealth", ["symbol", "label"], ElementID.value), ("volume", ["levelIcon", "levelValue"], .levelValue),
                                      ("battery", ["batteryGlyph", "percentage", "timeRemaining"], .timeRemaining)] {
            let text = try #require(Self.drawn(try Self.moved(kind, 4, 1, options, part.rawValue))[part]?.text, "\(kind)")
            #expect(text.unit == nil && !text.hasSmallUnits, "\(kind)")
        }
    }

    // MARK: Helpers

    private struct Version: Decodable { var version: Int }

    private static func widget(_ json: String) throws -> IslandWidget { try JSONDecoder().decode(IslandWidget.self, from: Data(json.utf8)) }

    private static func room(_ widget: IslandWidget) -> WidgetRoom {
        let grid = BoardGrid(columns: 12, rows: 3, gap: 5)
        let board = CGSize(width: CGFloat(grid.columns) * 43 - 5, height: CGFloat(grid.rows) * 43 - 5)
        let layout = IslandLayout(notch: CGSize(width: 185, height: 32), scale: .standard)
        return IslandWidgetView.room(widget, size: WidgetBoardGeometry(size: board, grid: grid).laidSize(for: widget.frame),
                                     board: WidgetBoardShape(grid: .standard, cornerRadius: ConcentricGeometry.boardCornerRadius(layout)))
    }

    private static func drawn(_ widget: IslandWidget) -> [ElementID: PlacedPart] {
        Dictionary(uniqueKeysWithValues: WidgetPlacement.parts(of: widget, in: room(widget)).map { ($0.id, $0) })
    }

    private static func expect(_ frame: CGRect?, _ wanted: [CGFloat]?, within tolerance: CGFloat, _ name: String) {
        guard let frame, let wanted else {
            Issue.record("\(name): drawn at \(String(describing: frame)), was at \(String(describing: wanted))")
            return
        }
        let far = zip([frame.minX, frame.minY, frame.width, frame.height], wanted).map { abs($0 - $1) }.max() ?? 0
        #expect(far <= tolerance, "\(name): \(frame), was \(wanted)")
    }
}
