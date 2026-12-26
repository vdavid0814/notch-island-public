import AppKit
import SwiftUI
import Testing
@testable import NotchIslandKit

/// The first page's live pictures (`WidgetPictureView`) as the island opens and closes round them.
@MainActor @Suite(.serialized) struct WhatsNewPicturesTests {
    /// A tile has no room for a moment as the page comes and goes. Drawn at no size at all, the gallery's scroll view was
    /// asked for its size in pixels and AppKit ended the app (0.9.5, Dec 24 2026).
    @Test(arguments: [CGSize(width: 260, height: 0), CGSize(width: 0, height: 180), .zero])
    func liveThroughATileWithNoRoom(_ none: CGSize) async throws {
        let pictures: [ReleaseNotes.Highlight.WidgetPicture] = [.gallery, .textSize, .sizes, .layouts, .labels, .titles, .kept]
        let model = AppModel(), whole = CGSize(width: 260, height: 180)
        for start in [whole, none] {
            let window = NSWindow(contentRect: CGRect(x: -5000, y: -5000, width: 800, height: 800), styleMask: .borderless, backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            let room = Room(size: start)
            let host = NSHostingView(rootView: Tiles(room: room, pictures: pictures).environment(model))
            window.contentView = host
            window.alphaValue = 0
            window.orderFrontRegardless()
            for size in [whole, none, whole, none, whole] {
                room.size = size
                host.layoutSubtreeIfNeeded()
                try await Task.sleep(for: .milliseconds(150))
            }
            window.close()
        }
    }

    @Observable final class Room {
        var size: CGSize
        init(size: CGSize) { self.size = size }
    }

    private struct Tiles: View {
        let room: Room
        let pictures: [ReleaseNotes.Highlight.WidgetPicture]

        var body: some View {
            ZStack {
                ForEach(Array(pictures.enumerated()), id: \.offset) { _, picture in
                    WidgetPictureView(picture: picture).frame(width: room.size.width, height: room.size.height)
                }
                ForEach(Array(ReleaseNotes.Highlight.ActivityPicture.allCases.enumerated()), id: \.offset) { _, picture in
                    ActivityPictureView(picture: picture).frame(width: room.size.width, height: room.size.height)
                }
            }
        }
    }
}
