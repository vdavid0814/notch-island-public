import Foundation

/// User preferences, persisted in `UserDefaults` under `ni2.<name>`.
///
/// The `ni2.` prefix keeps the rewrite from inheriting the legacy app's keys (same bundle id, but
/// different names, ranges and meanings). Each property writes itself back in `didSet`; loading
/// happens once in `init`, where property observers do not run.
///
/// Consumers observe the properties they care about (Observation tracks each one separately), so a
/// hover-delay slider drag touches nothing but the hover policy.
@Observable final class Preferences {
    /// Allowed hover-delay range in seconds; the Settings slider uses the same bounds.
    nonisolated static let hoverDelayRange: ClosedRange<Double> = 0...0.8
    /// Allowed close-delay range in seconds (pointer left the open island → it closes).
    nonisolated static let closeDelayRange: ClosedRange<Double> = 0...1
    nonisolated static let defaultCloseDelay: Double = 0.1
    nonisolated static let defaultHoverDelay: Double = 0.1
    /// How much what is behind the island is blurred under Clear in Dark Mode, 0 (none) … 1 (almost
    /// solid); `IslandGlassStyle.bodyBlur(amount:)` makes it points. 20 %, set again each time Clear
    /// is picked (asked for, Dec 1; 25 % was the blur tuned beside Control Center).
    nonisolated static let islandBlurRange: ClosedRange<Double> = 0...1
    nonisolated static let defaultIslandBlur: Double = 0.2
    /// The Now Playing pill's ears, as a part of their usual width (Live Activities ▸ Now Playing).
    nonisolated static let nowPlayingWidthRange: ClosedRange<Double> = 0.9...1.2
    /// How long the notice a connected display brings stays up (Live Activities ▸ Displays).
    nonisolated static let displayNoticeRange: ClosedRange<Double> = 1...30
    nonisolated static let defaultDisplayNoticeDuration: Double = 15
    /// The new track's title under the notch, as a part of its usual size (Live Activities ▸ New Track).
    nonisolated static let trackTitleSizeRange: ClosedRange<Double> = 0.8...1.3
    nonisolated static let defaultTrackTitleDuration: Double = 4

    nonisolated enum Key {
        static let prefix = "ni2."
        static let openOnHover = prefix + "openOnHover"
        static let hoverDelay = prefix + "hoverDelay"
        static let scale = prefix + "scale"
        static let hapticsEnabled = prefix + "hapticsEnabled"
        static let showNowPlaying = prefix + "showNowPlaying"
        static let showWebMedia = prefix + "showWebMedia"
        static let showPowerAlerts = prefix + "showPowerAlerts"
        static let showLevelHUD = prefix + "showLevelHUD"
        static let replaceSystemHUD = prefix + "replaceSystemHUD"
        static let shelfEnabled = prefix + "shelfEnabled"
        static let shelfClearing = prefix + "shelfClearing"
        static let shelfShowsCount = prefix + "shelfShowsCount"
        static let timerSound = prefix + "timerSound"
        static let showMenuBarIcon = prefix + "showMenuBarIcon"
        static let glassStyle = prefix + "glassStyle"
        static let theme = prefix + "theme"
        static let animationDuration = prefix + "animationDuration"
        static let openBounce = Motion.openBounceKey
        static let hideInFullscreen = prefix + "hideInFullscreen"
        static let commandSpaceOpensSiri = prefix + "commandSpaceOpensSiri"
        static let closeDelay = prefix + "closeDelay"
        static let islandBlur = prefix + "islandBlur"
        static let islandBlurColor = prefix + "islandBlurColor"
        static let levelStyle = prefix + "levelStyle"
        static let showAirPods = prefix + "showAirPods"
        static let siri = prefix + "siri"
        static let panel = prefix + "panel"
        static let pageSizes = prefix + "pageSizes"
        static let header = prefix + "header"
        static let levelDuration = prefix + "levelDuration"
        static let airPodsDuration = prefix + "airPodsDuration"
        static let powerDuration = prefix + "powerDuration"
        static let airPodsSystemCard = prefix + "airPodsSystemCard"
        static let musicBars = prefix + "musicBars"
        static let musicBarsOnPower = prefix + "musicBarsOnPower"
        static let musicBarsContinuousOnPower = prefix + "musicBarsContinuousOnPower"
        static let liquidVolume = prefix + "liquidVolume"
        static let liquidAirPods = prefix + "liquidAirPods"
        static let anchorEnabled = prefix + "anchor.enabled"
        static let anchorByDrag = prefix + "anchor.byDrag"
        /// The live copy up at the screen's top (0.6.1; "anchor.mirror" was the copy only while covered).
        static let anchorMirror = prefix + "anchor.onTop"
        static let anchorSize = prefix + "anchor.size"
        /// Where the name and Release sat, before they stayed beside the notch (only to remove it).
        static let anchorBar = prefix + "anchor.bar"
        static let anchorRaised = prefix + "anchor.raised"
        static let nowPlayingWidth = prefix + "nowPlayingWidth"
        static let islandScreen = prefix + "display.screen"
        static let displayNotice = prefix + "display.notice"
        static let displayNoticeDuration = prefix + "display.noticeDuration"
        static let restLine = prefix + "display.restLine"
        static let meetings = prefix + "meetings"
        static let lockScreen = prefix + "lockScreen"
        static let lyrics = prefix + "lyrics"
        static let agents = prefix + "agents"
        static let trackTitle = prefix + "trackTitle"
        static let trackTitleSize = prefix + "trackTitle.size"
        static let trackTitleDuration = prefix + "trackTitle.duration"
        static let trackTitleBrowsers = prefix + "trackTitle.browsers"
        static let trackTitleStyle = prefix + "trackTitle.style"
        static let trackTitleQuietsMusic = prefix + "trackTitle.quietsMusic"
        static let listenAgain = prefix + "listenAgain"
    }

