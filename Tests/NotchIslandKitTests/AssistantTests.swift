import AppKit
import CoreGraphics
import Foundation
import FoundationModels
import Synchronization
import Testing
@testable import NotchIslandKit

@Suite struct AssistantPresentationTests {
    @Test func fieldGrowsIntoSuggestionsAndListAtThePanelWidth() {
        let layout = IslandLayout(notch: CGSize(width: 156, height: 28), scale: .standard)
        let expanded = layout.size(for: .expanded(.home))
        let field = layout.size(for: .assistant(.field))
        let suggestions = layout.size(for: .assistant(.suggestions))
        let list = layout.size(for: .assistant(.list))
        #expect(field.width == expanded.width && suggestions.width == expanded.width && list.width == expanded.width)
        let fourRows = layout.size(for: .assistant(.rows(4)))
        // Only the field: the top inset, the 40 pt field and the bottom inset.
        #expect(field.height == CGFloat(28 + 8 + 40 + 12))
        // Four rows exactly: four rows and their spacing, one inset between, and the last row as
        // far above the bottom as the rows are in from the side (28 − 16 = 12, as the field's
        // 12): its capsule is concentric with the panel's corners.
        #expect(layout.assistantRowInset == 12)
        #expect(fourRows.height == field.height + 8 + 4 * 32 + 3 * 2)
        #expect(list.height == 28 + IslandLayout.assistantPageHeight)
        // All seven suggestions fill the list.
        #expect(field.height < fourRows.height && fourRows.height < list.height && suggestions.height == list.height)
        #expect(layout.bottomRadius(for: .assistant(.field)) == layout.bottomRadius(for: .expanded(.home)))
    }

    @Test func assistantOpensAndClosesWithThePanelSprings() {
        #expect(Motion.animation(from: .idle, to: .assistant(.field), reduceMotion: false) == Motion.open)
        #expect(Motion.animation(from: .expanded(.home), to: .assistant(.list), reduceMotion: false) == Motion.open)
        #expect(Motion.animation(from: .assistant(.suggestions), to: .idle, reduceMotion: false) == Motion.close)
        #expect(Motion.animation(from: .assistant(.field), to: .expanded(.home), reduceMotion: false) == Motion.close)
        #expect(Motion.animation(from: .expanded(.home), to: .expanded(.shelf), reduceMotion: false) == Motion.content)
    }

    @Test func roomChangesAreShortSprings() {
        let grow = Motion.animation(from: .assistant(.field), to: .assistant(.suggestions), reduceMotion: false)
        let shrink = Motion.animation(from: .assistant(.list), to: .assistant(.field), reduceMotion: false)
        #expect(grow == .lean(Motion.openSpring(duration: Motion.defaultDuration * 0.7)))
        #expect(shrink == .lean(Motion.closeSpring(duration: Motion.defaultDuration * 0.7)))
        #expect(Motion.animation(from: .assistant(.field), to: .assistant(.list), reduceMotion: true) == Motion.reduced)
    }

    @Test func everyRoomIsOneSurface() {
        for room in AssistantRoom.allCases {
            let presentation = IslandPresentation.assistant(room)
            #expect(presentation.surfaceKey == "assistant")
            #expect(presentation.isAssistant && presentation.isOpen && !presentation.isExpanded)
        }
        #expect(!IslandPresentation.expanded(.home).isAssistant)
    }
}

@Suite struct AssistantSearchTests {
    @Test func escapesTheQueryLanguage() {
        #expect(AssistantSearch.escaped("  a*b \"c\" \\d ") == #"a\*b \"c\" \\d"#)
    }

    @Test func ranksNamePrefixFirstThenRecentUse() {
        func hit(_ name: String, _ days: Double) -> AssistantHit {
            AssistantHit(kind: .file, url: URL(fileURLWithPath: "/tmp/\(name)"), name: name, contentType: nil,
                         lastUsed: Date(timeIntervalSinceReferenceDate: days * 86_400))
        }
        let ranked = AssistantSearch.rank([hit("My Safari notes", 30), hit("safari old", 1), hit("Safari new", 10)],
                                          for: "SAFARI")
        #expect(ranked.map(\.name) == ["Safari new", "safari old", "My Safari notes"])
    }

    @Test func matchesWordPrefixesIgnoringCaseAndAccents() {
        #expect(AssistantMatch.matches("System Settings", "sett"))
        #expect(AssistantMatch.matches("System Settings", "sys set"))
        #expect(AssistantMatch.matches("Zene", "zé"))
        #expect(AssistantMatch.matches("Next Track", "next"))
        #expect(!AssistantMatch.matches("Safari", "fari"))
        #expect(!AssistantMatch.matches("WhatsApp", "what is"))
        #expect(AssistantMatch.matches("Anything", "  "))
    }
}

/// Fixed lists instead of Spotlight and `shortcuts list`.
@MainActor func stubSources(
    apps: [String] = [], files: [String] = [], recent: [String] = [], allApps: [String] = [], shortcuts: [String] = [],
    panes: [SystemSettingsPane] = [], windows: [AssistantWindow] = [], emoji: [AssistantEmoji] = [], listsApps: Bool = false
) -> AssistantSources {
    func hits(_ names: [String], _ kind: AssistantHit.Kind) -> [AssistantHit] {
        names.enumerated().map { index, name in
            AssistantHit(kind: kind, url: URL(fileURLWithPath: "/stub/\(kind)/\(name)"), name: name, contentType: nil,
                         lastUsed: Date(timeIntervalSinceReferenceDate: Double(1000 - index)))
        }
    }
    let appHits = hits(apps, .app), fileHits = hits(files, .file), recentHits = hits(recent, .file)
    // `listsApps`: where the gallery lists apps from (`AssistantGallery.isListed`).
    let allAppHits = !listsApps ? hits(allApps, .app) : allApps.enumerated().map { index, name in
        AssistantHit(kind: .app, url: URL(fileURLWithPath: "/Applications/\(name).app"), name: name, contentType: nil,
                     lastUsed: Date(timeIntervalSinceReferenceDate: Double(1000 - index)))
    }
    return AssistantSources(
        apps: { query, limit in Array(appHits.filter { AssistantMatch.matches($0.name, query) }.prefix(limit)) },
        files: { query, limit, _ in Array(fileHits.filter { AssistantMatch.matches($0.name, query) }.prefix(limit)) },
        recentFiles: { _ in recentHits },
        allApps: { allAppHits },
        shortcuts: { shortcuts },
        isUnsupportedLanguage: { _ in false },
        settingsPanes: { panes },
        windows: { _ in windows },
        emoji: { emoji }
    )
}

@Suite struct AssistantModelTests {
    func freshDefaults() -> UserDefaults {
        let name = "AssistantModelTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    func model(_ sources: AssistantSources = stubSources(), defaults: UserDefaults? = nil) -> AssistantModel {
        let model = AssistantModel(defaults: defaults ?? freshDefaults(), sources: sources)
        model.begin()
        return model
    }

    @Test func bareFieldListsTheSuggestionsButNeedsNoList() {
        let model = model()
        // The quick picks: Applications, Files, Actions and Clipboard (the old list of every suggestion is gone).
        #expect(model.rows == AssistantModel.quickPickCategories.map(AssistantRow.category))
        #expect(!model.needsList && !model.revealsSuggestions)
        // Return on the bare field does nothing: nothing is shown to run.
        model.activateSelection()
        #expect(model.category == nil)
    }

