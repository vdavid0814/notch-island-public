import AppKit
import SwiftUI
import Testing
@testable import NotchIslandKit

/// Now Playing as it is on the board, with a made-up song that plays: what a click and a double click on it do.
@MainActor final class SongStage {
    let model = AppModel()
    let id: WidgetID
    let window: NSWindow
    let host: NSView
    let size: CGSize

    private struct Live: View {
        let id: WidgetID, size: CGSize
        @Environment(AppModel.self) private var model

        var body: some View {
            if let widget = model.widgets.board.widget(id) { IslandWidgetView(widget: widget, size: size).frame(width: size.width, height: size.height) }
        }
    }

    init(_ width: Int, _ height: Int, hasWords: Bool = false, _ kind: LyricsDemo.Kind = .timed, _ change: (inout IslandWidget) -> Void = { _ in }) async {
        var widget = NowPlayingLayoutTests.widget(width, height)
        if hasWords { widget.options.insert(.lyrics) }
        change(&widget)
        id = widget.id
        size = WidgetZoom.designSize(span: widget.frame.size)
        model.widgets.replace(with: WidgetBoard(widgets: [widget], grid: .standard))
        model.media.injectDemo(SampleSong.item, playing: true)
        model.lyrics.start(model)
        var demo = LyricsDemo()
        demo.kind = kind
        model.lyrics.demo(demo)
        let host = NSHostingView(rootView: Live(id: id, size: size).environment(model).environment(\.colorScheme, .dark).environment(\.locale, Locale(identifier: "en_US")))
        self.host = host
        window = NSWindow(contentRect: CGRect(origin: CGPoint(x: -5000, y: -5000), size: size), styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.backgroundColor = .black
        window.appearance = NSAppearance(named: .darkAqua)
        window.contentView = host
        window.orderFrontRegardless()
        await settle(0.3)
    }

    var widget: IslandWidget { model.widgets.board.widget(id)! }
    /// The parts as they are drawn now, with the words or without.
    var parts: [ElementID: CGRect] {
        let room = WidgetRoom(outer: size, padding: WidgetMetrics.padding(for: widget))
        let state = NowPlayingWordsState.now(widget, model.media.item, model, isPicture: false), shown = widget.showingSongWords(state.isShown)
        let told = SongTexts.fit(SampleSong.item.title, artist: SampleSong.item.artist, of: shown, in: room)
        return Dictionary(uniqueKeysWithValues: WidgetPlacement.parts(of: shown, in: told).map { ($0.id, $0.frame.offsetBy(dx: room.padding, dy: room.padding)) })
    }

    func settle(_ seconds: TimeInterval) async {
        host.layoutSubtreeIfNeeded()
        try? await Task.sleep(for: .seconds(seconds))
        host.layoutSubtreeIfNeeded()
    }

    /// `count` clicks on `part`'s middle, as a pointer's come.
    func click(_ part: ElementID, count: Int) async {
        guard let frame = parts[part] else { return }
        let place = CGPoint(x: frame.minX + min(frame.width / 2, 30), y: size.height - frame.midY)
        for click in 1...count {
            for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
                window.sendEvent(NSEvent.mouseEvent(with: type, location: place, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                                                    windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: click, pressure: 1)!)
                await settle(0.02)
            }
        }
        await settle(0.6)
    }

    /// A view of `type` that is seen.
    func has<Kind: NSView>(_ type: Kind.Type) -> Bool {
        func look(_ view: NSView) -> Bool { !view.isHidden && (view is Kind || view.subviews.contains(where: look)) }
        return look(host)
    }

    /// The words, in a list or on a line.
    var hasWords: Bool { has(LyricsScrollView.self) || has(LyricLineView.self) }

    func close() { model.lyrics.stop(); window.orderOut(nil) }
}

extension Driven {
    @Suite(.serialized) @MainActor struct SongWordsPressTests {
        @Test(arguments: [(8, 3), (8, 2), (11, 3), (12, 2)]) func twiceOnTheTitle(w: Int, h: Int) async {
            let stage = await SongStage(w, h, hasWords: true)
            defer { stage.close() }
            let before = stage.widget
            #expect(stage.parts[.lyrics] != nil && stage.hasWords)
            // Once is nothing.
            await stage.click(.trackInfo, count: 1)
            #expect(stage.widget == before)
            await stage.click(.trackInfo, count: 2)
            #expect(stage.widget.hidesSongWords && stage.parts[.lyrics] == nil && !stage.hasWords)
            // In the settings they are on all the same, and it is not a change to take back in Customize.
            #expect(stage.widget.shows(.lyrics) && !stage.model.widgets.undo())
            await stage.click(.trackInfo, count: 2)
            #expect(stage.widget == before && stage.hasWords)
            // The artist does the same.
            await stage.click(.artist, count: 2)
            #expect(stage.widget.hidesSongWords)
        }