    @ObservationIgnored private let defaults: UserDefaults

    /// Open the island when the pointer rests on the notch.
    var openOnHover: Bool { didSet { defaults.set(openOnHover, forKey: Key.openOnHover) } }
    /// Seconds the pointer must rest on the notch before it opens.
    var hoverDelay: Double { didSet { defaults.set(hoverDelay, forKey: Key.hoverDelay) } }
    /// Seconds after the pointer leaves the open island before it closes.
    var closeDelay: Double { didSet { defaults.set(closeDelay, forKey: Key.closeDelay) } }
    /// Settings ▸ Widgets, a widget's Background: Background blur (`islandBlurRange`).
    var islandBlur: Double { didSet { defaults.set(islandBlur, forKey: Key.islandBlur) } }
    /// Beside Background blur: the colour laid over the blurred island (`IslandGlassStyle.blurColorOpacity`);
    /// nil, the tuned black (`IslandGlassStyle.bodyDim`).
    var islandBlurColor: IslandTheme.RGB? {
        didSet {
            guard islandBlurColor != oldValue else { return }
            if let islandBlurColor { defaults.set(try? JSONEncoder().encode(islandBlurColor), forKey: Key.islandBlurColor) }
            else { defaults.removeObject(forKey: Key.islandBlurColor) }
        }
    }
    /// How volume and brightness changes show: the banner under the notch, or the small pill.
    var levelStyle: LevelHUDStyle { didSet { defaults.set(levelStyle.rawValue, forKey: Key.levelStyle) } }
    /// Size of the expanded island (compact and banner always hug the notch).
    var scale: IslandScale { didSet { defaults.set(scale.rawValue, forKey: Key.scale) } }
    var hapticsEnabled: Bool { didSet { defaults.set(hapticsEnabled, forKey: Key.hapticsEnabled) } }
    var showNowPlaying: Bool { didSet { defaults.set(showNowPlaying, forKey: Key.showNowPlaying) } }
    /// Also show YouTube and other playback in browsers and video apps (read only while one is open).
    var showWebMedia: Bool { didSet { defaults.set(showWebMedia, forKey: Key.showWebMedia) } }
    var showPowerAlerts: Bool { didSet { defaults.set(showPowerAlerts, forKey: Key.showPowerAlerts) } }
    var showLevelHUD: Bool { didSet { defaults.set(showLevelHUD, forKey: Key.showLevelHUD) } }
    /// Show AirPods (and other headphones) connecting, with their batteries.
    var showAirPods: Bool { didSet { defaults.set(showAirPods, forKey: Key.showAirPods) } }
    /// What the island's AirPods card does about macOS's own.
    var airPodsSystemCard: AirPodsSystemCard {
        didSet {
            defaults.set(airPodsSystemCard.rawValue, forKey: Key.airPodsSystemCard)
            AirPodsSystemCard.current = airPodsSystemCard
        }
    }
    /// Seconds each notice stays up (Live Activities).
    var levelDuration: Double { didSet { defaults.set(levelDuration, forKey: Key.levelDuration) } }
    var airPodsDuration: Double { didSet { defaults.set(airPodsDuration, forKey: Key.airPodsDuration) } }
    var powerDuration: Double { didSet { defaults.set(powerDuration, forKey: Key.powerDuration) } }

