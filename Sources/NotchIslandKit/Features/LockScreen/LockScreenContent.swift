import Foundation

/// Live Activities ▸ Lock Screen: what the notch shows while the Mac is locked, stored whole. Off until turned on: anyone
/// at the Mac sees it.
nonisolated struct LockScreenSettings: Codable, Equatable, Sendable {
    var isOn = false
    var showsSong = true
    var showsTimer = true
    var showsCharge = true

    init() {}

    /// Kept through versions: what is missing is as usual.
    init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let usual = LockScreenSettings()
        isOn = try c.decodeIfPresent(Bool.self, forKey: .isOn) ?? usual.isOn
        showsSong = try c.decodeIfPresent(Bool.self, forKey: .showsSong) ?? usual.showsSong
        showsTimer = try c.decodeIfPresent(Bool.self, forKey: .showsTimer) ?? usual.showsTimer
        showsCharge = try c.decodeIfPresent(Bool.self, forKey: .showsCharge) ?? usual.showsCharge
    }
}

/// All the notch may show on the Lock Screen. A list of what is allowed, not of what is left out: a file, an event, a copied
/// text or a search has no case here, so none can end up there.
nonisolated struct LockScreenContent: Equatable, Sendable {
    enum Pill: Equatable, Sendable { case countdown, stopwatch, song, charge }

    /// Beside the notch.
    var pill: Pill
    /// The song's card opens under the pointer (also while the pill counts a timer down).
    var hasSong: Bool

    struct State: Equatable, Sendable {
        var countdown = false
        var stopwatch = false
        /// Playing, or paused since the Mac was locked.
        var song = false
        var charging = false
    }

    /// The same order as on the island (`IslandResolver`): a timer the user set, then the music. nil: nothing at all, and
    /// no window either.
    static func resolve(_ state: State, _ settings: LockScreenSettings) -> LockScreenContent? {
        let song = settings.showsSong && state.song
        let pill: Pill? = if settings.showsTimer, state.countdown { .countdown }
            else if settings.showsTimer, state.stopwatch { .stopwatch }
            else if song { .song }
            else if settings.showsCharge, state.charging { .charge }
            else { nil }
        return pill.map { LockScreenContent(pill: $0, hasSong: song) }
    }
}

/// Its sizes: the pill as on the island, the card no taller than keeps it at the top of the screen, far from where macOS
/// asks for the password.
nonisolated enum LockScreenLayout {
    static let cardWidth: CGFloat = 400
    static let cardDetail: CGFloat = 106
    static let cardRadius: CGFloat = 24
    static let cardShoulder: CGFloat = 10

    static func size(_ layout: IslandLayout, pill: LockScreenContent.Pill, isOpen: Bool) -> CGSize {
        if isOpen { return card(layout) }
        return layout.size(for: .compact(pill == .song ? .nowPlaying : .timer))
    }

    static func card(_ layout: IslandLayout) -> CGSize {
        CGSize(width: max(cardWidth, layout.notch.width + 2 * layout.recordingEar), height: layout.notch.height + cardDetail)
    }

    /// The window: the card's size, whatever it shows, hanging from the top of the screen over the notch. Clear where
    /// nothing is drawn, so clicks there go to macOS.
    static func window(_ layout: IslandLayout, notch: CGRect, screen: CGRect) -> CGRect {
        let card = card(layout), pill = size(layout, pill: .song, isOpen: false)
        let width = min(max(card.width, pill.width), screen.width)
        return CGRect(x: (notch.midX - width / 2).rounded(), y: screen.maxY - card.height, width: width, height: card.height)
    }
}
