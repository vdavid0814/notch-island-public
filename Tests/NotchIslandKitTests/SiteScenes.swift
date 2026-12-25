import AppKit
import SwiftUI
import Testing
@testable import NotchIslandKit

/// The website's pictures of the island itself (`website/media/scenes`): the app's own view in each state, with
/// made-up content, drawn on nothing so the page can lay it over a desktop. On the Black look, since Liquid Glass is
/// only drawn on a screen. Only with `NI_SCENES=<folder>` set (`NI_SCENE=name,name`: only those):
/// `NI_SCENES="$PWD/website/media/scenes" NI_APPEARANCE=dark NI_GLASS_TINT=0 Scripts/test.sh --filter SiteScenes`
@MainActor @Suite(.serialized, .enabled(if: ProcessInfo.processInfo.environment["NI_SCENES"] != nil, "writes the website's pictures: NI_SCENES=<folder>"))
struct SiteScenes {
    /// Four pixels to a point, whatever the screen has.
    final class SharpWindow: NSWindow {
        override var backingScaleFactor: CGFloat { 4 }
        /// Controls as in a window being used.
        override var isKeyWindow: Bool { true }
        override var isMainWindow: Bool { true }
    }

    struct Scene {
        var name: String
        var presentation: IslandPresentation
        var prepare: (AppModel) -> Void = { _ in }
        var wait = 0.6
    }

    static let board = WidgetBoard(widgets: [
        (IslandWidgetKind.nowPlaying, GridRect(column: 0, row: 0, width: 6, height: 3)),
        (.monthCalendar, GridRect(column: 6, row: 0, width: 4, height: 2)),
        (.battery, GridRect(column: 10, row: 0, width: 2, height: 2)),
        (.wifi, GridRect(column: 6, row: 2, width: 1, height: 1)),
        (.bluetooth, GridRect(column: 7, row: 2, width: 1, height: 1)),
        (.darkMode, GridRect(column: 8, row: 2, width: 1, height: 1)),
        (.keepAwake, GridRect(column: 9, row: 2, width: 1, height: 1)),
        (.volume, GridRect(column: 10, row: 2, width: 2, height: 1)),
    ].map { IslandWidget(kind: $0.0, frame: $0.1, options: $0.0.defaultOptions) })

    static let timerBoard = WidgetBoard(widgets: [
        (IslandWidgetKind.timer, GridRect(column: 0, row: 0, width: 7, height: 3)),
        (.stopwatch, GridRect(column: 7, row: 0, width: 5, height: 2)),
        (.worldClock, GridRect(column: 7, row: 2, width: 5, height: 1)),
    ].map { IslandWidget(kind: $0.0, frame: $0.1, options: $0.0.defaultOptions) })

    static var song: NowPlayingItem {
        var song = SampleSong.item
        song.artworkData = SampleSong.cover.tiffRepresentation.flatMap { NSBitmapImageRep(data: $0)?.representation(using: .png, properties: [:]) }
        return song
    }

    static func power(_ level: Int, charging: Bool, minutes: Int) -> PowerState {
        PowerState(hasBattery: true, level: level, isCharging: charging, isPluggedIn: charging, isCharged: false, minutesRemaining: minutes, isLowPowerMode: false)
    }