    nonisolated static let noticeDurationRange: ClosedRange<Double> = 0.5...10
    /// Take over the volume/brightness keys so the system HUD does not appear (needs Accessibility).
    var replaceSystemHUD: Bool { didSet { defaults.set(replaceSystemHUD, forKey: Key.replaceSystemHUD) } }
    var shelfEnabled: Bool { didSet { defaults.set(shelfEnabled, forKey: Key.shelfEnabled) } }
    /// When files leave the shelf by themselves (`ShelfClearing`).
    var shelfClearing: ShelfClearing { didSet { defaults.set(shelfClearing.rawValue, forKey: Key.shelfClearing) } }
    /// While files wait on the shelf, the closed notch shows how many (`CompactActivity.shelf`).
    var shelfShowsCount: Bool { didSet { defaults.set(shelfShowsCount, forKey: Key.shelfShowsCount) } }
    var timerSound: Bool { didSet { defaults.set(timerSound, forKey: Key.timerSound) } }
    var showMenuBarIcon: Bool { didSet { defaults.set(showMenuBarIcon, forKey: Key.showMenuBarIcon) } }
    /// The island's surface: Liquid Glass, black, or black fading into the glass.
    var glassStyle: IslandGlassStyle { didSet { defaults.set(glassStyle.rawValue, forKey: Key.glassStyle) } }
    /// The island's colour (`IslandTheme`), shared with every view through `IslandThemeStore`.
    var theme: IslandTheme {
        didSet {
            guard theme != oldValue else { return }
            defaults.set(try? JSONEncoder().encode(theme), forKey: Key.theme)
            IslandThemeStore.shared.theme = theme
        }
    }
    /// Seconds the island takes to grow out of the notch (and to shrink back into it).
    var animationDuration: Double { didSet { defaults.set(animationDuration, forKey: Key.animationDuration) } }
    /// How much the island bounces as it opens, 0…1 (`Motion.openBounce(level:)`); 0.8 is the
    /// standard bounce.
    var openBounce: Double { didSet { defaults.set(openBounce, forKey: Key.openBounce) } }
    /// Step aside while the playing video (a film, a YouTube video) is in full screen.
    var hideInFullscreen: Bool { didSet { defaults.set(hideInFullscreen, forKey: Key.hideInFullscreen) } }
    /// Siri in the notch: opening, search, lists, answers, window size.
    var siri: SiriSettings {
        didSet {
            guard siri != oldValue, let data = try? JSONEncoder().encode(siri) else { return }
            defaults.set(data, forKey: Key.siri)
        }
    }
    /// The open panel's width and board height (Settings ▸ Widgets ▸ Size): every page's that has
    /// none of its own (`pageSizes`).
    var panel: PanelSettings {
        didSet {
            guard panel != oldValue, let data = try? JSONEncoder().encode(panel) else { return }
            defaults.set(data, forKey: Key.panel)
        }
    }
    /// The pages sized by themselves (Settings ▸ Widgets ▸ Size sets the page it shows), by their
    /// names (`ExpandedPage.rawValue`); the others take `panel` and `scale`.
    var pageSizes: [String: PageSize] {
        didSet {
            guard pageSizes != oldValue, let data = try? JSONEncoder().encode(pageSizes) else { return }
            defaults.set(data, forKey: Key.pageSizes)
        }
    }
    /// The panel's top bar: what stands left and right of the notch, and the picker's pages.
    var header: HeaderLayout {
        didSet {
            guard header != oldValue, let data = try? JSONEncoder().encode(header) else { return }
            if header.customPages != oldValue.customPages { Self.catalogue(header) }
            defaults.set(data, forKey: Key.header)
        }
    }

