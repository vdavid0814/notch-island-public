import Foundation
import Testing
@testable import NotchIslandKit

@MainActor @Suite struct AppSettingsStoreTests {
    private func defaults() -> UserDefaults { UserDefaults(suiteName: "AppSettingsStoreTests.\(UUID().uuidString)")! }

    @Test func onlyChoicesCountAsSettings() {
        for key in ["ni2.theme", "ni2.siri", "ni2.header", "ni2.widgetBoard", "ni2.widgetBoard.page.ABC", "ni2.anchor.size", "ni2.diagnostics.detailed"] {
            #expect(AppSettingsStore.isSetting(key), "\(key)")
        }
        for key in ["recentColors", "ni2.notchStyles", "ni2.widgetVersions", "ni2.appSettings", "ni2.appSettings.pending", "ni2.shelf",
                    "ni2.battery", "ni2.diagnostics.install", "ni2.telemetry.crashTimes", "ni2.widgetBoard.v2backup", "ni2.settings.pane",
                    SettingsTour.versionKey, SettingsTour.restoreKey] {
            #expect(!AppSettingsStore.isSetting(key), "\(key)")
        }
    }

    @Test func openingPutsBackWhatWasSavedAndNothingElse() throws {
        let defaults = defaults()
        defaults.set("fade", forKey: "ni2.glassStyle")
        defaults.set(0.98, forKey: "ni2.nowPlayingWidth")
        defaults.set(Data([1, 2]), forKey: "ni2.notchStyles")
        let store = AppSettingsStore(defaults: defaults)
        let saved = try #require(store.save())
        #expect(saved.name == "Settings 1" && store.isCurrent(saved))

        defaults.set("black", forKey: "ni2.glassStyle")
        defaults.set(true, forKey: "ni2.widgetBoard.page.New")
        defaults.set(Data([3]), forKey: "ni2.notchStyles")
        #expect(!store.isCurrent(saved))

        store.openAtNextLaunch(saved)
        // Nothing yet: the next launch does it.
        #expect(defaults.string(forKey: "ni2.glassStyle") == "black")
        AppSettingsStore.applyPending(defaults: defaults)
        #expect(defaults.string(forKey: "ni2.glassStyle") == "fade")
        #expect(defaults.double(forKey: "ni2.nowPlayingWidth") == 0.98)
        #expect(defaults.object(forKey: "ni2.widgetBoard.page.New") == nil)
        #expect(defaults.data(forKey: "ni2.notchStyles") == Data([3]))
        #expect(defaults.string(forKey: AppSettingsStore.pendingKey) == nil)
        // Once.
        defaults.set("black", forKey: "ni2.glassStyle")
        AppSettingsStore.applyPending(defaults: defaults)
        #expect(defaults.string(forKey: "ni2.glassStyle") == "black")
    }

    /// The settings from before the tour, put back after it, leave the tour marked as had: put back
    /// without it, it would start again at every launch.
    @Test func puttingBackKeepsTheTourHad() throws {
        let defaults = defaults()
        defaults.set("fade", forKey: "ni2.glassStyle")
        let store = AppSettingsStore(defaults: defaults)
        let before = try #require(store.save(name: "Before the Tour"))
        defaults.set(SettingsTour.version, forKey: SettingsTour.versionKey)
        defaults.set(before.id.uuidString, forKey: SettingsTour.restoreKey)
        defaults.set("black", forKey: "ni2.glassStyle")
        store.openAtNextLaunch(before)
        AppSettingsStore.applyPending(defaults: defaults)
        #expect(defaults.string(forKey: "ni2.glassStyle") == "fade")
        #expect(defaults.integer(forKey: SettingsTour.versionKey) == SettingsTour.version)
    }

    /// The app quit in the tour (its end never put the settings back): the next launch does, once.
    @Test func aTourNeverEndedPutsItsSettingsBackAtTheNextLaunch() throws {
        let defaults = defaults()
        defaults.set("fade", forKey: "ni2.glassStyle")
        let store = AppSettingsStore(defaults: defaults)
        let before = try #require(store.save(name: "Before the Tour"))
        defaults.set(SettingsTour.version, forKey: SettingsTour.versionKey)
        defaults.set(before.id.uuidString, forKey: SettingsTour.restoreKey)
        // What the tour did before the app quit.
        defaults.set("black", forKey: "ni2.glassStyle")
        defaults.set(Data([1]), forKey: "ni2.widgetBoard")
        AppSettingsStore.applyPending(defaults: defaults)
        #expect(defaults.string(forKey: "ni2.glassStyle") == "fade")
        #expect(defaults.object(forKey: "ni2.widgetBoard") == nil)
        #expect(defaults.string(forKey: SettingsTour.restoreKey) == nil)
        #expect(defaults.integer(forKey: SettingsTour.versionKey) == SettingsTour.version)
        // Once: what is set after it stays.
        defaults.set("black", forKey: "ni2.glassStyle")
        AppSettingsStore.applyPending(defaults: defaults)
        #expect(defaults.string(forKey: "ni2.glassStyle") == "black")
    }

