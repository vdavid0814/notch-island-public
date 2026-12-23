import CoreGraphics
import Foundation
import Testing
@testable import NotchIslandKit

@Suite struct ImageLookTests {
    private func widget(_ look: ImageLook) -> IslandWidget {
        var widget = IslandWidget(kind: .nowPlaying, frame: GridRect(column: 0, row: 0, width: 7, height: 3),
                                  options: IslandWidgetKind.nowPlaying.defaultOptions)
        widget.setImageLook(look, of: .artwork)
        return widget
    }

    /// A look is stored with the widget and read back; the widget's own one, or one on a part that is not
    /// a picture, is not stored at all.
    @Test func aLookIsStoredAndReadBack() throws {
        var stored = widget(ImageLook(keepsShape: true, fit: .fill))
        stored.imageLooks[.trackInfo] = ImageLook(fit: .edges)
        let data = try JSONEncoder().encode(stored)
        let read = try JSONDecoder().decode(IslandWidget.self, from: data)
        #expect(read.imageLook(of: .artwork) == ImageLook(keepsShape: true, fit: .fill))
        #expect(read.imageLooks[.trackInfo] == nil)
        let plain = try JSONDecoder().decode(IslandWidget.self, from: JSONEncoder().encode(widget(IslandWidgetKind.nowPlaying.spec.standardImage(of: .artwork))))
        #expect(plain.imageLooks.isEmpty)
    }

    @MainActor private func cover(_ widget: IslandWidget) -> CGRect? { WidgetPlacementTests.frames(widget)[.artwork] }

    /// To Edges: as tall as the widget, from its leading edge; Fill: as wide as the widget, centred on it.
    @MainActor @Test func theCoverGrowsToTheEdgesOrOverTheWidget() throws {
        let room = WidgetLayoutTests.room(widget(.plain)), whole = room.outer
        let edges = try #require(cover(widget(ImageLook(fit: .edges))))
        #expect(edges == CGRect(x: -room.padding, y: -room.padding, width: whole.height, height: whole.height))
        let fill = try #require(cover(widget(ImageLook(fit: .fill))))
        #expect(fill.width == whole.width && fill.height == whole.width)
        #expect(fill.minX == -room.padding && abs(fill.midY - room.height / 2) < 0.01)
        #expect(cover(widget(ImageLook(keepsShape: true, fit: .own))) == WidgetLayouts.layout(widget(.plain), room)[.artwork]?.frame)
    }

    /// Moved or resized by hand, a grown cover stays as it was drawn, at its own size from then on.
    @MainActor @Test func aGrownCoverMovedByHandKeepsWhereItWasDrawn() throws {
        var stored = widget(ImageLook(keepsShape: true, fit: .edges))
        let drawn = try #require(cover(stored)), moved = drawn.offsetBy(dx: 12, dy: 0)
        WidgetPlacement.set(.artwork, to: moved, in: &stored, room: WidgetLayoutTests.room(stored))
        #expect(stored.imageLook(of: .artwork) == ImageLook(keepsShape: true, fit: .own))
        let now = try #require(cover(stored))
        #expect(abs(now.minX - moved.minX) < 0.1 && abs(now.width - moved.width) < 0.1 && abs(now.height - moved.height) < 0.1)
    }

    /// Keeping its shape, a part resized by a side grows on the other axis too, about its middle.
    @Test func aSideKeepsTheShapeAboutItsMiddle() {
        var resize = ElementResize(id: .artwork, horizontal: 1, vertical: 0, start: CGRect(x: 10, y: 10, width: 40, height: 40),
                                   others: [], bounds: CGSize(width: 400, height: 200), release: 0)
        resize.move(by: CGSize(width: 20, height: 0), keepsRatio: true)
        #expect(resize.frame == CGRect(x: 10, y: 0, width: 60, height: 60))
        var free = ElementResize(id: .artwork, horizontal: 1, vertical: 0, start: CGRect(x: 10, y: 10, width: 40, height: 40),
                                 others: [], bounds: CGSize(width: 400, height: 200), release: 0)
        free.move(by: CGSize(width: 20, height: 0))
        #expect(free.frame == CGRect(x: 10, y: 10, width: 60, height: 40))
    }
}