    @Test func firstArrowRevealsTheSuggestionsThenMoves() {
        let model = model()
        model.moveSelection(by: 1)
        #expect(model.revealsSuggestions && model.selection == 0)
        model.moveSelection(by: 1)
        #expect(model.selection == 1)
        model.activateSelection()
        #expect(model.category == .files && model.needsList)
    }

    @Test func onlyTheKeysMarkTheSelection() {
        let model = model()
        #expect(!model.marksSelection)
        model.moveSelection(by: 1)
        #expect(model.marksSelection)
        model.moveSelection(by: 1)
        #expect(model.marksSelection && model.selection == 1)
        model.select(model.rows[2])
        #expect(!model.marksSelection && model.selection == 2)
        model.moveSelection(by: -1)
        #expect(model.marksSelection)
        model.query = "s"
        #expect(!model.marksSelection)
    }

    @Test func roomFollowsWhatShows() async {
        let model = model(stubSources(apps: ["Safari", "Safari Technology Preview", "Safe"]))
        #expect(model.room == .field)
        // The pointer: the quick picks (Applications, Files, Actions, Clipboard in a row); ↓: the list.
        model.isPointerOver = true
        #expect(model.room == .quickPicks && model.showsQuickPicks)
        #expect(model.quickPicks == AssistantModel.quickPickCategories)
        model.isPointerOver = false
        #expect(model.room == .field)
        model.moveSelection(by: 1)
        #expect(model.room == .quickPicks)
        // A query is exactly as tall as its rows, up to the full list, with Ask / Web / ChatGPT as
        // tiles under them.
        model.query = "zzqx"
        await model.settle()
        #expect(model.showsSearchTiles && model.room == .search(model.rows.count { !$0.isSearchTile }))
        model.query = "saf"
        await model.settle()
        let listed = model.rows.count { !$0.isSearchTile }
        #expect(listed >= 3 && model.room == .search(listed))
        let layout = IslandLayout(notch: CGSize(width: 156, height: 28), scale: .standard)
        #expect(layout.size(for: .assistant(.search(0))).height == layout.size(for: .assistant(.picks)).height)
        #expect(layout.size(for: .assistant(model.room)).height < layout.size(for: .assistant(.search(layout.siri.listRows))).height)
        #expect(layout.size(for: .assistant(.search(40))).height == layout.size(for: .assistant(.search(layout.siri.listRows))).height)
        #expect(layout.size(for: .assistant(.rows(40))).height == layout.size(for: .assistant(.list)).height)
        model.query = ""
        model.open(.applications)
        #expect(model.room == .gallery)
    }

    @Test func theKeysReachTheTilesAfterTheRows() async {
        let model = model(stubSources(apps: ["Mail"]))
        model.query = "mai"
        await model.settle()
        let rows = model.rows
        let tiles = rows.indices.filter { rows[$0].isSearchTile }
        #expect(!tiles.isEmpty && rows.first == .hit(model.apps[0]))
        // ←/→ stay with the field's caret until the keys are on a tile.
        #expect(!model.moveAmongTiles(by: 1))
        model.moveSelection(by: 0)
        model.moveSelection(by: 1)
        #expect(model.selection == tiles[0])
        #expect(model.moveAmongTiles(by: 1) && model.selection == tiles[1])
        #expect(model.moveAmongTiles(by: -5) && model.selection == tiles[0])
        model.moveSelection(by: -1)
        #expect(model.selection == 0 && !model.moveAmongTiles(by: 1))
    }

    @Test func twoFingersStepOutOfASuggestionAndBackIn() {
        let model = model()
        #expect(!model.swipeForward() && !model.swipeBack())
        model.open(.clipboard)
        #expect(model.swipeBack() && model.category == nil)
        #expect(model.swipeForward() && model.category == .clipboard)
        // Esc out of it counts as leaving it too.
        model.escape()
        #expect(model.category == nil && model.swipeForward() && model.category == .clipboard)
    }

    @Test func aSwipeIsSidewaysFarEnoughOncePerGesture() {
        var tracker = SwipeTracker()
        #expect(tracker.feed(phase: .began, dx: 0, dy: 0) == nil)
        #expect(tracker.feed(phase: .changed, dx: 25, dy: 2) == nil)
        #expect(tracker.feed(phase: .changed, dx: 25, dy: 2) == .right)
        #expect(tracker.feed(phase: .changed, dx: 60, dy: 0) == nil)
        #expect(tracker.feed(phase: .ended, dx: 0, dy: 0) == nil)
        // Mostly up and down: a scroll, not a swipe.
        #expect(tracker.feed(phase: .began, dx: 0, dy: 0) == nil)
        #expect(tracker.feed(phase: .changed, dx: -50, dy: 40) == nil)
        #expect(tracker.feed(phase: .changed, dx: -30, dy: 0) == nil)
        #expect(tracker.feed(phase: .began, dx: -45, dy: 0) == .left)
    }

    @Test func galleryIsTheLargestRoom() {
        let layout = IslandLayout(notch: CGSize(width: 156, height: 28), scale: .standard)
        let list = layout.size(for: .assistant(.list)), gallery = layout.size(for: .assistant(.gallery))
        #expect(gallery.width > list.width && gallery.height > list.height)
    }

    @Test func overTheFieldTheFirstArrowMoves() {
        let model = model()
        model.isPointerOver = true
        model.moveSelection(by: 1)
        #expect(model.selection == 1)
    }

    @Test func applicationsGalleryFiltersInMemory() async {
        let model = model(stubSources(allApps: ["Safari", "Music", "System Settings", "Mail"], listsApps: true))
        // By name: one row each, no Recent section over them.
        var settings = SiriSettings()
        settings.gallerySort = .name
        model.settings = { settings }
        model.open(.applications)
        await model.settle()
        #expect(model.rows.count == 4)
        model.query = "set"
        #expect(model.rows.compactMap { if case .hit(let hit) = $0 { hit.name } else { nil } } == ["System Settings"])
    }

    @Test func actionsFollowNowPlayingAndIncludeShortcuts() async {
        let model = model(stubSources(shortcuts: ["Find Music", "Count Songs"]))
        model.open(.actions)
        await model.settle()
        var titles = model.rows.compactMap { if case .action(let action) = $0 { action.title } else { nil } }
        #expect(!titles.contains("Pause") && titles.contains("Timer") && titles.contains("Find Music"))
        model.mediaState = { .playing }
        model.query = "p"
        titles = model.rows.compactMap { if case .action(let action) = $0 { action.title } else { nil } }
        #expect(titles.contains("Pause") && titles.contains("Previous Track") && !titles.contains("Timer"))
    }

    @Test func islandActionsGoThroughTheApp() async {
        let model = model()
        var commands: [AppCommand] = []
        var closed = false
        model.onCommand = { commands.append($0) }
        model.onClose = { closed = true }
        model.open(.actions)
        model.query = "stopw"
        model.activateSelection()
        #expect(commands == [.startStopwatch])
        // The app decides how to close (the panel may take the assistant's place).
        #expect(!closed)
    }