    /// The user's pages' names and symbols, for `ExpandedPage.title` wherever it is read.
    private static func catalogue(_ header: HeaderLayout) {
        CustomPage.catalog.withLock { $0 = Dictionary(header.customPages.map { ($0.page, $0) }) { first, _ in first } }
    }
    /// How the bars beside the notch move while music plays, on battery.
    var musicBars: MusicBarsStyle { didSet { defaults.set(musicBars.rawValue, forKey: Key.musicBars) } }
    /// … and on the charger (or a Mac without a battery).
    var musicBarsOnPower: MusicBarsStyle { didSet { defaults.set(musicBarsOnPower.rawValue, forKey: Key.musicBarsOnPower) } }
    /// Following the music: on the charger, listen 0.8 s in every 1.8 instead of 2 s in every 8.
    /// The island's liquid runs out to macOS's own volume / AirPods card when that one comes up away
    /// from the notch, and lies on it (`LiquidCard`).
    var liquidVolume: Bool { didSet { defaults.set(liquidVolume, forKey: Key.liquidVolume) } }
    var liquidAirPods: Bool { didSet { defaults.set(liquidAirPods, forKey: Key.liquidAirPods) } }
    /// Window Anchor: another app's window can be held under the notch (needs Accessibility).
    var anchorEnabled: Bool { didSet { defaults.set(anchorEnabled, forKey: Key.anchorEnabled) } }
    /// A window dragged to the notch is anchored when let go there.
    var anchorByDrag: Bool { didSet { defaults.set(anchorByDrag, forKey: Key.anchorByDrag) } }
    /// The anchored window shown up to the screen's top edge, in line with the menu bar and the
    /// notch, as a live copy the clicks go through to (needs Screen Recording; asked for the first
    /// time a window is anchored). Off: the window itself, just under the menu bar.
    var anchorMirror: Bool { didSet { defaults.set(anchorMirror, forKey: Key.anchorMirror) } }
    /// The live copy dragged up by the tab at its top: the picture as high as it goes, a slim black
    /// bar under it, the name and Release still beside the notch.
    var anchorRaised: Bool { didSet { defaults.set(anchorRaised, forKey: Key.anchorRaised) } }
    /// How wide the Now Playing pill's ears are: the cover and the bars move out with them.
    var nowPlayingWidth: Double { didSet { defaults.set(nowPlayingWidth, forKey: Key.nowPlayingWidth) } }
    /// The size every anchored window is given: a named one. A size saved before Automatic and Custom
    /// went from Settings stays until another is picked.
    var anchorSize: AnchorSizePreference {
        didSet { if let data = try? JSONEncoder().encode(anchorSize) { defaults.set(data, forKey: Key.anchorSize) } }
    }
    var musicBarsContinuousOnPower: Bool {
        didSet { defaults.set(musicBarsContinuousOnPower, forKey: Key.musicBarsContinuousOnPower) }
    }
    /// The screen the island lives on (Live Activities ▸ Displays, or the notice of a display
    /// connected).
    var islandScreen: IslandScreenChoice {
        didSet {
            guard islandScreen != oldValue, let data = try? JSONEncoder().encode(islandScreen) else { return }
            defaults.set(data, forKey: Key.islandScreen)
        }
    }
    /// A display connected brings a notice in the notch to pick the island's screen.
    var displayNotice: Bool { didSet { defaults.set(displayNotice, forKey: Key.displayNotice) } }
    /// Seconds that notice stays up.
    var displayNoticeDuration: Double { didSet { defaults.set(displayNoticeDuration, forKey: Key.displayNoticeDuration) } }
    /// On a screen without a notch, the faint line that shows where the island is at rest.
    var restLine: RestLine {
        didSet {
            guard restLine != oldValue, let data = try? JSONEncoder().encode(restLine) else { return }
            defaults.set(data, forKey: Key.restLine)
        }
    }
    /// An event about to start brings a notice in the notch, a call's with Join (`MeetingWatch`).
    var meetings: MeetingSettings {
        didSet {
            guard meetings != oldValue, let data = try? JSONEncoder().encode(meetings) else { return }
            defaults.set(data, forKey: Key.meetings)
        }
    }
    /// The words of the song that plays (`LyricsCenter`); off until turned on, for they are asked for on the network.
    var lyrics: LyricsSettings {
        didSet {
            guard lyrics != oldValue, let data = try? JSONEncoder().encode(lyrics) else { return }
            defaults.set(data, forKey: Key.lyrics)
        }
    }
    /// Coding agents at the notch (`AgentCenter`); off until turned on, for it puts hooks into Claude Code's settings.
    var agents: AgentSettings {
        didSet {
            guard agents != oldValue, let data = try? JSONEncoder().encode(agents) else { return }
            defaults.set(data, forKey: Key.agents)
        }
    }
    /// What the notch shows while the Mac is locked (`LockScreenNotch`); off until turned on.
    var lockScreen: LockScreenSettings {
        didSet {
            guard lockScreen != oldValue, let data = try? JSONEncoder().encode(lockScreen) else { return }
            defaults.set(data, forKey: Key.lockScreen)
        }
    }
    /// A new track (a song, a video) brings its title under the notch, in the cover's colour.
    var trackTitle: Bool { didSet { defaults.set(trackTitle, forKey: Key.trackTitle) } }
    /// How large that is, as a part of its usual size.
    var trackTitleSize: Double { didSet { defaults.set(trackTitleSize, forKey: Key.trackTitleSize) } }
    /// Seconds it stays up.
    var trackTitleDuration: Double { didSet { defaults.set(trackTitleDuration, forKey: Key.trackTitleDuration) } }
    /// The new track's look: the title alone, or larger with the artist and the album.
    var trackTitleStyle: TrackTitleStyle { didSet { defaults.set(trackTitleStyle.rawValue, forKey: Key.trackTitleStyle) } }
    /// The new title also for what plays in a browser (YouTube and other web videos).
    var trackTitleBrowsers: Bool { didSet { defaults.set(trackTitleBrowsers, forKey: Key.trackTitleBrowsers) } }
    /// While new titles show, Music's own song notification is turned off (`MusicNotifications`).
    var trackTitleQuietsMusic: Bool { didSet { defaults.set(trackTitleQuietsMusic, forKey: Key.trackTitleQuietsMusic) } }
    /// While nothing plays, Now Playing offers the song last played in Music (General).
    var listenAgain: Bool { didSet { defaults.set(listenAgain, forKey: Key.listenAgain) } }
    /// ⌘Space opens Siri in the notch instead of the system's Search window (needs Accessibility).
    var commandSpaceOpensSiri: Bool { didSet { defaults.set(commandSpaceOpensSiri, forKey: Key.commandSpaceOpensSiri) } }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        // "Your Desktop" is no longer offered as the preview wallpaper: a stored choice of it
        // becomes the default.
        if defaults.string(forKey: DesktopBackdropStyle.key) == DesktopBackdropStyle.desktop.rawValue {
            defaults.removeObject(forKey: DesktopBackdropStyle.key)
        }
        openOnHover = defaults.object(forKey: Key.openOnHover) as? Bool ?? true
        // Clamped because the stored value may come from a hand-edited plist or an older build.
        let delay = defaults.object(forKey: Key.hoverDelay) as? Double ?? Self.defaultHoverDelay
        hoverDelay = min(max(delay.isFinite ? delay : Self.defaultHoverDelay, Self.hoverDelayRange.lowerBound), Self.hoverDelayRange.upperBound)
        let close = defaults.object(forKey: Key.closeDelay) as? Double ?? Self.defaultCloseDelay
        closeDelay = min(max(close.isFinite ? close : Self.defaultCloseDelay, Self.closeDelayRange.lowerBound),
                         Self.closeDelayRange.upperBound)
        let blur = defaults.object(forKey: Key.islandBlur) as? Double ?? Self.defaultIslandBlur
        islandBlur = min(max(blur.isFinite ? blur : Self.defaultIslandBlur, Self.islandBlurRange.lowerBound),
                         Self.islandBlurRange.upperBound)
        islandBlurColor = defaults.data(forKey: Key.islandBlurColor).flatMap { try? JSONDecoder().decode(IslandTheme.RGB.self, from: $0) }
        levelStyle = defaults.string(forKey: Key.levelStyle).flatMap(LevelHUDStyle.init(rawValue:)) ?? .pill
        scale = defaults.string(forKey: Key.scale).flatMap(IslandScale.init(rawValue:)) ?? .compact
        hapticsEnabled = defaults.object(forKey: Key.hapticsEnabled) as? Bool ?? true
        showNowPlaying = defaults.object(forKey: Key.showNowPlaying) as? Bool ?? true
        showWebMedia = defaults.object(forKey: Key.showWebMedia) as? Bool ?? true
        showPowerAlerts = defaults.object(forKey: Key.showPowerAlerts) as? Bool ?? true
        showLevelHUD = defaults.object(forKey: Key.showLevelHUD) as? Bool ?? true
        showAirPods = defaults.object(forKey: Key.showAirPods) as? Bool ?? true
        // No longer in Settings (Oct 2026): the island covers macOS's AirPods card and flows out to
        // its cards, and takes the volume and brightness keys. A choice left otherwise before no
        // longer counts — with no control left for it, nobody could take it back.
        for key in [Key.airPodsSystemCard, Key.liquidVolume, Key.liquidAirPods, Key.replaceSystemHUD, Key.anchorBar] {
            defaults.removeObject(forKey: key)
        }
        airPodsSystemCard = .cover
        AirPodsSystemCard.current = .cover
        func duration(_ key: String, _ fallback: Double) -> Double {
            let value = defaults.object(forKey: key) as? Double ?? fallback
            return min(max(value.isFinite ? value : fallback, Self.noticeDurationRange.lowerBound), Self.noticeDurationRange.upperBound)
        }
        levelDuration = duration(Key.levelDuration, 1.5)
        airPodsDuration = duration(Key.airPodsDuration, 5)
        powerDuration = duration(Key.powerDuration, 3)
        trackTitleDuration = duration(Key.trackTitleDuration, Self.defaultTrackTitleDuration)
        trackTitle = defaults.object(forKey: Key.trackTitle) as? Bool ?? true
        trackTitleBrowsers = defaults.object(forKey: Key.trackTitleBrowsers) as? Bool ?? true
        trackTitleStyle = defaults.string(forKey: Key.trackTitleStyle).flatMap(TrackTitleStyle.init(rawValue:)) ?? .title
        trackTitleQuietsMusic = defaults.object(forKey: Key.trackTitleQuietsMusic) as? Bool ?? true
        let titleSize = defaults.object(forKey: Key.trackTitleSize) as? Double ?? 1
        trackTitleSize = min(max(titleSize.isFinite ? titleSize : 1, Self.trackTitleSizeRange.lowerBound), Self.trackTitleSizeRange.upperBound)
        listenAgain = defaults.object(forKey: Key.listenAgain) as? Bool ?? true
        replaceSystemHUD = true
        shelfEnabled = defaults.object(forKey: Key.shelfEnabled) as? Bool ?? true
        shelfClearing = defaults.string(forKey: Key.shelfClearing).flatMap(ShelfClearing.init(rawValue:)) ?? .never
        shelfShowsCount = defaults.object(forKey: Key.shelfShowsCount) as? Bool ?? false
        timerSound = defaults.object(forKey: Key.timerSound) as? Bool ?? true
        showMenuBarIcon = defaults.object(forKey: Key.showMenuBarIcon) as? Bool ?? true
        glassStyle = IslandGlassStyle(storedValue: defaults.string(forKey: Key.glassStyle))
        theme = defaults.data(forKey: Key.theme).flatMap { try? JSONDecoder().decode(IslandTheme.self, from: $0) } ?? .default
        hideInFullscreen = defaults.object(forKey: Key.hideInFullscreen) as? Bool ?? true
        commandSpaceOpensSiri = defaults.object(forKey: Key.commandSpaceOpensSiri) as? Bool ?? true
        let barsOnBattery = defaults.string(forKey: Key.musicBars).flatMap(MusicBarsStyle.init(rawValue:)) ?? .followMusic
        musicBars = barsOnBattery
        // Until chosen on its own, the charger follows the battery's choice.
        musicBarsOnPower = defaults.string(forKey: Key.musicBarsOnPower).flatMap(MusicBarsStyle.init(rawValue:)) ?? barsOnBattery
        musicBarsContinuousOnPower = defaults.object(forKey: Key.musicBarsContinuousOnPower) as? Bool ?? true
        liquidVolume = true
        liquidAirPods = true
        anchorEnabled = defaults.object(forKey: Key.anchorEnabled) as? Bool ?? true
        anchorByDrag = defaults.object(forKey: Key.anchorByDrag) as? Bool ?? true
        anchorMirror = defaults.object(forKey: Key.anchorMirror) as? Bool ?? true
        anchorSize = defaults.data(forKey: Key.anchorSize).flatMap { try? JSONDecoder().decode(AnchorSizePreference.self, from: $0) }
            ?? AnchorSizePreference(preset: .medium)
        anchorRaised = defaults.object(forKey: Key.anchorRaised) as? Bool ?? false
        let pillWidth = defaults.object(forKey: Key.nowPlayingWidth) as? Double ?? 1
        nowPlayingWidth = min(max(pillWidth.isFinite ? pillWidth : 1, Self.nowPlayingWidthRange.lowerBound), Self.nowPlayingWidthRange.upperBound)
        islandScreen = defaults.data(forKey: Key.islandScreen).flatMap { try? JSONDecoder().decode(IslandScreenChoice.self, from: $0) }
            ?? .automatic
        displayNotice = defaults.object(forKey: Key.displayNotice) as? Bool ?? true
        let noticeSeconds = defaults.object(forKey: Key.displayNoticeDuration) as? Double ?? Self.defaultDisplayNoticeDuration
        displayNoticeDuration = min(max(noticeSeconds.isFinite ? noticeSeconds.rounded() : Self.defaultDisplayNoticeDuration,
                                        Self.displayNoticeRange.lowerBound), Self.displayNoticeRange.upperBound)
        restLine = (defaults.data(forKey: Key.restLine).flatMap { try? JSONDecoder().decode(RestLine.self, from: $0) } ?? RestLine())
            .clamped()
        meetings = defaults.data(forKey: Key.meetings).flatMap { try? JSONDecoder().decode(MeetingSettings.self, from: $0) } ?? MeetingSettings()
        lyrics = defaults.data(forKey: Key.lyrics).flatMap { try? JSONDecoder().decode(LyricsSettings.self, from: $0) } ?? LyricsSettings()
        agents = defaults.data(forKey: Key.agents).flatMap { try? JSONDecoder().decode(AgentSettings.self, from: $0) } ?? AgentSettings()
        lockScreen = defaults.data(forKey: Key.lockScreen).flatMap { try? JSONDecoder().decode(LockScreenSettings.self, from: $0) } ?? LockScreenSettings()
        siri = defaults.data(forKey: Key.siri).flatMap { try? JSONDecoder().decode(SiriSettings.self, from: $0) } ?? SiriSettings()
        panel = defaults.data(forKey: Key.panel).flatMap { try? JSONDecoder().decode(PanelSettings.self, from: $0) } ?? PanelSettings()
        pageSizes = defaults.saved([String: PageSize].self, forKey: Key.pageSizes) ?? [:]
        let header = defaults.saved(HeaderLayout.self, forKey: Key.header) ?? .standard
        Self.catalogue(header)
        self.header = header
        let duration = defaults.object(forKey: Key.animationDuration) as? Double ?? Motion.defaultDuration
        animationDuration = min(
            max(duration.isFinite ? duration : Motion.defaultDuration, Motion.durationRange.lowerBound),
            Motion.durationRange.upperBound
        )
        let bounce = defaults.object(forKey: Key.openBounce) as? Double ?? Motion.defaultBounceLevel
        openBounce = min(max(bounce.isFinite ? bounce : Motion.defaultBounceLevel, Motion.bounceLevelRange.lowerBound),
                         Motion.bounceLevelRange.upperBound)
    }
}

