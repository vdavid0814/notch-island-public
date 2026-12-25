import AppKit
import Foundation
import Testing
@testable import NotchIslandKit

@Suite struct WidgetPartsTests {
    /// The symbols drawn by hand, read from the system's names; others are left to the system.
    @Test func drawnSymbolsAreReadFromTheirNames() {
        #expect(DrawnSymbol(symbol: "gobackward.15") == .seek(back: true, seconds: 15))
        #expect(DrawnSymbol(symbol: "arrow.counterclockwise") == .turn(back: true))
        #expect(DrawnSymbol(symbol: "wifi.slash") == .wifi(on: false))
        #expect(DrawnSymbol(symbol: "speaker.wave.2.fill") == .speaker(waves: 2, muted: false))
        #expect(DrawnSymbol(symbol: "speaker.slash.fill") == .speaker(waves: 0, muted: true))
        #expect(DrawnSymbol(symbol: "play.fill") == nil)
        #expect(DrawnSymbol(symbol: "gobackward") == nil)
        // The logos the system has no symbol for, by names of their own.
        #expect(DrawnSymbol(symbol: DrawnSymbol.bluetoothName) == .bluetooth)
        #expect(DrawnSymbol(symbol: DrawnSymbol.airDropName) == .airDrop)
        #expect(DrawnSymbol.isOwn(DrawnSymbol.bluetoothName) && !DrawnSymbol.isOwn("wifi"))
    }

    /// Every control is built as Wi-Fi is and every level as Volume is: the same parts, each named
    /// and drawn as its own control or level in Customize.
    @MainActor @Test func controlsAndLevelsHaveTheirBasesParts() {
        for kind in IslandWidgetKind.allCases {
            if kind.control != nil {
                #expect(kind.spec.buttons == [.controlButton], "\(kind)")
                #expect(kind.spec.texts.first == .controlName, "\(kind)")
            } else if kind.level != nil {
                #expect(kind.spec.progressBars == [.levelSlider] && kind.spec.buttons == [.levelIcon], "\(kind)")
                #expect(kind.spec.texts == [.levelName, .levelValue], "\(kind)")
            }
        }
        // Siri opens: no state to show, so no On or Off.
        #expect(IslandWidgetKind.assistant.spec.element(.controlStatus) == nil)
        #expect(WidgetControl.assistant.isAction && WidgetControl.system(.calculator).isAction && !WidgetControl.system(.wifi).isAction)
        #expect(WidgetControl.system(.bluetooth).symbol(on: true) == DrawnSymbol.bluetoothName)
        #expect(WidgetLevel.keyboard.symbol(LevelReading(value: 0, isMuted: false, isAvailable: true)) == "light.min")
    }

    @MainActor @Test func clipboardRowsArePartsOfTheirOwn() {
        let spec = IslandWidgetKind.clipboard.spec
        #expect(spec.texts == ClipboardLayout.rows.map { ElementID.clipText($0) })
        #expect(spec.buttons == ClipboardLayout.rows.map { ElementID.clipSymbol($0) })
        #expect(ElementID.clipText(3).clipRow == 3 && ElementID.clipSymbol(8).clipRow == 8 && ElementID.artist.clipRow == nil)
        var widget = IslandWidget(kind: .clipboard, frame: GridRect(column: 0, row: 0, width: 4, height: 2),
                                  options: IslandWidgetKind.clipboard.defaultOptions)
        #expect(widget.shows(.clipSymbols))
        #expect(widget.switchElement(for: .clipSymbol(2)) == .clipSymbols)
        // A text is resized by its box, never stretched.
        var style = TextStyle()
        style.box = TextStyle.BoxSize(width: 120, height: 60)
        widget.setTextStyle(style, of: .clipText(2))
        widget.scales[.clipText(2)] = ElementScale(x: 2, y: 2)
        widget.sanitize()
        #expect(widget.scales.isEmpty)
        #expect(widget.textStyle(of: .clipText(2)).box == TextStyle.BoxSize(width: 120, height: 60))
    }

