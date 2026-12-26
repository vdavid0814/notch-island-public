import AppKit
import Observation

/// The composition root: owns every store, controller and system service, and wires them together.
///
/// It holds no feature logic. Its jobs are (1) forwarding feature events to banners, haptics and
/// sounds, (2) starting and stopping features when preferences, permissions or system state
/// change, and (3) translating `AppCommand`s into intents on the stores.
@Observable final class AppModel {
    /// Created on first access (from `NotchIslandApp.init`, on the main actor). Creating it starts
    /// nothing; `start()` does, once the app has finished launching.
    static let shared: AppModel = {
        // Before anything reads a setting.
        AppSettingsStore.applyPending()
        return AppModel()
    }()

    /// Stands in for the notch while no screen exists, so views and layout always have a size.
    nonisolated static let fallbackNotchSize = CGSize(width: 180, height: 32)

    let preferences: Preferences
    let island = IslandModel()
    let banners = BannerCenter()
    let media = MediaController()
    /// Music's own song-change notification, off while the island shows new titles.
    private let musicNotifications = MusicNotifications()
    let power = PowerMonitor()
    /// The battery history (recorded from launch on), details and chart.
    let battery = BatteryCenter()
    let airPods = AirPodsMonitor()
    let listeningModes = AirPodsListeningModeWatch()
    /// The newest version from GitHub, downloaded from About.
    let updater = AppUpdater()
    let stats = SystemStatsMonitor()
    /// The chip's temperature (Chip Temperature, Fan Control), read only while shown.
    let thermals = ThermalMonitor()
    /// The fans (Fan Control, MacBook Pro only), read only while shown.
    let fans = FanCenter()
    /// The Screen Recording widget's recorder; the island shows it while it records.
    let recorder = ScreenRecorder()
    /// The Camera widget's camera, on only while shown (`CameraCenter`).
    let camera = CameraCenter()
    /// The saved movie in the screen's corner, as macOS shows its own recordings.
    @ObservationIgnored let recordingThumbnail = RecordingThumbnail()
    let levels = LevelsController()
    let shelf = ShelfStore()
    let timers = TimerStore()
    /// Home's board.
    let widgets = WidgetStore()
    /// Every page's board, home's among them.
    @ObservationIgnored private(set) var boards: WidgetPages!
    /// Widgets on the black in Light Mode with Liquid Glass (`LightGlassBackdrop`).
    @ObservationIgnored private(set) var lightBackdrop: LightGlassBackdrop!
    let studio = WidgetStudio()
    let tour = SettingsTour()
    let fullscreen = FullscreenMonitor()
    let assistant = AssistantModel()
    /// What the user copied, for Siri's Clipboard (⌘4).
    let clipboard = ClipboardHistory()
    /// Control Center switches (the Wi-Fi widget, the top bar's toggles).
    let controls = SystemControls()
    /// The coming events, read only while something shows them or watches for the next one (`MeetingWatch`).
    let calendar = CalendarService()
    /// The notice of an event about to start (Live Activities ▸ Calendar).
    let meetings = MeetingWatch()
    /// The words of the song that plays (Live Activities ▸ Lyrics).
    let lyrics = LyricsCenter()
    /// Coding agents: at work, done, or waiting for a permission (Live Activities ▸ Permission Requests).
    let agents = AgentCenter()
    /// The notch while the Mac is locked (Live Activities ▸ Lock Screen).
    let lockScreen = LockScreenNotch()
    /// The screens connected, and the notice a monitor plugged in brings.
    let displays = DisplayCenter()
    @ObservationIgnored private let commandSpaceTap = CommandSpaceTap()
    /// Whether ⌘Space is really caught (About ▸ Permissions shows it).
    private(set) var commandSpaceState: InterceptionState = .off
    /// `demo/quiet`: what plays goes on, unseen, so the island rests (for checking the rest with
    /// the user's music on). Not stored.
    var demoQuietsMedia = false
    let permissions = PermissionCenter()
    let activity = SystemActivity()
    let haptics: Haptics
    let launchAtLogin = LaunchAtLogin()
    /// Reports to the developer and the user's bug reports (About ▸ Diagnostics).
    let diagnostics = DiagnosticsCenter()

    /// Geometry of the screen the island lives on; nil while no screen exists (clamshell with no
    /// display, or the moment between two display configurations).
    private(set) var metrics: NotchMetrics?

    /// Recomputed from `metrics` and the preferences that size the island (scale, Siri's window,
    /// the panel) — at the size of the page the island shows (`size(of:)`); the window controller
    /// observes it to re-stage the panel when any changes, a page of another size too.
    var layout: IslandLayout {
        var layout = layout(for: island.page)
        if agents.cardHeight > 0 { layout.agentCardHeight = agents.cardHeight }
        layout.liveRows = liveItems.count
        layout.shelfPreview = island.page == .shelf && shelf.preview != nil
        return layout
    }

    /// What is going on, as the panel's strip shows it (`IslandController.updateLiveItems`).
    var liveItems: [LiveItem] = []

    /// The island at `page`'s size: its own (`PageSize`), or every page's.
    func layout(for page: ExpandedPage) -> IslandLayout { layout(for: size(of: page)) }

    /// The island at `size`.
    func layout(for size: PageSize) -> IslandLayout {
        IslandLayout(notch: metrics?.notchSize ?? Self.fallbackNotchSize, scale: size.scale,
                            screen: metrics?.screenFrame.size ?? .zero, siri: preferences.siri.layout,
                            nowPlayingWidth: CGFloat(preferences.nowPlayingWidth),
                            trackTitleSize: CGFloat(preferences.trackTitleSize),
                            trackTitleDetailed: preferences.trackTitleStyle == .details,
                            whatsNewRows: whatsNewRows, panel: size.panel.layout,
                            display: DisplayProfile.factor(for: metrics),
                            settingsFillsLikeReference: DisplayProfile.isKnown(metrics))
    }

    /// The island at the size of the page Settings ▸ Widgets shows and edits (Top Bar mode's blank
    /// page: every page's size).
    var studioLayout: IslandLayout {
        studio.showsBlankPage ? layout(for: PageSize(panel: preferences.panel, scale: preferences.scale)) : layout(for: studio.page)
    }

    /// Top Bar mode on the island at the size every page shares, so the stage stays short and the
    /// bars' cards under it are in sight without scrolling: the page shown if it has that size, or
    /// the first page that does, or the shelf, or a blank page (`WidgetStudio.showsBlankPage`). As
    /// the mode goes, the page shown before it again.
    private func studioModeChanged(from old: WidgetStudio.Mode, to new: WidgetStudio.Mode) {
        if new == .topBar {
            studio.pageBeforeTopBar = studio.page
            let pages = StudioPageBar.pages(self)
            let shared = { (page: ExpandedPage) in self.preferences.pageSizes[page.rawValue] == nil }
            let page = pages.contains(studio.page) && shared(studio.page) ? studio.page
                : pages.first { $0.isBoard && shared($0) } ?? (availablePages.contains(.shelf) ? .shelf : nil)
            studio.showsBlankPage = page == nil
            if let page { showStudioPage(page) }
        } else if old == .topBar {
            studio.showsBlankPage = false
            if let before = studio.pageBeforeTopBar, StudioPageBar.pages(self).contains(before) { showStudioPage(before) }
            studio.pageBeforeTopBar = nil
        }
    }

    /// `page` on the stage at once (in a mode switch's own turn), the shelf's card with it.
    private func showStudioPage(_ page: ExpandedPage) {
        let old = studio.page
        guard page != old else { return }
        studio.showPage(page)
        if page == .shelf || old == .shelf { ShelfCardFade.set(isShown: page == .shelf) }
    }

    /// A page's size: its own (set on it in Size), or every page's (`preferences.panel`, `.scale`).
    /// A page drawn otherwise (the shelf) takes every page's.
    func size(of page: ExpandedPage) -> PageSize {
        // The camera's stages grow from the size of the page it was on.
        let page = page.isCamera ? camera.returnPage : page
        return preferences.pageSizes[page.rawValue] ?? PageSize(panel: preferences.panel, scale: preferences.scale)
    }

    /// The board's cells of `page`.
    func panel(for page: ExpandedPage) -> PanelSettings { size(of: page).panel }

    /// The panel's pages on this Mac with these settings: the shelf while it is on, the battery page
    /// only with a battery (`open?page=` and Spotlight ask for the others in vain).
    var availablePages: [ExpandedPage] {
        ExpandedPage.allCases.filter { page in
            switch page {
            case .shelf: preferences.shelfEnabled
            case .battery: power.hasBattery
            default: true
            }
        } + preferences.header.customPages.map(\.page)
    }

    /// The panel's board set (Settings ▸ Widgets ▸ Size) for the page Size shows, not the others:
    /// its board follows the grid, each widget on its cells; `leadingColumns` of the columns added
    /// (or taken away) at the leading side.
    func setPanel(_ panel: PanelSettings, leadingColumns: Int? = nil) {
        let page = studio.page
        setSize(PageSize(panel: panel, scale: size(of: page).scale), of: page)
        boards.store(for: page).follow(panel.grid, leadingColumns: leadingColumns)
    }

    /// The ready-made size (Settings ▸ Widgets ▸ Size) of the page Size shows, not the others.
    func setScale(_ scale: IslandScale) {
        let page = studio.page
        setSize(PageSize(panel: size(of: page).panel, scale: scale), of: page)
    }

    /// The ready-made size of every page (General's Size when Open): none keeps one of its own.
    func setScaleEverywhere(_ scale: IslandScale) {
        preferences.scale = scale
        preferences.pageSizes = preferences.pageSizes.mapValues { PageSize(panel: $0.panel, scale: scale) }
        dropSizesLikeEveryPages()
    }

    /// The page Size shows, at its size, made every page's: each board on its grid.
    func applySizeToAllPages() {
        let size = size(of: studio.page)
        preferences.panel = size.panel
        preferences.scale = size.scale
        preferences.pageSizes = [:]
        boards.follow(size.panel.grid)
    }

    /// The page Size shows back at the size every page shares, its own taken away (Reset Size): its
    /// board on that grid, the columns it loses or gains shared between its sides.
    func resetPageSize() {
        let page = studio.page
        guard pageHasOwnSize else { return }
        let store = boards.store(for: page)
        preferences.pageSizes[page.rawValue] = nil
        let grid = panel(for: page).grid
        store.follow(grid, leadingColumns: Self.leadingColumns(of: store.board, to: grid.columns))
    }

    /// Whether the page Size shows has a size of its own (Reset Size takes it away).
    var pageHasOwnSize: Bool { preferences.pageSizes[studio.page.rawValue] != nil }

