import Foundation

/// Music's own "When song changes" notification (Music ▸ Settings ▸ General ▸ Notifications), a
/// second banner beside the island's new title. While the island shows new titles (and
/// Live Activities ▸ New Track ▸ "Turn off Music's song notification" is on) it is switched off in
/// Music's own settings; switched back to what it was as soon as that no longer holds, and on quit.
///
/// What Music had is kept in our defaults until it is put back, so a crash in between still
/// restores the user's own choice at the next quiet → loud change.
@MainActor
final class MusicNotifications {
    private static let domain = "com.apple.Music" as CFString
    private static let key = "userWantsPlaybackNotifications" as CFString
    /// What Music had before we turned it off: true, false, or absent ("unset", Music's default: on).
    private static let savedKey = "ni2.musicNotifications.saved"

    private let defaults: UserDefaults
    private var applied: Bool?

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// `quiet`: Music's song notification should be off now. Writes only on a change.
    func apply(quiet: Bool) {
        guard applied != quiet else { return }
        applied = quiet
        if quiet { silence() } else { restore() }
    }

    private func silence() {
        if defaults.object(forKey: Self.savedKey) == nil {
            let current = CFPreferencesCopyAppValue(Self.key, Self.domain) as? Bool
            defaults.set(current.map { $0 ? "true" : "false" } ?? "unset", forKey: Self.savedKey)
        }
        write(false)
        Log.media.notice("Music song notification off")
    }

    private func restore() {
        guard let saved = defaults.string(forKey: Self.savedKey) else { return }
        switch saved {
        case "true": write(true)
        case "false": write(false)
        default: write(nil)
        }
        defaults.removeObject(forKey: Self.savedKey)
        Log.media.notice("Music song notification restored (\(saved, privacy: .public))")
    }

    private func write(_ value: Bool?) {
        CFPreferencesSetAppValue(Self.key, value.map { $0 as CFBoolean } ?? nil, Self.domain)
        CFPreferencesAppSynchronize(Self.domain)
    }
}
