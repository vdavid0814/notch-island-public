import CoreGraphics
import Foundation
import Testing
@testable import NotchIslandKit

@MainActor @Suite struct ShelfPreviewTests {
    @Test func onlyAPlainEscIsTaken() {
        var pressed: Int64?
        #expect(ShelfKeyTap.swallows(keyCode: 53, isDown: true, flags: [], pressed: &pressed) == .escape)
        // Its repeats and key-up go with it.
        #expect(ShelfKeyTap.swallows(keyCode: 53, isDown: true, flags: [], pressed: &pressed) == .escape)
        #expect(ShelfKeyTap.swallows(keyCode: 53, isDown: false, flags: [], pressed: &pressed) == .escape)
        #expect(pressed == nil)
        // ⌘Esc is someone else's; Space (it opened the preview until Dec 14) and other keys never.
        #expect(ShelfKeyTap.swallows(keyCode: 53, isDown: true, flags: .maskCommand, pressed: &pressed) == nil)
        #expect(ShelfKeyTap.swallows(keyCode: 49, isDown: true, flags: [], pressed: &pressed) == nil)
        #expect(ShelfKeyTap.swallows(keyCode: 0, isDown: true, flags: [], pressed: &pressed) == nil)
        // A key-up whose key-down was not taken passes.
        #expect(ShelfKeyTap.swallows(keyCode: 53, isDown: false, flags: [], pressed: &pressed) == nil)
    }

    @Test func thePreviewMakesOnlyTheShelfTaller() {
        var layout = IslandLayout(notch: CGSize(width: 156, height: 28), scale: .standard,
                                  screen: CGSize(width: 1512, height: 982))
        let shelf = layout.size(for: .expanded(.shelf))
        let home = layout.size(for: .expanded(.home))
        layout.shelfPreview = true
        let open = layout.size(for: .expanded(.shelf))
        #expect(open.width == shelf.width)
        #expect(open.height == shelf.height + IslandLayout.shelfPreviewGap + layout.shelfPreviewHeight)
        #expect(layout.shelfPreviewHeight > 100)
        #expect(open.height <= layout.maximumExpandedSize.height)
        #expect(layout.size(for: .expanded(.home)) == home)
    }
}

@MainActor @Suite struct PageSwipeSpringTests {
    @Test func theBounceSliderScalesTheTurnsOvershootUpToTheFirstOne() {
        let top = PageSlide.Swipe.spring(level: 1)
        #expect(abs(top.damping - 24) < 0.01)
        #expect(PageSlide.Swipe.spring(level: 0).damping >= 2 * 300.0.squareRoot() - 0.01)
        let half = PageSlide.Swipe.spring(level: 0.5)
        let zeta = Double(half.damping) / (2 * 300.0.squareRoot())
        #expect(abs(Motion.overshoot(bounce: 1 - zeta) - PageSlide.Swipe.maxOvershoot / 2) < 0.001)
    }
}