    /// Other settings asked for since go before an unfinished tour's, which no longer wait.
    @Test func settingsAskedForGoBeforeAnUnfinishedTours() throws {
        let defaults = defaults()
        defaults.set("fade", forKey: "ni2.glassStyle")
        let store = AppSettingsStore(defaults: defaults)
        let before = try #require(store.save(name: "Before the Tour"))
        defaults.set(before.id.uuidString, forKey: SettingsTour.restoreKey)
        defaults.set("liquidGlass", forKey: "ni2.glassStyle")
        let other = try #require(store.save())
        defaults.set("black", forKey: "ni2.glassStyle")
        store.openAtNextLaunch(other)
        AppSettingsStore.applyPending(defaults: defaults)
        #expect(defaults.string(forKey: "ni2.glassStyle") == "liquidGlass")
        #expect(defaults.string(forKey: SettingsTour.restoreKey) == nil)
        AppSettingsStore.applyPending(defaults: defaults)
        #expect(defaults.string(forKey: "ni2.glassStyle") == "liquidGlass")
    }

    /// A tour's settings that are gone (deleted among the saved ones) change nothing.
    @Test func anUnfinishedTourWithoutItsSettingsChangesNothing() {
        let defaults = defaults()
        defaults.set("black", forKey: "ni2.glassStyle")
        defaults.set(UUID().uuidString, forKey: SettingsTour.restoreKey)
        AppSettingsStore.applyPending(defaults: defaults)
        #expect(defaults.string(forKey: "ni2.glassStyle") == "black")
        #expect(defaults.string(forKey: SettingsTour.restoreKey) == nil)
    }

    /// The oldest of as many as are kept, opened: what is set now takes the place of none it needs.
    @Test func openingTheOldestKeepsItUntilItIsOpened() throws {
        let defaults = defaults()
        let store = AppSettingsStore(defaults: defaults), start = Date(timeIntervalSince1970: 1_000_000)
        for index in 0..<AppSettingsStore.limit {
            defaults.set("style \(index)", forKey: "ni2.glassStyle")
            store.save(now: start.addingTimeInterval(Double(index)))
        }
        defaults.set("now", forKey: "ni2.glassStyle")
        let oldest = try #require(store.newestFirst.last)
        store.openAtNextLaunch(oldest)
        #expect(store.saved.contains(oldest) && store.saved.contains(where: { $0.isAutomatic }))
        AppSettingsStore.applyPending(defaults: defaults)
        #expect(defaults.string(forKey: "ni2.glassStyle") == "style 0")
        // Opened, it is the oldest again: the next save lets it go.
        let reopened = AppSettingsStore(defaults: defaults)
        reopened.save()
        #expect(reopened.saved.count == AppSettingsStore.limit && !reopened.saved.contains(oldest))
    }

    /// What was set before is kept, in the place of the last one kept so.
    @Test func openingKeepsWhatWasSetToComeBackTo() throws {
        let defaults = defaults()
        defaults.set("fade", forKey: "ni2.glassStyle")
        let store = AppSettingsStore(defaults: defaults)
        let first = try #require(store.save())
        defaults.set("black", forKey: "ni2.glassStyle")
        store.openAtNextLaunch(first)
        #expect(store.saved.count == 2 && store.saved.filter({ $0.isAutomatic }).count == 1)
        AppSettingsStore.applyPending(defaults: defaults)
        defaults.set("liquidGlass", forKey: "ni2.glassStyle")
        store.openAtNextLaunch(first)
        #expect(store.saved.count == 2 && store.saved.filter({ $0.isAutomatic }).count == 1)
        // Renamed, it is the user's: kept.
        let automatic = try #require(store.saved.first(where: { $0.isAutomatic }))
        store.rename(automatic.id, to: "Mine")
        #expect(!store.saved.contains(where: { $0.isAutomatic }))
    }
}
