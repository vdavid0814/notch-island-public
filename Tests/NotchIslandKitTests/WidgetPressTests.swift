import AppKit
import SwiftUI
import Testing
@testable import NotchIslandKit

/// A widget live in a window of its own, off the screen, pressed as the pointer does.
@MainActor final class WidgetStage {
    let model: AppModel
    let window: NSWindow
    let host: NSView
    let size: CGSize
    let room: WidgetRoom
    let widget: IslandWidget

    init(_ widget: IslandWidget, model: AppModel = AppModel()) async {
        self.model = model
        self.widget = widget
        let layout = IslandLayout(notch: CGSize(width: 185, height: 32), scale: .standard)
        let geometry = WidgetBoardGeometry(size: WidgetsSettingsPage.boardSize(layout), grid: .standard)
        size = geometry.laidSize(for: widget.frame)
        let board = WidgetBoardShape(grid: .standard, cornerRadius: ConcentricGeometry.boardCornerRadius(layout))
        room = IslandWidgetView.room(widget, size: size, board: board)
        let view = IslandWidgetView(widget: widget, size: size)
            .frame(width: size.width, height: size.height)
            .environment(\.widgetBoard, board)
            .environment(\.drawsWidgetSurface, false)
            .environment(model)
        let host = NSHostingView(rootView: view)
        self.host = host
        window = NSWindow(contentRect: CGRect(origin: CGPoint(x: -5000, y: -5000), size: size), styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        window.orderFrontRegardless()
        await settle(0.1)
    }

    /// Laid out, with time for what follows; the main thread is free meanwhile, other suites run on it too.
    func settle(_ seconds: TimeInterval = 0.03) async {
        host.layoutSubtreeIfNeeded()
        try? await Task.sleep(for: .seconds(seconds))
        host.layoutSubtreeIfNeeded()
    }

    func parts(hidden: Set<ElementID> = []) -> [PlacedPart] { WidgetPlacement.parts(of: widget, in: room.hiding(hidden)) }
    func frame(_ id: ElementID) -> CGRect { parts().first { $0.id == id }?.frame ?? .null }

    /// `point` in the widget's inside, from its top.
    func send(_ type: NSEvent.EventType, _ point: CGPoint) {
        let place = CGPoint(x: point.x + room.padding, y: size.height - point.y - room.padding)
        window.sendEvent(NSEvent.mouseEvent(with: type, location: place, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                                            windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!)
    }

    func click(_ point: CGPoint) async {
        send(.leftMouseDown, point)
        await settle(0.01)
        send(.leftMouseUp, point)
        await settle(0.03)
    }

    func drag(_ points: [CGPoint]) async {
        send(.leftMouseDown, points[0])
        for point in points.dropFirst() { send(.leftMouseDragged, point); await settle(0.01) }
        send(.leftMouseUp, points[points.count - 1])
        await settle(0.03)
    }

    func close() { window.orderOut(nil) }
}

/// A round part's middle, and just inside its edge at four corners.
@MainActor private func inside(_ frame: CGRect) -> [CGPoint] {
    let r = min(frame.width, frame.height) / 2 - 1.5
    return [CGPoint(x: frame.midX, y: frame.midY)] + stride(from: Double.pi / 4, to: 2 * .pi, by: .pi / 2).map { angle in
        CGPoint(x: frame.midX + CGFloat(cos(angle)) * r, y: frame.midY + CGFloat(sin(angle)) * r)
    }
}

extension Driven {
    /// The buttons, the line and the ring of the first kinds, pressed all round their shapes. Only what stays in
    /// the app is pressed: a control would really switch, a level really change.
    @Suite(.serialized) @MainActor struct WidgetPressTests {
        private typealias P = CoreKindsTests

        @Test(arguments: [(3, 1), (3, 2), (7, 3)]) func timerButtons(w: Int, h: Int) async {
            let stage = await WidgetStage(P.widget(.timer, w, h) { $0.insert(.addMinute) })
            defer { stage.close() }
            let timers = stage.model.timers
            let start = stage.frame(.timerActions)
            for point in inside(start) {
                timers.cancel(); await stage.settle()
                await stage.click(point)
                #expect(timers.countdown.isRunning, "start \(point) of \(start)")
            }
            // Cancel while it counts.
            let cancel = stage.frame(.timerCancel)
            for point in inside(cancel) {
                timers.start(duration: 300); await stage.settle(0.35)
                await stage.click(point)
                #expect(timers.countdown == .idle, "cancel \(point) of \(cancel)")
            }
            // Not there while none does (on a narrow one +1 is, in its place).
            timers.cancel(); await stage.settle(0.35)
            let draft = timers.draftDuration, add = stage.frame(.addMinute), isShared = add.intersects(cancel)
            await stage.click(CGPoint(x: cancel.midX, y: cancel.midY))
            #expect(timers.countdown == .idle && timers.draftDuration == draft + (isShared ? 60 : 0))
            if !add.isNull {
                for point in inside(add) {
                    let before = timers.draftDuration
                    await stage.click(point)
                    #expect(timers.draftDuration == before + 60, "+1 \(point) of \(add)")
                }
            }
            // Beside every button: nothing.
            timers.cancel(); await stage.settle()
            let clear = CGPoint(x: stage.frame(.readout).midX, y: stage.frame(.readout).midY)
            let now = timers.draftDuration
            await stage.click(clear)
            #expect(timers.countdown == .idle && timers.draftDuration == now)
        }

        @Test func timerDisabledAtZero() async {
            let stage = await WidgetStage(P.widget(.timer, 5, 2) { $0.insert(.timerSeconds) })
            defer { stage.close() }
            stage.model.timers.draftDuration = 0
            await stage.settle(0.1)
            let units = TimerDraftUnits(hours: false, seconds: true)
            #expect(!units.canStart(stage.model.timers.draftDuration))
            for point in inside(stage.frame(.timerActions)) { await stage.click(point) }
            #expect(stage.model.timers.countdown == .idle)
        }

        @Test(arguments: [(3, 1), (5, 1), (5, 2), (7, 3)]) func timerUnits(w: Int, h: Int) async {
            let stage = await WidgetStage(P.widget(.timer, w, h) { $0.insert(.timerHours); $0.insert(.timerSeconds) })
            defer { stage.close() }
            let timers = stage.model.timers
            timers.draftDuration = 3600 + 5 * 60 + 30
            await stage.settle(0.1)
            let readout = stage.frame(.readout)
            let part = stage.parts().first { $0.id == .readout }!
            let letters = WidgetText.fitted(part, text: "1:05:30").letters.offsetBy(dx: readout.minX, dy: readout.minY)
            var seen: [TimerUnit] = []
            for (share, unit) in [(0.05, TimerUnit.hours), (0.4, .minutes), (0.9, .seconds)] {
                await stage.click(CGPoint(x: letters.minX + letters.width * CGFloat(share), y: letters.midY))
                seen.append(timers.draftUnit)
                #expect(timers.draftUnit == unit, "\(w)x\(h) share \(share): \(timers.draftUnit)")
            }
            guard h > 1 else { return }
            // The marker under the ruler moves on to the next.
            let ruler = stage.frame(.ruler)
            timers.draftUnit = .hours; await stage.settle(0.1)
            await stage.click(CGPoint(x: ruler.midX, y: ruler.maxY - 5))
            #expect(timers.draftUnit == .minutes, "marker")
            await stage.click(CGPoint(x: ruler.midX + 16, y: ruler.maxY - 5))
            #expect(timers.draftUnit == .seconds, "marker's name")
            #expect(timers.countdown == .idle)
        }

        @Test(arguments: [(3, 1), (6, 2)]) func stopwatch(w: Int, h: Int) async {
            let stage = await WidgetStage(P.widget(.stopwatch, w, h) { $0.insert(.resetButton) })
            defer { stage.close() }
            let timers = stage.model.timers
            for point in inside(stage.frame(.stopwatchButton)) {
                let was = timers.stopwatch.isRunning
                await stage.click(point)
                #expect(timers.stopwatch.isRunning != was, "\(point) of \(stage.frame(.stopwatchButton))")
            }
            let start = stage.frame(.stopwatchButton)
            // A capsule's two ends.
            for x in [start.minX + 3, start.maxX - 3] {
                let was = timers.stopwatch.isRunning
                await stage.click(CGPoint(x: x, y: start.midY))
                #expect(timers.stopwatch.isRunning != was, "end \(x) of \(start)")
            }
            for point in inside(stage.frame(.resetButton)) {
                timers.startStopwatch(); await stage.settle(0.35)
                await stage.click(point)
                #expect(!timers.isStopwatchActive, "reset \(point)")
            }
        }

        @Test(arguments: [(3, 1), (7, 1), (3, 2), (5, 2), (7, 3), (12, 3)]) func nowPlaying(w: Int, h: Int) async {
            let model = AppModel()
            model.media.injectDemo(NowPlayingItem(title: "A Song", artist: "Artist", album: "Album", duration: 210), playing: true)
            let stage = await WidgetStage(P.widget(.nowPlaying, w, h) { $0.insert(.seekButtons) }, model: model)
            defer { stage.close() }
            func position() -> Double { model.media.clock?.position(at: .now) ?? -1 }
            for point in inside(stage.frame(.playbackButtons)) {
                let was = model.media.isPlaying
                await stage.click(point)
                #expect(model.media.isPlaying != was, "play \(point) of \(stage.frame(.playbackButtons))")
            }
            for id in [ElementID.seekBackButton, .seekForwardButton] where !stage.frame(id).isNull {
                for point in inside(stage.frame(id)) {
                    model.media.send(.seek(100)); await stage.settle()
                    await stage.click(point)
                    #expect(abs(position() - 100) > 5, "\(id.rawValue) \(point) of \(stage.frame(id)): \(position())")
                }
            }
            let line = stage.frame(.progress)
            if !line.isNull {
                model.media.send(.pause)
                model.media.send(.seek(10)); await stage.settle(0.1)
                // Along the line, which stands above the times.
                await stage.drag([0.2, 0.4, 0.6].map { CGPoint(x: line.minX + line.width * $0, y: line.minY + 9) })
                #expect(abs(position() - 126) < 8, "seek: \(position())")
                #expect(!model.island.isInteracting)
            }
        }

        /// Clicked where the song was when it was last sought (or began), long after it played on from there.
        @Test func nowPlayingLineAtTheLastPlaceSought() async {
            let model = AppModel()
            model.media.injectDemo(NowPlayingItem(title: "A Song", artist: "Artist", album: "Album", duration: 20), playing: true)
            let stage = await WidgetStage(P.widget(.nowPlaying, 7, 3), model: model)
            defer { stage.close() }
            let line = stage.frame(.progress)
            model.media.send(.seek(4))
            await stage.settle(1.5)
            await stage.click(CGPoint(x: line.minX + line.width * 0.2, y: line.minY + 9))
            let position = model.media.clock?.position(at: .now) ?? -1
            #expect(abs(position - 4) < 0.6, "\(position)")
        }

        @Test func levelRing() async {
            var value = 0.5
            let view = LevelRing(value: 0.5, diameter: 76) { value = $0 }.frame(width: 76, height: 76).environment(AppModel())
            let host = NSHostingView(rootView: view)
            let window = NSWindow(contentRect: CGRect(x: -5000, y: -5000, width: 76, height: 76), styleMask: .borderless, backing: .buffered, defer: false)
            window.contentView = host
            window.orderFrontRegardless()
            try? await Task.sleep(for: .seconds(0.05))
            for (type, y) in [(NSEvent.EventType.leftMouseDown, 5.0), (.leftMouseDragged, 20), (.leftMouseDragged, 40), (.leftMouseUp, 40)] {
                window.sendEvent(NSEvent.mouseEvent(with: type, location: CGPoint(x: 5, y: y), modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                                                    windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!)
                try? await Task.sleep(for: .seconds(0.01))
            }
            window.orderOut(nil)
            #expect(value > 0.6, "\(value)")
        }
    }
}
