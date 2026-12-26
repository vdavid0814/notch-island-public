import AppKit
import Testing
@testable import NotchIslandKit

/// The menu bar's menu: made as it opens, following the app while open, let go once closed.
@MainActor struct MenuBarMenuTests {
    private func wait(_ until: () -> Bool) async throws {
        let end = ContinuousClock.now + .seconds(5)
        while !until(), ContinuousClock.now < end { try await Task.sleep(for: .milliseconds(20)) }
    }

    @Test func itsItemsAreThereOnlyWhileOpenAndFollowTheApp() async throws {
        let model = AppModel()
        let owner = MenuBarMenu(model: model), menu = owner.menu
        #expect(menu.numberOfItems == 0)
        owner.menuNeedsUpdate(menu)
        owner.menuWillOpen(menu)
        let titles = menu.items.map(\.title)
        for title in ["Open Island", "Keep Island Open", "Start Timer", "Stopwatch", "Settings…", "Quit NotchIsland"] {
            #expect(titles.contains(String(localized: String.LocalizationValue(title))), "\(title)")
        }
        #expect(menu.items.first { $0.title == "Start Timer" }?.submenu?.numberOfItems == MenuBarMenu.timerPresets.count)
        #expect(menu.items.allSatisfy { $0.isSeparatorItem || $0.submenu != nil || ($0.target != nil && $0.isEnabled) })

        // A timer started while it is open: Cancel Timer comes in, and the others stay the same items.
        let first = menu.items.first
        let preset = try #require(menu.items.first { $0.submenu != nil }?.submenu?.items.last)
        _ = preset.target?.perform(preset.action, with: preset)
        // (Not started, the app keeps what it is told for later.)
        #expect(model.pendingCommands == [.startTimer(minutes: 45)])
        model.timers.start(minutes: 45)
        try await wait { menu.items.contains { $0.title == "Cancel Timer" } }
        let cancel = try #require(menu.items.first { $0.title == "Cancel Timer" })
        #expect(menu.items.first === first)
        _ = cancel.target?.perform(cancel.action, with: cancel)
        #expect(model.pendingCommands.last == .cancelTimer)
        model.timers.cancel()
        try await wait { !menu.items.contains { $0.title == "Cancel Timer" } }
        #expect(menu.items.map(\.title) == titles)

        owner.menuDidClose(menu)
        try await wait { menu.numberOfItems == 0 }
        #expect(menu.numberOfItems == 0)
    }
}
