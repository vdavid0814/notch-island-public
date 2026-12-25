import Foundation

/// Fake state for screenshots and visual verification. Kept in release builds on purpose: it is how
/// the island is checked without waiting for a charger, a timer or a track change.
/// What the notch shows in a picture of a live activity (`demo/picture?activity=`).
nonisolated enum PictureActivity: String, Sendable, CaseIterable {
    case idle, nowPlaying, airPods, volumeBanner, volumePill, power, meeting, agent
}

nonisolated enum DemoCommand: Sendable, Equatable {
    case media, charging, unplug, low, volume(Double), brightness(Double), timerDone, drop, shelf, reset
    /// The shelf's preview of its file at this index (as Space on it); nil closes it.
    case shelfPreview(Int?)
    /// Two fingers swiped sideways over the open panel, without the trackpad (`demo/pageswipe?dir=next|back`,
    /// `&short=1` stops before the page turns).
    case pageSwipe(next: Bool, turns: Bool)
    /// A volume change from outside the keys (an AirPods stem swipe): the island lies on macOS's card
    /// or runs out to it, without macOS's card or the real volume.
    case volumeCard(Double)
    /// Pointer over / away from the island, without moving the real pointer.
    case hover(Bool)
    /// The power source the island follows (`demo/power?source=battery|charger|real`), for
    /// measuring a switch without unplugging.
    case power(Bool?)
    /// Nobody at the Mac or back (`demo/away?on=1|0`), as a locked session does for Settings, without
    /// hiding the island.
    case away(Bool)
    /// The Replace macOS Spotlight switch, as Settings sets it (`demo/replacespotlight?on=1|0`).
    case replaceSpotlight(Bool)
    /// macOS asking for memory (`demo/memorypressure`), as its warning does for Settings.
    case memoryPressure
    /// Logs presentation, stage and where SwiftUI actually placed the island.
    case state
    /// Logs every segmented control on screen: its frame and the width it wants.
    case segments
    /// The page Settings ▸ Widgets edits, switched as its page bar does (`demo/studiopage?page=battery`).
    case studioPage(ExpandedPage)
    /// A widget of `kind` added to a page's board, as the gallery adds one
    /// (`demo/addwidget?kind=appUsage&page=battery`); `on=0` removes the page's widgets of that kind.
    /// `w` and `h` give it a size, `options` (comma-separated) its switched-on elements.
    case addWidget(IslandWidgetKind, ExpandedPage, Bool, size: GridSize? = nil, options: Set<ElementID>? = nil)
    /// What Settings ▸ Widgets' stage edits, switched as its mode bar does (`demo/studiomode?mode=size`).
    case studioMode(String)
    /// Logs the widget studio's page switch state (`demo/studiostate`), for stress tests.
    case studioState
    /// A new page of the user's, switched to as its "+" does (`demo/studionewpage`).
    case studioNewPage
    /// A click on the page bar's `n`th button after the pages (`demo/pressbarbutton?n=1`: the "+" on home).
    case pressBarButton(Int)
    /// A page of the user's taken away (`demo/studioremovepage?page=page.…`), for cleaning up after tests.
    case studioRemovePage(ExpandedPage)
    /// `rounds` bursts of quick page switches at random intervals, the state checked after each
    /// (`demo/studiostress?rounds=20&press=1`: with `press`, half of them pressed on the page bar).
    case studioStress(rounds: Int, press: Bool)
    /// A press on segment `segment` of the `bar`th segmented bar of Settings (top to bottom), held
    /// `hold` seconds, sent to the window as a click would be (`demo/pressbar?bar=2&segment=4&hold=0.1`):
    /// for measuring what a click on a bar costs while its glass slides, without the pointer.
    case pressBar(bar: Int, segment: Int, hold: Double)
    /// The AirPods-connected banner with sample batteries.
    case airPods
    /// What plays left out of the island, the music going on (`demo/quiet?on=1|0`).
    case quiet(Bool)
    /// A made-up event about to start (`demo/meeting?in=5&title=…&service=zoom|googleMeet|teams|webex|faceTime|none`):
    /// `in` minutes from now; nil: the calendar's own events again (`on=0`).
    case meeting(MeetingDemo?)
    /// Made-up words for the made-up song (`demo/lyrics?state=timed|plain|instrumental|missing|searching|unreachable&at=30&notch=0`);
    /// nil: the player's again (`on=0`).
    case lyrics(LyricsDemo?)
    /// The notch as on the Lock Screen, without locking (`demo/lockscreen?show=song,timer,charge&open=1`), with a made-up song;
    /// nil: gone again (`on=0`).
    case lockScreen(LockScreenDemo?)
    /// Made-up coding agents (`demo/agent?state=working|several|command|edit|long|tool|question|plan|queue|done|failed|needs`);
    /// nil: gone again (`on=0`). What is pressed on them goes nowhere.
    case agent(AgentDemo?)
    /// The notice a monitor plugged in brings (`demo/displays`), with the screens connected now.
    case displays
    /// A demo track of this title starts playing, as a new track does (`demo/track?title=…`).
    case track(String)
    /// Listen Again offers a sample song (`demo/lastplayed`), or the one kept again (`?on=0`).
    case lastPlayed(Bool)
    /// The card for the AirPods' noise control changing (`demo/airpodsmode?mode=anc|transparency|adaptive|off`).
    case airPodsMode(AirPodsListeningMode)
    /// Siri opened on its app gallery (as ⌘Space then ⌘1).
    case siriApps
    /// Siri opened on the clipboard history (as ⌘Space then ⌘4).
    case siriClipboard
    /// Types `text` into Siri a letter every 120 ms, as a person would (for measuring a search).
    case siriType(String, milliseconds: Int)
    /// A Siri answer of every kind of part (text, sources, files, photos, a message card), to see.
    case siriSample
    /// Switches the island's surface style, as the Settings cards do (animated).
    case surface(IslandGlassStyle)
    /// Holds every island spring this long after its start (nil: runs them again), so single frames
    /// of a transition can be compared.
    case freeze(TimeInterval?)
    /// The opening's curve being tried (`demo/opencurve?name=easeOut`, `OpenCurve`; no name: the shipped one).
    case openCurve(OpenCurve)
    /// The banner and landing outline of a window dragged to the notch (`demo/anchortarget[?on=0]`).
    case anchorTarget(Bool)
    /// The island as while the screen is recorded, without recording (`demo/recording[?on=0]`).
    case recording(Bool)
    /// The Camera widget: `on`, `off`, `large`, `full`, `back` (yellow), `close` (red), or
    /// `autostart` (every Camera widget's "Turn on when the notch opens", `on=0` to clear it).
    case camera(String, Bool)
    /// The newest recording's thumbnail in the screen's corner (`demo/recordingthumbnail`).
    case recordingThumbnail
    /// Crashes the app on purpose (`demo/crash`), to check that a crash reaches Sentry
    /// symbolicated. Only on the developer's Mac (`ni2.diagnostics.reference`); ignored elsewhere.
    case crash
    /// A made-up newer release, to see the update notice (`demo/update[?on=0]`); Update does nothing.
    case update(Bool)
    /// The open island, empty, in a surface style and at a size over a drawn desktop: what
    /// Settings' pictures of the styles and sizes are photographed from
    /// (`demo/picture?desktop=system|systemLight|checkerboard&style=smoked|black|fade&size=extraSmall|small|compact|standard|large`;
    /// `Scripts/settings-pictures.sh`).
    case picture(DesktopBackdropStyle, IslandGlassStyle, IslandScale)
    /// The same desktop with a live activity in the notch instead (`…&activity=nowPlaying|airPods|
    /// volumeBanner|volumePill|power`), or nothing but the notch (`idle`).
    case activityPicture(DesktopBackdropStyle, IslandGlassStyle, PictureActivity)
    /// That scene put away, and the style and size back as they were (`demo/picture?on=0`).
    case pictureEnd
    /// The picture scene's open island with its widgets on it, or empty again (`demo/picturewidgets?on=1|0`).
    case pictureWidgets(Bool)
}

