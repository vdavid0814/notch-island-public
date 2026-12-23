import AppKit
import SwiftUI
import Testing
@testable import NotchIslandKit

/// The first kinds (controls, readouts, Now Playing, Timer, Battery) in every size: nothing they need is
/// left out, nothing they say is cut, and their colours still say how things are.
@MainActor @Suite(.serialized) struct CoreKindsTests {
    static func widget(_ kind: IslandWidgetKind, _ w: Int, _ h: Int, column: Int = 0, _ change: (inout Set<ElementID>) -> Void = { _ in }) -> IslandWidget {
        var options = kind.defaultOptions
        change(&options)
        return IslandWidget(kind: kind, frame: GridRect(column: column, row: BoardGrid.standard.rows - h, width: w, height: h), options: options)
    }

    static func sizes(_ kind: IslandWidgetKind) -> [(Int, Int)] {
        (kind.minimumSize.height...kind.maximumSize.height).flatMap { h in (kind.minimumSize.width...kind.maximumSize.width).map { ($0, h) } }
    }

    /// What `text` comes to in part `id` of `widget`; nil: the part is not there.
    static func fitted(_ widget: IslandWidget, _ id: ElementID, _ text: String, shorter: [String] = [], widest: String? = nil) -> FittedText? {
        guard let slot = WidgetPlacement.parts(of: widget, in: WidgetLayoutTests.room(widget)).first(where: { $0.id == id }) else { return nil }
        let (part, shown) = WidgetText.shown(slot, text, shorter: shorter, widest: widest)
        return WidgetText.fitted(part, text: shown)
    }

    // MARK: Timer

    /// A timer that counts can always be cancelled, whatever is switched on in however small a widget.
    @Test func theTimerKeepsItsCancel() {
        for (w, h) in Self.sizes(.timer) {
            for mask in 0..<16 {
                let extras: [ElementID] = [.timerHours, .timerSeconds, .addMinute, .ruler]
                let widget = Self.widget(.timer, w, h) { options in
                    for (index, extra) in extras.enumerated() {
                        if mask & (1 << index) != 0 { options.insert(extra) } else { options.remove(extra) }
                    }
                }
                for scale in [IslandScale.extraSmall, .standard, .large] {
                    let layout = WidgetLayouts.layout(widget, WidgetLayoutTests.room(widget, scale: scale))
                    #expect(layout[.timerCancel] != nil, "\(w)x\(h) \(scale) \(widget.options)")
                }
            }
        }
    }

    // MARK: Now Playing

    /// Listen Again's words stand in the widget, clear of the titles and the cover, in every size on one row.
    @Test func listenAgainCoversNothing() throws {
        let button = Button("Listen Again") {}.lineLimit(1).islandButton().fixedSize().controlSize(.small).environment(AppModel())
        let real = NSHostingView(rootView: button).fittingSize.width
        for w in IslandWidgetKind.nowPlaying.minimumSize.width...IslandWidgetKind.nowPlaying.maximumSize.width {
            let widget = Self.widget(.nowPlaying, w, 1)
            let room = NowPlayingWidget.idleRoom(WidgetLayoutTests.room(widget), again: true)
            let layout = WidgetLayouts.layout(widget, room)
            let words = try #require(layout[.playbackButtons]?.frame, "\(w)x1")
            #expect(words.width >= real && words.minX >= 0 && words.maxX <= room.outer.width - room.padding - NowPlayingLayout.gap, "\(w)x1 \(words)")
            for slot in layout.slots where slot.id != .playbackButtons {
                #expect(!slot.frame.intersects(words), "\(w)x1 \(slot.id.rawValue) \(slot.frame) under \(words)")
            }
        }
    }

    // MARK: Battery