    /// Every widget's every text, sized by the inspector's slider: the letters are never larger than the size set and
    /// as large as set up to the slider's end. In a box, whatever that was.
    @MainActor @Test(arguments: IslandWidgetKind.allCases) func everyTextsSliderIsItsSize(_ kind: IslandWidgetKind) throws {
        let widget = WidgetPlacementTests.widget(kind)
        let room = WidgetLayoutTests.room(widget)
        for part in WidgetPlacement.parts(of: widget, in: room) where part.text != nil {
            for isBoxed in [false, true] {
                var start = widget
                if isBoxed {
                    let box = CGSize(width: max(part.frame.width * 0.7, 20), height: LayoutKit.band(part.text?.size ?? 12))
                    WidgetPlacement.set(part.id, to: CGRect(origin: part.frame.origin, size: box), boxed: true, in: &start, room: room)
                }
                let edited = EditedPartsTests.edited(start, texts: [part.id: "88"]), sizes = edited.sizes(of: part.id)
                var last: CGFloat = 0
                for size in Array(stride(from: sizes.lowerBound, to: sizes.upperBound, by: 2)) + [sizes.upperBound] {
                    let fitted = try #require(edited.styling(part.id) { $0.size = size }.fitted(part.id)), what = "\(kind) \(part.id.rawValue) \(isBoxed): \(size)"
                    #expect(fitted.points <= size + 0.01 && fitted.points >= last - 0.26, "\(what): \(fitted.points) after \(last)")
                    #expect(!fitted.isCut && fitted.points > size - 0.26, "\(what): \(fitted.points)")
                    last = fitted.points
                }
            }
        }
    }

    /// Clipboard's symbols one by one: on every row until set; one deleted goes alone (the
    /// others stay where they are), the last one switches Symbols off; ⌘C ⌘V adds one on the next
    /// row without one, styled, moved and sized as the one copied; no more than there are rows;
    /// kept only where the kind offers it, and saved.
    @MainActor @Test func clipboardSymbolsOneByOne() {
        var widget = IslandWidget(kind: .clipboard, frame: GridRect(column: 0, row: 0, width: 4, height: 2),
                                  options: IslandWidgetKind.clipboard.defaultOptions)
        widget.config.count = 4
        #expect(widget.clipSymbolRows == [1, 2, 3, 4])
        widget.config.symbolRows = [1]
        var look = ButtonLook(); look.material = .glass
        widget.buttonLooks[.clipSymbol(1)] = look
        widget.offsets[.clipSymbol(1)] = ElementOffset(x: 3, y: -2)
        let source = widget
        #expect(widget.paste(.clipSymbol(1), from: source, onto: [.clipSymbol(1)]) == .added(.clipSymbol(2)))
        #expect(widget.clipSymbolRows == [1, 2])
        #expect(widget.buttonLook(of: .clipSymbol(2)) == look && widget.offset(of: .clipSymbol(2)) == ElementOffset(x: 3, y: -2))
        _ = widget.paste(.clipSymbol(1), from: source, onto: [])
        _ = widget.paste(.clipSymbol(1), from: source, onto: [])
        #expect(widget.clipSymbolRows == [1, 2, 3, 4])
        #expect(widget.paste(.clipSymbol(1), from: source, onto: []) == .nothing)
        // Delete one: that one alone.
        widget.delete([.clipSymbol(2)])
        #expect(widget.clipSymbolRows == [1, 3, 4] && widget.shows(.clipSymbols))
        #expect(widget.buttonLooks[.clipSymbol(2)] == nil)
        // The next one pasted fills the gap.
        #expect(widget.paste(.clipSymbol(1), from: source, onto: []) == .added(.clipSymbol(2)))
        widget.delete([.clipSymbol(1), .clipSymbol(2), .clipSymbol(3), .clipSymbol(4)])
        #expect(!widget.shows(.clipSymbols) && widget.clipSymbolRows.isEmpty)
        // Pasted with Symbols off: on, with that one.
        #expect(widget.paste(.clipSymbol(1), from: source, onto: []) == .added(.clipSymbol(1)))
        #expect(widget.shows(.clipSymbols) && widget.clipSymbolRows == [1])
        // Fewer rows: only the rows there are.
        widget.config.symbolRows = [1, 3, 7]
        widget.config.count = 3
        #expect(widget.clipSymbolRows == [1, 3])
        widget.config.symbolRows = [19, 3, 3, 0]
        widget.sanitize()
        #expect(widget.config.symbolRows == [3])
        var clock = IslandWidget(kind: .worldClock, frame: GridRect(column: 0, row: 0, width: 3, height: 1), options: [])
        clock.config.symbolRows = [2]
        clock.sanitize()
        #expect(clock.config.symbolRows == nil)
        let data = try! JSONEncoder().encode(widget.config)
        #expect(try! JSONDecoder().decode(WidgetConfig.self, from: data).symbolRows == widget.config.symbolRows)
    }