    @Test func typingASuggestionsNameOffersItFirstAndReturnOpensIt() async {
        let model = model(stubSources(apps: ["App Store"], allApps: ["Safari", "Music"], listsApps: true))
        var settings = SiriSettings()
        settings.gallerySort = .name
        model.settings = { settings }
        model.query = "application"
        await model.settle()
        #expect(model.rows.first == .category(.applications))
        model.activateSelection()
        await model.settle()
        // Its name is not a filter for the list it opens.
        #expect(model.category == .applications && model.query.isEmpty && model.rows.count == 2)
        model.open(nil)
        // "app" starts an app's name: the app comes first, the suggestion after it.
        model.query = "app"
        await model.settle()
        #expect(model.rows.first.map { if case .hit(let hit) = $0 { hit.name == "App Store" } else { false } } == true)
        #expect(model.rows.contains(.category(.applications)))
        // Too short to mean a suggestion.
        #expect(AssistantModel.categories(named: "ap", in: AssistantCategory.allCases).isEmpty)
        #expect(AssistantModel.categories(named: "shortcuts", in: AssistantCategory.allCases) == [.actions])
    }

    @Test func rootQueryListsHitsActionsThenHandOffs() async {
        let model = model(stubSources(apps: ["Timer Pro"]))
        model.query = "timer"
        await model.settle()
        let rows = model.rows
        guard case .hit(let hit) = rows.first else {
            Issue.record("no hit first: \(rows)")
            return
        }
        #expect(hit.name == "Timer Pro")
        #expect(rows.contains(.action(.island(.timer))))
        #expect(rows.suffix(2) == [.searchWeb, .askChatGPT])
        // Files are read only once the user has asked for them (the folders are protected).
        #expect(!rows.contains { if case .hit(let hit) = $0 { hit.kind == .file } else { false } })
    }

    @Test func aLongerQueryDropsHitsThatNoLongerMatchAtOnce() async {
        let model = model(stubSources(apps: ["WhatsApp"]))
        model.query = "what"
        await model.settle()
        #expect(model.rows.first == model.apps.first.map(AssistantRow.hit))
        model.query = "what is 2+2"
        // Before the new search lands, Return must not open WhatsApp.
        #expect(model.apps.isEmpty)
        #expect(model.rows.first == .askChatGPT || model.rows.first == .askIntelligence)
    }

    @Test func aPickedRowStaysPickedWhenResultsLand() async {
        let model = model(stubSources(apps: ["Mail"]))
        model.query = "ma"
        await model.settle()
        let web = model.rows.firstIndex(of: .searchWeb)!
        model.select(.searchWeb)
        #expect(model.selection == web)
        model.query = "mai"
        model.select(.searchWeb)
        await model.settle()
        #expect(model.rows[model.selection] == .searchWeb)
    }

    @Test func filesAreRememberedOnceTheyWereReadable() async {
        let defaults = freshDefaults()
        let sources = stubSources(files: ["Report.pdf"], recent: ["Report.pdf"])
        let first = model(sources, defaults: defaults)
        var settled = 0
        first.onFileAccessSettled = { settled += 1 }
        first.open(.files)
        await first.settle()
        #expect(settled == 1 && !first.isAwaitingFileAccess)
        #expect(defaults.bool(forKey: AssistantModel.filesKey))
        #expect(first.rows.count == 1)
        let later = model(sources, defaults: defaults)
        later.query = "rep"
        await later.settle()
        #expect(later.rows.contains { if case .hit(let hit) = $0 { hit.name == "Report.pdf" } else { false } })
    }

    @Test func escapeStepsBackThenCloses() async {
        let model = model()
        var closed = false
        model.onClose = { closed = true }
        model.moveSelection(by: 1)
        model.open(.files)
        model.query = "hello"
        model.escape()
        #expect(model.query.isEmpty && model.category == .files && !closed)
        model.escape()
        #expect(model.category == nil && model.revealsSuggestions && !closed)
        model.escape()
        #expect(!model.revealsSuggestions && !closed)
        model.escape()
        #expect(closed)
    }

    @Test func deleteInAnEmptyFieldLeavesTheSuggestion() {
        let model = model()
        #expect(!model.deleteBackwardInEmptyField())
        model.open(.actions)
        model.query = "x"
        #expect(!model.deleteBackwardInEmptyField())
        model.query = ""
        #expect(model.deleteBackwardInEmptyField() && model.category == nil)
    }

    @Test func endForgetsEverythingButTheAppList() async {
        let model = model(stubSources(allApps: ["Safari"]))
        model.open(.applications)
        await model.settle()
        model.query = "s"
        model.end()
        #expect(model.query.isEmpty && model.category == nil && model.answer == nil)
        #expect(!model.needsList && !model.revealsSuggestions)
        // The app list stays for the next opening of the gallery (asking Spotlight again each time
        // was most of the gallery's energy).
        #expect(model.allApps.map(\.name) == ["Safari"])
    }

    @Test func questionsAreAnsweredOnReturn() async {
        #expect(AssistantModel.looksLikeQuestion("what is 2+2"))
        #expect(AssistantModel.looksLikeQuestion("mennyi az idő"))
        #expect(AssistantModel.looksLikeQuestion("weather?"))
        #expect(AssistantModel.looksLikeQuestion("mi van"))
        #expect(!AssistantModel.looksLikeQuestion("safari"))
        #expect(!AssistantModel.looksLikeQuestion("system settings"))
        let model = model(stubSources(apps: ["Whatever"]))
        model.query = "what is the weather"
        await model.settle()
        let first = model.rows.first
        #expect(first == .askIntelligence || first == .askChatGPT)
        // Each hand-off once.
        #expect(model.rows.filter { $0 == .askChatGPT }.count == 1)
    }

    @Test func languageGateIsConservative() {
        // Single words are unreliable, so they never demote the Ask row.
        #expect(!AssistantModel.isUnsupportedLanguage("safari"))
        #expect(!AssistantModel.isUnsupportedLanguage("What is the capital of France?"))
        #expect(AssistantModel.isUnsupportedLanguage("Mi Magyarország fővárosa és hány lakosa van?"))
    }

    @Test func languageGateComparesBaseLanguages() {
        // The recogniser says zh-Hans, the model lists zh.
        let supported = SystemLanguageModel.default.supportedLanguages.compactMap { $0.languageCode?.identifier }
        guard supported.contains("zh") else { return }
        #expect(!AssistantModel.isUnsupportedLanguage("北京 是 中国 的 首都 吗 今天 天气 怎么样"))
    }

    @Test func handOffURLs() {
        #expect(AssistantActions.webSearchURL(for: "a b&c")?.absoluteString == "https://www.google.com/search?q=a%20b%26c")
        #expect(AssistantActions.chatGPTURL(for: "hi")?.absoluteString == "https://chatgpt.com/?q=hi")
        // '+' would reach the search box as a space.
        #expect(AssistantActions.webSearchURL(for: "c++ 2+2")?.absoluteString == "https://www.google.com/search?q=c%2B%2B%202%2B2")
        #expect(AssistantActions.chatGPTURL(for: "1+1")?.absoluteString == "https://chatgpt.com/?q=1%2B1")
    }
}

