import AppKit
import SwiftUI
import Testing
@testable import NotchIslandKit

/// A widget on a board that has no room for a moment.
@MainActor @Suite(.serialized) struct ZoomedWidgetTests {
    /// Scaled to nothing, the Timer's ruler (a scroll view) was asked for its size in pixels and AppKit ended the app, as over
    /// What's New's pictures (`WhatsNewPicturesTests`).
    @Test func theTimerLivesThroughABoardWithNoRoom() async throws {
        let model = AppModel(), room = Room()
        let widget = IslandWidget(kind: .timer, frame: GridRect(column: 0, row: 0, width: 5, height: 2), options: IslandWidgetKind.timer.defaultOptions)
        let window = NSWindow(contentRect: CGRect(x: -5000, y: -5000, width: 400, height: 200), styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let host = NSHostingView(rootView: Stage(room: room, widget: widget).environment(model))
        window.contentView = host
        window.alphaValue = 0
        window.orderFrontRegardless()
        let whole = CGSize(width: 180, height: 70)
        for size in [whole, .zero, whole, CGSize(width: 180, height: 0), whole, CGSize(width: -8, height: 40), whole] {
            room.size = size
            host.layoutSubtreeIfNeeded()
            try await Task.sleep(for: .milliseconds(150))
        }
        window.close()
    }

    @Observable final class Room { var size = CGSize(width: 180, height: 70) }

    private struct Stage: View {
        let room: Room
        let widget: IslandWidget

        var body: some View { ZoomedWidgetView(widget: widget, size: room.size) }
    }
}