    /// A symbol taken away or put back in a small widget leaves the rows a larger one has as they were.
    @MainActor @Test func clipboardSymbolsBeyondItsRowsStay() {
        var widget = IslandWidget(kind: .clipboard, frame: GridRect(column: 0, row: 0, width: 4, height: 2),
                                  options: IslandWidgetKind.clipboard.defaultOptions)
        func rows(_ count: Int) -> [Int] {
            var larger = widget
            larger.frame.height = 3
            larger.config.count = count
            return larger.clipSymbolRows
        }
        widget.config.count = 3
        // Every row had one until one went.
        widget.removeClipSymbol(2)
        #expect(widget.clipSymbolRows == [1, 3] && rows(5) == [1, 3, 4, 5])
        // Put back, they are all of them again.
        #expect(widget.addClipSymbol() == .clipSymbol(2))
        #expect(widget.config.symbolRows == nil && rows(5) == [1, 2, 3, 4, 5])
        // Set one by one: the fifth stays with it, the fourth without.
        widget.config.symbolRows = [1, 3, 5]
        widget.removeClipSymbol(1)
        #expect(widget.clipSymbolRows == [3] && rows(5) == [3, 5])
        widget.addClipSymbol()
        widget.addClipSymbol()
        #expect(widget.clipSymbolRows == [1, 2, 3] && rows(5) == [1, 2, 3, 5])
        // Symbols off, then on with one: that one alone, at any size.
        widget.delete([.clipSymbol(1), .clipSymbol(2), .clipSymbol(3)])
        #expect(!widget.shows(.clipSymbols))
        #expect(widget.addClipSymbol() == .clipSymbol(1))
        #expect(widget.clipSymbolRows == [1] && rows(5) == [1])
    }

    /// ⌘C ⌘V elsewhere: a shape as a second one beside it; a text's style on another text (its own
    /// box kept); nothing where the sorts differ.
    @MainActor @Test func copyAndPasteParts() {
        var widget = IslandWidget(kind: .nowPlaying, frame: GridRect(column: 0, row: 0, width: 7, height: 3),
                                  options: IslandWidgetKind.nowPlaying.defaultOptions)
        let figure = WidgetFigure.new(.ring)
        widget.figures = [figure]
        widget.offsets[figure.id] = ElementOffset(x: 10, y: 10)
        var source = widget
        guard case .added(let copy) = widget.paste(figure.id, from: source, onto: [figure.id]) else { Issue.record("no copy"); return }
        #expect(widget.figures.count == 2 && copy != figure.id && widget.figure(copy)?.kind == .ring)
        #expect(widget.offset(of: copy) == ElementOffset(x: 16, y: 16))
        var title = TextStyle(); title.isBold = true; title.box = TextStyle.BoxSize(width: 90, height: 20)
        widget.setTextStyle(title, of: .trackInfo)
        var artist = TextStyle(); artist.box = TextStyle.BoxSize(width: 60, height: 14)
        widget.setTextStyle(artist, of: .artist)
        source = widget
        #expect(widget.paste(.trackInfo, from: source, onto: [.artist]) == .styled)
        #expect(widget.textStyle(of: .artist).isBold && widget.textStyle(of: .artist).box == artist.box)
        #expect(widget.paste(.trackInfo, from: source, onto: [.playbackButtons]) == .nothing)
    }

    /// The percentages beside a chart: every step's, but none too close to the last one written;
    /// 0 and 100 % always.
    @Test func aChartWritesThePercentagesThatFit() {
        var look = ChartLook()
        #expect(look.percentages == [0, 50, 100])
        look.percentStep = 10
        #expect(look.percentages.count == 11)
        let tall = BatteryChartPlot.written(look.percentages, height: 200)
        #expect(tall == look.percentages)
        let low = BatteryChartPlot.written(look.percentages, height: 60)
        #expect(low.first == 0 && low.last == 100 && low.count < 11)
        look.percentStep = 7
        look.sanitize()
        #expect(look.percentStep == 50)
        look.percentStep = 0
        #expect(look.percentages.isEmpty)
    }

