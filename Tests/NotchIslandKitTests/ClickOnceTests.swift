import AppKit
import SwiftUI
import Testing
@testable import NotchIslandKit

extension Driven {
    /// One click has its one effect: places where it was lost, came late, or was taken back.
    @Suite(.serialized) @MainActor struct ClickOnceTests {
        /// A view in a window of its own, off the screen, clicked as the pointer does.
        @MainActor final class Stage {
            let window: NSWindow

            init(_ view: some View, size: CGSize) async {
                window = NSWindow(contentRect: CGRect(origin: CGPoint(x: -5000, y: -5000), size: size), styleMask: .borderless, backing: .buffered, defer: false)
                window.isReleasedWhenClosed = false
                window.contentView = NSHostingView(rootView: view.frame(width: size.width, height: size.height))
                window.orderFrontRegardless()
                await settle(0.1)
            }

            func settle(_ seconds: TimeInterval) async {
                window.contentView?.layoutSubtreeIfNeeded()
                try? await Task.sleep(for: .seconds(seconds))
            }

            /// `point` from the window's top; `count`: 2 for the second click of a double one.
            func click(_ point: CGPoint, count: Int = 1) async {
                for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
                    window.sendEvent(NSEvent.mouseEvent(with: type, location: CGPoint(x: point.x, y: window.frame.height - point.y), modifierFlags: [],
                                                        timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil,
                                                        eventNumber: 0, clickCount: count, pressure: 1)!)
                    await settle(0.02)
                }
            }

            func close() { window.orderOut(nil) }
        }

        final class Count {
            var clicks = 0
        }

        /// A click on Now Playing's cover is the cover's: its layer takes none itself, and it fell through. (The real
        /// one would open the player: what is asked is only whose the click is.)
        @Test func theCoverTakesTheClick() async {
            let model = AppModel()
            defer { model.media.injectDemo(nil, playing: false) }
            let count = Count()
            // A song by no app this Mac has: a click opens nothing.
            model.media.injectDemo(NowPlayingItem(title: "A Song", artist: "Artist", album: "Album", duration: 210,
                                                  artworkData: SampleSong.cover.tiffRepresentation, bundleIdentifier: "nobody.no-such-player"), playing: false)
            await Task.yield()
            let stage = await Stage(NowPlayingArtwork(size: CGSize(width: 60, height: 60), radius: 8).environment(model)
                .background { Color.black.contentShape(.rect).onTapGesture { count.clicks += 1 } }, size: CGSize(width: 60, height: 60))
            defer { stage.close() }
            for _ in 0..<100 where model.media.artwork == nil { await stage.settle(0.02) }
            #expect(model.media.artwork != nil)
            await stage.settle(0.1)
            for point in [CGPoint(x: 30, y: 30), CGPoint(x: 8, y: 30), CGPoint(x: 52, y: 52)] {
                await stage.click(point)
                #expect(count.clicks == 0, "through at \(point)")
            }
        }

        /// A file on the shelf shows its preview at the click, not after the time a second one might come in.
        @Test func aShelfFileAnswersAtOnce() async throws {
            let file = FileManager.default.temporaryDirectory.appending(path: "click-once-\(UUID().uuidString).txt")
            try Data("x".utf8).write(to: file)
            defer { try? FileManager.default.removeItem(at: file) }
            let model = AppModel()
            let before = Set(model.shelf.items.map(\.id))
            defer { model.shelf.forget(Set(model.shelf.items.map(\.id)).subtracting(before)) }
            model.shelf.add([file])
            let item = try #require(model.shelf.items.first)
            let stage = await Stage(ShelfPage(scale: 1, thumbnails: ThumbnailCache()).environment(model), size: CGSize(width: 520, height: 180))
            defer { stage.close() }
            await stage.settle(0.6)
            await stage.click(CGPoint(x: 30, y: 40))
            await stage.settle(0.05)
            #expect(model.shelf.preview == item.id)
            model.shelf.preview = nil
        }

        /// A click on an info symbol shows its text, and one more keeps it: the pointer resting there had opened it
        /// already, and the click took it away.
        @Test func aHintClickedStaysShown() async {
            let stage = await Stage(InfoHint("What it does"), size: CGSize(width: 60, height: 60))
            defer { stage.close() }
            func isShown() -> Bool { stage.window.childWindows?.contains(where: \.isVisible) ?? false }
            // (As it comes on screen it looks once whether the pointer is on it.)
            await stage.settle(0.4)
            await stage.click(CGPoint(x: 30, y: 30))
            await stage.settle(0.5)
            #expect(isShown())
            await stage.click(CGPoint(x: 30, y: 30))
            await stage.settle(0.5)
            #expect(isShown())
        }
    }
}
