import AppKit

/// The app's icon in the menu bar, with `MenuBarMenu` under it. Shown while the preference says so;
/// dragged out of the menu bar (⌘-drag), the preference goes off with it.
///
/// An AppKit status item, not SwiftUI's `MenuBarExtra`: that one updates the whole app whenever its
/// button's appearance is set, and macOS sets it, twice, for the copies on the other Spaces each time
/// the app comes forward or goes back. Nothing about the icon had changed, and it was ~30 ms on the
/// main thread in the middle of every opening and closing of Siri and of Settings (measured); this one
/// takes none.
final class MenuBarItem {
    private let model: AppModel
    private var item: NSStatusItem?
    private var menu: MenuBarMenu?
    private var removal: NSKeyValueObservation?

    init(model: AppModel) {
        self.model = model
        follow()
    }

    private func follow() {
        let isShown = withObservationTracking { model.preferences.showMenuBarIcon } onChange: { [weak self] in
            Task { @MainActor in self?.follow() }
        }
        guard isShown != (item != nil) else { return }
        if isShown { show() } else { hide() }
    }

    private func show() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.behavior = .removalAllowed
        item.isVisible = true
        item.button?.image = NSImage(systemSymbolName: Self.symbol, accessibilityDescription: "NotchIsland")
        item.button?.setAccessibilityTitle("NotchIsland")
        let menu = MenuBarMenu(model: model)
        item.menu = menu.menu
        self.menu = menu
        self.item = item
        removal = item.observe(\.isVisible) { [weak self] _, _ in
            MainActor.assumeIsolated {
                guard let self, self.item?.isVisible == false else { return }
                self.model.preferences.showMenuBarIcon = false
            }
        }
    }

    private func hide() {
        removal = nil
        if let item { NSStatusBar.system.removeStatusItem(item) }
        (item, menu) = (nil, nil)
    }

    /// A pill hugging the top edge — the island itself. Resolved once with a fallback because SF
    /// Symbol availability follows the OS, not the SDK the app was built with.
    private static let symbol: String = {
        let preferred = "capsule.tophalf.filled"
        let fallback = "rectangle.topthird.inset.filled"
        return NSImage(systemSymbolName: preferred, accessibilityDescription: nil) != nil ? preferred : fallback
    }()
}