    /// A widget of a kind that came back since it was saved (a Bluetooth switch, kept unknown in
    /// `foreign` while the kind was gone) returns from there, with its own id and frame.
    @Test func aReturningKindComesBackFromForeign() throws {
        let id = WidgetID()
        let json = """
        {"version":3,"grid":{"columns":12,"rows":3},"widgets":[],"parked":[],
         "foreign":[{"kind":"bluetooth","id":"\(id)","frame":{"column":4,"row":1,"width":2,"height":1},"options":["controlName"]}]}
        """
        let board = try JSONDecoder().decode(WidgetBoard.self, from: Data(json.utf8))
        let widget = try #require(board.widget(id))
        #expect(widget.kind == .bluetooth)
        #expect(widget.frame == GridRect(column: 4, row: 1, width: 2, height: 1))
        #expect(widget.options == [.controlName])
        #expect(board.foreign.isEmpty)
    }

    /// Every widget's parts can be moved in Customize; its texts and buttons are among them, and
    /// each is one of its elements or one drawn inside one.
    @Test func everyKindsPartsCanBeCustomized() {
        for kind in IslandWidgetKind.allCases {
            let spec = kind.spec
            #expect(!spec.movable.isEmpty, "\(kind)")
            #expect(Set(spec.texts).isSubset(of: spec.movable), "\(kind)")
            #expect(Set(spec.buttons).isSubset(of: spec.movable), "\(kind)")
        }
        #expect(IslandWidgetKind.stopwatch.spec.buttons == [.resetButton, .stopwatchButton])
        #expect(IslandWidgetKind.dateTime.spec.texts == [.readout, .dateLine])
        #expect(IslandWidgetKind.wifi.spec.buttons == [.controlButton])
    }

    /// A clock restyled with its typeface left at Default keeps its own rounded figures.
    @MainActor @Test func aRestyledClockKeepsItsRoundedFigures() throws {
        var widget = WidgetPlacementTests.widget(.dateTime)
        widget.textStyles[.readout, default: .plain].isBold = true
        func font() throws -> NSFont {
            let part = try #require(WidgetPlacement.parts(of: widget, in: WidgetLayoutTests.room(widget)).first { $0.id == .readout })
            return TextFit.font(part.style, slot: try #require(part.text), points: 20)
        }
        #expect(try font().fontName.contains("Rounded"))
        widget.textStyles[.readout]?.design = .serif
        #expect(try font().fontName.contains("NewYork"))
    }
}

/// The readouts built as World Clock is: what each says as the battery and the Mac change.
@Suite struct ReadoutWidgetTests {
    static let locale = Locale(identifier: "en_US@hours=h23")
    static let zone = TimeZone(identifier: "Europe/Budapest")!
    static let now = Date(timeIntervalSince1970: 1_790_235_660)

    static func reading(_ kind: IslandWidgetKind, _ state: PowerState, details: BatteryDetails? = nil,
                        lastCharge: BatteryLastCharge? = nil) -> WidgetReading {
        BatteryReadings.reading(kind, state: state, details: details, lastCharge: lastCharge, now: now, locale: locale, timeZone: zone)
    }

    @Test func batteryFiguresFollowThePower() {
        let onBattery = PowerState(hasBattery: true, level: 40, isCharging: false, isPluggedIn: false, isCharged: false,
                                   minutesRemaining: 150, isLowPowerMode: false)
        #expect(Self.reading(.batteryTime, onBattery).value == "2h 30m")
        #expect(Self.reading(.batteryTime, onBattery).caption == "Remaining")
        var held = onBattery
        held.isPluggedIn = true
        held.minutesRemaining = nil
        #expect(Self.reading(.batteryTime, held).value == "On Hold")
        #expect(Self.reading(.charger, onBattery).detail == ["Not Connected"])
        // Nothing read yet: a dash, never a made-up figure.
        #expect(Self.reading(.batteryHealth, onBattery).value == Readouts.nothing)
        let cycles = Self.reading(.batteryCycles, onBattery, details: BatteryReadings.sampleDetails)
        #expect(cycles.caption == "Battery Cycles" && cycles.following == ["of 1000"] && cycles.share != nil)
        var draw = BatteryReadings.sampleDetails
        draw.chargeWatts = nil
        #expect(Self.reading(.batteryPower, onBattery, details: draw).detail.first == "From the Battery")
        // Charged at 18:30 the day before.
        let charge = BatteryReadings.sampleLastCharge(now: Self.now, timeZone: Self.zone)
        let last = Self.reading(.batteryLastCharge, onBattery, lastCharge: charge)
        #expect(last.caption == "Last Charged" && last.value == "18:30" && last.detail.first == "Yesterday, to 100%")
    }