    /// The columns `board` gains (or, negative, loses) at its leading side on its way to `columns`:
    /// half of them, kept centred — and, losing some, so that none of its widgets is cut off where
    /// that can be.
    nonisolated static func leadingColumns(of board: WidgetBoard, to columns: Int) -> Int {
        let change = columns - board.grid.columns
        guard change < 0, !board.widgets.isEmpty else { return change / 2 }
        let lost = -change
        let first = board.widgets.map(\.frame.column).min() ?? 0
        let end = board.widgets.map { $0.frame.column + $0.frame.width }.max() ?? board.grid.columns
        let fewest = max(0, lost - (board.grid.columns - end)), most = min(lost, first)
        return -(fewest <= most ? min(max(lost / 2, fewest), most) : lost / 2)
    }

    /// Whether some page's size differs from the one Size shows (Apply to All Pages would change it).
    var pagesDifferInSize: Bool {
        let shown = size(of: studio.page)
        return preferences.header.orderedPages.filter(\.isBoard).contains { size(of: $0) != shown }
    }

    private func setSize(_ size: PageSize, of page: ExpandedPage) {
        preferences.pageSizes[page.rawValue] = size
        dropSizesLikeEveryPages()
    }

    /// A page's own size that is every page's anyway is not kept.
    private func dropSizesLikeEveryPages() {
        let every = PageSize(panel: preferences.panel, scale: preferences.scale)
        preferences.pageSizes = preferences.pageSizes.filter { $0.value != every }
    }

    /// The saved notch styles (Settings ▸ Widgets' Save Notch Style and Open Notch Styles).
    let notchStyles = NotchStyleStore()
    let appSettings = AppSettingsStore()

    /// The island as Settings ▸ Widgets has it now, as a notch style (not yet named or kept).
    func currentNotchStyle() -> NotchStyle {
        let pages = preferences.header.orderedPages.filter(\.isBoard)
        let boards = Dictionary(uniqueKeysWithValues: pages.map { ($0.rawValue, self.boards.store(for: $0).board) })
        let look = NotchStyle.Look(glassStyle: preferences.glassStyle, theme: preferences.theme,
                                   musicBars: preferences.musicBars.rawValue, musicBarsOnPower: preferences.musicBarsOnPower.rawValue,
                                   levelStyle: preferences.levelStyle.rawValue)
        return NotchStyle(name: "", panel: preferences.panel, scale: preferences.scale, header: preferences.header, boards: boards,
                          look: look, pageSizes: preferences.pageSizes)
    }

    /// Whether the island is as `style` has it.
    func isCurrent(_ style: NotchStyle) -> Bool {
        let now = currentNotchStyle()
        return now.panel == style.panel && now.scale == style.scale && now.header == style.header && now.boards == style.boards
            && (style.look == nil || now.look == style.look) && now.pageSizes ?? [:] == style.pageSizes ?? [:]
    }

    /// The island as `style` has it: its look, its pages and top bar, its cells and size, every board. A page
    /// of the user's it does not have goes, with its board; a board it does not have is emptied.
    /// The boards' changes are steps Undo takes back.
    func open(_ style: NotchStyle) {
        if let look = style.look {
            preferences.glassStyle = look.glassStyle
            preferences.theme = look.theme
            if let bars = MusicBarsStyle(rawValue: look.musicBars) { preferences.musicBars = bars }
            if let bars = MusicBarsStyle(rawValue: look.musicBarsOnPower) { preferences.musicBarsOnPower = bars }
            if let level = LevelHUDStyle(rawValue: look.levelStyle) { preferences.levelStyle = level }
        }
        preferences.header = style.header.replacing(preferences.header)
        boards.sync(preferences.header.orderedPages)
        preferences.scale = style.scale
        preferences.panel = style.panel
        preferences.pageSizes = style.pageSizes ?? [:]
        for page in preferences.header.orderedPages where page.isBoard {
            let store = boards.store(for: page)
            store.load(style.boards[page.rawValue] ?? WidgetBoard(widgets: [], grid: panel(for: page).grid))
        }
        if !preferences.header.orderedPages.contains(studio.pendingPage ?? studio.page) { studio.showPage(.home) }
        if !preferences.header.orderedPages.contains(island.page) { island.page = .home }
    }

    /// The panel, its scale and every board as they are now (Settings ▸ Widgets ▸ Size).
    func sizeSnapshot() -> SizeSnapshot {
        SizeSnapshot(panel: preferences.panel, scale: preferences.scale, pageSizes: preferences.pageSizes, boards: boards.snapshot())
    }

    /// All of it back as `snapshot` had it, every widget where it was.
    func restoreSize(_ snapshot: SizeSnapshot) {
        preferences.scale = snapshot.scale
        preferences.panel = snapshot.panel
        preferences.pageSizes = snapshot.pageSizes
        boards.restore(snapshot.boards)
    }

    /// The board the Widgets stage shows and edits: the studio's page's.
    var editedWidgets: WidgetStore { boards.store(for: studio.page) }

    /// Clear picked in Settings (asked for, Dec 1): its background blur starts at 20 %. Its widgets'
    /// background, black at 20 %, is set by `LightGlassBackdrop` as Clear begins.
    func pickClear() {
        preferences.islandBlur = Preferences.defaultIslandBlur
    }

    /// A new page of the user's, an empty board, at the picker's end; nil at the limit.
    @discardableResult
    func addPage(title: String? = nil, symbol: String = CustomPage.defaultSymbol) -> ExpandedPage? {
        var header = preferences.header
        let trimmed = title?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard let page = header.addCustomPage(title: trimmed.isEmpty ? header.nextCustomTitle : trimmed, symbol: symbol) else { return nil }
        preferences.header = header
        _ = boards.store(for: page)
        return page
    }

    /// Takes a page of the user's away with its board and its widgets' data.
    func removePage(_ page: ExpandedPage) {
        guard page.isCustom else { return }
        preferences.header.removeCustomPage(page)
        if studio.page == page || studio.pendingPage == page { studio.showPage(.home) }
        if island.page == page { island.page = .home }
        boards.sync(preferences.header.orderedPages)
        preferences.pageSizes[page.rawValue] = nil
    }

    /// The pages the top bar's picker offers, in the user's order (`HeaderLayout`). A hidden page
    /// is still there for what asks for it by name (the battery in the bar, `open?page=`).
    var pickerPages: [ExpandedPage] { preferences.header.pages(among: availablePages) }

    /// Window Anchor: another app's window held under the notch.
    let anchor = WindowAnchor()
    /// The anchored window up at the screen's top, as a live copy the clicks go through to.
    let anchorMirror = AnchorMirror()
    /// A window is held under the notch: the top bar shows its release button.
    var isWindowAnchored: Bool { anchor.isAnchored }

    /// The page the panel shows: the one chosen, or home once that one is gone (the shelf switched
    /// off while it was the page).
    var panelPage: ExpandedPage {
        island.page == .whatsNew || island.page == .appInfo || island.page.isCamera || availablePages.contains(island.page) ? island.page : .home
    }

    /// The camera at a stage of its own in the island (`ExpandedPage.camera`, `.cameraFull`), or
    /// back on the panel's page it grew from: the island keeps open until it is closed.
    func showCamera(_ page: ExpandedPage) {
        if page.isCamera, !island.page.isCamera { camera.returnPage = island.page }
        controller.showCamera(page)
    }

    /// Red: the camera off, the panel back as it was.
    func closeCamera() {
        camera.turnOff()
        controller.showCamera(camera.returnPage)
    }

    /// Created at the end of `init` (it needs `self`) and never replaced, hence not observed.
    @ObservationIgnored private(set) var controller: IslandController!

    @ObservationIgnored private let dragMonitor = DragSessionMonitor()
    @ObservationIgnored private let demo = DemoDirector()
    /// `demo/away`: Settings told nobody is at the Mac (or that someone is back).
    func simulateAway(_ away: Bool) {
        windowController?.userAway(away)
    }

    @ObservationIgnored private var windowController: IslandWindowController?
    @ObservationIgnored private var settingsWindow: SettingsWindowController?
    @ObservationIgnored private var customizeWindow: WidgetEditorWindowController?

    @ObservationIgnored private var isRunning = false
    @ObservationIgnored private var hasStartedController = false
    @ObservationIgnored private var isFollowingTransitions = false
    /// Commands that arrive before `start()`: a URL that launches the app is delivered before
    /// `applicationDidFinishLaunching`.
    @ObservationIgnored private(set) var pendingCommands: [AppCommand] = []

    /// The feature state last applied; nil while stopped.
    @ObservationIgnored private var appliedFeatures: FeatureState?
    /// Bumped by `stop()` so a re-arm that was already queued by the observation loop dies.
    @ObservationIgnored private var featureGeneration = 0
    /// True between a forwarded `externalDragBegan()` and its `externalDragEnded()`, so the two
    /// always pair up even if the shelf is switched off or a drag-out flag flips mid-drag.
    @ObservationIgnored private var isForwardingDrag = false
    /// The volume card that runs out to macOS's own when that one is not under the notch.
    @ObservationIgnored private(set) lazy var liquidCard = LiquidCard(model: self)

