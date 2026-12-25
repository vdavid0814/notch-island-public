import Foundation
import Testing
@testable import NotchIslandKit

/// Nothing the user saved is lost because this version cannot read it: an older app opened after a newer one, a damaged value.
@MainActor @Suite struct SavedValuesTests {
    /// Defaults of their own, removed when done.
    private func scratch(_ body: (UserDefaults) throws -> Void) rethrows {
        let name = "SavedValuesTests.\(UUID().uuidString)", defaults = UserDefaults(suiteName: name)!
        defer { UserDefaults.standard.removePersistentDomain(forName: name) }
        try body(defaults)
    }

    /// `value` as JSON, with what `later` puts in it: something this version does not know.
    private func stored(_ value: some Encodable, _ later: (inout [String: Any]) -> Void) throws -> [String: Any] {
        var object = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(value)) as? [String: Any])
        later(&object)
        return object
    }

    private func list(_ key: String, in defaults: UserDefaults) throws -> [[String: Any]] {
        let data = try #require(defaults.data(forKey: key))
        return try #require(JSONSerialization.jsonObject(with: data) as? [[String: Any]])
    }

    private func widget(_ kind: IslandWidgetKind = .stopwatch) -> IslandWidget {
        IslandWidget(kind: kind, frame: GridRect(column: 0, row: 0, width: 5, height: 1), options: kind.defaultOptions, id: WidgetID())
    }

    private func style(_ name: String) -> NotchStyle {
        NotchStyle(name: name, panel: PanelSettings(), scale: .compact, header: .standard, boards: [ExpandedPage.home.rawValue: .standard])
    }

    // MARK: Lists

    /// One version of a widget this app does not know: the others are there, and a save writes it back as it was.
    @Test func aWidgetVersionThatCannotBeReadStaysWithTheOthers() throws {
        try scratch { defaults in
            let known = WidgetVersion(name: "Version 1", widget: widget())
            let later = try stored(WidgetVersion(name: "Later", widget: widget())) { object in
                object["widget"] = ["kind": "hologram", "frame": ["column": 0, "row": 0, "width": 2, "height": 1], "beam": [1.5, 2]] as [String: Any]
            }
            defaults.set(try JSONSerialization.data(withJSONObject: [later, stored(known) { _ in }]), forKey: WidgetVersionStore.key)

            let store = WidgetVersionStore(defaults: defaults)
            #expect(store.versions == [known])
            store.save(widget())
            store.rename(known.id, to: "Mine")
            store.deleteAll(of: .stopwatch)
            let left = try list(WidgetVersionStore.key, in: defaults)
            #expect(left.count == 1 && left.first.map { NSDictionary(dictionary: $0).isEqual(to: later) } == true)
            #expect(WidgetVersionStore(defaults: defaults).versions.isEmpty)
        }
    }

    @Test func aNotchStyleThatCannotBeReadStaysWithTheOthers() throws {
        try scratch { defaults in
            let known = style("Mine")
            let later = try stored(style("Later")) { $0["scale"] = "gigantic" }
            defaults.set(try JSONSerialization.data(withJSONObject: [later, stored(known) { _ in }]), forKey: NotchStyleStore.key)

            let store = NotchStyleStore(defaults: defaults)
            #expect(store.styles.map(\.id) == [known.id])
            store.save(style(""))
            let names = try list(NotchStyleStore.key, in: defaults).compactMap { $0["name"] as? String }
            #expect(names == ["Mine", "Style 1", "Later"])
            #expect(try list(NotchStyleStore.key, in: defaults).last?["scale"] as? String == "gigantic")
        }
    }

    /// Opened at the next launch all the same, beside one that cannot be read.
    @Test func savedSettingsOpenBesideOnesThatCannotBeRead() throws {
        try scratch { defaults in
            defaults.set("fade", forKey: "ni2.glassStyle")
            let first = AppSettingsStore(defaults: defaults), saved = try #require(first.save())
            let list = try list(AppSettingsStore.key, in: defaults) + [["name": "Later", "sections": [1, 2]]]
            defaults.set(try JSONSerialization.data(withJSONObject: list), forKey: AppSettingsStore.key)
            defaults.set("black", forKey: "ni2.glassStyle")

            let store = AppSettingsStore(defaults: defaults)
            #expect(store.saved.map(\.id) == [saved.id])
            store.openAtNextLaunch(saved)
            AppSettingsStore.applyPending(defaults: defaults)
            #expect(defaults.string(forKey: "ni2.glassStyle") == "fade")
            #expect(try self.list(AppSettingsStore.key, in: defaults).contains { $0["name"] as? String == "Later" })
        }
    }

    // MARK: Whole values

    /// A value that is no list at all stays under a key of its own before the first save goes over it: each such value once,
    /// and none over another.
    @Test func aDamagedValueIsKeptBeforeItIsWrittenOver() throws {
        scratch { defaults in
            let key = NotchStyleStore.key, damaged = Data("{\"styles\":[".utf8), other = Data("never a list".utf8)
            defaults.set(damaged, forKey: key)
            #expect(NotchStyleStore(defaults: defaults).styles.isEmpty)
            NotchStyleStore(defaults: defaults).save(style("New"))
            #expect(defaults.data(forKey: UserDefaults.unreadableKey(key)) == damaged)
            #expect(defaults.data(forKey: UserDefaults.unreadableKey(key, 2)) == nil)
            #expect(NotchStyleStore(defaults: defaults).styles.map(\.name) == ["New"])

            defaults.set(other, forKey: key)
            _ = NotchStyleStore(defaults: defaults)
            #expect(defaults.data(forKey: UserDefaults.unreadableKey(key)) == damaged)
            #expect(defaults.data(forKey: UserDefaults.unreadableKey(key, 2)) == other)
        }
    }

    /// No setting of the app's: neither saved with them nor taken away as others are opened. And no page's board.
    @Test func whatIsKeptIsNoSetting() {
        for key in [WidgetStore.key, WidgetPages.key(for: .newCustom()), NotchStyleStore.key, "ni2.header"] {
            #expect(!AppSettingsStore.isSetting(UserDefaults.unreadableKey(key)))
            #expect(!UserDefaults.unreadableKey(key).hasPrefix(WidgetStore.key))
        }
    }

    // MARK: Boards

    /// A board that cannot be read: a page's under a key of its own, not in the place of home's from before version 3.
    @Test func anUnreadableBoardIsKept() throws {
        try scratch { defaults in
            let old = Data(WidgetMigrationTests.version2.utf8), damaged = Data("[1,2".utf8)
            let pageKey = WidgetPages.key(for: .newCustom())
            defaults.set(damaged, forKey: pageKey)
            defaults.set(old, forKey: WidgetStore.key)
            let page = WidgetStore(defaults: defaults, key: pageKey, seed: WidgetBoard(widgets: [])), home = WidgetStore(defaults: defaults)
            for store in [page, home] {
                store.add(.wifi)
                store.flush()
            }
            #expect(defaults.data(forKey: UserDefaults.unreadableKey(pageKey)) == damaged)
            #expect(defaults.data(forKey: WidgetMigration.backupKey) == old)
            #expect(WidgetStore(defaults: defaults, key: pageKey).board.widgets.map(\.kind) == [.wifi])
        }
    }

    /// A widget of a kind this version has, stored in a way it cannot read, is kept as one of a kind it has not.
    @Test func aWidgetStoredOtherwiseIsKept() throws {
        let json = #"{"version":4,"widgets":[{"kind":"wifi","frame":{"column":0,"row":0,"width":2,"height":1},"options":[]},{"kind":"timer","place":"wide"}]}"#
        let board = try JSONDecoder().decode(WidgetBoard.self, from: Data(json.utf8))
        #expect(board.widgets.map(\.kind) == [.wifi])
        #expect(board.foreign == [.object(["kind": .string("timer"), "place": .string("wide")])])
        let again = try JSONDecoder().decode(WidgetBoard.self, from: JSONEncoder().encode(board))
        #expect(again == board)
    }

    // MARK: The user's pages

    /// A page this version cannot read, or a top bar it cannot: neither goes, nor the board of any page the user did not take
    /// away, at launch or as another page goes.
    @Test func pagesThatCannotBeReadKeepTheirBoards() throws {
        try scratch { defaults in
            var header = HeaderLayout.standard
            let added = [header.addCustomPage(title: "Work"), header.addCustomPage(title: "Home")]
            let kept = try #require(added[0]), gone = try #require(added[1])
            let later = ExpandedPage.newCustom()
            var object = try stored(header) { _ in }
            object["customPages"] = try #require(object["customPages"] as? [Any]) + [["page": later.rawValue, "name": "Later"]]
            defaults.set(try JSONSerialization.data(withJSONObject: object), forKey: "ni2.header")
            let board = try JSONEncoder().encode(WidgetBoard.standard)
            for page in [kept, gone, later] { defaults.set(board, forKey: WidgetPages.key(for: page)) }

            let preferences = Preferences(defaults: defaults)
            #expect(preferences.header.customPages.map(\.page) == [kept, gone])
            let pages = WidgetPages(home: WidgetStore(defaults: defaults), defaults: defaults)
            pages.sync(preferences.header.orderedPages)
            #expect(defaults.data(forKey: WidgetPages.key(for: later)) == board)

            preferences.header.removeCustomPage(gone)
            pages.sync(preferences.header.orderedPages)
            #expect(defaults.data(forKey: WidgetPages.key(for: gone)) == nil)
            #expect(defaults.data(forKey: WidgetPages.key(for: kept)) == board)
            #expect(defaults.data(forKey: WidgetPages.key(for: later)) == board)

            // Written back as it was; a saved style's bar does not take it away either.
            let page = JSONValue.object(["page": .string(later.rawValue), "name": .string("Later")])
            #expect(Preferences(defaults: defaults).header.unreadPages == [page])
            preferences.header = HeaderLayout.standard.replacing(preferences.header)
            let again = Preferences(defaults: defaults).header
            #expect(again.unreadPages == [page] && again.customPages.isEmpty)
            #expect(again.replacing(again) == again)
        }
    }

    @Test func anUnreadableTopBarIsKeptWithEveryBoard() throws {
        try scratch { defaults in
            let damaged = Data("[\"a bar\"]".utf8), board = try JSONEncoder().encode(WidgetBoard.standard), page = ExpandedPage.newCustom()
            defaults.set(damaged, forKey: "ni2.header")
            defaults.set(Data("7".utf8), forKey: "ni2.pageSizes")
            defaults.set(board, forKey: WidgetPages.key(for: page))
            let preferences = Preferences(defaults: defaults)
            #expect(preferences.header == .standard && preferences.pageSizes.isEmpty)
            WidgetPages(home: WidgetStore(defaults: defaults), defaults: defaults).sync(preferences.header.orderedPages)
            _ = preferences.header.addCustomPage(title: "New")
            #expect(defaults.data(forKey: UserDefaults.unreadableKey("ni2.header")) == damaged)
            #expect(defaults.data(forKey: UserDefaults.unreadableKey("ni2.pageSizes")) == Data("7".utf8))
            #expect(defaults.data(forKey: WidgetPages.key(for: page)) == board)
        }
    }

    // MARK: Names

    /// A name typed by hand may end in the largest number there is: none comes after it.
    @Test func theNextNameCountsPastAnyNumber() {
        #expect([Int]().nextFree == 1 && [2, 7, 3].nextFree == 8)
        #expect([2, .max].nextFree == 3 && [Int.max - 1].nextFree == .max)
        scratch { defaults in
            let styles = NotchStyleStore(defaults: defaults), versions = WidgetVersionStore(defaults: defaults)
            styles.save(style("Style \(Int.max)"))
            versions.save(widget(), name: "Version \(Int.max)")
            #expect(styles.save(style("")).name == "Style 1")
            #expect(versions.save(widget()).name == "Version 1")
            _ = AppSettingsStore(defaults: defaults).save(name: "Settings \(Int.max)")
            #expect(AppSettingsStore(defaults: defaults).nextName == "Settings 1")
        }
    }
}
