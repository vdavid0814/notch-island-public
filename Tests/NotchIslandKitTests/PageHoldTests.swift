import AppKit
import SwiftUI
import Testing
@testable import NotchIslandKit

/// A Settings page stands still under an open popover of a button on it (`PageHold`), and only then.
@MainActor @Suite struct PageHoldTests {
    private static func window() -> NSWindow {
        let window = NSWindow(contentRect: CGRect(x: -10_000, y: -10_000, width: 100, height: 100), styleMask: .borderless,
                              backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        return window
    }

    @Test func onlyAnOpenPopoverOfThatWindowHoldsIt() {
        let page = Self.window(), other = Self.window(), popover = Self.window()
        defer { [popover, page, other].forEach { $0.orderOut(nil) } }
        let host = NSHostingView(rootView: Text("New Page").holdsPage())
        host.frame = CGRect(x: 0, y: 0, width: 100, height: 100)
        popover.contentView = host
        host.layoutSubtreeIfNeeded()
        #expect(!PageHold.holds(page))
        page.orderFrontRegardless()
        page.addChildWindow(popover, ordered: .above)
        #expect(PageHold.holds(page) && !PageHold.holds(other))
        // Closed, whatever became of its content: the page scrolls again.
        page.removeChildWindow(popover)
        popover.orderOut(nil)
        #expect(!PageHold.holds(page))
    }

    /// Any other window over the page (a help popover, a menu) does not stop it.
    @Test func oneWithoutTheMarkDoesNot() {
        let page = Self.window(), popover = Self.window()
        defer { [popover, page].forEach { $0.orderOut(nil) } }
        popover.contentView = NSHostingView(rootView: Text("Help"))
        page.orderFrontRegardless()
        page.addChildWindow(popover, ordered: .above)
        #expect(!PageHold.holds(page))
    }
}
