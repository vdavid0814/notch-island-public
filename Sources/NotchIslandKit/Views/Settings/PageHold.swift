import AppKit
import SwiftUI

/// In a popover that hangs from a button on a Settings page: the page does not scroll while it is open, as
/// nothing does under an open menu.
///
/// A scroll (or the last of one, still running as the button was clicked) took the button away from under its
/// popover: AppKit follows it only once the scroll is handed over (`ScrollCoalescer`), and not off the page's edge.
/// The new page's popover was left standing over the gallery, nothing to do with what was under it (Dec 23 2026).
///
/// Asked of the windows themselves at each scroll, not counted as popovers come and go: a count missed once
/// would have stopped the page for good.
final class PageHold: NSView {
    private static let views = NSHashTable<PageHold>.weakObjects()

    /// A popover of `window`'s that holds its page is open.
    static func holds(_ window: NSWindow) -> Bool {
        views.allObjects.contains { view in
            guard let popover = view.window, popover.isVisible else { return false }
            return popover.parent === window
        }
    }

    override init(frame: NSRect) {
        super.init(frame: frame)
        Self.views.add(self)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

private struct PageHoldMark: NSViewRepresentable {
    func makeNSView(context: Context) -> PageHold { PageHold(frame: .zero) }
    func updateNSView(_ view: PageHold, context: Context) {}
}

extension View {
    /// The page under this popover stands still while it is open (`PageHold`).
    func holdsPage() -> some View { background { PageHoldMark() } }
}
