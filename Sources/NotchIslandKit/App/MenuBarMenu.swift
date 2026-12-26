import AppKit

/// The menu under the menu bar's icon (`MenuBarItem`). Its items are made as it opens and let go once it has closed, and
/// follow the app while it is open: kept as a SwiftUI menu from launch on, it held 2–3 MB for something seldom opened
/// (measured, Dec 26 2026).
final class MenuBarMenu: NSObject, NSMenuDelegate {
    let menu = NSMenu()
    private let model: AppModel
    private var isOpen = false

    /// Minutes offered under Start Timer.
    nonisolated static let timerPresets = [1, 5, 10, 15, 25, 45]

    init(model: AppModel) {
        self.model = model
        super.init()
        menu.autoenablesItems = false
        menu.delegate = self
    }

    // MARK: Opening and closing

    func menuNeedsUpdate(_ menu: NSMenu) {
        if !isOpen { follow() }
    }

    func menuWillOpen(_ menu: NSMenu) { isOpen = true }

    func menuDidClose(_ menu: NSMenu) {
        isOpen = false
        // The item chosen acts after this.
        DispatchQueue.main.async { [weak self] in
            if let self, !self.isOpen { self.menu.removeAllItems() }
        }
    }

    /// The items for what the app is doing now, and again when that changes while the menu is open.
    private func follow() {
        let new = withObservationTracking { contents() } onChange: { [weak self] in
            Task { @MainActor in
                if let self, self.isOpen { self.follow() }
            }
        }
        show(new)
    }

    /// Only what is another now is put in place of what was there: the item under the pointer stays chosen.
    private func show(_ new: [NSMenuItem]) {
        for (index, item) in new.enumerated() {
            if index < menu.numberOfItems {
                if Self.isSame(menu.items[index], item) { continue }
                menu.removeItem(at: index)
            }
            menu.insertItem(item, at: index)
        }
        while menu.numberOfItems > new.count { menu.removeItem(at: menu.numberOfItems - 1) }
    }

    private static func isSame(_ a: NSMenuItem, _ b: NSMenuItem) -> Bool {
        a.isSeparatorItem == b.isSeparatorItem && a.title == b.title && a.state == b.state && a.identifier == b.identifier
            && a.submenu?.items.map(\.title) == b.submenu?.items.map(\.title)
    }

    // MARK: What stands in it

    private func contents() -> [NSMenuItem] {
        var items = [
            item(String(localized: "Open Island"), "capsule.tophalf.filled") { $0.perform(.open(nil)) },
        ]
        // A checkmark item; the pin is otherwise only reachable inside the island. (Through the island's controller, which
        // owns the pin policy.)
        let pin = item(String(localized: "Keep Island Open"), "pin") { $0.perform(.togglePin) }
        pin.state = model.island.isPinned ? .on : .off
        items += [pin, .separator()]

        items.append(submenu(String(localized: "Start Timer"), "timer", Self.timerPresets.map { minutes in
            item(Self.timerTitle(minutes: minutes)) { $0.perform(.startTimer(minutes: Double(minutes))) }
        }))
        if model.timers.isCountdownActive {
            items.append(item(String(localized: "Cancel Timer"), "xmark.circle") { $0.perform(.cancelTimer) })
        }
        items.append(item(String(localized: "Stopwatch"), "stopwatch") { $0.perform(.startStopwatch) })

        // Only with something to control: transport items for an empty player would do nothing.
        if model.preferences.showNowPlaying, model.media.item != nil {
            let isPlaying = model.media.isPlaying
            items.append(submenu(String(localized: "Now Playing"), "music.note", [
                item(isPlaying ? String(localized: "Pause") : String(localized: "Play"), isPlaying ? "pause.fill" : "play.fill") {
                    $0.perform(.media(.togglePlayPause))
                },
                item(String(localized: "Next"), "forward.fill") { $0.perform(.media(.next)) },
                item(String(localized: "Previous"), "backward.fill") { $0.perform(.media(.previous)) },
            ]))
        }

        if model.canAnchorWindows {
            items.append(.separator())
            items.append(model.isWindowAnchored
                ? item(String(localized: "Release Window"), "rectangle.topthird.inset.filled") { $0.perform(.releaseAnchoredWindow) }
                : item(String(localized: "Anchor Front Window"), "rectangle.topthird.inset.filled") { $0.perform(.anchorFrontWindow) })
        }

        items += [
            .separator(),
            item(String(localized: "Customize Island"), "square.grid.3x2") { $0.perform(.customize) },
            item(String(localized: "Settings…"), "gearshape", key: ",") { $0.perform(.showSettings) },
            .separator(),
            item(String(localized: "Quit NotchIsland"), key: "q") { _ in NSApp.terminate(nil) },
        ]
        return items
    }

    private func item(_ title: String, _ symbol: String? = nil, key: String = "", _ act: @escaping @MainActor (AppModel) -> Void) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: #selector(MenuBarAction.choose), keyEquivalent: key)
        let action = MenuBarAction { [model] in act(model) }
        // (`target` alone does not keep it.)
        item.target = action
        item.representedObject = action
        item.image = symbol.flatMap { NSImage(systemSymbolName: $0, accessibilityDescription: nil) }
        return item
    }

    private func submenu(_ title: String, _ symbol: String, _ items: [NSMenuItem]) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: ""), menu = NSMenu(title: title)
        item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
        menu.autoenablesItems = false
        menu.items = items
        item.submenu = menu
        return item
    }

    /// "1 minute", "5 minutes" — Foundation's unit formatter handles plural rules for every locale.
    nonisolated static func timerTitle(minutes: Int, locale: Locale = .autoupdatingCurrent) -> String {
        Duration.seconds(minutes * 60).formatted(
            Duration.UnitsFormatStyle(allowedUnits: [.minutes], width: .wide).locale(locale)
        )
    }
}

/// What one item does; the item keeps it.
private final class MenuBarAction: NSObject {
    private let act: @MainActor () -> Void
    init(_ act: @escaping @MainActor () -> Void) { self.act = act }
    @objc func choose() { act() }
}