/// The widget a `widget/…` link means: the first on the board of a kind, or one instance.
nonisolated enum WidgetTarget: Sendable, Equatable {
    case kind(IslandWidgetKind)
    case instance(WidgetID)
}

/// Everything the app can be asked to do from outside the island: the menu bar menu and the
/// `notchisland://` URL scheme. An agent app has no window to click, so the scheme is also what makes
/// it scriptable (Shortcuts, `open`, tests).
nonisolated enum AppCommand: Sendable, Equatable {
    case open(ExpandedPage?), close, togglePin
    case media(MediaCommand)
    case startTimer(minutes: Double), cancelTimer, startStopwatch
    case showSettings
    /// The island's screen, as Live Activities ▸ Displays sets it (`display?on=auto|macbook|monitor`).
    case islandScreen(IslandScreenChoice)
    /// Settings on one tab (`settings/widgets`…).
    case showSettingsPane(IslandSettingsPane)
    /// About's Storage page (`settings/storage`): what fills the disk.
    case showStorage
    /// What's New from About's button (`settings/whatsnew`): in Settings' place, two fingers lead back.
    case showWhatsNewFromSettings
    /// Settings' two-finger step back or forward (`demo/swipe?back=1|0`), without the trackpad.
    case swipeSettings(back: Bool)
    /// A widget's editor in Settings ▸ Widgets (`widget/timer`, `widget/<id>`).
    case editWidget(WidgetTarget)
    /// The same widget opened straight in Customize (`widget/<kind>?customize=1`).
    case customizeWidget(WidgetTarget)
    /// The widget editor (Customize Island).
    case customize
    /// The tour bringing a part of Settings forward (`tour/appearance`), or ending (`tour/end`).
    case tour(TourFocus?)
    /// ⌘Space (Siri or Spotlight), from the notch.
    case assistant
    /// A diagnostics report now (`diagnostics/send`); only while the user has diagnostics on.
    case sendDiagnostics
    /// The hourly report now (light unless a full one is due): for measuring its cost.
    case sendPeriodicDiagnostics
    /// The developer's Mac writes its numbers as the reference (`diagnostics/baseline`).
    case publishBaseline
    /// Window Anchor: the window in front goes under the notch (`anchor/front`); the held one is
    /// let go (`anchor/release`).
    case anchorFrontWindow, releaseAnchoredWindow
    /// Starts or stops recording the screen (`record`), as the Screen Recording widget does.
    case toggleRecording
    /// The fans back to macOS and Fan Control's helper removed (`fans/remove-helper`).
    case removeFanHelper
    /// What this version brought, in the notch (`whatsnew`), as after an update.
    case showWhatsNew
    /// The same on a topic's cards (`whatsnew/details?topic=new|performance|fixed|known`), as from More Details.
    case showWhatsNewDetails(ReleaseNotes.Section)
    /// How NotchIsland works and what it costs (`AppInfoPage`).
    case showAppInfo
    case demo(DemoCommand)

    /// For testing and measuring (`demo/…`, `tour/…`, `diagnostics/…`): a URL with one of these is
    /// ignored but on the developer's Mac (`ni2.diagnostics.reference`) and in debug builds.
    var isDeveloperOnly: Bool {
        switch self {
        case .demo, .swipeSettings, .tour, .sendDiagnostics, .sendPeriodicDiagnostics, .publishBaseline: true
        default: false
        }
    }

    static let scheme = "notchisland"
    /// `timer` without `minutes`.
    static let defaultTimerMinutes: Double = 5
    /// Upper bound for URL-started timers (24 h); anything longer is almost certainly a typo.
    static let maximumTimerMinutes: Double = 24 * 60
    static let defaultDemoVolume = 0.6
    static let defaultDemoBrightness = 0.4

    /// Parses `notchisland://<route>[?query]`.
    ///
    /// Routes and parameter names are case-insensitive; both `notchisland://media/next` and
    /// `notchisland:media/next` work. Unknown routes and malformed parameters return nil (so the
    /// caller can log them) instead of guessing.
    ///
    ///     open[?page=home|shelf|timer|battery]   close   pin   settings[/general|widgets|activities|permissions|about]
    ///     settings/storage   settings/whatsnew   demo/swipe[?back=1|0]
    ///     customize   widget/<kind>|<id>   siri   diagnostics/send   diagnostics/baseline
    ///     media/play|pause|toggle|next|previous
    ///     timer[?minutes=N]   timer/cancel   stopwatch   fans/remove-helper   whatsnew[/details?topic=…]
    ///     demo/media|charging|unplug|low|timerdone|drop|shelf|shelfpreview[?index=]|pageswipe[?dir=next|back&short=1]|reset
    ///     demo/volume[?level=0…1]   demo/brightness[?level=0…1]
    ///     demo/hover[?inside=1|0]   demo/state   demo/surface?style=smoked|black|fade   demo/airpods
    ///     demo/meeting[?in=minutes&title=…&service=zoom|…|none&on=0]
    ///     demo/freeze[?t=seconds]   demo/anchortarget[?on=0]   demo/picture?style=…&size=…|on=0
    ///     anchor/front   anchor/release
    static func parse(_ url: URL) -> AppCommand? {
        guard url.scheme?.lowercased() == scheme,
              let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        else { return nil }

        var segments: [String] = []
        if let host = components.host, !host.isEmpty { segments.append(host) }
        segments += components.path.split(separator: "/").map(String.init)
        let route = segments.map { $0.lowercased() }.joined(separator: "/")

        var query: [String: String] = [:]
        for item in components.queryItems ?? [] where query[item.name.lowercased()] == nil {
            query[item.name.lowercased()] = item.value ?? ""
        }

        switch route {
        case "open":
            guard let page = query["page"] else { return .open(nil) }
            // A page of the user's is named by its UUID as stored (capitals): as given first.
            return (ExpandedPage(rawValue: page) ?? ExpandedPage(rawValue: page.lowercased())).map { .open($0) }
        case "close": return .close
        case "pin": return .togglePin
        case "settings": return .showSettings
        case let route where route.hasPrefix("widget/"):
            let name = String(route.dropFirst("widget/".count))
            let target: WidgetTarget? = WidgetID(string: name).map { .instance($0) }
                ?? IslandWidgetKind.allCases.first { $0.rawValue.lowercased() == name }.map { .kind($0) }
            return target.map { query["customize"] == "1" ? .customizeWidget($0) : .editWidget($0) }
        case "settings/storage": return .showStorage
        case "settings/whatsnew": return .showWhatsNewFromSettings
        case "demo/swipe": return .swipeSettings(back: query["back"] != "0")
        case let route where route.hasPrefix("settings/"):
            return IslandSettingsPane.named(String(route.dropFirst("settings/".count))).map { .showSettingsPane($0) }
        case "customize": return .customize
        case "tour/end": return .tour(nil)
        case let route where route.hasPrefix("tour/"):
            // The route comes lowercased: `nowplayingseek` is `nowPlayingSeek`.
            let name = String(route.dropFirst("tour/".count))
            return TourFocus.allCases.first { $0.rawValue.lowercased() == name }.map { .tour($0) }
        case "assistant", "siri": return .assistant
        case "diagnostics/send": return .sendDiagnostics
        case "diagnostics/periodic": return .sendPeriodicDiagnostics
        case "diagnostics/baseline": return .publishBaseline
        case "anchor/front": return .anchorFrontWindow
        case "anchor/release": return .releaseAnchoredWindow
        case "demo/anchortarget": return .demo(.anchorTarget(query["on"] != "0"))
        case "demo/recording": return .demo(.recording(query["on"] != "0"))
        case "demo/camera": return .demo(.camera(query["do"] ?? "on", query["on"] != "0"))
        case "demo/recordingthumbnail": return .demo(.recordingThumbnail)
        case "demo/crash": return .demo(.crash)
        case "demo/update": return .demo(.update(query["on"] != "0"))
        case "record": return .toggleRecording

        case "media/play": return .media(.play)
        case "media/pause": return .media(.pause)
        case "media/toggle": return .media(.togglePlayPause)
        case "media/next": return .media(.next)
        case "media/previous": return .media(.previous)

        case "timer":
            guard let raw = query["minutes"] else { return .startTimer(minutes: defaultTimerMinutes) }
            guard let minutes = Double(raw), minutes > 0, minutes <= maximumTimerMinutes else { return nil }
            return .startTimer(minutes: minutes)
        case "timer/cancel": return .cancelTimer
        case "stopwatch": return .startStopwatch
        case "fans/remove-helper": return .removeFanHelper
        case "whatsnew": return .showWhatsNew
        case "whatsnew/details": return .showWhatsNewDetails(query["topic"].flatMap(ReleaseNotes.Section.init) ?? .new)
        case "appinfo": return .showAppInfo

        case "demo/media": return .demo(.media)
        case "demo/charging": return .demo(.charging)
        case "demo/unplug": return .demo(.unplug)
        case "demo/low": return .demo(.low)
        case "demo/timerdone": return .demo(.timerDone)
        case "demo/drop": return .demo(.drop)
        case "demo/shelf": return .demo(.shelf)
        case "demo/shelfpreview": return .demo(.shelfPreview(query["index"].flatMap { Int($0) }))
        case "demo/pageswipe": return .demo(.pageSwipe(next: query["dir"] != "back", turns: query["short"] != "1"))
        case "demo/reset": return .demo(.reset)
        case "demo/volume":
            return level(query["level"], default: defaultDemoVolume).map { .demo(query["external"] == "1" ? .volumeCard($0) : .volume($0)) }
        case "demo/brightness":
            return level(query["level"], default: defaultDemoBrightness).map { .demo(.brightness($0)) }
        case "demo/hover":
            switch query["inside"]?.lowercased() {
            case nil, "1", "true": return .demo(.hover(true))
            case "0", "false": return .demo(.hover(false))
            default: return nil
            }
        case "demo/state": return .demo(.state)
        case "demo/power":
            switch query["source"]?.lowercased() {
            case "battery": return .demo(.power(true))
            case "charger": return .demo(.power(false))
            case "real", nil: return .demo(.power(nil))
            default: return nil
            }
        case "demo/away": return .demo(.away(query["on"] != "0"))
        case "demo/replacespotlight": return .demo(.replaceSpotlight(query["on"] != "0"))
        case "demo/memorypressure": return .demo(.memoryPressure)
        case "demo/segments": return .demo(.segments)
        case "demo/airpods": return .demo(.airPods)
        case "demo/displays": return .demo(.displays)
        case "demo/meeting":
            guard query["on"] != "0" else { return .demo(.meeting(nil)) }
            return MeetingDemo(query).map { .demo(.meeting($0)) }
        case "demo/agent":
            guard query["on"] != "0" else { return .demo(.agent(nil)) }
            return AgentDemo(rawValue: query["state"] ?? "command").map { .demo(.agent($0)) }
        case "demo/lyrics":
            guard query["on"] != "0" else { return .demo(.lyrics(nil)) }
            return LyricsDemo(query).map { .demo(.lyrics($0)) }
        case "demo/lockscreen":
            guard query["on"] != "0" else { return .demo(.lockScreen(nil)) }
            return LockScreenDemo(query).map { .demo(.lockScreen($0)) }
        case "demo/track": return .demo(.track(query["title"].flatMap { $0.isEmpty ? nil : $0 } ?? "Island Lights"))
        case "demo/lastplayed": return .demo(.lastPlayed(query["on"] != "0"))
        case "demo/quiet": return .demo(.quiet(query["on"] != "0"))
        case "display":
            switch query["on"] {
            case "auto": return .islandScreen(.automatic)
            case "macbook", "builtin": return .islandScreen(.builtIn)
            case "monitor", "external": return .islandScreen(.external(nil))
            default: return nil
            }
        case "demo/airpodsmode":
            let modes: [String: AirPodsListeningMode] = ["anc": .noiseCancellation, "transparency": .transparency,
                                                         "adaptive": .adaptive, "off": .off]
            return modes[query["mode"]?.lowercased() ?? "anc"].map { .demo(.airPodsMode($0)) }
        case "demo/siriapps": return .demo(.siriApps)
        case "demo/siriclipboard": return .demo(.siriClipboard)
        case "demo/sirisample": return .demo(.siriSample)
        case "demo/siritype": return .demo(.siriType(query["text"] ?? "notch", milliseconds: query["ms"].flatMap(Int.init) ?? 120))
        case "demo/surface":
            return query["style"].flatMap { IslandGlassStyle(rawValue: $0.lowercased()) }.map { .demo(.surface($0)) }
        case "demo/pressbar":
            guard let bar = query["bar"].flatMap(Int.init), let segment = query["segment"].flatMap(Int.init) else { return nil }
            return .demo(.pressBar(bar: bar, segment: segment, hold: query["hold"].flatMap(Double.init) ?? 0.1))
        case "demo/studiostate": return .demo(.studioState)
        case "demo/studionewpage": return .demo(.studioNewPage)
        case "demo/pressbarbutton": return .demo(.pressBarButton(query["n"].flatMap(Int.init) ?? 0))
        case "demo/studioremovepage": return query["page"].flatMap(ExpandedPage.init(rawValue:)).map { .demo(.studioRemovePage($0)) }
        case "demo/studiostress":
            return .demo(.studioStress(rounds: query["rounds"].flatMap(Int.init) ?? 20, press: query["press"] == "1"))
        case "demo/studiomode":
            guard let mode = query["mode"]?.lowercased(), ["widgets", "topbar", "size"].contains(mode) else { return nil }
            return .demo(.studioMode(mode))
        case "demo/studiopage": return query["page"].flatMap(ExpandedPage.init(rawValue:)).map { .demo(.studioPage($0)) }
        case "demo/addwidget":
            guard let kind = query["kind"].flatMap(IslandWidgetKind.init(rawValue:)) else { return nil }
            let size = query["w"].flatMap(Int.init).flatMap { w in query["h"].flatMap(Int.init).map { GridSize(width: w, height: $0) } }
            let options = query["options"].map { Set($0.split(separator: ",").map { ElementID(rawValue: String($0)) }) }
            return .demo(.addWidget(kind, query["page"].flatMap(ExpandedPage.init(rawValue:)) ?? .home, query["on"] != "0",
                                    size: size, options: options))
        case "demo/picturewidgets": return .demo(.pictureWidgets(query["on"] != "0"))
        case "demo/picture":
            if query["on"] == "0" { return .demo(.pictureEnd) }
            guard let style = query["style"].flatMap({ IslandGlassStyle(rawValue: $0.lowercased()) }),
                  // A drawn desktop: the user's own is not for a picture that ships.
                  let desktop = DesktopBackdropStyle(rawValue: query["desktop"] ?? DesktopBackdropStyle.system.rawValue),
                  desktop != .desktop else { return nil }
            if let activity = query["activity"] {
                return PictureActivity(rawValue: activity).map { .demo(.activityPicture(desktop, style, $0)) }
            }
            guard let scale = query["size"].flatMap(IslandScale.init(rawValue:)) else { return nil }
            return .demo(.picture(desktop, style, scale))
        case "demo/opencurve":
            guard let name = query["name"], !name.isEmpty else { return .demo(.openCurve(.standard)) }
            return OpenCurve(rawValue: name).map { .demo(.openCurve($0)) }
        case "demo/freeze":
            guard let raw = query["t"] else { return .demo(.freeze(nil)) }
            guard let time = TimeInterval(raw), time >= 0 else { return nil }
            return .demo(.freeze(time))

        default: return nil
        }
    }

    /// A 0…1 level; missing means `fallback`, out of range or non-numeric means invalid.
    private static func level(_ raw: String?, default fallback: Double) -> Double? {
        guard let raw else { return fallback }
        guard let value = Double(raw), (0...1).contains(value) else { return nil }
        return value
    }
}