    init(preferences: Preferences = Preferences()) {
        self.preferences = preferences
        boards = WidgetPages(home: widgets)
        // A panel stored before the board was set by its cells: its board's grid at the default cell.
        if preferences.panel.isFromBefore {
            let grid = widgets.board.grid
            preferences.panel = PanelSettings(cell: PanelSettings().cell, gap: Double(grid.gap), columns: grid.columns, rows: grid.rows)
        }
        // Each page on its own size's grid.
        boards.grid = { [unowned preferences] page in
            (preferences.pageSizes[page.rawValue]?.panel ?? preferences.panel).grid
        }
        boards.followPages()
        boards.sync(preferences.header.orderedPages)
        haptics = Haptics(preferences: preferences)
        controller = IslandController(model: self)
        studio.onCustomizingChange = { [unowned self] old in
            settingsHistory.moved(from: SettingsPlace(pane: settingsPane, customizing: old), to: settingsPlace)
        }
        studio.onModeChange = { [unowned self] old, new in studioModeChanged(from: old, to: new) }
        assistant.onClose = { [weak self] in self?.controller.closeAssistant() }
        recorder.onStop = { [weak self] in self?.controller.recordingStopped() }
        recorder.onStart = { [weak self] in self?.recordingThumbnail.dismiss(animated: false) }
        recorder.onSaved = { [weak self] url, display in self?.recordingThumbnail.show(url, display: display) }
        assistant.onCommand = { [weak self] command in
            guard let self else { return }
            if case .open = command {
                // The panel takes the assistant's place, as the header's Siri button came from it.
                self.perform(command)
                self.controller.closeAssistant()
            } else {
                // Closed first, so the keyboard is handed back before a window (Settings) opens.
                self.controller.closeAssistant()
                self.perform(command)
            }
        }
        assistant.mediaState = { [weak self] in
            guard let self, self.preferences.showNowPlaying, self.media.item != nil else { return .none }
            return self.media.isPlaying ? .playing : .paused
        }
        assistant.onFileAccessSettled = { [weak self] in self?.windowController?.assistantNeedsKeyboard() }
        assistant.settings = { [weak preferences] in preferences?.siri ?? SiriSettings() }
        assistant.enableCurrencies = { [weak preferences] in preferences?.siri.convertsCurrency = true }
        assistant.clipboard = { [weak self] in self?.clipboard.itemsForList() ?? [] }
        assistant.setGalleryLayout = { [weak preferences] in preferences?.siri.galleryLayout = $0 }
        assistant.keepsLists = { [weak self] in self?.preferences.commandSpaceOpensSiri ?? true }
        assistant.system = .live(controls: controls, isPinned: { [weak self] in self?.island.isPinned ?? false })
        assistant.timerIsActive = { [weak self] in self?.timers.isCountdownActive ?? false }
        // People & Calendar (⌘8): the events the Up Next widget reads, leased while it is open.
        assistant.calendarAccess = { [weak self] in
            switch self?.calendar.access {
            case .granted?: .granted
            case .notDetermined?: .notDetermined
            default: .denied
            }
        }
        assistant.calendarEvents = { [weak self] query in
            guard let self else { return [] }
            return CalendarService.upcoming(self.calendar.events, matching: query)
        }
        assistant.requestCalendar = { [weak self] in self?.calendar.requestAccess() }
        assistant.onCalendarLease = { [weak self] holds in
            if holds { self?.calendar.acquire() } else { self?.calendar.release() }
        }
        assistant.widgetKinds = { [weak self] in self?.widgets.board.widgets.map(\.kind) ?? [] }
        assistant.pages = { [weak self] in self?.availablePages ?? [] }
        assistant.anchorIsHolding = { [weak self] in
            guard let self, self.canAnchorWindows else { return nil }
            return self.anchor.isAnchored
        }
        assistant.onAnchorWindow = { [weak self] window in
            guard let self else { return }
            // The keyboard goes back first; then the window comes forward, and is taken once it is there.
            self.controller.closeAssistant()
            RunningWindows.switchTo(window)
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .milliseconds(400))
                self?.anchor.anchorFront()
            }
        }
        assistant.onClip = { [weak self] item, action in self?.clipAction(item, action) }
        assistant.onPaste = { [weak self] item, plain in
            guard let self else { return }
            // Siri gives the keyboard back to the app the user was typing in, then ⌘V lands there.
            let placed = self.clipboard.place(item, plain: plain)
            self.controller.closeAssistant()
            Task { @MainActor in
                await placed?.value
                try? await Task.sleep(for: .milliseconds(180))
                ClipboardHistory.pasteIntoFrontApp()
            }
        }
        commandSpaceTap.setModifiers(preferences.siri.shortcut.modifiers)
        commandSpaceTap.onStateChange = { [weak self] state in
            guard let self else { return }
            self.commandSpaceState = state
            // Refused for want of Input Monitoring (macOS 27): its own prompt, once.
            if case .failed = state, !CGPreflightListenEventAccess() { self.permissions.promptInputMonitoringOnce() }
        }
        // A permission allowed (or the list changed): refused key taps get another try.
        permissions.onChange = { [weak self] in
            self?.commandSpaceTap.retryIfFailed()
            self?.levels.retryInterception()
        }
        // A Reset of Accessibility or Input Monitoring: the key taps go before the permission does,
        // at once (the feature loop follows a moment later, too late). Let go, they are refused
        // until the user allows the app again: tried patiently, not given up after three attempts.
        permissions.onHoldKeyTaps = { [weak self] in
            self?.commandSpaceTap.stop()
            self?.levels.setInterceptionEnabled(false)
            self?.commandSpaceTap.expectRefusals()
            self?.levels.expectInterceptionRefusals()
        }
        // Like the system's ⌘Space: opens Siri, and closes it again.
        commandSpaceTap.onPress = { [weak self] in
            guard let self else { return }
            if self.island.presentation.isAssistant {
                guard self.preferences.siri.shortcutCloses else { return }
                self.controller.closeAssistant()
            } else {
                self.controller.openAssistant()
            }
        }
        wireFeatureEvents()
    }

    // MARK: Lifecycle

    /// Starts every service. Idempotent. Works without a screen: the menu bar and Settings stay
    /// usable and the window controller anchors the island once a display appears.
    func start() {
        guard !isRunning else { return }
        isRunning = true
        Log.app.notice("start")
        PerfTrace.install()

        permissions.start()
        battery.start(power: power, activity: activity)
        activity.start()
        launchAtLogin.refresh()
        power.start()
        airPods.start()
        displays.onConnected = { [weak self] _ in self?.displayConnected() }
        displays.start()
        meetings.start(self)
        lyrics.start(self)
        agents.start(self)
        shelf.pruneMissingInBackground()
        shelf.clearLeftMadeFilesInBackground()
        startShelfClearing()
        lightBackdrop = LightGlassBackdrop(model: self)
        lightBackdrop.start()

        // The window controller must exist before the island controller applies its first
        // presentation, because it stages the panel in `willTransition`.
        let window = windowController ?? IslandWindowController(model: self)
        windowController = window
        window.start()
        if !hasStartedController {
            hasStartedController = true
            controller.start()
        }
        followTransitions()
        observeFeatures()
        diagnostics.start(model: self)
        updater.startAutomaticChecks()
        // Fan Control's graphs: their past kept once one is on a board (and its readings recorded).
        fans.onRead = { [weak self] in self?.thermals.record(speed: $0, maximum: $1) }
        if FanSensors.hasFans, boards.hasFanControl { thermals.keepHistory() }
        // The liquid card's frames for where macOS's card is expected, once the launch has settled.
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(20))
            self?.liquidCard.prewarm()
        }

        // Just updated and a permission in use is missing (a copy signed differently): About shows
        // which one, instead of features that silently do nothing. Otherwise what the new version
        // brought, in the notch, until it is closed. The tour never comes by itself (a beta, Dec 1):
        // only Settings ▸ About ▸ Take the Tour starts it.
        if updater.updatedFrom != nil {
            Task { [weak self] in
                try? await Task.sleep(for: .seconds(3))
                guard let self, self.isRunning else { return }
                if self.permissionsNeedAttention {
                    self.controller.openSettings(pane: .about)
                } else if ReleaseNotes.current.version == self.updater.current {
                    self.controller.showWhatsNew(byItself: true)
                }
            }
        }

        // Siri's app icons are kept on disk for the next launch (a test run keeps none).
        AssistantIcons.disk = .caches

        let queued = pendingCommands
        pendingCommands.removeAll()
        queued.forEach(perform)

        // What the first opening of Siri needs, read ahead while nothing else is going on.
        if !hasPrewarmed {
            hasPrewarmed = true
            // At background priority: what it reads off the main thread runs on the efficiency cores.
            Task(priority: .background) { [weak self] in
                try? await Task.sleep(for: .seconds(12), tolerance: .seconds(3))
                // Not while macOS's Spotlight is the one ⌘Space opens: NotchIsland's is seldom
                // opened then, and nothing of it is kept (`AssistantModel.keepsLists`).
                guard let self, self.isRunning, !self.island.presentation.isAssistant,
                      self.preferences.commandSpaceOpensSiri else { return }
                await self.assistant.prewarm()
                guard self.isRunning, !self.island.presentation.isOpen else { return }
                AssistantRehearsal.run(model: self)
            }
        }
    }

    @ObservationIgnored private var hasPrewarmed = false
    /// NotchIsland's Spotlight replaced macOS's at the last look (`observeFeatures`).
    @ObservationIgnored private var keptSiriLists = true

    // MARK: Shelf and Clipboard

    @ObservationIgnored private var shelfClearingTimer: Timer?

    /// Files past Settings ▸ General ▸ Shelf ▸ Clear's time go: looked at every ten minutes (with
    /// two minutes' leeway, riding along with other wake-ups) while that is set and files wait.
    private func startShelfClearing() {
        shelfClearingTimer?.invalidate()
        let timer = Timer(timeInterval: 600, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.clearExpiredShelfFiles() }
        }
        timer.tolerance = 120
        RunLoop.main.add(timer, forMode: .common)
        shelfClearingTimer = timer
        clearExpiredShelfFiles()
    }

    func clearExpiredShelfFiles() {
        guard !shelf.items.isEmpty else { return }
        shelf.removeExpired(lifetime: preferences.shelfClearing.lifetime)
    }

    /// What a Clipboard row's keys and menu do besides pasting it (`ClipAction`).
    func clipAction(_ item: ClipboardItem, _ action: ClipAction) {
        switch action {
        case .togglePin:
            clipboard.togglePin(item)
        case .copy:
            clipboard.place(item)
        case .delete:
            clipboard.remove(item)
        case .open:
            if let url = item.smart?.openURL {
                controller.closeAssistant()
                NSWorkspace.shared.open(url)
            } else if let url = item.previewURL {
                controller.closeAssistant()
                NSWorkspace.shared.open(url)
            }
        case .addToShelf:
            guard preferences.shelfEnabled else { return }
            switch item.kind {
            case .files: shelf.add(item.fileURLs)
            case .image:
                // Read off the main thread: a screenshot is several megabytes.
                if let url = item.imageURL {
                    Task { [shelf] in
                        if let data = await Task.detached(priority: .userInitiated, operation: { try? Data(contentsOf: url) }).value {
                            shelf.add(.image(data))
                        }
                    }
                }
            case .text:
                if case .link(let url)? = item.smart, let url = ClipboardSmart.link(url).openURL { shelf.add(.link(url)) }
                else { shelf.add(.text(item.text)) }
            }
            // A click in a menu, not something dropped.
            haptics.play(.tick)
        }
    }

    /// Stops every service and removes every observer. Idempotent.
    func stop() {
        guard isRunning else { return }
        isRunning = false
        featureGeneration += 1
        Log.app.notice("stop")

        demo.cancel()
        diagnostics.stop()
        FeatureState.actions(from: appliedFeatures, to: .off).forEach(run)
        appliedFeatures = nil
        clipboard.setWatching(false)
        musicNotifications.apply(quiet: false)
        shelfClearingTimer?.invalidate()
        shelfClearingTimer = nil
        power.stop()
        displays.stop()
        meetings.stop()
        lyrics.stop()
        agents.stop()
        lockScreen.setEnabled(false, model: self)
        battery.stop()
        airPods.stop()
        listeningModes.stop()
        activity.stop()
        permissions.stop()
        windowController?.stop()
    }

    // MARK: Intents

    func perform(_ command: AppCommand) {
        guard isRunning else {
            pendingCommands.append(command)
            return
        }
        Log.app.info("command: \(String(describing: command), privacy: .public)")
        switch command {
        case .open(let page):
            // An explicit request (menu or URL). Without the pointer the island controller closes
            // it again after a while unless the user moves in.
            controller.expand(page: page, pinned: false, userInitiated: true)
        case .close:
            controller.collapse()
        case .togglePin:
            controller.togglePinned()
        case .media(let mediaCommand):
            // With Now Playing off every media source is stopped; a command would have no target.
            guard preferences.showNowPlaying else {
                Log.media.info("ignored \(String(describing: mediaCommand), privacy: .public): Now Playing is off")
                return
            }
            media.send(mediaCommand)
        case .startTimer(let minutes):
            timers.start(minutes: minutes)
        case .cancelTimer:
            timers.cancel()
        case .startStopwatch:
            timers.startStopwatch()
        case .showWhatsNew:
            controller.showWhatsNew()
        case .showWhatsNewDetails(let section):
            whatsNewSection = section
            whatsNewDetails = true
            controller.showWhatsNew()
        case .showAppInfo:
            controller.showAppInfo()
        case .islandScreen(let choice):
            preferences.islandScreen = choice
        case .removeFanHelper:
            Task { await fans.removeHelper() }
        case .showSettings:
            showSettings()
        case .showSettingsPane(let pane):
            showSettings(pane: pane)
        case .tour(let focus):
            showTour(focus, byLink: true)
        case .showStorage:
            showSettings(pane: .about)
            // Once About is up, its drive opened, as a click on it does.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { [weak self] in self?.settingsInfo = .storage }
        case .swipeSettings(let back):
            swipeSettings(back: back)
        case .showWhatsNewFromSettings:
            showSettings(pane: .about)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { [weak self] in self?.openWhatsNewFromSettings() }
        case .editWidget(.kind(let kind)):
            editWidget(widgets.board.first(of: kind)?.id)
        case .editWidget(.instance(let id)):
            editWidget(boards.page(containing: id) != nil ? id : nil)
        case .customizeWidget(let target):
            let id: WidgetID? = switch target {
            case .kind(let kind): widgets.board.first(of: kind)?.id
            case .instance(let id): boards.page(containing: id) != nil ? id : nil
            }
            editWidget(id)
            // Once Settings is up on the widget, its Customize, as the Customize button does.
            if let id { DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { [weak self] in self?.studio.customizing = id } }
        case .customize:
            showCustomize()
        case .assistant:
            controller.openAssistant()
        case .sendDiagnostics:
            guard diagnostics.isEnabled else {
                Log.app.notice("diagnostics/send ignored: diagnostics are off")
                return
            }
            Task { await diagnostics.sendReport(.manual) }
        case .sendPeriodicDiagnostics:
            guard diagnostics.isEnabled else { return }
            Task { await diagnostics.sendReport(.periodic) }
        case .publishBaseline:
            Task { await diagnostics.publishBaseline() }
        case .anchorFrontWindow:
            // Asking for it says the user wants it: the permission it needs is asked for.
            if preferences.anchorEnabled, !permissions.accessibilityTrusted { permissions.promptOrOpenAccessibilitySettings() }
            anchor.anchorFront()
        case .releaseAnchoredWindow:
            anchor.release()
        case .toggleRecording:
            recorder.toggle(display: metrics?.displayID)
        case .demo(let demoCommand):
            demo.run(demoCommand, model: self)
        }
    }

    /// The style the island is drawn in: the user's, except in Low Power Mode, where it is plain
    /// black — no glass sampling its backdrop, no fade gradient (the user asked for it).
    var effectiveGlassStyle: IslandGlassStyle {
        activity.isLowPowerMode ? .black : preferences.glassStyle
    }

    /// The Settings tab shown in the island; remembered across launches.
    var settingsPane: IslandSettingsPane = IslandSettingsPane.named(
        UserDefaults.standard.string(forKey: IslandSettingsPane.key) ?? ""
    ) ?? .general {
        didSet {
            UserDefaults.standard.set(settingsPane.rawValue, forKey: IslandSettingsPane.key)
            settingsHistory.moved(from: SettingsPlace(pane: oldValue, customizing: studio.customizing,
                                                      info: oldValue == .about ? settingsInfo : nil), to: settingsPlace)
        }
    }

    /// Settings' steps back and forward (two fingers sideways, `swipeSettings`).
    @ObservationIgnored let settingsHistory = SettingsHistory()

    /// Where Settings is now.
    var settingsPlace: SettingsPlace {
        SettingsPlace(pane: settingsPane, customizing: studio.customizing, info: settingsPane == .about ? settingsInfo : nil)
    }

    /// About's Storage measuring, 0…1, shown round the notch (`StorageLoadingBand`); nil: not measuring.
    var storageLoading: Double?

    /// What About has led to.
    var settingsInfo: SettingsInfoPage? {
        didSet {
            guard settingsInfo != oldValue, settingsPane == .about else { return }
            settingsHistory.moved(from: SettingsPlace(pane: .about, customizing: studio.customizing, info: oldValue), to: settingsPlace)
        }
    }

    /// Opens saved app settings: NotchIsland starts again with them (`AppSettingsStore`).
    func open(_ settings: SavedAppSettings) {
        boards.flush()
        appSettings.openAtNextLaunch(settings)
        AppUpdater.reopenAfterExit(Bundle.main.bundleURL)
        NSApp.terminate(nil)
    }

    /// The topic What's New shows: its window fits that topic's rows.
    var whatsNewSection = ReleaseNotes.Section.new
    /// What's New shows its cards (More Details); false: its highlights, as it opens.
    var whatsNewDetails = false

    /// The rows What's New's window is as high as: the highlights', or the topic's.
    private var whatsNewRows: Int {
        let notes = ReleaseNotes.current
        return whatsNewDetails || notes.highlights.isEmpty ? notes.rows(whatsNewSection) : ReleaseNotes.highlightRows
    }

    /// What's New from About's button: the island's page in Settings' place, a step of Settings'
    /// history (two fingers lead back to Settings, `WhatsNewPage`).
    func openWhatsNewFromSettings() {
        settingsInfo = .whatsNew
        controller.showWhatsNewOverSettings()
    }

    /// Two fingers sideways in Settings: to the right back where the user was, to the left forward
    /// again. A widget removed since is not opened in Customize again.
    func swipeSettings(back: Bool) {
        let wasOnWhatsNew = settingsInfo == .whatsNew
        _ = settingsHistory.step(back ? .back : .forward, from: settingsPlace) { place in
            settingsPane = place.pane
            settingsInfo = place.info
            studio.customizing = place.customizing.flatMap { boards.page(containing: $0) != nil ? $0 : nil }
        }
        // What's New is the island's page, not Settings': the step goes between the two.
        if settingsInfo == .whatsNew, !wasOnWhatsNew {
            controller.showWhatsNewOverSettings()
        } else if settingsInfo != .whatsNew, wasOnWhatsNew {
            controller.openSettings(pane: settingsPane, isStep: true)
        }
    }

    /// A widget whose editor Settings ▸ Widgets should open (from the island's context menu).
    var editingWidget: WidgetID?

    /// The open island shown empty, for Settings' pictures to be photographed (`demo/picture`).
    var isPictureScene = false
    /// The same scene with the island's widgets on it, for the website's footage (`demo/picturewidgets`).
    var pictureShowsWidgets = false

    /// Settings ▸ Widgets, with the widget's editor open (nil: the page alone).
    func editWidget(_ id: WidgetID?) {
        if let page = id.flatMap(boards.page(containing:)) { studio.showPage(page) }
        editingWidget = id
        showSettings(pane: .widgets)
    }

    /// Lets go of the window held under the notch.
    func releaseAnchoredWindow() {
        anchor.release()
    }

    /// Window Anchor can run: the preference is on and Accessibility is trusted.
    var canAnchorWindows: Bool { appliedFeatures?.anchor ?? false }

    /// The notch screen for Settings' size picture (a MacBook's own when there is none).
    var anchorScreenForSettings: AnchorScreen {
        anchorScreen ?? AnchorScreen(frame: CGRect(x: 0, y: 0, width: 1512, height: 982), band: 33, notch: CGSize(width: 185, height: 32))
    }

    /// The notch screen for the anchor, in the window server's coordinates (y down from the top of
    /// the primary display).
    private var anchorScreen: AnchorScreen? {
        guard let metrics, let screen = notchScreen, let primary = NSScreen.screens.first else { return nil }
        let frame = CGRect(x: metrics.screenFrame.minX, y: primary.frame.maxY - metrics.screenFrame.maxY,
                           width: metrics.screenFrame.width, height: metrics.screenFrame.height)
        // The menu bar (a pixel taller than the notch's safe area on this Mac); the safe area where
        // the bar hides itself.
        let band = max(screen.safeAreaInsets.top, screen.frame.maxY - screen.visibleFrame.maxY)
        return AnchorScreen(frame: frame, band: band, notch: metrics.notchSize)
    }

    /// Settings grows out of the notch, on `pane` (none: General); without a notch screen (nothing
    /// to grow out of) it opens as a window.
    /// The tour on `focus`, on its page of Settings (About's Take the Tour, `tour/…`); nil ends it.
    /// By its link, the step is set up first to be done (`setUpTourStep`).
    func showTour(_ focus: TourFocus?, byLink: Bool = false) {
        // The battery page's steps only where there is a battery: on to Size without them.
        if let focus, TourFocus.batteryPage.contains(focus), !BatteryAvailability.hasBattery { return showTour(.openSize, byLink: byLink) }
        if let pane = focus?.pane {
            // From one of the tour's pages to another, the tour shows the way and waits for the
            // click (`SettingsFocusView`); otherwise — or opened by its link — Settings opens on it.
            let leads = SettingsPresence.shared.isShown && tour.focus?.pane != nil && settingsPane != pane && !byLink
            if !leads { showSettings(pane: pane) }
        }
        tour.choice = nil
        if focus == .widgets, tour.focus != .widgets { emptyIslandForTour() }
        if focus == .newPage {
            // Room for it: the pages earlier tours made, gone with their widgets.
            for page in preferences.header.customPages where page.title == Self.tourPageTitle { removePage(page.page) }
            // No room for another page of the user's own (none of theirs is taken): on to Size without it.
            if preferences.header.customPages.count >= CustomPage.limit { return showTour(.openSize) }
            tour.page = nil
            tour.pagesBefore = Set(preferences.header.customPages.map(\.page))
            studio.customizing = nil
        }
        if byLink, let focus { setUpTourStep(focus) }
        // Its page on the stage (made here where the tour came to the step by its link).
        if focus?.isOnNewPage == true {
            let page = tourPage()
            if studio.page != page, studio.pendingPage != page { studio.showPage(page) }
        }
        // Its widget there first, where the tour came here without it; an elements step's tiles are
        // in the widget's settings, which open as its Edit opens them.
        if let focus, let kind = focus.needs {
            let store = tourStore(for: focus)
            if store.board.first(of: kind) == nil { place(kind, on: store) }
            if !focus.elements.isEmpty, let id = store.board.first(of: kind)?.id { editingWidget = id }
        }
        // By its link, the steps before it on its widget done. Customize as the step has it: closed,
        // the widget's settings open on its Customize; or open on the widget.
        if byLink, let focus, let kind = focus.needs, !focus.isOnNewPage, let id = boards.home.board.first(of: kind)?.id {
            let earlier = TourFocus.allCases.prefix { $0 != focus }
            boards.home.update(id) { widget in earlier.forEach { TourBlueprint.dress(&widget, after: $0) } }
        }
        if let focus, let kind = focus.customizes, let id = boards.home.board.first(of: kind)?.id {
            if focus.opensCustomize {
                if studio.customizing != nil { studio.customizing = nil }
                // On Home's widgets, from wherever the tour was (Top Bar mode, its battery page); the
                // page changes a moment later, and the widget's settings open on Home's.
                let elsewhere = studio.mode != .widgets || studio.page != .home
                if studio.mode != .widgets { studio.mode = .widgets }
                showStudioPage(.home)
                DispatchQueue.main.asyncAfter(deadline: .now() + (elsewhere ? 0.45 : 0)) { [weak self] in
                    guard let self, self.tour.focus == focus else { return }
                    self.editingWidget = id
                }
            } else if studio.customizing != id {
                studio.customizing = id
            }
        } else if byLink, studio.customizing != nil {
            studio.customizing = nil
        }
        // What the stage's page is as its sizing begins: one row more, or a column, is the step's goal.
        if focus?.resizes == true { tour.panelBefore = panel(for: studio.pendingPage ?? studio.page) }
        // A step already as it asks (Size open already, Siri out, Shelf last, one page only to size):
        // the one after it.
        if let focus, !focus.resizes, tourGoal(focus) != nil { return showTour(focus.next) }
        // Usage and Energy on the island itself, Settings closed; Settings again after it.
        if focus == .usageEnergy {
            controller.showOverSettings(page: tourPage())
        } else if tour.focus == .usageEnergy {
            TourIslandPanel.hide()
            if focus?.pane == nil { controller.collapse() }
        }
        let ends = focus == nil && tour.focus != nil
        tour.focus = focus
        if focus == .usageEnergy { TourIslandPanel.show(model: self) }
        if focus == .welcome { TourWelcomePanel.show(model: self) } else { TourWelcomePanel.hide() }
        // Over the screen it shows at once; on Settings once the page is there (`SettingsFocusView`).
        if let focus, focus.pane == nil { tourHeadlineShown(focus) }
        // Ended (its last step, End Tour, Settings closed): the settings kept as it started back, once
        // the tour has faded.
        if ends { DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { [weak self] in self?.restoreAfterTour() } }
    }

    /// The tour from its first step (About's Take the Tour, the only way it starts): every setting kept
    /// first, to be put back once it ends — the tour rebuilds the island. Not started where they
    /// could not be kept. A step opened by its link, to try it, keeps nothing.
    func startTour() {
        guard keepSettingsForTour() else { return }
        showTour(TourFocus.allCases.first)
    }

    /// Every setting as it is now kept as "Before the Tour", among the saved app settings, and named
    /// as the one to put back (`SettingsTour.restoreKey`): by the tour's end (`restoreAfterTour`), or
    /// by the next launch where the app quit in the tour (`AppSettingsStore.applyPending`). Only as
    /// the tour starts, so none waits where no tour ran; one waiting already (a tour begun again)
    /// stays, the settings from before the first.
    private func keepSettingsForTour() -> Bool {
        let defaults = UserDefaults.standard
        if let id = defaults.string(forKey: SettingsTour.restoreKey), appSettings.saved.contains(where: { $0.id.uuidString == id }) {
            return true
        }
        // The boards' changes still waiting to be written are settings too.
        boards.flush()
        guard let backup = appSettings.save(name: String(localized: "Before the Tour")) else {
            Log.app.error("tour not started: the settings could not be kept")
            return false
        }
        defaults.set(backup.id.uuidString, forKey: SettingsTour.restoreKey)
        Log.app.notice("tour: settings kept as \(backup.name, privacy: .public)")
        return true
    }

    /// The tour has ended: every setting as it was before it — widgets, pages, top bar, look — the
    /// app opening again with them (`open(_:)`). Ended before it changed any (End Tour on its first
    /// steps): nothing to put back, the app stays as it is and the copy kept goes.
    private func restoreAfterTour() {
        let defaults = UserDefaults.standard
        guard tour.focus == nil, let id = defaults.string(forKey: SettingsTour.restoreKey) else { return }
        defaults.removeObject(forKey: SettingsTour.restoreKey)
        guard let backup = appSettings.saved.first(where: { $0.id.uuidString == id }) else { return }
        boards.flush()
        if appSettings.isCurrent(backup) {
            Log.app.notice("tour ended: no setting changed, nothing to put back")
            return appSettings.delete(backup.id)
        }
        Log.app.notice("tour ended: settings back from \(backup.name, privacy: .public)")
        open(backup)
    }

    /// A step opened by its link (`notchisland://tour/…`, to try any one of them) as the tour comes
    /// to it: what it asks for not done yet — its widget not Added, the one it works on put there
    /// anew, Siri back in the bar, Shelf before the last page — and the stage in the step's mode on
    /// its page. Otherwise a step already as it asks would be passed over at once.
    private func setUpTourStep(_ focus: TourFocus) {
        let all = TourFocus.allCases
        let index = { (step: TourFocus) in all.firstIndex(of: step) ?? 0 }
        let isOnHome = (index(focus) > index(.widgets) && index(focus) < index(.newPage)) || focus.customizes != nil
        // The mode at once (not slid to): the page it shows comes after it, Top Bar's own pick.
        let mode: WidgetStudio.Mode? = switch focus {
        case .openSize: studio.mode == .size ? .widgets : nil
        case .resizeIsland, .resizeWider, .applyAllPages, .resetSize: .size
        case .openTopBar: studio.mode == .topBar ? .widgets : nil
        case .removeSiri, .shelfLast, .colourAll, .colourOne: .topBar
        default: (index(focus) > index(.widgets) && index(focus) < index(.openSize)) || focus.customizes != nil ? .widgets : nil
        }
        if let mode, studio.mode != mode { studio.mode = mode }
        // Home's steps on Home; Size's on a page of widgets (not the shelf).
        if isOnHome || (mode == .size && !studio.page.isBoard) { showStudioPage(.home) }
        // The widget it Adds off its board, and the later steps' (their places free, as the tour has
        // them); the one it works on too, put back where the tour's step finds it (`needs`, in
        // `showTour`).
        if isOnHome || focus.isOnNewPage {
            let store = tourStore(for: focus)
            let steps = all[index(focus)...].filter { $0.isOnNewPage == focus.isOnNewPage }
            // Those Customize's later steps work on too, or those steps would all count as done already.
            let later = steps.compactMap(\.widgetKind) + steps.compactMap(\.customizes).filter { $0 != focus.customizes }
            for kind in later + [focus.needs].compactMap({ $0 }) {
                if let widget = store.board.first(of: kind) { store.remove(widget.id) }
            }
        }
        // Home's widgets to pick, or to customize, as the Add steps before leave them; their plate back
        // at its 40 %.
        if isOnHome, index(focus) >= index(.pickAll) {
            for step in all[..<index(focus)] where !step.isOnNewPage {
                if let kind = step.widgetKind { place(kind, on: boards.home) }
            }
        }
        // Battery as its parts' step leaves it: its time left alone.
        if focus == .timeShown {
            let store = tourStore(for: focus)
            place(.battery, on: store)
            if let id = store.board.first(of: .battery)?.id {
                for element in TourFocus.batteryParts.elements { store.setOption(element.id, element.on, for: id) }
            }
        }
        if focus == .plate {
            for widget in boards.home.board.widgets where widget.background == .plate {
                boards.home.update(widget.id) { $0.backgroundOpacity = nil }
            }
        }
        // A page of a size of its own for Apply to All Pages to give every page, or Reset Size to
        // take back: a row taller, as Make It Taller leaves it.
        if (focus == .applyAllPages && !pagesDifferInSize) || (focus == .resetSize && !pageHasOwnSize) {
            var panel = panel(for: studio.page)
            panel.rows += panel.rows < PanelSettings.rowRange.upperBound ? 1 : -1
            setPanel(panel)
        }
        var header = preferences.header
        if focus == .removeSiri, !header.contains(.siri) {
            let side = HeaderLayout.standard.side(of: .siri) ?? .trailing
            header.place(.siri, on: side, at: HeaderLayout.standard.items(on: side).firstIndex(of: .siri) ?? 0)
        }
        // Button Colour: every button in its own colour again, nothing picked; the one to colour alone
        // not green yet.
        if focus == .colourAll {
            header.setTint(nil, of: HeaderItem.allCases.map(HeaderPart.item) + header.orderedPages.map(HeaderPart.page))
            studio.headerPicks = []
        }
        if focus == .colourOne, header.tint(of: .item(TourFocus.colourOneItem)).map(Self.isGreen) == true {
            header.setTint(nil, of: [.item(TourFocus.colourOneItem)])
        }
        if focus == .shelfLast, availablePages.contains(.shelf) {
            header.setPage(.shelf, hidden: false, among: availablePages)
            let pages = header.pages(among: availablePages)
            if pages.count >= 2, pages.last == .shelf, let before = header.orderedPages.firstIndex(of: pages[pages.count - 2]) {
                header.movePage(.shelf, to: before)
            }
        }
        if header != preferences.header { preferences.header = header }
    }

    /// The island the tour's widget steps start from: the top bar as it comes, Home and Shelf alone
    /// in the page picker, nothing on Home; the Widgets page on Home's widgets.
    private func emptyIslandForTour() {
        // The pages earlier tours made, gone with their widgets: this one makes its own.
        for page in preferences.header.customPages where page.title == Self.tourPageTitle { removePage(page.page) }
        var header = preferences.header
        header.resetBars()
        for page in availablePages where page != .home && page != .shelf {
            _ = header.setPage(page, hidden: true, among: availablePages)
        }
        preferences.header = header
        let home = boards.home
        home.load(WidgetBoard(widgets: [], grid: home.board.grid))
        studio.customizing = nil
        // The mode first: leaving Top Bar mode shows the page shown before it again.
        studio.mode = .widgets
        studio.showPage(.home)
    }

    /// An Add step's widget put on Home where the tour's island has it (or as near as there is
    /// room), as it comes; then on, as a choice on the step.
    func tourPlace(_ kind: IslandWidgetKind, on focus: TourFocus) {
        guard tour.focus == focus, !tour.hasChosen else { return }
        place(kind, on: tourStore(for: focus))
        tourChoiceMade(on: focus, picked: String(localized: "\(kind.title) added"))
    }

    /// What the tour names the page it makes, as its headline asks.
    static let tourPageTitle = "Battery"

    /// The board `focus` builds: the tour's page from `newPage` on, Home before it.
    func tourStore(for focus: TourFocus? = nil) -> WidgetStore {
        (focus ?? tour.focus)?.isOnNewPage == true ? boards.store(for: tourPage()) : boards.home
    }

    /// The page `newPage` made; where the tour came without it, the Battery page of the user's
    /// there is, or a new one.
    @discardableResult
    func tourPage() -> ExpandedPage {
        let custom = preferences.header.customPages
        if let page = tour.page, custom.contains(where: { $0.page == page }) { return page }
        let page = custom.first { $0.title == Self.tourPageTitle }?.page
            ?? addPage(title: Self.tourPageTitle, symbol: "battery.100percent") ?? .home
        tour.page = page
        return page
    }

    /// The tour's widget of `kind` on `store`'s board (`TourBlueprint.added`), or as near as there is room.
    private func place(_ kind: IslandWidgetKind, on store: WidgetStore) {
        let board = store.board
        // Once: a step taken again does not add a second.
        guard board.first(of: kind) == nil else { return }
        if var widget = TourBlueprint.added(kind) {
            if !board.isFree(widget.frame, for: kind),
               let rect = board.placement(for: kind, size: widget.frame.size, near: widget.frame) ?? board.freeSlot(for: kind) {
                widget.frame = rect
            }
            store.load(WidgetBoard(widgets: board.widgets + [widget], grid: board.grid, parked: board.parked, foreign: board.foreign))
        } else {
            _ = store.add(kind)
        }
    }

    /// An element switched by an elements step's tile; once each is as the step has it, on.
    func tourSetElement(_ element: TourFocus.Element, _ on: Bool) {
        guard let focus = tour.focus, focus.elements.contains(where: { $0.kind == element.kind && $0.id == element.id }),
              !tour.hasChosen else { return }
        let store = tourStore(for: focus)
        guard let widget = store.board.first(of: element.kind) else { return }
        store.setOption(element.id, on, for: widget.id)
        guard let now = store.board.first(of: element.kind),
              focus.elements.allSatisfy({ now.shows($0.id) == $0.on }) else { return }
        let done = focus.elements.map { element in
            let title = element.kind.spec.element(element.id)?.title ?? element.id.rawValue
            return element.on ? String(localized: "\(title) on") : String(localized: "\(title) off")
        }
        tourChoiceMade(on: focus, picked: ListFormatter.localizedString(byJoining: done))
    }

    /// Usage by App's title clicked on the tour's copy of it: Usage ⇄ Energy, as on the island.
    func tourSwitchMeasure() {
        guard tour.focus == .usageEnergy, !tour.hasChosen else { return }
        let store = tourStore(for: .usageEnergy)
        guard let widget = store.board.first(of: .appUsage) else { return }
        let energy = !AppUsageWidget.showsEnergy(widget)
        store.update(widget.id) { $0.config.energy = energy ? true : nil }
        tourMeasureSwitched()
    }

    /// Usage by App switched, by the tour's ring or its own title on the island: the step is done.
    func tourMeasureSwitched() {
        guard tour.focus == .usageEnergy, !tour.hasChosen,
              let widget = tourStore(for: .usageEnergy).board.first(of: .appUsage) else { return }
        let shown = AppUsageWidget.showsEnergy(widget) ? AppUsageWidget.energyTitle : AppUsageWidget.title
        tourChoiceMade(on: .usageEnergy, picked: String(localized: "\(shown) shown"))
    }

    /// A step done on Settings itself: every widget on Home picked, their plate at 20 %, the new
    /// page made, the tour page's chart made bigger and its Battery moved — or an Add step's widget
    /// put on the board some other way than its card's Add (dragged onto the stage).
    func tourProgress() {
        guard let focus = tour.focus, focus.isHandsOn || focus.widgetKind != nil, !tour.hasChosen else { return }
        // Customize closed before its step was done (Esc): its Customize again, to carry on.
        if focus.isInCustomize, !focus.closesCustomize, studio.customizing == nil, SettingsPresence.shared.isShown {
            return showTour(TourFocus.allCases.first { $0.opensCustomize && $0.customizes == focus.customizes })
        }
        if let kind = focus.widgetKind {
            guard tourStore(for: focus).board.first(of: kind) != nil else { return }
            return tourChoiceMade(on: focus, picked: String(localized: "\(kind.title) added"))
        }
        let widgets = boards.home.board.widgets
        switch focus {
        case .pickAll:
            guard widgets.count >= 2, tour.pickCount >= widgets.count else { return }
            tourChoiceMade(on: focus, picked: String(localized: "All \(widgets.count) widgets picked"))
        case .plate:
            let plates = widgets.filter { $0.background == .plate }
            guard !plates.isEmpty, plates.allSatisfy({ abs(($0.backgroundOpacity ?? $0.background.defaultOpacity) - 0.2) < 0.026 }) else { return }
            tourChoiceMade(on: focus, picked: String(localized: "Plate at 20 %"))
        case .newPage:
            guard let made = preferences.header.customPages.first(where: { !tour.pagesBefore.contains($0.page) }) else { return }
            tour.page = made.page
            tourChoiceMade(on: focus, picked: String(localized: "“\(made.title)” page created"))
        case .openSize, .resizeIsland, .resizeWider, .applyAllPages, .resetSize, .openTopBar, .removeSiri, .shelfLast,
             .colourAll, .colourOne,
             .customizeNowPlaying, .coverFit, .titleColour, .artistBold, .progressColour, .playPlace, .closeNowPlaying,
             .customizeTimer, .timerElements, .cancelSize, .closeTimer,
             .customizeRecording, .recordingColour, .recordingSymbol, .closeRecording:
            if let picked = tourGoal(focus) { tourChoiceMade(on: focus, picked: picked) }
        case .resizeChart, .moveBattery:
            let kind: IslandWidgetKind = focus == .resizeChart ? .batteryChart : .battery
            guard let now = tourStore(for: focus).board.first(of: kind), let goal = TourBlueprint.widget(kind) else { return }
            if focus == .resizeChart {
                guard now.frame.size == goal.frame.size else { return }
                tourChoiceMade(on: focus, picked: String(localized: "\(kind.title) is \(goal.frame.width) × \(goal.frame.height)"))
            } else {
                guard now.frame.column == goal.frame.column, now.frame.row == goal.frame.row else { return }
                tourChoiceMade(on: focus, picked: String(localized: "\(kind.title) moved"))
            }
        default:
            break
        }
    }

    /// What a Size or Top Bar step has come to once it is done, for its pill; nil: not yet.
    private func tourGoal(_ focus: TourFocus) -> String? {
        let panel = panel(for: studio.page)
        let size = "\(panel.columns) × \(panel.rows)"
        switch focus {
        case .openSize, .openTopBar:
            let mode: WidgetStudio.Mode = focus == .openSize ? .size : .topBar
            guard (studio.pendingMode ?? studio.mode) == mode else { return nil }
            return focus == .openSize ? String(localized: "Size open") : String(localized: "Top Bar open")
        case .resizeIsland, .resizeWider:
            guard let before = tour.panelBefore,
                  focus == .resizeIsland ? panel.rows > before.rows : panel.columns > before.columns else { return nil }
            return String(localized: "This page is \(size)")
        case .applyAllPages:
            return pagesDifferInSize ? nil : String(localized: "Every page is \(size)")
        case .resetSize:
            return pageHasOwnSize ? nil : String(localized: "This page is back at \(size)")
        case .removeSiri:
            return preferences.header.contains(.siri) ? nil : String(localized: "Siri taken out")
        case .shelfLast:
            return pickerPages.last == .shelf || !pickerPages.contains(.shelf) ? String(localized: "Shelf at the end") : nil
        case .colourAll:
            // Every button and page in one colour (nothing picked).
            let header = preferences.header
            let parts = HeaderItem.allCases.filter { $0 != .pages }.map(HeaderPart.item) + header.orderedPages.map(HeaderPart.page)
            guard let first = header.tint(of: parts[0]), parts.allSatisfy({ header.tint(of: $0) == first }) else { return nil }
            return String(localized: "Every button coloured")
        case .colourOne:
            // The one green, alone: some other button not.
            let header = preferences.header, item = TourFocus.colourOneItem
            guard let tint = header.tint(of: .item(item)), Self.isGreen(tint),
                  (header.leading + header.trailing).contains(where: { $0 != item && $0 != .pages && header.tint(of: .item($0)) != tint })
            else { return nil }
            return String(localized: "\(item.title) is green")
        case .customizeNowPlaying, .customizeTimer, .customizeRecording:
            guard let id = focus.customizes.flatMap({ boards.home.board.first(of: $0)?.id }), studio.customizing == id else { return nil }
            return String(localized: "Customize open")
        case .closeNowPlaying, .closeTimer, .closeRecording:
            guard studio.customizing == nil, let kind = focus.customizes else { return nil }
            return String(localized: "\(kind.title) is done")
        default:
            guard let kind = focus.customizes, let widget = boards.home.board.first(of: kind),
                  TourBlueprint.isDone(focus, widget, in: editedRoom(of: widget)) else { return nil }
            return String(localized: "Done")
        }
    }

    /// A colour a person would call green.
    nonisolated static func isGreen(_ rgb: IslandTheme.RGB) -> Bool {
        let color = NSColor(srgbRed: rgb.red, green: rgb.green, blue: rgb.blue, alpha: 1)
        return (0.2...0.47).contains(color.hueComponent) && color.saturationComponent > 0.3 && color.brightnessComponent > 0.25
    }

    /// A step's second way on (`TourFocus.skipTitle`): Only This Page, the size kept for it; or a part
    /// on its outline as the user sees it, left as it is.
    func tourSkip() {
        guard let focus = tour.focus, focus.skipTitle != nil, !tour.hasChosen else { return }
        if focus.lookPart != nil { return tourChoiceMade(on: focus, picked: String(localized: "Done")) }
        let panel = panel(for: studio.page)
        tourChoiceMade(on: focus, picked: String(localized: "Only this page is \(panel.columns) × \(panel.rows)"))
    }

    /// A headline is on screen: after its while, on to the next step (a click goes on sooner).
    func tourHeadlineShown(_ focus: TourFocus) {
        guard let hold = focus.hold else { return }
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: hold)
            guard let self, self.tour.focus == focus else { return }
            self.showTour(focus.next)
        }
    }

    /// A choice made on the tour's part: it shows for a moment, then the next part (or the end).
    /// Only the first counts: meanwhile the part takes no other.
    func tourChoiceMade(on focus: TourFocus, picked: String) {
        guard tour.focus == focus, !tour.hasChosen else { return }
        tour.choice = picked
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: focus.afterChoice)
            guard let self, self.tour.focus == focus else { return }
            self.showTour(focus.next)
        }
    }

    func showSettings(pane: IslandSettingsPane? = nil) {
        if isRunning, metrics != nil {
            controller.openSettings(pane: pane)
        } else {
            if let pane { settingsPane = pane }
            showSettingsWindow()
        }
    }

    /// The widget editor is Settings' Widgets tab.
    func showCustomize() {
        if isRunning, metrics != nil {
            controller.openSettings(pane: .widgets)
        } else {
            let editor = customizeWindow ?? WidgetEditorWindowController(model: self)
            customizeWindow = editor
            editor.show()
        }
    }

    func showSettingsWindow() {
        let settings = settingsWindow ?? SettingsWindowController(model: self)
        settingsWindow = settings
        settings.show()
    }

    /// Called by the window controller whenever it (re)anchors the island.
    func updateMetrics(_ metrics: NotchMetrics?) {
        guard metrics != self.metrics else { return }
        self.metrics = metrics
        if let metrics {
            Log.window.notice("anchored on display \(metrics.displayID, privacy: .public), notch \(metrics.notchSize.width, privacy: .public)×\(metrics.notchSize.height, privacy: .public) physical: \(metrics.isPhysical, privacy: .public)")
        } else {
            Log.window.notice("no screen")
        }
        // The full-screen check needs the notch screen; at launch it may run before it is known.
        fullscreen.refresh()
        controller.notchGeometryChanged()
    }

    /// `demo/state`: the island as the window layer and SwiftUI see it, in the log.
    func logIslandState() {
        guard let windowController else {
            Log.window.notice("state: window layer not started")
            return
        }
        windowController.logState()
        for (kind, summary) in OpeningMeter.shared.summaries().sorted(by: { $0.key.rawValue < $1.key.rawValue }) {
            Log.window.notice("state: \(kind.title, privacy: .public): \(summary.line, privacy: .public)")
        }
        for (title, line) in DiagnosticsMemory.lines() {
            Log.window.notice("state: \(title, privacy: .public): \(line, privacy: .public)")
        }
    }

    /// A feature that is on cannot work for want of Accessibility or Input Monitoring.
    var permissionsNeedAttention: Bool {
        let prefs = preferences
        let needsTrust = prefs.commandSpaceOpensSiri || prefs.replaceSystemHUD || prefs.anchorEnabled
        return (needsTrust && !permissions.accessibilityTrusted) || (prefs.commandSpaceOpensSiri && !permissions.inputMonitoringAllowed)
    }

    /// For diagnostics reports: the feature state last applied, and whether ⌘Space is listened for.
    var diagnosticsFeatureState: String { appliedFeatures.map { String(describing: $0) } ?? "stopped" }
    var diagnosticsCommandSpaceTapRunning: Bool { commandSpaceState == .active }
    /// The applied features want the ⌘Space tap (so a stopped tap is a problem).
    var diagnosticsCommandSpaceWanted: Bool { appliedFeatures?.commandSpace ?? false }

    /// Settings ▸ Siri changed the shortcut: the key tap listens for the new modifier at once.
    func siriShortcutChanged(_ shortcut: SiriShortcut) {
        commandSpaceTap.setModifiers(shortcut.modifiers)
    }

    // MARK: Wiring

    private func wireFeatureEvents() {
        power.onEvent = { [weak self] event in self?.powerEvent(event) }
        airPods.onConnect = { [weak self] info in self?.airPodsConnected(info) }
        airPods.onOutputsChanged = { [weak self] outputs in self?.listeningModes.follow(outputs) }
        listeningModes.onChange = { [weak self] name, mode in self?.airPodsModeChanged(name: name, to: mode) }
        airPods.systemCard = { [weak self] in self?.preferences.airPodsSystemCard ?? .cover }
        airPods.onUpdate = { [weak self] info in self?.airPodsUpdated(info) }
        levels.onChange = { [weak self] kind, source in self?.levelChanged(kind, source: source) }
        levels.onVolumeTouched = { [weak self] in self?.liquidCard.volumeTouched() }
        timers.onFinished = { [weak self] in self?.timerFinished() }
        media.onTrackChange = { [weak self] in self?.trackChanged() }
        dragMonitor.onDragBegan = { [weak self] in self?.externalDragBegan() }
        dragMonitor.onDragEnded = { [weak self] in self?.externalDragEnded() }
        anchor.screen = { [weak self] in self?.anchorScreen }
        anchor.onTargeted = { [weak self] targeted in self?.controller.setAnchorTargeted(targeted) }
        anchor.size = { [weak self] screen in
            (self?.preferences.anchorSize ?? AnchorSizePreference()).size(on: screen)
        }
        anchor.onHeldChanged = { [weak self] held in
            guard let self else { return }
            // Up at the screen's top as a live copy (the real window right under the menu bar).
            self.anchorMirror.update(held: held, screen: self.anchorScreen)
        }
        anchor.onAppWindowsChanged = { [weak self] in self?.anchorMirror.appWindowsChanged() }
        anchorMirror.onRelease = { [weak self] in self?.anchor.release(reason: "released from the stage") }
        anchorMirror.onRaisedChanged = { [weak self] raised in self?.preferences.anchorRaised = raised }
        anchorMirror.setRaised(preferences.anchorRaised)
    }

    private func powerEvent(_ event: PowerEvent) {
        // Passive: nothing appears by itself over a full-screen video (the banner would also count
        // down invisibly and pop out stale afterwards).
        guard preferences.showPowerAlerts, appliedFeatures?.hidden != true else { return }
        banners.post(.power(event), duration: preferences.powerDuration)
        haptics.play(.alert)
    }

    func airPodsConnected(_ info: AirPodsInfo) {
        DiagnosticsFlow.record(info.listeningMode.map { "airpods mode: \($0)" } ?? "airpods connected: \(info)")
        // Passive, like a power notice: nothing appears by itself over a full-screen video — but
        // macOS's own card does, and covering it is hiding it, not showing something more.
        guard preferences.showAirPods,
              appliedFeatures?.hidden != true || preferences.airPodsSystemCard == .cover else { return }
        // Covering macOS's card away from the notch: the liquid runs to it.
        if preferences.airPodsSystemCard == .cover,
           liquidCard.airPodsConnected(info, duration: preferences.airPodsDuration, flows: preferences.liquidAirPods) {
            haptics.play(.alert)
            return
        }
        banners.post(.airPods(info), duration: preferences.airPodsDuration)
        haptics.play(.alert)
    }

    /// The AirPods' noise control changed: macOS shows its card, the island covers it as it does the
    /// connection card (the same settings: shown or not, over macOS's card, flowing out, how long).
    func airPodsModeChanged(name: String, to mode: AirPodsListeningMode) {
        // The batteries last read at once (macOS's card shows them too), fresher ones after.
        var info = airPods.lastInfo[name] ?? AirPodsInfo(name: name, model: .init(name: name, productID: nil))
        info.listeningMode = mode
        airPodsConnected(info)
        Task { [weak self] in
            guard var fresh = await AirPodsMonitor.readInfo(named: name), let self else { return }
            self.airPods.remember(fresh)
            fresh.listeningMode = mode
            self.airPodsUpdated(fresh)
        }
    }

    /// Fresher batteries: only into the card still up for these headphones.
    private func airPodsUpdated(_ info: AirPodsInfo) {
        guard !liquidCard.airPodsUpdated(info), case .airPods(let shown)? = banners.current, shown.name == info.name,
              shown.listeningMode == info.listeningMode, shown != info else { return }
        banners.post(.airPods(info), duration: preferences.airPodsDuration)
    }

    /// How much longer a banner over macOS's volume card stays (asked for, v0.4.7).
    static let coveringExtra: Double = 0.2

    private func levelChanged(_ kind: LevelKind, source: LevelChangeSource) {
        if kind == .volume { controls.soundChanged() }
        // `.island`: the user is dragging the island's own slider and already sees the value.
        if source == .external { DiagnosticsFlow.record("\(kind) changed elsewhere") }
        guard preferences.showLevelHUD, source != .island else { return }
        // Over a full-screen video only a key press is answered; a Control Center or auto-brightness
        // change stays invisible there. A volume change elsewhere (an AirPods stem swipe) brings
        // macOS's own card up there too: that one is covered.
        if appliedFeatures?.hidden == true, source != .key, !(kind == .volume && source == .external) { return }
        // macOS's own card away from the notch (the desktop, a tiled window): the liquid runs to it.
        if liquidCard.handleLevel(kind, source: source, duration: preferences.levelDuration + Self.coveringExtra,
                                  flows: preferences.liquidVolume) {
            if source == .key { haptics.play(.tick) }
            return
        }
        // A key press is the user asking to see the level; a change made elsewhere is only a notice
        // and must not bury a banner already up (a power event, a finished timer).
        // A volume change made elsewhere (an AirPods stem swipe) brings macOS's own volume card up
        // under the notch, past any key tap; the banner then lies over it, in either style.
        let banner: BannerKind = if kind == .volume, source == .external { .levelCovering(kind) }
            else if preferences.levelStyle == .pill { .levelPill(kind) } else { .level(kind) }
        // Over macOS's card a little longer: it stays up a moment past a banner of the usual length.
        let duration = preferences.levelDuration + (banner == .levelCovering(kind) ? Self.coveringExtra : 0)
        banners.post(banner, duration: duration, preempting: source == .key)
        // Only a key press is felt; a Control Center slider drag (`.external`) must not buzz.
        if source == .key { haptics.play(.tick) }
    }

    /// A new song or video: its title under the notch (Live Activities ▸ New Track). A notice nobody
    /// asked for: it buries no other banner, waits for no open island, and stays away over a
    /// full-screen video.
    private func trackChanged() {
        // On the Lock Screen the player is listened to (`LockScreenNotch`), the island is not there to say it.
        guard !activity.isSuspended else { return }
        guard preferences.showNowPlaying, preferences.trackTitle, !demoQuietsMedia,
              appliedFeatures?.hidden != true, !island.presentation.isOpen else { return }
        // New Track ▸ "Browser videos too" off: YouTube and other web media change quietly.
        if !preferences.trackTitleBrowsers, SystemPlayers.isBrowser(media.item?.bundleIdentifier) { return }
        banners.post(.trackTitle, duration: preferences.trackTitleDuration, preempting: false)
    }

    private func timerFinished() {
        banners.post(.timerFinished, duration: IslandController.finishedTimerBanner)
        if preferences.timerSound {
            NSSound(named: "Glass")?.play()
        }
        haptics.play(.alert)
    }

    private func externalDragBegan() {
        // A drag that started on one of our own shelf tiles is not a drop candidate.
        guard preferences.shelfEnabled, !shelf.isDraggingOut, !isForwardingDrag else { return }
        isForwardingDrag = true
        controller.externalDragBegan()
    }

    private func externalDragEnded() {
        guard isForwardingDrag else { return }
        isForwardingDrag = false
        controller.externalDragEnded()
    }

    /// Told of every change of the island's, after the island layer's own. (Opening and closing are felt
    /// by `IslandController.presentationChanged` alone: played here too, one opening was asked for twice.)
    private func followTransitions() {
        guard !isFollowingTransitions else { return }
        isFollowingTransitions = true
        let previous = island.didTransition
        island.didTransition = { [weak self] from, to in
            previous?(from, to)
            self?.updateAnchorIslandReach(to)
            self?.meetings.islandChanged()
            self?.agents.islandChanged()
        }
    }

    /// The anchored window's name and Release beside the notch move out past the island's compact
    /// ears (what is playing) while those are out.
    private func updateAnchorIslandReach(_ presentation: IslandPresentation) {
        guard case .compact = presentation else { return anchorMirror.setIslandReach(0) }
        let layout = self.layout
        let reach = (layout.size(for: presentation).width - layout.notch.width) / 2 + layout.shoulderRadius(for: presentation)
        anchorMirror.setIslandReach(reach.rounded(.up))
    }

    // MARK: Feature observation

    private func currentFeatureState() -> FeatureState {
        FeatureState(
            showNowPlaying: preferences.showNowPlaying,
            showWebMedia: preferences.showWebMedia,
            showLevelHUD: preferences.showLevelHUD,
            levelWidgets: boards.needsLevels,
            replaceSystemHUD: preferences.replaceSystemHUD,
            accessibilityTrusted: permissions.accessibilityTrusted,
            keyTapsHeld: permissions.keyTapsHeld,
            shelfEnabled: preferences.shelfEnabled,
            suspended: activity.isSuspended,
            hideInFullscreen: preferences.hideInFullscreen,
            fullscreenActive: isPlayingVideoFullscreen,
            fullscreenPresent: needsMenuBarGuard,
            commandSpaceOpensSiri: preferences.commandSpaceOpensSiri,
            liquidVolume: preferences.liquidVolume,
            liquidAirPods: preferences.liquidAirPods,
            anchorEnabled: preferences.anchorEnabled,
            anchorByDrag: preferences.anchorByDrag,
            anchorMirror: preferences.anchorMirror,
            anchorPaused: metrics == nil,
            anchorAway: !fullscreen.fullscreenApps.isEmpty,
            lockScreen: preferences.lockScreen,
            lockedAwake: activity.isLockedAwake
        )
    }

    /// Re-arming observation loop. Tracking covers only the properties `currentFeatureState()`
    /// reads, so hover-delay or size slider drags never wake it; when it does fire, only the
    /// difference to the applied state is acted on.
    private func observeFeatures() {
        let generation = featureGeneration
        let (state, watchesClipboard, quietsMusic, hasFanControl, hasLoadGraph) = withObservationTracking {
            (currentFeatureState(), preferences.siri.showsClipboard,
             preferences.showNowPlaying && preferences.trackTitle && preferences.trackTitleQuietsMusic,
             boards.hasFanControl, boards.hasLoadGraph)
        } onChange: { [weak self] in
            // Fires in willSet on the mutating thread; the hop lands after the new value is set.
            Task { @MainActor [weak self] in
                guard let self, self.isRunning, self.featureGeneration == generation else { return }
                self.observeFeatures()
            }
        }
        clipboard.setWatching(watchesClipboard)
        musicNotifications.apply(quiet: quietsMusic)
        // The widget with the graph taken off the boards: its past is kept no more (one put back
        // starts it as it is shown).
        if !hasFanControl { thermals.stopHistory() }
        if !hasLoadGraph { stats.stopHistory() }
        let siri = preferences.siri
        clipboard.keepsImages = siri.clipboardKeepsImages
        clipboard.forgetAfterDays = siri.clipboardForgetDays
        clipboard.ignoredApps = Set(siri.clipboardIgnoredApps)
        // Turned off with Siri closed: what it kept goes now (`AssistantModel.keepsLists`).
        if !preferences.commandSpaceOpensSiri, keptSiriLists, !island.presentation.isAssistant { assistant.releaseKept() }
        // Turned on: all of it read ahead and kept again.
        if preferences.commandSpaceOpensSiri, !keptSiriLists {
            Task(priority: .background) { [weak self] in await self?.assistant.prewarm() }
        }
        keptSiriLists = preferences.commandSpaceOpensSiri
        let actions = FeatureState.actions(from: appliedFeatures, to: state)
        appliedFeatures = state
        guard !actions.isEmpty else { return }
        Log.app.notice("features: \(String(describing: actions), privacy: .public)")
        actions.forEach(run)
    }

    /// Hidden for a video playing in full screen, straight from the inputs (see `FeatureState.hidden`).
    var hidesForFullscreenVideo: Bool {
        preferences.hideInFullscreen && isPlayingVideoFullscreen && !activity.isSuspended
    }

    /// A full-screen app is on the notch screen, whose physical notch is where the pointer goes, and
    /// the menu bar hides in full screen (System Settings ▸ Control Center ▸ "Automatically hide and
    /// show the menu bar"; with it always shown there is nothing to keep hidden).
    private var needsMenuBarGuard: Bool {
        !fullscreen.fullscreenApps.isEmpty && (metrics?.isPhysical ?? false)
            && !UserDefaults.standard.bool(forKey: "AppleMenuBarVisibleInFullscreen")
    }

    /// The app playing the current media (playing, or paused a moment ago) has a full-screen window:
    /// a video watched in full screen. A full-screen app that is not the player never counts.
    private var isPlayingVideoFullscreen: Bool {
        guard media.isActive, let player = media.item?.bundleIdentifier else { return false }
        return fullscreen.fullscreenApps.contains(player)
    }

    // MARK: Displays

    /// A monitor was plugged in beside another screen: the notice to pick the island's screen, on
    /// the screen the island is on (after it has moved there, if the choice is "Monitor").
    func displayConnected() {
        guard preferences.displayNotice else { return }
        showDisplaysNotice()
    }

    /// The displays notice (also `demo/displays`), for as long as Live Activities ▸ Displays says.
    func showDisplaysNotice() {
        let count = displayChoices(includesAutomatic: false).count
        guard count > 1 else { return }
        banners.post(.displays(count), duration: preferences.displayNoticeDuration)
    }

    /// The screens a bar offers (`IslandScreenPicker.choices`). A Mac with a battery is a MacBook:
    /// its own screen is offered also while it is closed.
    func displayChoices(includesAutomatic: Bool) -> [IslandScreenChoice] {
        IslandScreenPicker.choices(screens: displays.screens, current: preferences.islandScreen,
                                   hasBuiltIn: power.hasBattery, includesAutomatic: includesAutomatic)
    }

    /// The screen the island is on now, as the notice's bar names it.
    var currentScreenChoice: IslandScreenChoice {
        guard let id = metrics?.displayID, let screen = displays.screens.first(where: { $0.metrics.displayID == id }) else {
            return preferences.islandScreen
        }
        return screen.choice
    }

    /// The screen the island lives on.
    var notchScreen: NSScreen? {
        guard let id = metrics?.displayID else { return nil }
        return NSScreen.screens.first {
            ($0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value == id
        }
    }

    private func run(_ action: FeatureAction) {
        switch action {
        case .startMedia: media.start()
        case .stopMedia: media.stop()
        case .setWebMedia(let enabled): media.setWebMediaEnabled(enabled)
        case .startLevels: levels.start()
        case .stopLevels: levels.stop()
        case .setInterception(let enabled): levels.setInterceptionEnabled(enabled)
        case .requestAccessibility: permissions.requestAccessibility()
        case .startDragMonitor: dragMonitor.start()
        case .stopDragMonitor:
            dragMonitor.stop()
            externalDragEnded()
        case .setSuspended(let suspended):
            if suspended { controller.closeAssistant() }
            windowController?.setSuspended(suspended)
            media.setSuspended(appliedFeatures?.mediaSuspended ?? suspended)
            thermals.setSuspended(suspended)
            stats.setSuspended(suspended)
            if !suspended { meetings.returned(); agents.returned() }
        case .setLockScreen(let enabled): lockScreen.setEnabled(enabled, model: self)
        case .showLockScreen(let shown):
            media.setSuspended(appliedFeatures?.mediaSuspended ?? activity.isSuspended)
            lockScreen.setShown(shown)
        case .setFullscreenMonitor(let enabled):
            if enabled {
                fullscreen.screen = { [weak self] in self?.notchScreen }
                fullscreen.start()
            } else {
                fullscreen.stop()
            }
        case .setHidden(let hidden):
            // Media keeps running: it is what tells us when the video stops playing.
            controller.setHidden(hidden)
            if !hidden { meetings.returned(); agents.returned() }
        case .setFullscreenPresent(let present):
            controller.setFullscreenPresent(present)
            // Where macOS's card comes up depends on it: its frames, if not worked out yet.
            liquidCard.prewarm()
        case .setCommandSpace(let enabled):
            if enabled { commandSpaceTap.start() } else { commandSpaceTap.stop() }
        case .prewarmLiquid: liquidCard.prewarm()
        case .setAnchor(let enabled):
            anchor.setEnabled(enabled)
            setAnchorQuitWatch(enabled)
        case .setAnchorDrag(let enabled): anchor.setDragEnabled(enabled)
        case .setAnchorPaused(let paused):
            anchor.setPaused(paused)
            // Paused with the copy still up: a full-screen app in front.
            anchorMirror.setAway(paused)
        case .setAnchorMirrorPaused(let paused): anchorMirror.setPaused(paused)
        case .setAnchorMirror(let enabled): anchorMirror.setEnabled(enabled)
        }
    }

    @ObservationIgnored private var anchorQuitToken: (any NSObjectProtocol)?

    /// An app quitting takes its anchored window with it (watched only while the anchor runs).
    private func setAnchorQuitWatch(_ enabled: Bool) {
        let center = NSWorkspace.shared.notificationCenter
        if let anchorQuitToken { center.removeObserver(anchorQuitToken) }
        anchorQuitToken = nil
        guard enabled else { return }
        anchorQuitToken = center.addObserver(forName: NSWorkspace.didTerminateApplicationNotification, object: nil, queue: .main) { [weak self] note in
            let pid = (note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication)?.processIdentifier
            MainActor.assumeIsolated {
                if let pid { self?.anchor.applicationTerminated(pid) }
            }
        }
    }
}
