import AppKit
import SwiftUI
import Testing
@testable import NotchIslandKit

@MainActor private final class ClickFlag { var count = 0 }

/// A restyled button takes a click anywhere on its shape, not only on its symbol (a shape larger than
/// the symbol's room lost the clicks beside the symbol).
@MainActor @Suite(.serialized) struct ButtonHitTests {
    func click(material: ButtonLook.Material, at offset: CGPoint) -> Int {
        var look = ButtonLook()
        look.material = material
        let frame = CGRect(x: 0, y: 0, width: 27, height: 27)
        let part = PlacedPart(id: .playbackButtons, slot: .button(.playbackButtons, frame), frame: frame, look: look)
        return clicks(CGSize(width: 120, height: 120), at: CGPoint(x: 60 + offset.x, y: 60 - offset.y)) { flag in
            WidgetButton(part: part, symbol: "play.fill", title: "Play") { flag.count += 1 }
        }
    }

    /// How often a click at `point`, from the top-leading corner of a window as large as `size`, was taken.
    private func clicks(_ size: CGSize, at point: CGPoint, on view: (ClickFlag) -> some View) -> Int {
        let flag = ClickFlag()
        let host = NSHostingView(rootView: view(flag).frame(width: size.width, height: size.height).environment(AppModel()))
        let window = NSWindow(contentRect: CGRect(origin: CGPoint(x: 200, y: 200), size: size), styleMask: .borderless,
                              backing: .buffered, defer: false)
        window.contentView = host
        window.orderFrontRegardless()
        host.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            let event = NSEvent.mouseEvent(with: type, location: CGPoint(x: point.x, y: size.height - point.y), modifierFlags: [],
                                           timestamp: ProcessInfo.processInfo.systemUptime,
                                           windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!
            window.sendEvent(event)
            RunLoop.main.run(until: Date().addingTimeInterval(0.01))
        }
        RunLoop.main.run(until: Date().addingTimeInterval(0.02))
        window.orderOut(nil)
        return flag.count
    }

    @Test(arguments: [ButtonLook.Material.solid, .glass])
    func aClickAnywhereOnTheShapeTakes(material: ButtonLook.Material) {
        // A symbol on a 27-pt circle: its middle, the shape beside the symbol, and past the shape.
        #expect(click(material: material, at: .zero) == 1)
        #expect(click(material: material, at: CGPoint(x: 11, y: 0)) == 1)
        #expect(click(material: material, at: CGPoint(x: 0, y: -11)) == 1)
        #expect(click(material: material, at: CGPoint(x: 18, y: 0)) == 0)
    }

    /// A graph's time is hit all over its glass and some points round it, with and without the glass; the names never.
    @Test(arguments: [ChartLook.Time.glass, .plain]) func aGraphsTimeIsEasyToHit(time: ChartLook.Time) throws {
        let size = CGSize(width: 260, height: 100)
        var look = ChartLook()
        look.time = time
        let lines = [GraphNames.Line(name: "CPU", tint: LoadGraph.cpuTint), GraphNames.Line(name: "RAM", tint: LoadGraph.memoryTint)]
        let captions = GraphCaptions(.statsGraphText, size: size, style: nil, look: look, window: 600, names: .lines(lines))
        let row = try #require(captions.rows?.key), width = GraphCaptions.width(ofTime: try #require(captions.time), captions.type, look)
        let widget = IslandWidget(kind: .systemStats, frame: GridRect(column: 0, row: 0, width: 6, height: 3), options: [.cpuLoad, .statsGraph])
        func click(_ x: CGFloat, _ y: CGFloat) -> Int {
            clicks(size, at: CGPoint(x: x, y: y)) { flag in
                HistoryGraph(widget: widget, picture: false, size: size) { _ in
                    GraphKey(captions: captions, size: size) { flag.count += 1 }
                        .frame(width: size.width, height: size.height, alignment: .topLeading)
                }
            }
        }
        let middle = (row.lowerBound + row.upperBound) / 2
        #expect(click(width / 2, middle) == 1)
        #expect(click(1, row.upperBound - 1) == 1)
        #expect(click(width + 4, middle) == 1)
        #expect(click(width / 2, row.lowerBound - 4) == 1)
        #expect(click(width / 2, row.lowerBound - 12) == 0)
        #expect(click(size.width - 10, middle) == 0)
    }
}