@Suite struct CommandSpaceTapTests {
    @Test func swallowsCommandSpaceAndItsKeyUpOnly() {
        var pressed = false
        // ⌘Space down, a repeat, then the key-up: all ours.
        #expect(CommandSpaceTap.swallows(keyCode: 49, isDown: true, flags: .maskCommand, pressed: &pressed))
        #expect(CommandSpaceTap.swallows(keyCode: 49, isDown: true, flags: .maskCommand, pressed: &pressed))
        #expect(CommandSpaceTap.swallows(keyCode: 49, isDown: false, flags: [], pressed: &pressed))
        #expect(!pressed)
        // Other shortcuts on Space are left alone.
        #expect(!CommandSpaceTap.swallows(keyCode: 49, isDown: true, flags: [.maskCommand, .maskAlternate], pressed: &pressed))
        #expect(!CommandSpaceTap.swallows(keyCode: 49, isDown: true, flags: [.maskCommand, .maskShift], pressed: &pressed))
        #expect(!CommandSpaceTap.swallows(keyCode: 49, isDown: true, flags: .maskControl, pressed: &pressed))
        #expect(!CommandSpaceTap.swallows(keyCode: 49, isDown: true, flags: [], pressed: &pressed))
        // A key-up whose down we never saw (the tap armed mid-press) goes through.
        #expect(!CommandSpaceTap.swallows(keyCode: 49, isDown: false, flags: [], pressed: &pressed))
        // Other keys with ⌘ are never touched.
        #expect(!CommandSpaceTap.swallows(keyCode: 12, isDown: true, flags: .maskCommand, pressed: &pressed))
    }
}

@Suite struct IslandPanelKeyboardTests {
    func key(_ characters: String, _ flags: NSEvent.ModifierFlags) -> NSEvent {
        NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: flags, timestamp: 0, windowNumber: 0,
                         context: nil, characters: characters, charactersIgnoringModifiers: characters,
                         isARepeat: false, keyCode: 0)!
    }

    @Test func appShortcutsAreSwallowedEditingOnesAreNot() {
        #expect(IslandPanel.isSwallowedShortcut(key("q", .command)))
        #expect(IslandPanel.isSwallowedShortcut(key("h", [.command, .option])))
        #expect(IslandPanel.isSwallowedShortcut(key("w", .command)))
        #expect(!IslandPanel.isSwallowedShortcut(key("v", .command)))
        #expect(!IslandPanel.isSwallowedShortcut(key("c", .command)))
        #expect(!IslandPanel.isSwallowedShortcut(key("q", [])))
    }
}

@Suite struct IslandSettingsTests {
    @Test func settingsIsALargeOpenSurface() {
        let layout = IslandLayout(notch: CGSize(width: 156, height: 28), scale: .standard)
        let settings = layout.size(for: .settings)
        #expect(settings.width > layout.size(for: .expanded(.home)).width)
        #expect(IslandPresentation.settings.isOpen && IslandPresentation.settings.takesKeyboard)
        #expect(!IslandPresentation.expanded(.home).takesKeyboard)
        #expect(Motion.animation(from: .expanded(.home), to: .settings, reduceMotion: false) == Motion.open)
        #expect(Motion.animation(from: .settings, to: .idle, reduceMotion: false) == Motion.close)
    }

    @Test func settingsOutranksThePanelButNotSiri() {
        var inputs = IslandInputs()
        inputs.wantsExpanded = true
        inputs.wantsSettings = true
        #expect(IslandResolver.resolve(inputs) == .settings)
        inputs.wantsAssistant = true
        #expect(IslandResolver.resolve(inputs).isAssistant)
    }

    @Test func settingsRoutes() {
        #expect(AppCommand.parse(URL(string: "notchisland://settings")!) == .showSettings)
        #expect(AppCommand.parse(URL(string: "notchisland://settings/widgets")!) == .showSettingsPane(.widgets))
        #expect(AppCommand.parse(URL(string: "notchisland://settings/nope")!) == nil)
    }
}

@Suite struct WidgetStyleTests {
    @Test func oldBoardsDecodeWithDefaults() throws {
        let json = #"{"widgets":[{"kind":"stopwatch","frame":{"column":7,"row":0,"width":5,"height":1},"options":["resetButton","readout","bogus"]}]}"#
        let board = try JSONDecoder().decode(WidgetBoard.self, from: Data(json.utf8))
        let stopwatch = try #require(board.first(of: .stopwatch))
        #expect(stopwatch.options == [.resetButton, .readout])
        #expect(stopwatch.background == .plate)
    }

    @Test func styleRoundTripsAndKeepsTheFrame() throws {
        var board = WidgetBoard.standard
        board.update(.legacy(.stopwatch)) { widget in
            widget.background = .none
            widget.frame = GridRect(column: 0, row: 0, width: 1, height: 1)   // ignored
        }
        let data = try JSONEncoder().encode(board)
        let decoded = try JSONDecoder().decode(WidgetBoard.self, from: data)
        let stopwatch = try #require(decoded.widget(.legacy(.stopwatch)))
        #expect(stopwatch.background == .none)
        #expect(stopwatch.frame == WidgetBoard.standard.first(of: .stopwatch)?.frame)
    }

    @Test func wifiIsAControlWidget() {
        #expect(WidgetCategory.controls.kinds.first == .wifi)
        // Control Center's controls and the screen recording.
        #expect(WidgetCategory.controls.kinds.count == SystemControl.allCases.count + 1)
        #expect(WidgetCategory.controls.kinds.last == .screenRecording)
        #expect(IslandWidgetKind.wifi.systemControl == .wifi)
        #expect(IslandWidgetKind.wifi.minimumSize == GridSize(width: 1, height: 1))
        #expect(IslandWidgetKind.wifi.options == [.controlName, .controlStatus])
        var board = WidgetBoard(widgets: [])
        let wifi = board.add(.wifi)
        #expect(wifi != nil && board.first(of: .wifi)?.frame.size == GridSize(width: 2, height: 1))
    }

    @Test func anUnknownWidgetDoesNotLoseTheBoard() throws {
        // A board saved by the version with one combined Controls widget.
        let json = #"{"widgets":[{"kind":"controls","frame":{"column":0,"row":0,"width":5,"height":1},"options":[]},{"kind":"stopwatch","frame":{"column":7,"row":0,"width":5,"height":1},"options":["readout"]}]}"#
        let board = try JSONDecoder().decode(WidgetBoard.self, from: Data(json.utf8))
        #expect(board.widgets.map(\.kind) == [.stopwatch])
        // Kept as it was, for a build that knows it.
        #expect(board.foreign.count == 1)
    }

    @Test func settingsFitsTheScreen() {
        let screen = CGSize(width: 1280, height: 832)
        let layout = IslandLayout(notch: CGSize(width: 156, height: 32), scale: .standard, screen: screen)
        let size = layout.size(for: .settings)
        #expect(size.width <= screen.width - 2 * IslandLayout.settingsSideMargin)
        #expect(size.height <= screen.height - IslandLayout.settingsBottomMargin)
        #expect(size.width >= 1000 && size.height >= 600)
        let huge = IslandLayout(notch: CGSize(width: 180, height: 38), scale: .standard, screen: CGSize(width: 3000, height: 2000))
        #expect(huge.size(for: .settings).width == IslandLayout.settingsMaximum.width)
    }
}


@Suite struct SiriSettingsTests {
    @Test func matchingModes() {
        #expect(AssistantMatch.matches("Safari", "saf"))
        #expect(!AssistantMatch.matches("Safari", "far"))
        #expect(AssistantMatch.matches("Safari", "far", .anywhere))
        #expect(!AssistantMatch.matches("Safari", "sfr", .anywhere))
        #expect(AssistantMatch.matches("Safari", "sfr", .fuzzy))
        #expect(!AssistantMatch.matches("Safari", "zzz", .fuzzy))
        #expect(AssistantMatch.isSubsequence("vsc", of: "visual studio code"))
    }