    /// Four files made here, so the shelf shows nothing of the user's.
    static func shelfFiles() throws -> [URL] {
        let folder = FileManager.default.temporaryDirectory.appending(path: "notchisland-site-shelf", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        func picture(_ name: String, light: Bool) throws -> URL {
            let renderer = ImageRenderer(content: DefaultWallpaper(light: light).frame(width: 960, height: 640))
            renderer.scale = 1
            let url = folder.appending(path: name)
            if let image = renderer.cgImage { try WidgetSnapshotTests.png(image).write(to: url) }
            return url
        }
        func document(_ name: String) throws -> URL {
            let url = folder.appending(path: name)
            let page = VStack(alignment: .leading, spacing: 14) {
                Text("Weekend plan").font(.system(size: 34, weight: .bold))
                ForEach(0..<9, id: \.self) { row in
                    RoundedRectangle(cornerRadius: 3).fill(.black.opacity(0.16)).frame(width: [420, 380, 440, 250, 0, 430, 400, 440, 300][row], height: 9)
                }
            }.padding(56).frame(width: 595, height: 780, alignment: .topLeading).background(.white)
            ImageRenderer(content: page).render { size, draw in
                var box = CGRect(origin: .zero, size: size)
                guard let context = CGContext(url as CFURL, mediaBox: &box, nil) else { return }
                context.beginPDFPage(nil); draw(context); context.endPDFPage(); context.closePDF()
            }
            return url
        }
        let notes = folder.appending(path: "Packing list.txt")
        try "Tent\nTorch\nWalking shoes\nMaps\n".write(to: notes, atomically: true, encoding: .utf8)
        return [try picture("Dunes.png", light: true), try document("Weekend plan.pdf"), try picture("Night.png", light: false), notes]
    }

    static func copies() -> [ClipboardItem] {
        func ago(_ minutes: Double) -> Date { .now.addingTimeInterval(-minutes * 60) }
        return [
            ClipboardItem(text: "Shall we say 10:30 at the station?", copied: ago(1), sourceBundleID: "com.apple.MobileSMS", sourceName: "Messages"),
            ClipboardItem(text: "https://www.apple.com/macbook-pro", copied: ago(6), sourceBundleID: "com.apple.Safari", sourceName: "Safari"),
            ClipboardItem(text: "#5B8CFF", copied: ago(14), sourceBundleID: "com.apple.freeform", sourceName: "Freeform"),
            ClipboardItem(text: "1 Infinite Loop, Cupertino, CA 95014", copied: ago(48), sourceBundleID: "com.apple.AddressBook", sourceName: "Contacts"),
            ClipboardItem(text: "Tent, torch, walking shoes, maps", copied: ago(130), sourceBundleID: "com.apple.Notes", sourceName: "Notes"),
        ]
    }

    static let answer = SiriReply(blocks: [
        .paragraph([SiriRun(text: "The "), SiriRun(text: "Moon", link: true), SiriRun(text: " is on average "), SiriRun(text: "384,400 km", bold: true),
                    SiriRun(text: " away from "), SiriRun(text: "Earth", link: true),
                    SiriRun(text: ". It comes as close as 363,300 km and goes as far as 405,500 km, because its path round Earth is an ellipse.")], heading: false),
        .sources(["nasa.gov", "+3"]),
        .buttons(["Show More"]),
    ])

    static func scenes() throws -> [Scene] {
        let files = try shelfFiles()
        func search(_ text: String, _ model: AppModel) {
            model.assistant.begin()
            model.assistant.query = text
        }
        return [
            Scene(name: "home", presentation: .expanded(.home)) { $0.widgets.replace(with: board) },
            Scene(name: "music", presentation: .compact(.nowPlaying)) { $0.media.injectDemo(song, playing: true) },
            Scene(name: "track", presentation: .banner(.trackTitle)) { $0.media.injectDemo(song, playing: true) },
            Scene(name: "volume", presentation: .banner(.level(.volume))) { $0.levels.injectDemo(.volume, value: 0.6) },
            Scene(name: "volumepill", presentation: .banner(.levelPill(.volume))) { $0.levels.injectDemo(.volume, value: 0.6) },
            Scene(name: "brightness", presentation: .banner(.level(.brightness))) { $0.levels.injectDemo(.brightness, value: 0.75) },
            Scene(name: "airpods", presentation: .banner(.airPods(AirPodsInfo(name: "AirPods Pro", model: .airPodsPro, left: 80, right: 82, chargingCase: 86)))),
            Scene(name: "noise", presentation: .banner(.airPods(AirPodsInfo(name: "AirPods Pro", model: .airPodsPro, left: 80, right: 82, chargingCase: 86, listeningMode: .transparency)))),
            Scene(name: "anchor", presentation: .banner(.anchorTarget)),
            Scene(name: "power", presentation: .banner(.power(.connected))) { $0.power.injectDemo(power(76, charging: true, minutes: 72), event: nil) },
            Scene(name: "low", presentation: .banner(.power(.low(threshold: 10)))) { $0.power.injectDemo(power(10, charging: false, minutes: 38), event: nil) },
            Scene(name: "timer", presentation: .compact(.timer)) { $0.timers.start(duration: 24 * 60 + 9) },
            Scene(name: "timerdone", presentation: .banner(.timerFinished)) { $0.timers.start(duration: 25 * 60) },
            Scene(name: "timerpage", presentation: .expanded(.timer)) { $0.boards.store(for: .timer).replace(with: timerBoard) },
            Scene(name: "stopwatch", presentation: .compact(.stopwatch)),
            Scene(name: "recording", presentation: .compact(.recording)) { $0.recorder.demo(true) },
            Scene(name: "drop", presentation: .banner(.dropTarget)),
            Scene(name: "shelf", presentation: .expanded(.shelf), prepare: { $0.shelf.add(files) }, wait: 2.5),
            Scene(name: "shelfpreview", presentation: .expanded(.shelf), prepare: { $0.shelf.add(files); $0.shelf.preview = $0.shelf.items.first?.id }, wait: 2.5),
            Scene(name: "clipboard", presentation: .assistant(.rows(5)), prepare: {
                $0.assistant.clipboard = { copies() }
                $0.assistant.begin()
                $0.assistant.open(.clipboard)
            }, wait: 1.2),
            Scene(name: "search", presentation: .assistant(.search(3)), prepare: { search("saf", $0) }, wait: 2.5),
            Scene(name: "sum", presentation: .assistant(.search(1)), prepare: { search("200 + 10%", $0) }, wait: 2),
            Scene(name: "zone", presentation: .assistant(.search(1)), prepare: { search("15:00 london in budapest", $0) }, wait: 2),
            Scene(name: "emoji", presentation: .assistant(.list), prepare: { $0.assistant.begin(); $0.assistant.open(.emoji); $0.assistant.query = "party" }, wait: 2),
            Scene(name: "siri", presentation: .assistant(.answer(0)), prepare: {
                $0.assistant.begin()
                $0.assistant.showSample(answer)
            }, wait: 1.5),
        ]
    }

    @Test func pictures() async throws {
        let environment = ProcessInfo.processInfo.environment
        let folder = URL(fileURLWithPath: try #require(environment["NI_SCENES"]))
        let only = environment["NI_SCENE"].map { Set($0.split(separator: ",").map(String.init)) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for scene in try Self.scenes() where only?.contains(scene.name) ?? true {
            try await Self.shoot(scene, to: folder)
        }
    }

    static func fields(in view: NSView) -> [NSTextField] {
        ((view as? NSTextField).map { [$0] } ?? []) + view.subviews.flatMap(fields)
    }

    /// The desktops the page lays the island over, with a menu bar that makes room for it.
    @Test func desktops() throws {
        let folder = URL(fileURLWithPath: try #require(ProcessInfo.processInfo.environment["NI_SCENES"]))
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let size = CGSize(width: 1280, height: 800)
        for light in [true, false] {
            // Without a menu bar for the top of the page, whose own bar is there.
            for room in [630, 400, 0] as [CGFloat] {
                let view = ZStack(alignment: .top) {
                    DefaultWallpaper(light: light)
                    if room > 0 {
                        PreviewMenuBar(height: 32, notchWidth: room, darkText: light, date: Calendar.current.date(bySettingHour: 9, minute: 41, second: 0, of: SitePictures.date))
                    }
                }
                .frame(width: size.width, height: size.height)
                .environment(\.colorScheme, .dark)
                let renderer = ImageRenderer(content: view)
                renderer.scale = 2
                let image = try #require(renderer.cgImage)
                try WidgetSnapshotTests.png(image).write(to: folder.appending(path: "desk-\(light ? "light" : "dark")-\(Int(room)).png"))
            }
        }
    }

    /// What is picked in a segmented bar is drawn by its glass, which only a screen shows: its symbol or word put
    /// where it is.
    static func pickedSegments(of host: NSView, into rep: NSBitmapImageRep) {
        func bars(_ view: NSView) -> [NSSegmentedControl] { ((view as? NSSegmentedControl).map { [$0] } ?? []) + view.subviews.flatMap(bars) }
        guard let context = NSGraphicsContext(bitmapImageRep: rep) else { return }
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = context
        for bar in bars(host) where bar.selectedSegment >= 0 && !bar.isHiddenOrHasHiddenAncestor {
            // Drawn as wide as it wants to be, round the middle of its frame: with a width set for each segment, those,
            // else each as wide as what is in it, with the room left shared out evenly.
            let whole = max(bar.intrinsicContentSize.width, 1), left = (bar.bounds.width - whole) / 2
            let set = (0..<bar.segmentCount).map { bar.width(forSegment: $0) }
            let contents = (0..<bar.segmentCount).map { segment in
                bar.image(forSegment: segment)?.size.width ?? NSAttributedString(string: bar.label(forSegment: segment) ?? "", attributes: [.font: bar.font ?? .systemFont(ofSize: 11)]).size().width
            }
            let base = set.allSatisfy { $0 > 0 } ? set : contents
            let room = (whole - base.reduce(0, +)) / CGFloat(bar.segmentCount)
            let start = left + base[..<bar.selectedSegment].reduce(0) { $0 + $1 + room }, width = base[bar.selectedSegment] + room
            let picked = bar.convert(CGRect(x: start, y: 0, width: width, height: bar.bounds.height), to: host)
            let place = CGRect(x: picked.minX, y: host.isFlipped ? host.bounds.height - picked.maxY : picked.minY, width: picked.width, height: picked.height)
            if let image = bar.image(forSegment: bar.selectedSegment) {
                let white = NSImage(size: image.size, flipped: false) { rect in
                    image.draw(in: rect); NSColor.white.set(); rect.fill(using: .sourceIn); return true
                }
                white.draw(in: CGRect(x: place.midX - image.size.width / 2, y: place.midY - image.size.height / 2, width: image.size.width, height: image.size.height))
            } else if let label = bar.label(forSegment: bar.selectedSegment), !label.isEmpty {
                let text = NSAttributedString(string: label, attributes: [.font: bar.font ?? .systemFont(ofSize: 11), .foregroundColor: NSColor.white])
                let size = text.size()
                text.draw(at: CGPoint(x: place.midX - size.width / 2, y: place.midY - size.height / 2))
            }
        }
    }

    /// Customize with a part picked, for the page's part about it.
    @Test func customize() async throws {
        let folder = URL(fileURLWithPath: try #require(ProcessInfo.processInfo.environment["NI_SCENES"]))
        let model = AppModel()
        for (name, kind, size, part) in [("customize-button", IslandWidgetKind.nowPlaying, (7, 3), ElementID.playbackButtons), ("customize-text", .nowPlaying, (7, 3), .trackInfo)] {
            var widget = IslandWidget(kind: kind, frame: GridRect(column: 0, row: 0, width: size.0, height: size.1), options: kind.defaultOptions)
            widget.sanitize()
            model.editedWidgets.replace(with: WidgetBoard(widgets: [widget]))
            model.media.injectDemo(Self.song, playing: true)
            let editing = ElementEditing()
            let first = CustomizeHost.window(widget.id, model: model, editing: editing, height: 660)
            let host = try #require(first.contentView)
            first.contentView = nil
            let window = SharpWindow(contentRect: CGRect(origin: CGPoint(x: -9000, y: -9000), size: host.frame.size), styleMask: .borderless, backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            window.appearance = NSAppearance(named: .darkAqua)
            window.contentView = host
            try await Task.sleep(for: .seconds(0.4))
            editing.selected = part
            try await Task.sleep(for: .seconds(1))
            host.layoutSubtreeIfNeeded()
            let rep = try #require(NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(host.bounds.width * 3), pixelsHigh: Int(host.bounds.height * 3), bitsPerSample: 8,
                                                    samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
            rep.size = host.bounds.size
            host.cacheDisplay(in: host.bounds, to: rep)
            Self.pickedSegments(of: host, into: rep)
            try WidgetSnapshotTests.png(try #require(rep.cgImage)).write(to: folder.appending(path: "\(name).png"))
            window.contentView = nil
            window.close()
        }
    }

    static func shoot(_ scene: Scene, to folder: URL) async throws {
        let suite = "SiteScenes.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = Preferences(defaults: defaults)
        preferences.glassStyle = .black
        preferences.scale = .standard
        // Search by what is typed only: no files, windows, shortcuts or people of this Mac.
        preferences.siri.searchDelay = 0
        preferences.siri.showsFiles = false
        preferences.siri.showsWindows = false
        preferences.siri.showsActions = false
        preferences.siri.showsPeople = false
        let model = AppModel(preferences: preferences)
        defer { model.assistant.end(); model.recorder.demo(false) }
        scene.prepare(model)
        model.island.apply(scene.presentation, animation: nil)
        let canvas = CGSize(width: 820, height: 600)
        let root = IslandRootView()
            .environment(model)
            .environment(\.isWidgetSample, true)
            // As in the gallery: nothing of this Mac is read.
            .environment(\.isWidgetPreview, true)
            .environment(\.widgetDate, SitePictures.date)
            .environment(\.locale, Locale(identifier: "en_GB@hours=h23"))
            .environment(\.timeZone, TimeZone(identifier: "Europe/Budapest")!)
            .environment(\.colorScheme, .dark)
            .frame(width: canvas.width, height: canvas.height)
        let host = NSHostingView(rootView: root)
        let window = SharpWindow(contentRect: CGRect(origin: CGPoint(x: -9000, y: -9000), size: canvas), styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.isOpaque = false
        window.backgroundColor = .clear
        window.appearance = NSAppearance(named: .darkAqua)
        window.contentView = host
        host.frame = CGRect(origin: .zero, size: canvas)
        host.layoutSubtreeIfNeeded()
        try await Task.sleep(for: .seconds(scene.wait))
        // As tall as what it found, as the controller sizes it.
        if case .assistant = scene.presentation {
            let room = model.assistant.room
            model.island.apply(.assistant(room), animation: nil)
            try await Task.sleep(for: .seconds(0.6))
            // The caret after the text, as typed.
            for field in fields(in: host) { field.currentEditor()?.selectedRange = NSRange(location: field.stringValue.utf16.count, length: 0) }
        } else if case .expanded(let page) = scene.presentation {
            model.island.page = page
            model.island.apply(scene.presentation, animation: nil)
            try await Task.sleep(for: .seconds(0.6))
        }
        host.layoutSubtreeIfNeeded()
        host.displayIfNeeded()
        let size = model.layout.size(for: model.island.presentation)
        let rep = try #require(NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(canvas.width * 4), pixelsHigh: Int(canvas.height * 4), bitsPerSample: 8,
                                                samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
        rep.size = canvas
        host.cacheDisplay(in: host.bounds, to: rep)
        pickedSegments(of: host, into: rep)
        // The island and its shoulders, nothing round them.
        let margin: CGFloat = 24
        let crop = CGRect(x: ((canvas.width - size.width) / 2 - margin) * 4, y: 0, width: (size.width + margin * 2) * 4, height: (size.height + 4) * 4).integral
        let image = try #require(rep.cgImage?.cropping(to: crop))
        try WidgetSnapshotTests.png(image).write(to: folder.appending(path: "\(scene.name).png"))
        print("scene \(scene.name) \(Int(size.width))x\(Int(size.height)) \(model.island.presentation)")
        window.contentView = nil
        window.close()
    }
}
