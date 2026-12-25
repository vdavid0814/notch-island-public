import Foundation
import Observation

/// Every setting of the app as it stood, saved to come back to (General's Save App Settings): the
/// `ni2.` defaults that are choices of the user's, boards and top bar included, under a name.
nonisolated struct SavedAppSettings: Sendable, Codable, Equatable, Identifiable {
    let id: UUID
    var name: String
    let date: Date
    /// The values, as a property list.
    let values: Data
    /// Kept by the app itself, to come back to: before another was opened, before the tour.
    var isAutomatic = false
}

/// The saved settings, as JSON under `ni2.appSettings`. Opening one quits the app: every part reads
/// its settings as it starts, so they are put in place at the next launch, before anything has read
/// them (`applyPending`).
@Observable final class AppSettingsStore {
    nonisolated static let key = "ni2.appSettings"
    /// What the next launch is to open.
    nonisolated static let pendingKey = "ni2.appSettings.pending"
    /// Past this the oldest go as the user saves another (`trim`).
    static let limit = 30

    private(set) var saved: [SavedAppSettings]

    @ObservationIgnored private let defaults: UserDefaults
    /// The ones this version cannot read, written back as they were.
    @ObservationIgnored private let unread: [JSONValue]

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        (saved, unread) = defaults.savedList(of: SavedAppSettings.self, forKey: Self.key)
    }

    /// What is kept in the defaults but is no setting: lists saved on purpose, records, what the app
    /// remembers for itself. Opening saved settings leaves these as they are.
    nonisolated private static let notSettings: Set<String> = [
        key, pendingKey, NotchStyleStore.key, "ni2.widgetVersions", "ni2.battery", "ni2.battery.maximumCapacity",
        SystemBatteryHealth.failedKey, "ni2.shelf",
        "ni2.airpods.last", "ni2.anchor.memory", "ni2.lastAppearanceDark", "ni2.settings.pane", "ni2.settings.section",
        "ni2.siriAppsElsewhere", "ni2.levels.volumeCard", SystemCardLifetimes.key, "ni2.studio.topBarHintHidden",
        // The tour had, and the settings to put back after it: put back, they would start it again.
        SettingsTour.versionKey, SettingsTour.restoreKey,
        // Music's own notification setting as it was found, to be put back once: an old one would be put back again.
        "ni2.musicNotifications.saved",
        // The update waved away, how often an earlier version looked for one, and that files were found once.
        AppUpdater.dismissedKey, AppUpdater.checksPerDayKey, AssistantModel.filesKey,
    ]

    nonisolated static func isSetting(_ key: String) -> Bool {
        guard key.hasPrefix("ni2."), !notSettings.contains(key), !key.hasSuffix("backup") else { return false }
        if key == "ni2.diagnostics.detailed" { return true }
        return !key.hasPrefix("ni2.diagnostics") && !key.hasPrefix("ni2.telemetry")
    }

    nonisolated private static func current(in defaults: UserDefaults) -> [String: Any] {
        defaults.dictionaryRepresentation().filter { isSetting($0.key) }
    }

    /// The settings among `values`: ones saved by an earlier version may hold what is no setting any more.
    nonisolated private static func decoded(_ values: Data) -> [String: Any]? {
        (try? PropertyListSerialization.propertyList(from: values, format: nil) as? [String: Any])?.filter { isSetting($0.key) }
    }

    /// Newest first.
    var newestFirst: [SavedAppSettings] { saved.sorted { $0.date > $1.date } }

    /// The next name: "Settings 1", "Settings 2"… past the highest one taken.
    var nextName: String {
        let numbers = saved.compactMap { $0.name.hasPrefix("Settings ") ? Int($0.name.dropFirst("Settings ".count)) : nil }
        return "Settings \(numbers.nextFree)"
    }

    /// The settings as they are now, kept. With a name they are the app's own copy, not one the user saved. `opening`, the
    /// ones about to be opened, does not go for them, however old it is.
    @discardableResult func save(name: String? = nil, isAutomatic: Bool = false, opening: UUID? = nil, now: Date = .now) -> SavedAppSettings? {
        guard let values = try? PropertyListSerialization.data(fromPropertyList: Self.current(in: defaults), format: .binary, options: 0) else { return nil }
        let new = SavedAppSettings(id: UUID(), name: name ?? nextName, date: now, values: values, isAutomatic: isAutomatic || name != nil)
        saved.append(new)
        trim(keeping: [new.id, opening])
        persist()
        return new
    }

    /// Past the limit the app's own copies go first. The user's go, oldest first, only for one the user saves: a copy the
    /// app makes pushes none of them out. The copy an unfinished tour is to put back stays.
    private func trim(keeping kept: [UUID?]) {
        let isUsers = saved.last?.isAutomatic == false
        let tour = defaults.string(forKey: SettingsTour.restoreKey)
        let oldestFirst = newestFirst.reversed().filter { !kept.contains($0.id) && $0.id.uuidString != tour }
        let candidates = oldestFirst.filter(\.isAutomatic) + (isUsers ? oldestFirst.filter { !$0.isAutomatic } : [])
        let dropped = Set(candidates.prefix(max(saved.count - Self.limit, 0)).map(\.id))
        saved.removeAll { dropped.contains($0.id) }
    }

    /// The app's settings are these now: nothing to open.
    func isCurrent(_ settings: SavedAppSettings) -> Bool {
        guard let values = Self.decoded(settings.values) else { return false }
        return NSDictionary(dictionary: values).isEqual(to: Self.current(in: defaults))
    }

    /// Renamed; an empty name keeps the old one.
    func rename(_ id: UUID, to name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let index = saved.firstIndex(where: { $0.id == id }), saved[index].name != trimmed else { return }
        saved[index].name = trimmed
        saved[index].isAutomatic = false
        persist()
    }

    func delete(_ id: UUID) {
        saved.removeAll { $0.id == id }
        persist()
    }

    func deleteAll() {
        saved.removeAll()
        persist()
    }

    /// `settings` to be opened at the next launch; what is set now is kept first, in the place of the
    /// last one kept so, to come back to.
    func openAtNextLaunch(_ settings: SavedAppSettings) {
        saved.removeAll { $0.isAutomatic && $0.id != settings.id }
        if !isCurrent(settings) { save(name: String(localized: "Before \(settings.name)"), isAutomatic: true, opening: settings.id) }
        defaults.set(settings.id.uuidString, forKey: Self.pendingKey)
        persist()
        defaults.synchronize()
    }

    /// At launch, before anything has read a setting: the settings asked for are put in place, those
    /// they don't have taken away (back to their defaults).
    /// A tour that never ended (the app quit in it, or crashed) left the settings from before it
    /// waiting (`SettingsTour.restoreKey`): they are put back the same way, as its end would have —
    /// unless others were asked for since.
    nonisolated static func applyPending(defaults: UserDefaults = .standard) {
        let unfinishedTour = defaults.string(forKey: SettingsTour.restoreKey)
        defaults.removeObject(forKey: SettingsTour.restoreKey)
        guard let pending = defaults.string(forKey: pendingKey) ?? unfinishedTour else { return }
        defaults.removeObject(forKey: pendingKey)
        guard let settings = defaults.savedList(of: SavedAppSettings.self, forKey: key).entries.first(where: { $0.id.uuidString == pending }),
              let values = decoded(settings.values) else { return }
        for key in current(in: defaults).keys where values[key] == nil { defaults.removeObject(forKey: key) }
        for (key, value) in values { defaults.set(value, forKey: key) }
    }

    private func persist() { defaults.saveList(saved, unread: unread, forKey: Self.key) }
}