    /// The percentage on its own says how the battery is, as the battery would: green, yellow or red.
    @Test func thePercentageAloneIsColoured() {
        #expect(StatusTint.none.color == nil)
        for tint in [StatusTint.charging, .low, .lowPower] { #expect(tint.color != nil) }
        for (w, h) in Self.sizes(.battery) {
            let widget = Self.widget(.battery, w, h) { $0.remove(.batteryGlyph); $0.insert(.percentage) }
            let slot = WidgetLayouts.layout(widget, WidgetLayoutTests.room(widget))[.percentage]
            #expect(slot?.text?.tone == .accent, "\(w)x\(h)")
        }
    }

    @Test func theTimeLeftIsNeverCut() {
        let states = [1438, nil].flatMap { minutes in [false, true].map { charging in
            PowerState(hasBattery: true, level: 100, isCharging: charging, isPluggedIn: charging, isCharged: false,
                       minutesRemaining: minutes, isLowPowerMode: false)
        } }
        for (w, h) in Self.sizes(.battery) {
            for state in states {
                for hidesBattery in [false, true] {
                    let widget = Self.widget(.battery, w, h) { if hidesBattery { $0.remove(.batteryGlyph) } }
                    let percentage = Self.fitted(widget, .percentage, BatteryWidget.percentText(state))
                    let time = BatteryWidget.remaining(state).flatMap {
                        Self.fitted(widget, .timeRemaining, $0, shorter: BatteryWidget.remaining(state, short: true).map { [$0] } ?? [])
                    }
                    // One cell wide a word has no room: a symbol says it (`BatteryWidget.body`).
                    let isShown = BatteryWidget.wordSymbol(state) == nil || WidgetLayoutTests.room(widget).width >= BatteryLayout.leastWord
                    #expect(percentage?.isCut != true && (!isShown || time?.isCut != true), "\(w)x\(h) \(state) without battery \(hidesBattery)")
                }
            }
        }
    }

    /// Cut out of the battery, the percentage is shown too: Customize offers its switch at every size it is seen at.
    @Test func thePercentagesSwitchWorks() {
        for (w, h) in Self.sizes(.battery) {
            let widget = Self.widget(.battery, w, h), room = WidgetLayoutTests.room(widget), layout = WidgetLayouts.layout(widget, room)
            let isSeen = layout[.batteryGlyph] != nil || layout[.percentage] != nil
            #expect(WidgetLayouts.hasRoom(for: .percentage, in: widget, room: room) == isSeen, "\(w)x\(h)")
        }
    }

    /// Zoomed in Customize a widget with glass is drawn in two passes: its ring in one of them only.
    @Test func theRingIsDrawnOnce() throws {
        var widget = Self.widget(.battery, 2, 2)
        var look = ButtonLook()
        look.material = .glass
        widget.buttonLooks[.batteryRing] = look
        let model = AppModel()
        // On the track, past the part filled (76 % in a picture): at ten o'clock.
        func track(_ passes: [WidgetLayerPass]) throws -> Double {
            let view = ZStack {
                Color.black
                ForEach(passes.indices, id: \.self) { index in
                    Self.still(widget, size: CGSize(width: 88, height: 88), model: model).environment(\.widgetLayerPass, passes[index])
                }
            }
            return try #require(Self.pixels(view, size: CGSize(width: 88, height: 88)).colorAt(x: 19 * 2, y: 19 * 2)?.usingColorSpace(.sRGB)).redComponent
        }
        let once = try track([.all])
        #expect(once > 0.05)
        #expect(abs(try track([.underlay, .overlay]) - once) < 0.01)
    }

    // MARK: Controls

    /// What `names` say in part `id` of `widget`, in the words chosen for it.
    static func worded(_ widget: IslandWidget, _ id: ElementID, _ names: [String]) -> FittedText? {
        WidgetPlacement.parts(of: widget, in: WidgetLayoutTests.room(widget)).first { $0.id == id }.map {
            WidgetText.fitted($0, text: ControlWidget.wording(names, for: $0))
        }
    }

    /// A name is never cut, nor is a state, in whatever size they show.
    @Test func controlsSayTheirNames() {
        for kind in IslandWidgetKind.allCases {
            guard let control = kind.control else { continue }
            for (w, h) in Self.sizes(kind) {
                let widget = Self.widget(kind, w, h)
                #expect(Self.worded(widget, .controlName, control.names)?.isCut != true, "\(kind.rawValue) \(w)x\(h)")
                // (Where the sound plays is of any length: `aDevicesNameIsReadWhole`.)
                if control == .system(.soundOutput) { continue }
                for on in [true, false] {
                    // (While the screen is recorded it reads for how long.)
                    let state = on && control == .screenRecording ? "1:02:45" : control.status(on: on)
                    let status = Self.fitted(widget, .controlStatus, state, widest: control.longestStatus)
                    #expect(status?.isCut != true, "\(kind.rawValue) \(w)x\(h)")
                }
            }
        }
    }

    /// Where the sound plays, in the words there is room for: whole, on as many lines as that takes, and never smaller
    /// than what the widget is called; in two cells that name in the place of one that cannot be read there.
    @Test func aDevicesNameIsReadWhole() throws {
        let names = ["Speakers", "AirPods Pro", "MacBook Pro Speakers", "Emily’s AirPods Max", "External Headphones", "Studio Display Speakers",
                     "Multi-Output Device", "Beats Studio Buds +", "WH-1000XM5", "LG UltraFine Display Audio"]
        for scale in [IslandScale.extraSmall, .compact, .standard, .large] {
            for (w, h) in Self.sizes(.soundOutput) {
                let widget = Self.widget(.soundOutput, w, h), base = WidgetLayoutTests.room(widget, scale: scale)
                for name in names {
                    let device = ControlWidget.device(name, of: widget, in: base), parts = WidgetPlacement.parts(of: widget, in: device.room)
                    #expect(([name] + SoundOutput.shorter(name)).contains(device.name) || w < 3 && h == 1 && device.name == "Sound Output")
                    let title = parts.first { $0.id == .controlName }.map { WidgetText.fitted($0, text: ControlWidget.wording(WidgetControl.system(.soundOutput).names, for: $0)) }
                    guard let part = parts.first(where: { $0.id == .controlStatus }) else {
                        #expect(w == 1, "\(name) \(w)x\(h) \(scale)")
                        continue
                    }
                    let fitted = WidgetText.fitted(part, text: device.name)
                    #expect(!fitted.isCut && fitted.points >= 8.75, "\(name) \(w)x\(h) \(scale): \(fitted.points)")
                    #expect((title?.points ?? 0) <= fitted.points && title?.isCut != true, "\(name) \(w)x\(h) \(scale)")
                    #expect(part.slot.frame.minY >= -base.padding && part.slot.frame.maxY <= base.height + base.padding, "\(name) \(w)x\(h) \(scale)")
                }
            }
        }
        // Two rows tall a long one has its second line before it has fewer words.
        let widget = Self.widget(.soundOutput, 4, 2)
        #expect(ControlWidget.device("Studio Display Speakers", of: widget, in: WidgetLayoutTests.room(widget)).name == "Studio Display Speakers")
        // Moved in Customize, both have fixed places, the same with every device.
        var moved = widget
        moved.setOffset(ElementOffset(x: 4, y: 0), of: .controlStatus)
        let room = WidgetLayoutTests.room(moved)
        #expect(ControlWidget.device("Studio Display Speakers", of: moved, in: room).room == room)
    }

    @Test func aDeviceInFewerWords() {
        #expect(SoundOutput.shorter("AirPods Pro").isEmpty && SoundOutput.shorter("JBL Speakers").isEmpty)
        #expect(SoundOutput.shorter("Emily’s AirPods Pro") == ["AirPods Pro"])
        #expect(SoundOutput.shorter("MacBook Pro Speakers") == ["Speakers"])
        #expect(SoundOutput.shorter("Anna's Studio Display Speakers") == ["Studio Display Speakers", "Studio Display"])
        #expect(SoundOutput.shorter("External Headphones") == ["Headphones"] && SoundOutput.shorter("Multi-Output Device") == ["Multi-Output"])
        #expect(SoundOutput.shorter("LG UltraFine Display Audio") == ["LG UltraFine"])
    }

    /// A control that is its widget is as round as the widget, where the cells are larger than its corners too.
    @Test func aWholeControlFillsItsCorners() throws {
        // Dark Mode in a picture is on; in the middle of the board, every corner is the standard one.
        let widget = Self.widget(.darkMode, 1, 2, column: 3) { $0 = [] }, size = CGSize(width: 47, height: 102)
        let view = Self.still(widget, size: size, model: AppModel())
            .background(Color(.sRGB, red: 1, green: 0, blue: 0), in: .rect(cornerRadius: WidgetMetrics.cornerRadius, style: .continuous))
        let color = try #require(Self.pixels(view, size: size).colorAt(x: 13, y: 13)?.usingColorSpace(.sRGB))
        #expect(color.greenComponent > 0.3, "\(color)")
    }

    // MARK: Readouts

    /// No reading is cut, in the locales with the longest: "10:58 PM", "212,45 GB", "128d 23h".
    @Test func readingsAreNeverCut() {
        let zone = TimeZone(identifier: "Europe/Budapest")!, now = Date(timeIntervalSince1970: 1_790_292_000)
        for locale in ["en_US", "de_DE"].map(Locale.init(identifier:)) {
            var readings: [(IslandWidgetKind, WidgetReading)] = [
                (.memory, SystemReadings.memory(11_240_000_000, of: 17_179_869_184, locale: locale)),
                (.memory, SystemReadings.memory(101_240_000_000, of: 137_438_953_472, locale: locale)),
                (.diskSpace, SystemReadings.disk((212_450_000_000, 494_380_000_000), locale: locale)),
                (.diskSpace, SystemReadings.disk((1_210_000_000_000, 1_995_000_000_000), locale: locale)),
                (.uptime, SystemReadings.uptime(23 * 3600 + 58 * 60, thermal: .nominal, locale: locale)),
                (.uptime, SystemReadings.uptime(28 * 86400 + 23 * 3600, thermal: .nominal, locale: locale)),
            ]
            for city in [nil, "America/Los_Angeles", "Asia/Tokyo"] {
                var config = WidgetConfig()
                config.timeZone = city
                readings.append((.worldClock, WorldClockWidget.reading(config, at: now, locale: locale, home: zone)))
            }
            for minutes in [718, nil] {
                let state = PowerState(hasBattery: true, level: 60, isCharging: false, isPluggedIn: false, isCharged: false,
                                       minutesRemaining: minutes, isLowPowerMode: false)
                let last = BatteryLastCharge(level: 100, date: now)
                for kind in [IslandWidgetKind.batteryTime, .batteryHealth, .batteryCycles, .batteryPower, .batteryTemperature, .charger, .batteryLastCharge] {
                    readings.append((kind, BatteryReadings.reading(kind, state: state, details: BatteryReadings.sampleDetails, lastCharge: last,
                                                                   now: now, locale: locale, timeZone: zone)))
                }
            }
            for (kind, reading) in readings {
                for (w, h) in Self.sizes(kind) {
                    let widget = Self.widget(kind, w, h), place = "\(kind.rawValue) \(w)x\(h) \(locale.identifier)"
                    #expect(Self.fitted(widget, .value, reading.value, widest: reading.widest)?.isCut != true, "\(place) \(reading.value)")
                    #expect(Self.fitted(widget, .label, reading.caption, shorter: reading.shorter)?.isCut != true, "\(place) \(reading.caption)")
                }
            }
        }
    }

    // MARK: Pictures

    /// `widget` as Settings pictures it, without its plate.
    static func still(_ widget: IslandWidget, size: CGSize, model: AppModel) -> some View {
        IslandWidgetView(widget: widget, size: size)
            .frame(width: size.width, height: size.height)
            .environment(\.isWidgetPreview, true)
            .environment(\.drawsWidgetSurface, false)
            .environment(\.colorScheme, .dark)
            .environment(model)
    }

    /// `view` at two pixels a point.
    static func pixels(_ view: some View, size: CGSize) throws -> NSBitmapImageRep {
        let renderer = ImageRenderer(content: view.frame(width: size.width, height: size.height))
        renderer.scale = 2
        return NSBitmapImageRep(cgImage: try #require(renderer.cgImage))
    }
}