    @Test func theMacsFigures() {
        #expect(SystemReadings.uptime(90 * 60, thermal: .nominal, locale: Self.locale).value == "1h 30m")
        // Hot, it is said where there is no room for a second fact too.
        let hot = SystemReadings.uptime(SystemReadings.sampleUptime, thermal: .serious, locale: Self.locale)
        #expect(hot.caption == "Uptime" && hot.detail.first == "Running Hot" && hot.fuller?.first == "Running Hot")
        #expect(SystemReadings.disk(nil, locale: Self.locale).value == Readouts.nothing)
        #expect(SystemReadings.disk() != nil)
    }
}

/// The timer's ruler and time: the ruler's look kept with the widget, the time in its units.
@Suite struct TimerWidgetTests {
    @Test func theRulersLookIsKeptWithItsWidget() throws {
        var widget = IslandWidget(kind: .timer, frame: GridRect(column: 0, row: 0, width: 5, height: 2),
                                  options: IslandWidgetKind.timer.defaultOptions)
        var look = RulerLook()
        look.color = .custom(.rgb(0.3, 0.7, 1))
        look.ends = .sharp
        look.material = .glass
        look.corners = .round
        look.fill = .colour
        look.fillColor = .rgb(0.2, 0.3, 0.9)
        widget.setRulerLook(look, of: .ruler)
        let again = try JSONDecoder().decode(IslandWidget.self, from: JSONEncoder().encode(widget))
        #expect(again.rulerLook(of: .ruler) == look)
        #expect(again.isGlass(.ruler))
        // The plain look is no look at all; a look on a part that is no ruler is dropped.
        widget.setRulerLook(.plain, of: .ruler)
        #expect(widget.rulerLooks.isEmpty)
        widget.rulerLooks[.readout] = look
        widget.sanitize()
        #expect(widget.rulerLooks.isEmpty)
        #expect(IslandWidgetKind.timer.spec.rulers == [.ruler])
    }

    /// The unit's name beside the marker: a switch of its own, moved with the ruler's look, set as
    /// a text of the ruler's (kept with the widget, its move kept within reach).
    @Test func theUnitsNameIsSetAndMoved() throws {
        #expect(IslandWidgetKind.timer.spec.innerTexts == [.rulerUnit])
        #expect(IslandWidgetKind.timer.defaultOptions.contains(.rulerUnit))
        var widget = IslandWidget(kind: .timer, frame: GridRect(column: 0, row: 0, width: 5, height: 2),
                                  options: IslandWidgetKind.timer.defaultOptions)
        var look = RulerLook()
        look.unitOffset = ElementOffset(x: -40, y: 3)
        widget.setRulerLook(look, of: .ruler)
        var style = TextStyle()
        style.size = 13
        style.isBold = true
        style.box = TextStyle.BoxSize(width: 30, height: 12)
        widget.setTextStyle(style, of: .rulerUnit)
        let again = try JSONDecoder().decode(IslandWidget.self, from: JSONEncoder().encode(widget))
        #expect(again.rulerLook(of: .ruler).unitOffset == ElementOffset(x: -40, y: 3))
        #expect(again.textStyle(of: .rulerUnit) == style)
        let ruler = try #require(WidgetPlacement.parts(of: again, in: WidgetLayoutTests.room(again)).first { $0.id == .ruler })
        #expect(TimerWidget.unitName(again, ruler)?.style == style)
        widget.options.remove(.rulerUnit)
        #expect(TimerWidget.unitName(widget, ruler) == nil)
        look.unitOffset = ElementOffset(x: 900, y: .nan)
        look.sanitize()
        #expect(look.unitOffset == .zero)
        look.unitOffset = ElementOffset(x: 900, y: -900)
        look.sanitize()
        #expect(look.unitOffset == ElementOffset(x: RulerLook.unitReach, y: -RulerLook.unitReach))
    }