/// The line that stands for the island at rest on a screen without a notch (a monitor, a MacBook
/// Air M1): a faint grey stroke with round ends at the top of the screen, where the island comes
/// out — barely seen, so the menu bar looks as it does without the app.
nonisolated struct RestLine: Sendable, Hashable, Codable {
    var isShown = true
    /// Points across.
    var length: Double = 64
    /// Points high (the ends are half of it round).
    var thickness: Double = 3
    /// How much of the grey shows, 0–1.
    var opacity: Double = 0.35

    static let lengthRange: ClosedRange<Double> = 24...160
    static let thicknessRange: ClosedRange<Double> = 2...8
    static let opacityRange: ClosedRange<Double> = 0.1...0.9
    /// From the screen's top edge to the line.
    static let topInset: CGFloat = 4

    func clamped() -> RestLine {
        func clamp(_ value: Double, _ range: ClosedRange<Double>, _ fallback: Double) -> Double {
            min(max(value.isFinite ? value : fallback, range.lowerBound), range.upperBound)
        }
        let standard = RestLine()
        return RestLine(isShown: isShown, length: clamp(length, Self.lengthRange, standard.length),
                        thickness: clamp(thickness, Self.thicknessRange, standard.thickness),
                        opacity: clamp(opacity, Self.opacityRange, standard.opacity))
    }
}

