import Foundation
import Testing
@testable import NotchIslandKit

/// What the app remembers for itself is no setting, and its own copies push none of the user's out.
@MainActor @Suite struct SavedSettingsRecordsTests {
    private static let records: [String: Any] = [
        "ni2.musicNotifications.saved": "true", AppUpdater.dismissedKey: "0.9.4", AppUpdater.checksPerDayKey: 4, AssistantModel.filesKey: true,
    ]

    private func defaults() -> UserDefaults { UserDefaults(suiteName: "SavedSettingsRecordsTests.\(UUID().uuidString)")! }

    private func fill(_ store: AppSettingsStore, _ defaults: UserDefaults) {
        for index in 0..<AppSettingsStore.limit {
            defaults.set("style \(index)", forKey: "ni2.glassStyle")
            store.save(now: Date(timeIntervalSince1970: 1_000_000 + Double(index)))
        }
    }

    @Test func recordsAreNotSaved() throws {
        let defaults = defaults()
        defaults.set("fade", forKey: "ni2.glassStyle")
        for (key, value) in Self.records { defaults.set(value, forKey: key) }
        let saved = try #require(AppSettingsStore(defaults: defaults).save())
        let values = try #require(try PropertyListSerialization.propertyList(from: saved.values, format: nil) as? [String: Any])
        #expect(values["ni2.glassStyle"] as? String == "fade")
        for key in Self.records.keys { #expect(values[key] == nil, "\(key)") }
    }

    /// Settings saved by an earlier version hold the records: they still read as the current ones, and opening them writes
    /// none back and takes none away.
    @Test func recordsInOldSavedSettingsStayThere() throws {
        let defaults = defaults()
        var values = Self.records
        values["ni2.glassStyle"] = "fade"
        let old = SavedAppSettings(id: UUID(), name: "Old", date: .now,
                                   values: try PropertyListSerialization.data(fromPropertyList: values, format: .binary, options: 0))
        defaults.set(try JSONEncoder().encode([old]), forKey: AppSettingsStore.key)
        defaults.set("fade", forKey: "ni2.glassStyle")
        defaults.set("0.9.5", forKey: AppUpdater.dismissedKey)
        let store = AppSettingsStore(defaults: defaults)
        let read = try #require(store.saved.first)
        #expect(store.isCurrent(read))

        defaults.set("black", forKey: "ni2.glassStyle")
        store.openAtNextLaunch(read)
        AppSettingsStore.applyPending(defaults: defaults)
        #expect(defaults.string(forKey: "ni2.glassStyle") == "fade")
        #expect(defaults.string(forKey: AppUpdater.dismissedKey) == "0.9.5")
        #expect(defaults.object(forKey: "ni2.musicNotifications.saved") == nil)
        #expect(defaults.object(forKey: AssistantModel.filesKey) == nil)
    }

    @Test func theToursCopyPushesNoneOut() throws {
        let defaults = defaults(), store = AppSettingsStore(defaults: defaults)
        fill(store, defaults)
        let users = store.saved
        let copy = try #require(store.save(name: "Before the Tour"))
        #expect(users.allSatisfy(store.saved.contains))
        // Nor when the user saves again after it: the copy goes, and one for the one saved.
        store.save()
        #expect(store.saved.count == AppSettingsStore.limit && !store.saved.contains(copy))
        #expect(users.dropFirst().allSatisfy(store.saved.contains))
    }

    /// Saved in the tour: the copy its end puts back is still needed.
    @Test func aCopyStillToBePutBackStays() throws {
        let defaults = defaults(), store = AppSettingsStore(defaults: defaults)
        fill(store, defaults)
        let copy = try #require(store.save(name: "Before the Tour"))
        defaults.set(copy.id.uuidString, forKey: SettingsTour.restoreKey)
        store.save()
        #expect(store.saved.contains(copy) && store.saved.count == AppSettingsStore.limit)
    }

    /// Tour after tour: the app's own copies do not pile up past the limit.
    @Test func theAppsCopiesDoNotPileUp() {
        let defaults = defaults(), store = AppSettingsStore(defaults: defaults)
        fill(store, defaults)
        for _ in 0..<5 { store.save(name: "Before the Tour") }
        #expect(store.saved.count == AppSettingsStore.limit + 1)
    }
}