    @Test func theTimeReadsInItsUnits() {
        let minutes = TimerDraftUnits()
        #expect(TimerWidget.draftText(5 * 60, units: minutes) == "5:00")
        let all = TimerDraftUnits(hours: true, seconds: true)
        #expect(TimerWidget.draftText(3600 + 5 * 60 + 30, units: all) == "1:05:30")
        #expect(TimerWidget.draftText(5 * 60, units: TimerDraftUnits(hours: true)) == "0:05")
        // Without hours, minutes however many: three digits of them, never hours.
        #expect(TimerWidget.draftText(120 * 60, units: minutes) == "120:00")
        #expect(TimerWidget.draftText(120 * 60 + 16, units: TimerDraftUnits(seconds: true)) == "120:16")
        #expect(TimerWidget.countdownText(119 * 60 + 59, units: minutes) == "119:59")
        #expect(TimerWidget.countdownText(3600 + 59, units: TimerDraftUnits(hours: true)) == "1:00:59")
        // The parts not being set faded: seconds picked, the minutes and the colon.
        #expect(TimerWidget.draftSegments(120 * 60 + 16, units: TimerDraftUnits(seconds: true), current: .seconds)
                == [LabelSegment(text: "120", isFaded: true), LabelSegment(text: ":", isFaded: true), LabelSegment(text: "16")])
        // Hours and seconds are switches of their own, off in a new timer.
        #expect(!IslandWidgetKind.timer.defaultOptions.contains(.timerHours))
        #expect(IslandWidgetKind.timer.options.contains(.timerSeconds))
    }
}

/// The calendar's grid of days: a background behind each day and one behind the grid, kept with
/// the widget; the days' numbers a text of their own.
@Suite struct DayGridLookTests {
    @Test func theGridsLookIsKeptWithItsWidget() throws {
        var widget = IslandWidget(kind: .monthCalendar, frame: GridRect(column: 0, row: 0, width: 4, height: 3),
                                  options: IslandWidgetKind.monthCalendar.defaultOptions)
        var look = DayGridLook()
        look.day.material = .solid
        look.day.corners = .round
        look.grid.material = .glass
        look.grid.fill = .colour
        look.grid.fillColor = .rgb(0.3, 0.5, 1)
        widget.setDayGridLook(look, of: .monthGrid)
        var style = TextStyle()
        style.isBold = true
        style.size = 9
        widget.setTextStyle(style, of: .monthDays)
        let again = try JSONDecoder().decode(IslandWidget.self, from: JSONEncoder().encode(widget))
        #expect(again.dayGridLook(of: .monthGrid) == look)
        #expect(again.textStyle(of: .monthDays) == style)
        #expect(again.isGlass(.monthGrid))
        #expect(IslandWidgetKind.monthCalendar.spec.dayGrids == [.monthGrid])
        #expect(IslandWidgetKind.monthCalendar.spec.innerTexts == [.monthDays])
        // The plain look is no look at all; a look on a part that is no grid is dropped.
        widget.setDayGridLook(.plain, of: .monthGrid)
        #expect(widget.dayGridLooks.isEmpty)
        widget.dayGridLooks[.label] = look
        widget.sanitize()
        #expect(widget.dayGridLooks.isEmpty)
    }

    /// The days and the weekdays are switches since version 4: a calendar saved before keeps them,
    /// one saved since keeps them off where they were switched off.
    @Test func theDaysAreASwitchAndOldCalendarsKeepThem() throws {
        #expect(IslandWidgetKind.monthCalendar.spec.element(.monthGrid)?.isRequired == false)
        #expect(IslandWidgetKind.monthCalendar.defaultOptions.isSuperset(of: [.label, .monthGrid, .monthWeekdays]))
        let old = #"{"version":3,"kind":"monthCalendar","frame":{"column":0,"row":0,"width":4,"height":3},"options":["label"]}"#
        let decoded = try JSONDecoder().decode(IslandWidget.self, from: Data(old.utf8))
        #expect(decoded.shows(.monthGrid) && decoded.shows(.monthWeekdays) && decoded.shows(.label))
        var off = decoded
        off.options = [.label]
        let again = try JSONDecoder().decode(IslandWidget.self, from: JSONEncoder().encode(off))
        #expect(!again.shows(.monthGrid) && !again.shows(.monthWeekdays))
    }
}
