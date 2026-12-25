import Foundation
import Testing
@testable import NotchIslandKit

/// Reset to Default Widgets (Remove All Widgets on a page that starts empty): on the panel's own grid, and undone by ⌘Z.
@MainActor @Suite struct WidgetResetTests {
    private func store(_ seed: WidgetBoard = .standard) -> WidgetStore {
        WidgetStore(defaults: UserDefaults(suiteName: "WidgetResetTests.\(UUID().uuidString)")!, seed: seed)
    }

    @Test func aResetKeepsThePanelsGrid() {
        let store = store(), panel = BoardGrid(columns: 14, rows: 4, gap: 8)
        store.follow(panel)
        let placed = store.board
        store.add(.battery)
        store.reset()
        #expect(store.board.grid == panel)
        #expect(store.board == placed)
    }

    @Test func undoBringsBackWhatAResetTookAway() throws {
        let store = store()
        store.follow(BoardGrid(columns: 14, rows: 4, gap: 8))
        let id = try #require(store.board.widgets.first).id
        store.remove(id)
        let before = store.board
        // Right after another change: a step of its own all the same.
        store.reset()
        #expect(store.board.contains(id))
        #expect(store.undo() && store.board == before)
    }

    @Test func aPageThatStartsEmptyIsEmptiedAndUndone() {
        let grid = BoardGrid(columns: 14, rows: 4, gap: 8)
        let store = store(WidgetBoard(widgets: [], grid: grid))
        store.add(.wifi)
        let before = store.board
        store.reset()
        #expect(store.board.widgets.isEmpty && store.board.grid == grid)
        #expect(store.undo() && store.board == before)
    }

    /// Every symbol offered for a page has a name of its own for VoiceOver.
    @Test func everyPageSymbolIsNamed() {
        let names = CustomPage.symbols.map(PageLookFields.name(ofSymbol:))
        #expect(Set(names).count == names.count)
        #expect(zip(CustomPage.symbols, names).allSatisfy { $0 != $1 })
    }
}
