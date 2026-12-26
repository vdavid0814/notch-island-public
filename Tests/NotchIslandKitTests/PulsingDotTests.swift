import AppKit
import Testing
@testable import NotchIslandKit

/// The live row's dot: off while its panel is hidden, and back where it would have been.
@MainActor struct PulsingDotTests {
    @Test func aHiddenPanelsDotIsStillOnlyAfterTheClose() async throws {
        let view = PulsingDotView()
        view.hide(false) {}
        #expect(!view.isQuiet)
        var changes = 0
        view.hide(true) { changes += 1 }
        // Still seen while the panel closes.
        #expect(!view.isQuiet && changes == 0)
        // (The whole suite keeps the main thread for long.)
        let end = ContinuousClock.now + .seconds(90)
        while changes == 0, ContinuousClock.now < end { try await Task.sleep(for: .milliseconds(50)) }
        #expect(view.isQuiet && changes == 1)
        // Shown again: at once.
        view.hide(false) { changes += 1 }
        #expect(!view.isQuiet && changes == 1)
    }

    @Test func openedAgainBeforeItWasGoneItGoesOn() async throws {
        let view = PulsingDotView()
        view.hide(false) {}
        view.hide(true) { Issue.record("went off though shown") }
        view.hide(false) {}
        try await Task.sleep(for: .seconds(FloatingDot.restBefore + 0.3))
        #expect(!view.isQuiet)
    }

    @Test func madeInAHiddenPanelItNeverStarts() {
        let view = PulsingDotView()
        view.hide(true) {}
        #expect(view.isQuiet)
    }

    @Test func aViewWithoutAWindowStaysTheIslandsOwn() {
        let view = PulsingDotView()
        FloatingDot.shared.look(at: view)
        FloatingDot.shared.islandMoves()
        #expect(!FloatingDot.shared.isAway(view) && !view.dot.isHidden)
        FloatingDot.shared.leave(view)
    }
}