        /// At a size too small for the words there are none, nothing offers them, and they are never asked for; larger, they are there.
        @Test(arguments: [(3, 3), (7, 3), (7, 2), (12, 1)]) func tooSmall(w: Int, h: Int) async {
            let stage = await SongStage(w, h, hasWords: true), plain = await SongStage(w, h)
            defer { stage.close(); plain.close() }
            #expect(stage.parts == plain.parts && !stage.hasWords)
            let before = stage.widget
            await stage.click(.trackInfo, count: 2)
            await stage.click(.artist, count: 2)
            #expect(stage.widget == before && !stage.hasWords)
            let state = NowPlayingWordsState.now(stage.widget, stage.model.media.item, stage.model, isPicture: false)
            #expect(!state.isShown && !state.canSwitch)
        }

        /// Off in the widget's settings, a double click is nothing, on a song that has words too; on there, they are.
        @Test(arguments: [(8, 3), (8, 2)]) func offInTheSettings(w: Int, h: Int) async {
            let stage = await SongStage(w, h)
            defer { stage.close() }
            let before = stage.widget
            await stage.click(.trackInfo, count: 2)
            await stage.click(.artist, count: 2)
            #expect(stage.widget == before && !stage.hasWords)
            stage.model.widgets.setOption(.lyrics, true, for: stage.id)
            await stage.settle(0.6)
            #expect(stage.hasWords)
        }

        /// A song without words, a video: the widget is as it is without them, and a double click does nothing.
        @Test(arguments: [LyricsDemo.Kind.missing, .instrumental, .browser, .notASong]) func nothingToShow(_ kind: LyricsDemo.Kind) async {
            let stage = await SongStage(8, 3, hasWords: true, kind)
            defer { stage.close() }
            let plain = await SongStage(8, 3)
            defer { plain.close() }
            #expect(stage.parts == plain.parts && !stage.has(LyricsScrollView.self), "\(kind)")
            await stage.click(.trackInfo, count: 2)
            #expect(stage.widget.shows(.lyrics) && !stage.widget.hidesSongWords, "\(kind)")
        }

        /// The next song has none, the one after it does: its room goes and comes.
        @Test func fromSongToSong() async {
            let stage = await SongStage(8, 3, hasWords: true)
            defer { stage.close() }
            #expect(stage.has(LyricsScrollView.self))
            var demo = LyricsDemo()
            demo.kind = .missing
            stage.model.lyrics.demo(demo)
            await stage.settle(0.6)
            #expect(!stage.has(LyricsScrollView.self) && stage.parts[.lyrics] == nil)
            demo.kind = .timed
            stage.model.lyrics.demo(demo)
            await stage.settle(0.6)
            #expect(stage.has(LyricsScrollView.self))
        }

        /// The island's own picture of it, live: `NI_INSPECT=<folder>`.
        @Test func pictures() async throws {
            guard let folder = ProcessInfo.processInfo.environment["NI_INSPECT"] else { return }
            for (w, h) in [(6, 3), (8, 3), (10, 3), (12, 3), (6, 2), (8, 2), (10, 2), (12, 2)] {
                for hasWords in [false, true] {
                    let stage = await SongStage(w, h, hasWords: hasWords)
                    stage.model.media.send(.seek(72))
                    await stage.settle(0.5)
                    let picture = try #require(NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(stage.size.width) * 2, pixelsHigh: Int(stage.size.height) * 2, bitsPerSample: 8,
                                                                samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
                    let context = try #require(NSGraphicsContext(bitmapImageRep: picture)).cgContext
                    stage.window.displayIfNeeded()
                    CATransaction.flush()
                    if stage.host.layer?.isGeometryFlipped == true { context.translateBy(x: 0, y: stage.size.height * 2); context.scaleBy(x: 2, y: -2) } else { context.scaleBy(x: 2, y: 2) }
                    context.setFillColor(CGColor(gray: 0.08, alpha: 1))
                    context.fill(CGRect(origin: .zero, size: stage.size))
                    stage.host.layer?.render(in: context)
                    try picture.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: folder).appendingPathComponent("live-\(w)x\(h)\(hasWords ? "-words" : "").png"))
                    stage.close()
                }
            }
        }
    }
}