/// How the bars beside the notch move while music plays.
nonisolated enum MusicBarsStyle: String, Sendable, CaseIterable, Identifiable {
    /// They follow what is playing (the system-audio permission; macOS shows its purple dot).
    case followMusic
    /// A set animation, the same for every song: nothing is listened to.
    case animation

    var id: String { rawValue }

    var title: String {
        switch self {
        case .followMusic: "Follow the Music"
        case .animation: "Animation"
        }
    }
}

/// How a volume or brightness change shows in the notch.
/// Live Activities ▸ New Track's look.
nonisolated enum TrackTitleStyle: String, Sendable, CaseIterable, Identifiable {
    /// The title alone, in one line under the pill.
    case title
    /// A little larger: the whole title in the cover's colour, the artist and the album under it.
    case details

    var id: String { rawValue }

    var title: String {
        switch self {
        case .title: "Title"
        case .details: "Details"
        }
    }
}

nonisolated enum LevelHUDStyle: String, Sendable, CaseIterable, Identifiable {
    /// Under the notch: the symbol, a full slider and the percentage.
    case banner
    /// Beside the notch only, like Now Playing's pill: the symbol on the left, a small slider on
    /// the right.
    case pill

    var id: String { rawValue }

    var title: String {
        switch self {
        case .banner: "Banner"
        case .pill: "Minimal"
        }
    }
}

/// macOS shows its own card when AirPods connect, and an app cannot turn it off.
nonisolated enum AirPodsSystemCard: String, Sendable, CaseIterable, Identifiable {
    /// The island's card comes at once, above macOS's, and hides it.
    case cover
    /// The island's card waits until macOS's has gone.
    case after
    /// Only macOS's card shows.
    case skip

    var id: String { rawValue }

    var title: String {
        switch self {
        case .cover: "Cover It"
        case .after: "After It"
        case .skip: "Don't Show"
        }
    }

    /// The user's choice, for the window layer (set by `Preferences`).
    nonisolated(unsafe) static var current: AirPodsSystemCard = .cover
}