    @Test func oldOrPartialValuesKeepDefaults() throws {
        let decoded = try JSONDecoder().decode(SiriSettings.self, from: Data(#"{"galleryColumns": 40, "matching": "fuzzy"}"#.utf8))
        #expect(decoded.galleryColumns == SiriSettings.galleryColumnsRange.upperBound)
        #expect(decoded.matching == .fuzzy)
        #expect(decoded.resultsPerKind == 3 && decoded.shortcut == .commandSpace && decoded.folders.count == 4)
        let roundTrip = try JSONDecoder().decode(SiriSettings.self, from: JSONEncoder().encode(decoded))
        #expect(roundTrip == decoded)
    }

    @Test func windowSizesFollowTheSettings() {
        let notch = CGSize(width: 180, height: 32)
        let standard = IslandLayout(notch: notch, scale: .standard)
        var settings = SiriSettings()
        #expect(IslandLayout(notch: notch, scale: .standard, siri: settings.layout).size(for: .assistant(.list))
                == standard.size(for: .assistant(.list)))
        settings.galleryColumns = 12
        settings.galleryRows = 6
        settings.widthFactor = 1.2
        let custom = IslandLayout(notch: notch, scale: .standard, siri: settings.layout)
        #expect(custom.size(for: .assistant(.gallery)).width > standard.size(for: .assistant(.gallery)).width)
        #expect(custom.size(for: .assistant(.gallery)).height > standard.size(for: .assistant(.gallery)).height)
        #expect(custom.size(for: .assistant(.field)).width > standard.size(for: .assistant(.field)).width)
    }

    /// The named sizes saved before the sliders keep their size; a value out of range comes back in it.
    @Test func namedSizesBecomeSliderValues() throws {
        func decoded(_ json: String) throws -> SiriSettings { try JSONDecoder().decode(SiriSettings.self, from: Data(json.utf8)) }
        let old = try decoded(#"{"panelSize":"large","galleryIconSize":"extraLarge","showsFiles":false}"#)
        #expect(old.widthFactor == 1.2 && old.galleryIcon == 72 && !old.showsFiles)
        #expect(try decoded(#"{"panelSize":"small","galleryIconSize":"small"}"#).widthFactor == 0.85)
        #expect(try decoded("{}").widthFactor == 1 && decoded("{}").galleryIcon == 48)
        #expect(try decoded(#"{"widthFactor":3,"galleryIcon":1}"#).widthFactor == SiriSettings.widthFactorRange.upperBound)
        #expect(try decoded(#"{"widthFactor":3,"galleryIcon":1}"#).galleryIcon == SiriSettings.galleryIconRange.lowerBound)
        // Saved again, the new values are what comes back.
        var settings = SiriSettings()
        settings.widthFactor = 0.7
        settings.galleryIcon = 80
        #expect(try JSONDecoder().decode(SiriSettings.self, from: JSONEncoder().encode(settings)) == settings)
    }

    @Test func otherShortcutModifiers() {
        var pressed = false
        #expect(CommandSpaceTap.swallows(keyCode: 49, isDown: true, flags: .maskAlternate, modifiers: .maskAlternate, pressed: &pressed))
        pressed = false
        #expect(!CommandSpaceTap.swallows(keyCode: 49, isDown: true, flags: .maskCommand, modifiers: .maskAlternate, pressed: &pressed))
    }

    @Test func webSearchEngines() {
        #expect(AssistantActions.webSearchURL(for: "a b", engine: .duckDuckGo)?.absoluteString == "https://duckduckgo.com/?q=a%20b")
    }
}

@MainActor @Suite struct ClipboardTests {
    func history() -> (ClipboardHistory, NSPasteboard) {
        let board = NSPasteboard(name: NSPasteboard.Name("ClipboardTests.\(UUID().uuidString)"))
        return (ClipboardHistory(pasteboard: board, storeURL: nil), board)
    }

    @Test func keepsCopiesNewestFirstWithoutDuplicatesUpToTheLimit() {
        let (history, _) = history()
        history.add("one")
        history.add("two")
        history.add("one")
        #expect(history.items.map(\.text) == ["one", "two"])
        for i in 0..<(ClipboardHistory.limit + 5) { history.add("item \(i)") }
        #expect(history.items.count == ClipboardHistory.limit)
        #expect(history.items.first?.text == "item \(ClipboardHistory.limit + 4)")
        history.add("   \n")
        #expect(history.items.first?.text == "item \(ClipboardHistory.limit + 4)")
    }

    @Test func readsNewCopiesButNeverConcealedOnes() {
        let (history, board) = history()
        board.clearContents()
        board.setString("hello", forType: .string)
        history.check()
        #expect(history.items.map(\.text) == ["hello"])
        board.clearContents()
        board.declareTypes([.string, NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType")], owner: nil)
        board.setString("secret", forType: .string)
        history.check()
        #expect(history.items.map(\.text) == ["hello"])
        // Placing an item puts it on top without it counting as a new copy.
        history.add("other")
        history.place(history.items[1])
        history.check()
        #expect(history.items.map(\.text) == ["hello", "other"])
        #expect(board.string(forType: .string) == "hello")
    }

    @Test func clipboardSuggestionListsAndFiltersCopiesAndPastesTheSelection() {
        let defaults = UserDefaults(suiteName: "ClipboardTests.\(UUID().uuidString)")!
        let model = AssistantModel(defaults: defaults, sources: stubSources())
        model.begin()
        let items = [ClipboardItem(text: "DELIVERY/screenshots/P3-fitness/", copied: .now),
                     ClipboardItem(text: "fitness,apple,watch\nrun", copied: .now)]
        model.clipboard = { items }
        var pasted: ClipboardItem?
        model.onPaste = { item, _ in pasted = item }
        #expect(model.rows.contains(.category(.clipboard)))
        model.open(.clipboard)
        #expect(model.rows == items.map(AssistantRow.clip))
        #expect(model.room == .rows(2))
        #expect(model.selectedClip == items[0])
        model.moveSelection(by: 1)
        #expect(model.selectedClip?.preview == "fitness,apple,watch")
        model.activateSelection()
        #expect(pasted == items[1])
        model.query = "screens"
        #expect(model.rows == [.clip(items[0])])
    }
}


/// Records what Spotlight asks of the Mac instead of doing it: no test may lock, sleep, restart or
/// empty anything.
@MainActor final class SystemRecorder {
    var calls: [String] = []
    var states: [AssistantCommand: Bool] = [:]

    var system: AssistantSystem {
        AssistantSystem(
            state: { command, isSwitching, found in
                self.calls.append("state \(command.id)\(isSwitching ? " live" : "")")
                found(self.states[command])
            },
            setControl: { self.calls.append("set \($0.rawValue) \($1)") },
            run: { self.calls.append("run \($0.rawValue)") },
            open: { self.calls.append("open \($0.absoluteString)") },
            switchTo: { self.calls.append("switch \($0.id)") },
            hide: { self.calls.append("hide \($0.pid)") },
            quit: { self.calls.append("quit \($0.pid)") },
            quickLook: { url, closed in
                self.calls.append("quicklook \(url.path)")
                self.closePreview = closed
            },
            reveal: { self.calls.append("reveal \($0.path)") }
        )
    }

    /// Closes the Quick Look the model opened last.
    var closePreview: (() -> Void)?
}

@MainActor @Suite struct AssistantReachTests {
    func model(_ sources: AssistantSources = stubSources(), recorder: SystemRecorder? = nil) -> AssistantModel {
        let model = AssistantModel(defaults: UserDefaults(suiteName: "AssistantReachTests.\(UUID().uuidString)")!, sources: sources)
        if let recorder { model.system = recorder.system }
        model.begin()
        return model
    }

    static let windows = [
        AssistantWindow(pid: 11, appName: "Safari", appPath: "/Applications/Safari.app", title: "Apple", index: 0),
        AssistantWindow(pid: 11, appName: "Safari", appPath: "/Applications/Safari.app", title: "GitHub", index: 2),
        AssistantWindow(pid: 22, appName: "Finder", appPath: "/System/Library/CoreServices/Finder.app"),
    ]

    @Test func categoriesFiveToSevenHaveTheirKeysAndToggles() throws {
        #expect([AssistantCategory.system, .windows, .emoji].map(\.rawValue) == [5, 6, 7])
        // Settings saved before these existed turn them on.
        let old = try JSONDecoder().decode(SiriSettings.self, from: Data(#"{"showsClipboard": false}"#.utf8))
        #expect(old.showsSystem && old.showsWindows && old.showsEmoji)
        #expect(old.categories == [.applications, .files, .actions, .system, .windows, .emoji, .people])
        var settings = SiriSettings()
        settings.showsEmoji = false
        let model = model()
        model.settings = { settings }
        model.open(.emoji)
        #expect(model.category == nil)
        model.open(.windows)
        #expect(model.category == .windows)
    }

    @Test func systemListsCommandsWithTheirStateAndPanes() async {
        let recorder = SystemRecorder()
        recorder.states[.control(.wifi)] = true
        let model = model(stubSources(panes: await SystemSettingsPane.table()), recorder: recorder)
        model.open(.system)
        await model.settle()
        #expect(model.rows.contains(.command(.control(.wifi))) && model.rows.contains(.command(.mac(.restart))))
        #expect(model.rows.contains { if case .settingsPane = $0 { true } else { false } })
        // Read once as the list opened, without a permission prompt.
        #expect(model.commandStates[.control(.wifi)] == true && recorder.calls.contains("state control:wifi"))
        // "Cancel Timer" only with a timer, a widget's editor only for one on the board.
        #expect(!model.rows.contains(.command(.cancelTimer)))
        model.timerIsActive = { true }
        model.widgetKinds = { [.stopwatch, .stopwatch] }
        #expect(model.rows.contains(.command(.cancelTimer)))
        #expect(model.rows.filter { $0 == .command(.editWidget(.stopwatch)) }.count == 1)
    }

    @Test func windowAnchorRowsFollowWhetherItCanRunAndHoldsAWindow() async {
        let model = model()
        var commands: [AppCommand] = []
        model.onCommand = { commands.append($0) }
        // Not running (off, or no Accessibility): nothing to anchor with.
        model.query = "anchor window"
        await model.settle()
        #expect(!model.rows.contains(.command(.anchorWindow)) && !model.rows.contains(.command(.releaseWindow)))
        model.anchorIsHolding = { false }
        #expect(model.rows.contains(.command(.anchorWindow)) && !model.rows.contains(.command(.releaseWindow)))
        model.select(.command(.anchorWindow))
        model.activateSelection()
        model.anchorIsHolding = { true }
        #expect(model.rows.contains(.command(.releaseWindow)) && !model.rows.contains(.command(.anchorWindow)))
        model.select(.command(.releaseWindow))
        model.activateSelection()
        #expect(commands == [.anchorFrontWindow, .releaseAnchoredWindow])
        // ⌘↩ on a window only when the anchor runs, and only on a row the user picked.
        let window = AssistantWindow(pid: 1, appName: "Notes", appPath: "/System/Applications/Notes.app", title: "Note", index: 0)
        var anchored: [AssistantWindow] = []
        model.onAnchorWindow = { anchored.append($0) }
        model.anchorIsHolding = { nil }
        model.select(.window(window))
        #expect(!model.anchorSelectedWindow() && anchored.isEmpty)
    }

    @Test func togglesReadTheLiveStateBeforeSwitching() async {
        let recorder = SystemRecorder()
        recorder.states[.control(.wifi)] = false
        let model = model(recorder: recorder)
        var closed = false
        model.onClose = { closed = true }
        model.open(.system)
        #expect(model.commandStates[.control(.wifi)] == false)
        // Switched on in Control Center meanwhile: the switch goes by what the Mac has now.
        recorder.states[.control(.wifi)] = true
        model.query = "wifi"
        #expect(model.rows.first == .command(.control(.wifi)))
        model.activateSelection()
        #expect(recorder.calls.suffix(2) == ["state control:wifi live", "set wifi false"])
        #expect(closed)
    }

    @Test func macCommandsRunThroughTheExecutor() {
        for command in MacCommand.allCases where command != .emptyTrash {
            let recorder = SystemRecorder()
            let model = model(recorder: recorder)
            var closed = false
            model.onClose = { closed = true }
            model.open(.system)
            model.select(.command(.mac(command)))
            model.activateSelection()
            #expect(recorder.calls.last == "run \(command.rawValue)" && closed, "\(command)")
        }
    }

    @Test func emptyTrashNeedsASecondReturn() async {
        let recorder = SystemRecorder()
        let model = model(recorder: recorder)
        var closed = false
        model.onClose = { closed = true }
        let trash = AssistantRow.command(.mac(.emptyTrash))
        model.open(.system)
        model.select(trash)
        model.activateSelection()
        #expect(model.confirming == trash.id && !recorder.calls.contains("run emptyTrash") && !closed)
        // Moving away and back asks again.
        model.moveSelection(by: -1)
        #expect(model.confirming == nil)
        model.moveSelection(by: 1)
        model.activateSelection()
        #expect(model.confirming == trash.id && !recorder.calls.contains("run emptyTrash"))
        // So does typing.
        model.query = "trash"
        #expect(model.confirming == nil)
        model.select(trash)
        model.activateSelection()
        try? await Task.sleep(for: .milliseconds(450))
        model.activateSelection()
        #expect(recorder.calls.last == "run emptyTrash" && closed && model.confirming == nil)
    }

    @Test func islandCommandsGoThroughTheApp() async {
        let model = model()
        var commands: [AppCommand] = []
        model.onCommand = { commands.append($0) }
        model.timerIsActive = { true }
        model.widgetKinds = { [.stopwatch] }
        for (query, row) in [("timer 10", AssistantRow.command(.timer(minutes: 10))), ("10 min timer", .command(.timer(minutes: 10))),
                             ("keep island open", .command(.keepOpen)), ("cancel timer", .command(.cancelTimer)),
                             ("customize stopwatch", .command(.editWidget(.stopwatch))), ("island settings widgets", .command(.settings(.widgets))),
                             ("open island", .command(.page(.home)))] {
            model.query = query
            await model.settle()
            #expect(model.rows.contains(row), "\(query)")
            model.select(row)
            model.activateSelection()
        }
        #expect(commands == [.startTimer(minutes: 10), .startTimer(minutes: 10), .togglePin, .cancelTimer,
                             .editWidget(.kind(.stopwatch)), .showSettingsPane(.widgets), .open(.home)])
        // A typed timer comes first, even before an answer to a "question" of three words.
        model.query = "10 min timer"
        #expect(model.rows.first == .command(.timer(minutes: 10)))
    }

    @Test func typedTimers() {
        #expect(AssistantCommand.timerMinutes(in: "timer 10") == 10)
        #expect(AssistantCommand.timerMinutes(in: "10 min timer") == 10)
        #expect(AssistantCommand.timerMinutes(in: "Timer 1.5 h") == 90)
        #expect(AssistantCommand.timerMinutes(in: "set a timer for 25 minutes") == 25)
        #expect(AssistantCommand.timerMinutes(in: "90s timer") == 1.5)
        #expect(AssistantCommand.timerMinutes(in: "időzítő 10 perc") == 10)
        #expect(AssistantCommand.timerMinutes(in: "timer") == nil)
        #expect(AssistantCommand.timerMinutes(in: "10 min") == nil)
        #expect(AssistantCommand.timerMinutes(in: "timer 10 20") == nil)
        #expect(AssistantCommand.timerMinutes(in: "timer pro 10") == nil)
        #expect(AssistantCommand.timerMinutes(in: "timer 0") == nil)
        #expect(AssistantCommand.timerMinutes(in: "timer 2000 h") == nil)
    }

    @Test func settingsPanesMatchTheirSynonymsAndOpenTheirLink() async {
        let recorder = SystemRecorder()
        let model = model(stubSources(panes: await SystemSettingsPane.table()), recorder: recorder)
        var closed = false
        model.onClose = { closed = true }
        func firstPane(_ query: String) async -> String? {
            model.query = query
            await model.settle()
            return model.rows.lazy.compactMap { if case .settingsPane(let pane) = $0 { pane.title } else { nil } }.first
        }
        model.open(.system)
        await model.settle()
        #expect(await firstPane("hot corners") == "Desktop & Dock")
        #expect(await firstPane("dock") == "Desktop & Dock")
        #expect(await firstPane("sound") == "Sound")
        #expect(await firstPane("webcam") == "Camera Access")
        #expect(await firstPane("filevault") == "FileVault")
        model.query = "webcam"
        model.select(model.rows.first { if case .settingsPane = $0 { true } else { false } }!)
        model.activateSelection()
        #expect(recorder.calls.last == "open x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?Privacy_Camera")
        #expect(closed)
        // Every pane has a working link and a distinct place.
        let table = await SystemSettingsPane.table()
        #expect(table.count >= 55 && Set(table.map(\.id)).count == table.count && table.allSatisfy { $0.url != nil })
    }

    @Test func windowsSwitchHideAndQuit() async {
        let recorder = SystemRecorder()
        let model = model(stubSources(windows: Self.windows), recorder: recorder)
        var closed = false
        model.onClose = { closed = true }
        model.open(.windows)
        await model.settle()
        #expect(model.rows == Self.windows.map(AssistantRow.window))
        model.query = "git"
        #expect(model.rows == [.window(Self.windows[1])])
        // By the app's name too.
        model.query = "finder"
        #expect(model.rows == [.window(Self.windows[2])])
        model.query = "saf"
        model.moveSelection(by: 0)
        #expect(model.hideSelectedApp() && !closed)
        #expect(model.quitSelectedApp())
        #expect(recorder.calls == ["hide 11", "quit 11"])
        // The quit app's rows go at once.
        #expect(model.rows.isEmpty)
        model.query = ""
        model.activateSelection()
        #expect(recorder.calls.last == "switch 22:0" && closed)
        // Other rows leave ⌘H and ⌘Q to the panel.
        model.open(.system)
        #expect(!model.hideSelectedApp() && !model.quitSelectedApp())
    }

    @Test func emojiAreFoundByAliasAndNameAndPaste() async throws {
        let table = await EmojiTable.build()
        let characters = Set(table.map(\.character))
        #expect(table.count > 1000)
        // Every alias names an emoji the table has.
        #expect(EmojiTable.aliases.keys.allSatisfy { characters.contains($0) })
        #expect(characters.isSuperset(of: ["😂", "❤️", "🇭🇺", "❤️‍🔥"]))
        let model = model(stubSources(emoji: table))
        var pasted: ClipboardItem?
        model.onPaste = { item, _ in pasted = item }
        model.open(.emoji)
        await model.settle()
        func first(_ query: String) -> String? {
            model.query = query
            if case .emoji(let emoji) = model.rows.first { return emoji.character }
            return nil
        }
        #expect(first("thumbs up") == "👍")
        #expect(first("ok") == "👌")
        #expect(first("fire") == "🔥")
        #expect(first("heart") == "❤️")
        #expect(first("hungary") == "🇭🇺")
        model.query = "laugh"
        #expect(model.rows.contains(.emoji(try #require(table.first { $0.character == "😂" }))))
        model.activateSelection()
        #expect(pasted?.text == "😂" || pasted?.text == "🤣")
    }

    @Test func rootMixesInTheBestOfEachKindInOrder() async {
        let sources = stubSources(apps: ["Wireless Diagnostics"], panes: await SystemSettingsPane.table(),
                                  windows: [AssistantWindow(pid: 5, appName: "Notes", appPath: "/System/Applications/Notes.app", title: "Wiki draft")],
                                  emoji: [AssistantEmoji(character: "🧙", name: "mage", aliases: ["wizard"])])
        let model = model(sources)
        model.query = "wi"
        await model.settle()
        let rows = model.rows
        func kind(_ row: AssistantRow) -> Int? {
            switch row {
            case .hit: 0
            case .command: 1
            case .settingsPane: 2
            case .window: 3
            case .emoji: 4
            case .searchWeb: 5
            default: nil
            }
        }
        let kinds = rows.compactMap(kind)
        #expect(kinds == kinds.sorted() && Set(kinds) == [0, 1, 2, 3, 4, 5], "\(rows.map(\.id))")
        // No more of each than "results of each kind" and the root's limit allow.
        #expect(kinds.filter { $0 == 2 }.count == AssistantModel.rootActionLimit)
        var settings = SiriSettings()
        settings.resultsPerKind = 1
        settings.showsEmoji = false
        model.settings = { settings }
        #expect(model.rows.compactMap(kind).filter { $0 == 2 }.count == 1)
        #expect(!model.rows.contains { if case .emoji = $0 { true } else { false } })
    }

    @Test func rowsAreComposedOncePerQueryAcrossHovers() async {
        let model = model(stubSources(apps: ["Mail", "Maps"]))
        model.query = "ma"
        await model.settle()
        func storage(_ rows: [AssistantRow]) -> UnsafeRawPointer? { rows.withUnsafeBufferPointer { UnsafeRawPointer($0.baseAddress) } }
        let before = model.rows
        for row in before { model.select(row) }
        // The same rows, not composed again: the very same storage.
        #expect(storage(model.rows) == storage(before))
        model.query = "mai"
        await model.settle()
        #expect(storage(model.rows) != storage(before))
    }
}

/// What the root's search reads per opening: running apps without Accessibility, the emoji table once.
@MainActor @Suite struct AssistantReadsTests {
    nonisolated static let apps = [AssistantWindow(pid: 11, appName: "Safari", appPath: "/Applications/Safari.app")]
    nonisolated static let titled = [AssistantWindow(pid: 11, appName: "Safari", appPath: "/Applications/Safari.app", title: "Apple", index: 0)]

    @Test func rootListsRunningAppsWithoutAccessibilityAndBuildsEmojiOnce() async {
        let titleReads = Mutex<[Bool]>([])
        let emojiBuilds = Mutex(0)
        var sources = stubSources()
        sources.windows = { titles in
            titleReads.withLock { $0.append(titles) }
            return titles ? Self.titled : Self.apps
        }
        sources.emoji = {
            emojiBuilds.withLock { $0 += 1 }
            return [AssistantEmoji(character: "🧭", name: "compass", aliases: ["safari"])]
        }
        let model = AssistantModel(defaults: UserDefaults(suiteName: "AssistantReadsTests.\(UUID().uuidString)")!, sources: sources)
        model.begin()
        for query in ["sa", "saf", "safa", "safari"] {
            model.query = query
            await model.settle()
        }
        #expect(model.rows.contains(.window(Self.apps[0])))
        #expect(titleReads.withLock { $0 } == [false])
        #expect(emojiBuilds.withLock { $0 } == 1)
        // ⌘6 reads the titles.
        model.open(.windows)
        await model.settle()
        #expect(model.rows == Self.titled.map(AssistantRow.window))
        #expect(titleReads.withLock { $0 } == [false, true])
        // The running apps go with the opening; the table is kept a while (`AssistantKeepTests`),
        // so an opening right after builds none.
        model.end()
        #expect(model.windows == nil && model.emoji != nil)
        model.begin()
        model.query = "sa"
        await model.settle()
        #expect(emojiBuilds.withLock { $0 } == 1)
        #expect(titleReads.withLock { $0 } == [false, true, false])
        model.end()
    }

    @Test func otherRowsNeverWaitForTheRunningApps() async {
        var sources = stubSources(shortcuts: ["Wiki"], panes: await SystemSettingsPane.table(),
                                  emoji: [AssistantEmoji(character: "🧙", name: "mage", aliases: ["wizard"])])
        sources.windows = { _ in
            try? await Task.sleep(for: .seconds(3))
            return AssistantReadsTests.apps
        }
        let model = AssistantModel(defaults: UserDefaults(suiteName: "AssistantReadsTests.\(UUID().uuidString)")!, sources: sources)
        model.begin()
        model.query = "wi"
        // Polled rather than a fixed wait: under a loaded full-suite run the search can land late,
        // but always well before the 3 s the windows take.
        for _ in 0..<48 where model.settingsPanes == nil || model.shortcuts == nil || model.emoji == nil {
            try? await Task.sleep(for: .milliseconds(50))
        }
        #expect(model.windows == nil)
        #expect(model.settingsPanes != nil && model.shortcuts != nil && model.emoji != nil)
        model.end()
    }
}

/// Return, clicks and ⌘H/⌘Q act only on what the user can see and meant.
@MainActor @Suite struct AssistantIntentTests {
    func model(_ sources: AssistantSources = stubSources(), recorder: SystemRecorder) -> AssistantModel {
        let model = AssistantModel(defaults: UserDefaults(suiteName: "AssistantIntentTests.\(UUID().uuidString)")!, sources: sources)
        model.system = recorder.system
        // Never before the search lands (the slow-search test sets it back): every main-actor suite
        // shares one thread, so under a full run 10 s of wall clock passed before the stub search
        // had its turn, and Return went to the switch.
        model.returnWait = .seconds(3600)
        model.begin()
        return model
    }

    static func hitURL(_ app: String) -> String { URL(fileURLWithPath: "/stub/app/\(app)").absoluteString }

    @Test func returnRightAfterTypingWaitsForTheQuerysResults() async {
        // Before the apps land the first row is a switch or a Mac command; after, an app.
        for (query, app) in [("blu", "Bluebook"), ("mic", "Microsoft Word"), ("sle", "Sleep Cycle"), ("lo", "Logic Pro")] {
            let recorder = SystemRecorder()
            recorder.states[.control(.bluetooth)] = true
            recorder.states[.control(.microphone)] = true
            let model = model(stubSources(apps: [app]), recorder: recorder)
            model.query = query
            model.activateSelection()
            #expect(!recorder.calls.contains { $0.hasPrefix("set") || $0.hasPrefix("run") || $0.hasPrefix("open") }, "\(query)")
            await model.settle()
            let acted = recorder.calls.filter { !$0.hasPrefix("state") }
            #expect(acted == ["open \(Self.hitURL(app))"], "\(query): \(acted)")
        }
    }

    @Test func returnOnASwitchRunsOnceItsResultsLandedAndItIsStillFirst() async {
        let recorder = SystemRecorder()
        recorder.states[.control(.bluetooth)] = true
        let model = model(recorder: recorder)
        model.query = "bluetooth"
        model.activateSelection()
        #expect(!recorder.calls.contains("set bluetooth false"))
        await model.settle()
        #expect(recorder.calls.last == "set bluetooth false")
    }

    @Test func aSlowSearchLetsReturnGoAfterItsWaitButNeverToASwitch() async {
        var sources = stubSources(apps: ["Bluebook"])
        let fast = sources.apps
        sources.apps = { query, limit in
            // Never lands while the test runs (a new query or `end()` cancels it).
            try? await Task.sleep(for: .seconds(30))
            return await fast(query, limit)
        }
        let recorder = SystemRecorder()
        recorder.states[.control(.bluetooth)] = true
        let model = model(sources, recorder: recorder)
        model.returnWait = .milliseconds(400)
        var commands: [AppCommand] = []
        model.onCommand = { commands.append($0) }
        model.query = "open island"
        model.activateSelection()
        #expect(commands.isEmpty)
        for _ in 0..<50 where commands.isEmpty { try? await Task.sleep(for: .milliseconds(100)) }
        #expect(commands == [.open(.home)])
        model.query = "blu"
        #expect(model.rows.first == .command(.control(.bluetooth)))
        model.activateSelection()
        try? await Task.sleep(for: .seconds(1))
        #expect(!recorder.calls.contains { $0.hasPrefix("set") })
        model.end()
    }

    @Test func emptyTrashIsConfirmedOnlyByAReturnAfterAPause() async {
        let recorder = SystemRecorder()
        let model = model(recorder: recorder)
        let trash = AssistantRow.command(.mac(.emptyTrash))
        model.open(.system)
        // A double click arms it, and never empties.
        model.perform(trash)
        model.perform(trash)
        #expect(model.confirming == trash.id && !recorder.calls.contains("run emptyTrash"))
        // A Return at once is the same double press.
        model.select(trash)
        model.activateSelection()
        #expect(!recorder.calls.contains("run emptyTrash"))
        try? await Task.sleep(for: .milliseconds(450))
        // A click after the pause still does not.
        model.perform(trash)
        #expect(model.confirming == trash.id && !recorder.calls.contains("run emptyTrash"))
        model.activateSelection()
        #expect(recorder.calls.last == "run emptyTrash" && model.confirming == nil)
    }

    @Test func hideAndQuitNeedARowTheUserChose() async {
        let recorder = SystemRecorder()
        let model = model(stubSources(windows: AssistantReachTests.windows), recorder: recorder)
        model.open(.windows)
        await model.settle()
        // The first row is only where the list starts.
        #expect(!model.hideSelectedApp() && !model.quitSelectedApp())
        model.query = "saf"
        #expect(!model.hideSelectedApp() && !model.quitSelectedApp())
        #expect(recorder.calls.isEmpty)
        model.moveSelection(by: 1)
        #expect(model.hideSelectedApp())
        model.query = ""
        model.select(.window(AssistantReachTests.windows[0]))
        #expect(model.quitSelectedApp())
        #expect(recorder.calls == ["hide 11", "quit 11"])
        // The row the list falls back to after a quit was not chosen.
        #expect(model.rows == [.window(AssistantReachTests.windows[2])])
        #expect(!model.quitSelectedApp())
    }
}
