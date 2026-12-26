import AppKit
import Observation
import SwiftUI

/// What the automatic close of an expanded island depends on, as plain values.
nonisolated struct AutoCloseInputs: Sendable, Equatable {
    var isExpanded = false
    var isPinned = false
    var isInteracting = false
    /// A menu of the app's is open (the top bar's "⋯", a widget's context menu).
    var isMenuOpen = false
    var isDropTargeted = false
    var isLingeringAfterDrop = false
    var isPointerInside = false
    var pointerHasVisited = false
}

nonisolated enum AutoCloseDecision: Sendable, Equatable {
    /// The island is not expanded; nothing to close.
    case notApplicable
    case keepOpen
    /// The pointer visited and left: close after the grace period.
    case closeAfterGrace
    /// Opened without the pointer (menu, URL, drop) and it never came: close after the timeout.
    case closeIfNeverVisited

    static func decide(_ i: AutoCloseInputs) -> AutoCloseDecision {
        guard i.isExpanded else { return .notApplicable }
        if i.isPinned || i.isInteracting || i.isMenuOpen || i.isDropTargeted || i.isLingeringAfterDrop || i.isPointerInside {
            return .keepOpen
        }
        return i.pointerHasVisited ? .closeAfterGrace : .closeIfNeverVisited
    }
}

/// When a showing banner stops counting down. The island controller is its only writer
/// (`BannerCenter.isHeld`): two writers would each undo the other's release and could leave a
/// banner up forever.
nonisolated enum BannerHold {
    /// `isLevel`: a volume or brightness card, which the pointer holds only on its slider
    /// (`isPointerOnSlider`); anywhere else on it, it lingers instead (`lingers`).
    static func isHeld(hasBanner: Bool, isBannerShowing: Bool, isPointerInside: Bool, isInteracting: Bool,
                       isLevel: Bool = false, isPointerOnSlider: Bool = false) -> Bool {
        // A drag in progress holds whatever banner is current, also when it replaced the one the
        // slider belongs to; the pointer holds only a banner it is actually over.
        hasBanner && (isInteracting || (isPointerInside && isBannerShowing && (!isLevel || isPointerOnSlider)))
    }

    /// A volume or brightness card with the pointer on it but not holding it: it goes
    /// `BannerSchedule.cardLinger` later than its own time, and still by itself (asked for, Dec 14).
    static func lingers(hasBanner: Bool, isBannerShowing: Bool, isPointerInside: Bool, isLevel: Bool) -> Bool {
        hasBanner && isLevel && isBannerShowing && isPointerInside
    }
}

/// When, in the hover delay, the panel's page is built ahead of its opening, and how
/// (`IslandController.schedulePrewarm`).
nonisolated enum PanelPrewarm: Equatable {
    /// Built now: `lowered` on the efficiency cores, else at the thread's own priority.
    case build(lowered: Bool)
    /// The pointer is still on its way (or passing by): looked at again a moment later.
    case lookAgain

    /// Shorter delays have no room for it: the opening builds the page itself. From here on it is begun
    /// in the delay, also where it takes longer: what is done by the opening is not waited for.
    static let shortestDelay: TimeInterval = 0.04
    /// Building the page takes ~55 ms at the thread's own priority and about twice that on the
    /// efficiency cores (measured, `docs/ENERGY-LOG.md`): there only where that long is left, or the
    /// opening would wait for it.
    static let loweredBuild: TimeInterval = 0.12
    /// A delay longer than this leaves its first part alone: who only rests there costs nothing.
    static let lead: TimeInterval = 0.2
    /// The first part of any delay, in which a pointer passing by has gone again.
    static let passingShare = 0.35
    static let lookInterval: TimeInterval = 0.03
    /// Points a second. One that crosses the notch without opening it does so within the delay: at
    /// the standard 0.1 s, ~185 pt at 1850 or more. One that comes to rest is slower by then.
    static let restingSpeed: CGFloat = 1000

    /// How long after the pointer came onto the island it is first looked at; nil: not at all.
    static func firstLook(delay: TimeInterval) -> TimeInterval? {
        guard delay >= shortestDelay else { return nil }
        return max(delay * passingShare, delay - lead)
    }

    /// `moved`: how far the pointer came in the `elapsed` seconds since the last look.
    static func decide(moved: CGFloat, elapsed: TimeInterval, remaining: TimeInterval) -> PanelPrewarm {
        guard moved <= restingSpeed * max(elapsed, 0) else { return .lookAgain }
        return .build(lowered: remaining >= loweredBuild)
    }
}

nonisolated extension BannerKind {
    /// Volume or brightness, in any of its looks.
    var isLevel: Bool {
        switch self {
        case .level, .levelPill, .levelCovering: true
        default: false
        }
    }
}

nonisolated extension BannerKind {
    /// Banners with their own controls (a slider, buttons). The pointer is over
    /// them to use those controls, so hovering or clicking must not expand the
    /// island out from under it.
    var isInteractive: Bool {
        switch self {
        case .level, .levelPill, .levelCovering, .timerFinished, .displays, .meeting, .agentRequest, .agentNotice: true
        case .power, .dropTarget, .anchorTarget, .airPods, .trackTitle: false
        }
    }

    /// The direct answer to a key the user just pressed: shows even over a full-screen video, where
    /// nothing appears by itself. (While hidden, `AppModel` posts a level banner only for key
    /// presses, so a Control Center or AirPods change stays invisible there.)
    var showsWhileHidden: Bool {
        switch self {
        case .level, .levelPill: true
        // Over macOS's own card, which comes up over a full-screen app all the same: hiding it is
        // the point (asked for, Nov 24 2026: in Safari's full screen macOS's card showed bare).
        case .levelCovering: true
        case .airPods: IslandLayout.coversAirPodsCard
        // Work stands still until it is answered (asked for, Dec 24 2026).
        case .agentRequest: true
        case .power, .timerFinished, .dropTarget, .anchorTarget, .displays, .trackTitle, .meeting, .agentNotice: false
        }
    }
}

/// The island's policy brain: turns store state and pointer/drag events into
/// one presentation, and owns every timer that policy needs (one per concern).
@MainActor final class IslandController {
    /// While the pointer is over the space a closing island is leaving (not over the island as it now
    /// is), hover-open looks again this often until the pointer reaches the island or leaves.
    static let hoverPollInterval: TimeInterval = 0.08
    /// Pointer left the expanded island: wait this long before closing (the default of the user's
    /// `Preferences.closeDelay`).
    static let closeGrace: TimeInterval = Preferences.defaultCloseDelay
    /// Opened without the pointer: close if it has not arrived by then.
    static let unvisitedTimeout: TimeInterval = 6
    /// After a drop, stay on the shelf this long regardless of the pointer.
    static let dropLinger: TimeInterval = 1.5
    /// A drag ended elsewhere: clear the drop banner after this long, so a drop
    /// that did land on the island is handled before the banner goes away.
    static let dragEndClearDelay: TimeInterval = 0.45
    /// How long a finished timer's banner is up; then the timer counts as seen.
    static let finishedTimerBanner: TimeInterval = 30

    private unowned let model: AppModel
    private let pointerMonitor = PointerMonitor()
    let pointerRest = PointerRest()

    /// Local mouse-up monitor, installed only while `isInteracting`; see `watchInteraction()`.
    private var releaseMonitor: Any?

    private let hoverDwell = DelayedAction()
    /// Looks at the pointer in the hover delay, for the panel's page to be built ahead (`PanelPrewarm`).
    private let prewarmLook = DelayedAction()
    private let closeTimer = DelayedAction()
    private let unvisitedTimer = DelayedAction()
    private let dropLingerTimer = DelayedAction()
    private let dragEndTimer = DelayedAction()
    /// Re-checks the pointer against the assistant's real shape (see `updateAssistantHover`).
    private let assistantHoverCheck = DelayedAction()
    /// How often, while the pointer is in the hover region but not yet over the assistant.
    static let assistantHoverInterval: TimeInterval = 0.05

    private var isStarted = false
    /// Invalidates observation callbacks registered before the last start/stop.
    private var observationGeneration = 0

    private var wantsExpanded = false
    private var isDragInProgress = false
    /// A window is dragged where letting go anchors it (see `setAnchorTargeted`).
    private var isAnchorTargeted = false
    private var openWasUserInitiated = false
    private var pointerHasVisited = false
    /// Set when the island closes under a resting pointer: hovering must not
    /// reopen it until the pointer has left once.
    private var suppressHoverOpenUntilExit = false
    /// While recording, the panel was asked for: it shows instead of the recording card until it closes.
    private var wantsPanelWhileRecording = false
    /// Until when a finished timer's banner is up, also while another banner has its place.
    private var timerBannerEnd: ContinuousClock.Instant?
    /// Opened from the terminal beside the notch: the agents at work show, not the panel.
    private var wantsQuestion = false
    /// When the island last became smaller under the pointer: a question's card took the panel's place, or a row of what is
    /// going on went. The pointer that is outside by it has not left it, which would close it at once.
    private var shrankAt: Date?
    /// The island's outline is smaller by then, and the pointer reported outside.
    private static let shrinking: TimeInterval = 1
    /// `demo/hover`: a pointer that exists only for the controller, wherever the real one is.
    private var isPointerSimulated = false
    /// A full-screen window covers the notch screen (see `setHidden`).
    private var isHidden = false
    /// The assistant is open (see `openAssistant`).
    private var wantsAssistant = false
    /// Settings is open in the island (see `openSettings`).
    private var wantsSettings = false
    private let bandGuard = NotchBandGuard()
    private var menuObservers: [any NSObjectProtocol] = []

    /// Tracking-area state from the hosting view (exact island rect).
    private var trackingInside = false
    /// PointerMonitor state (rect + slack); non-nil only while expanded, and
    /// then authoritative, because tracking exits can go missing.
    private var monitorInside: Bool?

    private var pointerInside: Bool { monitorInside ?? trackingInside }

    /// The policy's own state, for diagnostics.
    var diagnosticsSnapshot: [(String, String)] {
        [("wantsExpanded", "\(wantsExpanded)"), ("isDragInProgress", "\(isDragInProgress)"),
         ("openWasUserInitiated", "\(openWasUserInitiated)"), ("pointerHasVisited", "\(pointerHasVisited)"),
         ("suppressHoverOpenUntilExit", "\(suppressHoverOpenUntilExit)"), ("isPointerSimulated", "\(isPointerSimulated)"),
         ("isHidden", "\(isHidden)"), ("wantsAssistant", "\(wantsAssistant)"), ("wantsSettings", "\(wantsSettings)"),
         ("trackingInside", "\(trackingInside)"), ("monitorInside", monitorInside.map { "\($0)" } ?? "—"),
         ("isStarted", "\(isStarted)")]
    }

    init(model: AppModel) {
        self.model = model
        pointerRest.moved = { [weak self] in self?.reconcile() }
        pointerMonitor.onChange = { [weak self] inside in
            self?.pointerMonitorChanged(inside)
        }
        bandGuard.screen = { [weak model] in model?.notchScreen }
        bandGuard.notchRect = { [weak model] in model?.metrics?.notchRect }
        bandGuard.isIslandOpen = { [weak model] in model?.island.presentation.isOpen ?? false }
        bandGuard.coverClicked = { [weak self] in
            guard let self, !self.model.assistant.isAwaitingFileAccess else { return }
            self.closeKeyboardOverlay()
        }
    }

    // MARK: Lifecycle

    /// Begins observing the inputs and applies the first presentation. Idempotent.
    func start() {
        guard !isStarted else { return }
        isStarted = true
        model.banners.onExpire = { [weak self] kind in
            self?.bannerExpired(kind)
        }
        observationGeneration += 1
        observeInputs()
        updateLiveItems()
        inputsChanged()
        // A menu open over the panel (the top bar's "⋯", a context menu) keeps it open: the pointer
        // leaves the island to reach the menu's items.
        let center = NotificationCenter.default
        menuObservers = [
            center.addObserver(forName: NSMenu.didBeginTrackingNotification, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.model.island.isMenuOpen = true }
            },
            center.addObserver(forName: NSMenu.didEndTrackingNotification, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.model.island.isMenuOpen = false }
            },
        ]
        // The island's own context menus (`islandMenu`) keep it open the same way.
        IslandMenus.shared.onOpenChange = { [weak self] isOpen in self?.model.island.isMenuOpen = isOpen }
    }

    func stop() {
        guard isStarted else { return }
        isStarted = false
        observationGeneration += 1
        model.banners.onExpire = nil
        for timer in [hoverDwell, prewarmLook, closeTimer, unvisitedTimer, dropLingerTimer, dragEndTimer] { timer.cancel() }
        pointerMonitor.stop()
        pointerRest.shows(nil)
        pointerRest.watch(false)
        monitorInside = nil
        setReleaseMonitor(installed: false)
        menuObservers.forEach(NotificationCenter.default.removeObserver)
        menuObservers = []
        IslandMenus.shared.close()
        IslandMenus.shared.onOpenChange = nil
        model.island.isMenuOpen = false
    }

    // MARK: Full screen

    /// A full-screen window is on the physical notch screen and its menu bar hides there: keep it out
    /// of sight while the pointer goes into the notch (`NotchBandGuard`).
    func setFullscreenPresent(_ present: Bool) {
        bandGuard.setActive(present)
    }

    /// The notch screen moved or changed size: the menu-bar guard's band and zone follow.
    func notchGeometryChanged() {
        bandGuard.islandChanged()
    }

    // MARK: Hiding

    /// Steps aside for a video playing in full screen: nothing shows by itself, but the notch keeps its
    /// invisible hit target, so hovering, clicking or dropping a file there opens the island as
    /// usual, and it goes back to hiding when it closes. The menu-bar guard (`NotchBandGuard`)
    /// keeps the menu bar out of sight there meanwhile.
    func setHidden(_ hidden: Bool) {
        guard hidden != isHidden else { return }
        isHidden = hidden
        // Step aside for the video, but not out from under a pointer that is using the panel: the
        // usual auto-close ends it once the pointer leaves, and hiding applies then. A panel closed
        // here gives up its pin too, so the next hover-open is not silently pinned over the video.
        if hidden, !pointerInside, !model.island.isInteracting {
            for timer in [hoverDwell, closeTimer, unvisitedTimer, dropLingerTimer] { timer.cancel() }
            if model.island.isPinned { model.island.isPinned = false }
            wantsExpanded = false
            wantsPanelWhileRecording = false
        }
        inputsChanged()
    }

    // MARK: Explicit intents

    func expand(page: ExpandedPage? = nil, pinned: Bool = false, userInitiated: Bool) {
        if userInitiated {
            MainThrift.raise()
            // Asked for now (`open?page=`, Pin): in Settings' or Siri's place. Left behind them, the
            // panel came up only once they were closed.
            wantsAssistant = false
            wantsSettings = false
        }
        wantsQuestion = false
        hoverDwell.cancel()
        // A page asked for by name (a file dragged to the shelf, `open?page=`) is the panel, also
        // while recording; the pointer and a plain open bring the recording card then.
        if page != nil, hasNotice { wantsPanelWhileRecording = true }
        if let page, model.island.page != page, model.availablePages.contains(page) || page == .whatsNew || page == .appInfo { model.island.show(page) }
        if pinned, !model.island.isPinned { model.island.isPinned = true }
        if page == nil, !wantsExpanded, let next = pageOpenedNext, next != model.island.page { model.island.page = next }
        if !wantsExpanded {
            wantsExpanded = true
            openWasUserInitiated = userInitiated
        }
        // Every open request starts the close policy afresh: whether the pointer is there now
        // decides between the grace and the never-visited timeout, and a timeout armed by an
        // earlier request (`open?page=timer`, then `open?page=shelf` 5 s later) must not cut this
        // one short.
        pointerHasVisited = pointerInside
        closeTimer.cancel()
        unvisitedTimer.cancel()
        inputsChanged()
    }

    /// The page an opening without one asked for shows. Closed on the camera's stage, the one the camera grew from; closed on
    /// one that is not in the picker (What's New, one the user has since hidden), the first there. nil: the
    /// picker is empty, and the page stays.
    var pageOpenedNext: ExpandedPage? {
        let page = model.island.page.isCamera ? model.camera.returnPage : model.island.page
        return model.pickerPages.contains(page) ? page : model.pickerPages.first ?? (model.island.page.isCamera ? page : nil)
    }

    /// What this version brought (`WhatsNewPage`), in the panel and kept open until it is closed
    /// (Done, a click elsewhere, another page). `byItself`, after an update: it waits for Settings or
    /// Siri to close; asked for, it takes their place.
    func showWhatsNew(byItself: Bool = false) {
        if !byItself {
            wantsAssistant = false
            wantsSettings = false
        }
        expand(page: .whatsNew, pinned: true, userInitiated: false)
    }

    /// The same in Settings' place, one change of the island (`AppModel.openWhatsNewFromSettings`).
    func showWhatsNewOverSettings() {
        wantsSettings = false
        expand(page: .whatsNew, pinned: true, userInitiated: true)
    }

    /// A page in Settings' place, kept open (the tour's step on the island itself,
    /// `TourFocus.usageEnergy`): Settings closes as the page opens, one change of the island.
    func showOverSettings(page: ExpandedPage) {
        wantsSettings = false
        expand(page: page, pinned: true, userInitiated: true)
    }

    /// How NotchIsland works and what it costs (`AppInfoPage`), kept open the same way.
    func showAppInfo() {
        expand(page: .appInfo, pinned: true, userInitiated: true)
    }

    // MARK: Camera

    /// The camera's stage (`ExpandedPage.camera`, `.cameraFull`) or the panel's page it grew from,
    /// in the open panel, kept open (pinned: a click elsewhere closes it, as every pinned panel).
    /// The page changes as SwiftUI animates it (not on the items' layers): the island's outline
    /// grows out of the notch to the new size, the picture with it.
    func showCamera(_ page: ExpandedPage) {
        wantsQuestion = false
        MainThrift.raise()
        hoverDwell.cancel()
        if !model.island.isPinned { model.island.isPinned = true }
        if model.island.page != page { model.island.page = page }
        if !wantsExpanded {
            wantsExpanded = true
            openWasUserInitiated = true
        }
        pointerHasVisited = pointerInside
        closeTimer.cancel()
        unvisitedTimer.cancel()
        inputsChanged()
    }

    // MARK: Recording

    /// The recording card's own click: the panel, as without a recording.
    func openPanelWhileRecording() {
        guard !wantsPanelWhileRecording else { return }
        wantsPanelWhileRecording = true
        inputsChanged()
    }

    // MARK: Agents

    /// From the panel's row (`LiveStrip`): the question in the panel's place, all of it.
    func showAgentQuestion() {
        guard model.agents.isWaiting else { return }
        wantsQuestion = true
        shrankAt = .now
        wantsExpanded = true
        inputsChanged()
    }

    /// The recording ended: its card closes (the panel, if that was open, stays).
    func recordingStopped() {
        if case .expanded(.recording) = model.island.presentation { close(releasingPin: true) }
        if !wantsExpanded { wantsPanelWhileRecording = false }
        inputsChanged()
    }

    /// The update notice was closed: its card closes with it.
    func updateNoticeEnded() {
        if case .expanded(.update) = model.island.presentation { close(releasingPin: true) }
        if !wantsExpanded { wantsPanelWhileRecording = false }
        inputsChanged()
    }

    /// A recording, an update or a call about to start: the pointer opens its card instead of the panel once its pill shows.
    private var hasNotice: Bool { model.recorder.isRecording || model.updater.notice != nil || model.meetings.ongoing != nil || model.agents.isWaiting }

    /// The minutes left to a call, or an agent's question, come beside the notch: a panel already open stays the panel.
    func noticeCardBegins() {
        if wantsExpanded { wantsPanelWhileRecording = true }
    }

    /// Joined, closed or over, answered: its card closes with it.
    func noticeCardEnded(_ page: ExpandedPage) {
        if case .expanded(page) = model.island.presentation { close(releasingPin: true) }
        inputsChanged()
    }

    /// Explicit close (menu, URL, a close button): also releases the pin, and closes the assistant.
    func collapse() {
        let closesOverlay = wantsAssistant || wantsSettings
        wantsAssistant = false
        wantsSettings = false
        close(releasingPin: true)
        // close() returns early when nothing was expanded (the assistant clears wantsExpanded), and
        // wantsAssistant is not observed: resolve here or the assistant stays on screen.
        if closesOverlay { inputsChanged() }
    }

    // MARK: Assistant

    /// Siri in the notch. From the open panel it takes the panel's place (and closing it goes back
    /// to the notch, not to the panel); from anywhere else it grows out of the notch. It shows even
    /// while the island is hidden for a full-screen video: the user asked for it.
    func openAssistant() {
        MainThrift.raise()
        for timer in [hoverDwell, closeTimer, unvisitedTimer] { timer.cancel() }
        wantsExpanded = false
        wantsPanelWhileRecording = false
        if model.island.isPinned { model.island.isPinned = false }
        guard !wantsAssistant else { return }
        wantsAssistant = true
        openWasUserInitiated = true
        // The first opening sets Siri's views, the text field and the text input system up
        // (~110 ms over a few turns, Energy Impact ~110; later openings ~30 ms): on the
        // efficiency cores, a little slower, once.
        if !hasOpenedAssistant {
            hasOpenedAssistant = true
            MainThrift.lowPower(for: 0.65)
        }
        inputsChanged()
    }

    private var hasOpenedAssistant = false

    /// Settings in the island, on `pane`; opened without one, on General (asked for: not the page
    /// it was closed on). It takes the open panel's or the assistant's place. `isStep`: back from
    /// What's New, a step of Settings' own history, which goes on.
    func openSettings(pane: IslandSettingsPane? = nil, isStep: Bool = false) {
        MainThrift.raise()
        for timer in [hoverDwell, closeTimer, unvisitedTimer] { timer.cancel() }
        if let pane {
            model.settingsPane = pane
        } else if !wantsSettings, model.settingsPane != .general {
            // Not a step of the user's: two fingers back do not lead to the page of the last visit.
            model.settingsHistory.withoutRecording { model.settingsPane = .general }
        }
        wantsExpanded = false
        wantsPanelWhileRecording = false
        let wasAssistant = wantsAssistant
        wantsAssistant = false
        if model.island.isPinned { model.island.isPinned = false }
        Log.island.notice("open settings from \(String(describing: self.model.island.presentation), privacy: .public)\(self.wantsSettings ? " (already open)" : "", privacy: .public)")
        guard !wantsSettings else {
            // Siri was open over Settings: it goes now (`wantsAssistant` is not observed).
            if wasAssistant { inputsChanged() }
            return
        }
        if !isStep { model.settingsHistory.clear() }
        wantsSettings = true
        openWasUserInitiated = true
        // Opening Settings draws a page near the screen's size on the CPU (shadows, blurs,
        // gradients): on the performance cores that burst cost ~1 J; on the efficiency cores, a
        // little slower, a fraction of it. The growth itself runs in the render server.
        MainThrift.lowPower(for: 0.7)
        inputsChanged()
    }

    /// Asked for now, resolved in a turn of its own on the efficiency cores (`lowPowerTurn`): the
    /// close's first turn (the island's content swapped, Settings' place taken down) was ~105 ms
    /// on a performance core in the click's own turn. Whatever else changes the inputs meanwhile
    /// resolves it at once.
    func closeSettings() {
        guard wantsSettings else { return }
        wantsSettings = false
        MainThrift.lowPowerTurn { [weak self] in self?.inputsChanged() }
    }

    /// Esc, a click outside, or the island losing the keyboard: whichever of the two is open; both,
    /// where Siri was opened over Settings, in one change of the island (one after the other,
    /// Settings came up for a moment between them).
    func closeKeyboardOverlay() {
        if wantsSettings {
            wantsAssistant = false
            closeSettings()
        } else {
            closeAssistant()
        }
    }

    func closeAssistant() {
        guard wantsAssistant else { return }
        wantsAssistant = false
        inputsChanged()
    }

    /// Pinning keeps the island open, so pinning a closed island opens it.
    func togglePinned() {
        if model.island.isPinned {
            model.island.isPinned = false
            reconcile()
        } else {
            expand(pinned: true, userInitiated: true)
        }
    }

    // MARK: Pointer

    /// `demo/hover`: pretend the pointer entered or left, without moving the real one.
    func simulatePointer(inside: Bool) {
        isPointerSimulated = inside
        if inside { pointerEntered() } else { pointerExited() }
    }

    func pointerEntered() {
        MainThrift.raise()
        trackingInside = true
        // A tracking-area entry is proof enough while the monitor runs, too.
        if monitorInside != nil { monitorInside = true }
        pointerChanged()
    }

    /// The page the pointer opens: the shelf from its count in the pill, else the last one.
    private var pointerPage: ExpandedPage? {
        model.island.presentation == .compact(.shelf) ? .shelf : nil
    }

    func pointerExited() {
        trackingInside = false
        pointerChanged()
    }

    /// Expands a non-expanded island at once. Clicks while expanded belong to
    /// the panel's controls; pin is explicit (`togglePinned`), never a click.
    func clicked() {
        guard canOpenFromPointer else { return }
        expand(page: pointerPage, userInitiated: true)
    }

    // MARK: Swipe to Siri

    /// Downward scroll collected over the closed island (points; the gesture's own direction).
    private var swipeDown: CGFloat = 0
    private var swipeFired = false
    private var lastSwipeEvent: TimeInterval = 0

    /// Two fingers swiped down on the notch — or the wheel turned down over it — open Siri, once per
    /// gesture, when the user has that on (Settings ▸ Siri). Only on a closed island (idle, pill or
    /// notice): an open panel's own scroll views keep their scrolling.
    func scrolled(_ event: NSEvent) -> Bool {
        if case .expanded(let page) = model.island.presentation, !page.isNoticeCard { return swipedPages(event) }
        // What an agent asks is scrolled through.
        if model.island.presentation == .banner(.agentRequest) { return false }
        let settings = model.preferences.siri
        guard settings.swipeOpens, !model.island.presentation.isOpen else { return false }
        // A new gesture (or a wheel turned again after a pause) starts from zero.
        if event.phase == .began || (event.phase.isEmpty && event.momentumPhase.isEmpty
                                     && event.timestamp - lastSwipeEvent > 0.35) {
            swipeDown = 0
            swipeFired = false
        }
        lastSwipeEvent = event.timestamp
        if event.phase == .ended || event.phase == .cancelled || !event.momentumPhase.isEmpty {
            return swipeFired
        }
        // Fingers moving down: with natural scrolling the delta is positive.
        let delta = event.isDirectionInvertedFromDevice ? event.scrollingDeltaY : -event.scrollingDeltaY
        let points = event.hasPreciseScrollingDeltas ? delta : delta * 10
        swipeDown = max(0, swipeDown + points)
        if !swipeFired, swipeDown >= settings.swipeDistance {
            swipeFired = true
            openAssistant()
        }
        return true
    }

    // MARK: Swipe between pages

    /// Sideways scroll collected over the open panel (points; to the right positive, the fingers' way).
    private var pageSwipe: CGFloat = 0
    private var pageSwipeFired = false
    private var lastPageSwipeEvent: TimeInterval = 0
    /// How far two fingers go sideways to turn a page.
    /// (The page follows the fingers this far before it clicks over: 60 felt early, Dec 14.)
    static let pageSwipeDistance: CGFloat = 85

    /// Two fingers swiped sideways on the open panel turn its page, once per gesture, in the
    /// picker's order: to the left the next, to the right the one before (as the trackpad turns
    /// pages elsewhere). What scrolls by itself under the fingers — the timer's ruler, the shelf's
    /// files — is an AppKit scroll view that takes the scroll first: it moves, the page does not.
    private func swipedPages(_ event: NSEvent) -> Bool {
        guard event.hasPreciseScrollingDeltas else { return false }
        if event.phase == .began || (event.phase.isEmpty && event.momentumPhase.isEmpty
                                     && event.timestamp - lastPageSwipeEvent > 0.35) {
            pageSwipe = 0
            pageSwipeFired = false
        }
        lastPageSwipeEvent = event.timestamp
        if event.phase == .ended || event.phase == .cancelled || !event.momentumPhase.isEmpty {
            if !pageSwipeFired { PanelPageMotion.shared.releaseFingers() }
            return pageSwipeFired
        }
        // Mostly sideways only: an up-or-down scroll is left alone.
        guard abs(event.scrollingDeltaX) > abs(event.scrollingDeltaY) else { return pageSwipeFired }
        let fingersRight = event.isDirectionInvertedFromDevice ? event.scrollingDeltaX : -event.scrollingDeltaX
        pageSwipe += fingersRight
        guard !pageSwipeFired else { return true }
        guard abs(pageSwipe) >= Self.pageSwipeDistance else {
            // Before it turns, the page follows the fingers (on the render server), and springs
            // back should they stop short — also when no phase says so (`fingersLetGo`).
            followFingers(travel: pageSwipe)
            fingersLetGo.schedule(after: 0.25) { [weak self] in
                guard let self, !self.pageSwipeFired else { return }
                PanelPageMotion.shared.releaseFingers()
            }
            return true
        }
        pageSwipeFired = true
        fingersLetGo.cancel()
        if !turnPage(by: pageSwipe < 0 ? 1 : -1, bySwipe: true) { PanelPageMotion.shared.releaseFingers() }
        return true
    }

    private var fingersLetGo = DelayedAction()

    /// The shown page `travel` points along with the fingers, the page they bring in beside it
    /// (where there is none, rubber-banded).
    private func followFingers(travel: CGFloat) {
        guard !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return }
        let pages = model.pickerPages
        let page = model.panelPage
        let factor = model.layout.factor
        guard let index = pages.firstIndex(of: page) else { return }
        // Fingers to the left bring in the next page, from the right.
        let side: CGFloat = travel < 0 ? 1 : -1
        let next = index + (travel < 0 ? 1 : -1)
        guard travel != 0, pages.indices.contains(next) else {
            PanelPageMotion.shared.followFingers(PageSlide.Swipe.follow(travel, scale: factor), page: page, peek: nil)
            return
        }
        // It waits `PageSlide.distance` to its side of its place; seen a page's width from it.
        let width = model.layout.size(for: .expanded(page)).width
        let base = side * (width - PageSlide.distance * factor)
        PanelPageMotion.shared.followFingers(travel, page: page, peek: .init(page: pages[next], base: base))
    }

    /// `demo/pageswipe`: the fingers' travel at a trackpad's pace (a frame at a time), then the
    /// turn — or, `turns` false, short of it and back.
    func simulatePageSwipe(next: Bool, turns: Bool) {
        Task { @MainActor in
            let sign: CGFloat = next ? -1 : 1
            let steps = turns ? 15 : 9
            for step in 1...steps {
                followFingers(travel: sign * CGFloat(step) * 6)
                try? await Task.sleep(for: .milliseconds(16))
            }
            if turns {
                if !turnPage(by: next ? 1 : -1, bySwipe: true) { PanelPageMotion.shared.releaseFingers() }
            } else {
                PanelPageMotion.shared.releaseFingers()
            }
        }
    }

    /// The page `step` away in the picker, if there is one (no wrapping round); false if there is none.
    @discardableResult func turnPage(by step: Int, bySwipe: Bool = false) -> Bool {
        let pages = model.pickerPages
        guard let index = pages.firstIndex(of: model.panelPage), pages.indices.contains(index + step) else { return false }
        // The click first, with the turn it marks.
        model.haptics.play(bySwipe ? .pageTurn : .tick)
        PanelPageMotion.shared.isSwipeTurn = bySwipe
        model.island.show(pages[index + step])
        PanelPageMotion.shared.isSwipeTurn = false
        // Where the items could not be found for the switch, they do not stay where the fingers had them.
        PanelPageMotion.shared.releaseFingers()
        return true
    }

    // MARK: Drag and drop

    func dragEntered() {
        // A file dragged onto the notch goes to the shelf, over whatever the assistant was doing.
        wantsAssistant = false
        wantsSettings = false
        if !model.island.isDropTargeted { model.island.isDropTargeted = true }
        expand(page: .shelf, userInitiated: true)
    }

    func dragExited() {
        if model.island.isDropTargeted { model.island.isDropTargeted = false }
        reconcile()
    }

    func dropped(_ urls: [URL]) -> Bool { dropped(.files(urls)) }

    func dropped(_ drop: ShelfDrop) -> Bool {
        if model.island.isDropTargeted { model.island.isDropTargeted = false }
        guard drop != .files([]), model.preferences.shelfEnabled, !model.shelf.isDraggingOut else {
            reconcile()
            return false
        }
        switch drop {
        case .files(let urls): model.shelf.add(urls)
        case .content(let content): model.shelf.add(content)
        }
        model.haptics.play(.drop)
        // The drag ended here; no need to wait for the monitor's end signal.
        dragEndTimer.cancel()
        isDragInProgress = false
        dropLingerTimer.schedule(after: Self.dropLinger) { [weak self] in self?.reconcile() }
        expand(page: .shelf, userInitiated: false)
        // The drop itself was the visit, wherever the pointer is reported to be.
        pointerHasVisited = true
        return true
    }

    func externalDragBegan() {
        dragEndTimer.cancel()
        guard !isDragInProgress else { return }
        isDragInProgress = true
        inputsChanged()
    }

    func externalDragEnded() {
        guard isDragInProgress else { return }
        dragEndTimer.schedule(after: Self.dragEndClearDelay) { [weak self] in
            guard let self else { return }
            self.isDragInProgress = false
            self.inputsChanged()
        }
    }

    /// Window Anchor: a dragged window's pointer came into, or left, the zone under the notch.
    func setAnchorTargeted(_ targeted: Bool) {
        guard targeted != isAnchorTargeted else { return }
        isAnchorTargeted = targeted
        inputsChanged()
    }

    // MARK: Resolution

    /// Recomputes the presentation from the current inputs and applies it.
    func inputsChanged() {
        let next = IslandResolver.resolve(resolverInputs())
        let from = model.island.presentation
        if next != from {
            let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
            let animation = Motion.animation(
                from: from, to: next, reduceMotion: reduceMotion, duration: model.preferences.animationDuration
            )
            let spring = reduceMotion ? nil : Motion.spring(from: from, to: next, duration: model.preferences.animationDuration)
            let follows = Motion.surfaceFollowsOutline(from: from, to: next, style: model.effectiveGlassStyle)
            model.island.apply(next, animation: animation, spring: spring, surfaceFollows: follows)
            // What actually happened: a request from inside another transition is deferred.
            let applied = model.island.presentation
            if applied != from { presentationChanged(from: from, to: applied) }
            if applied.isOpen != from.isOpen { bandGuard.islandChanged() }
            // The assistant's query, search and answers live only while it is on screen.
            if applied.isAssistant, !from.isAssistant { model.assistant.begin() }
            if from.isAssistant, !applied.isAssistant {
                model.assistant.end()
                assistantHoverCheck.cancel()
                model.assistant.isPointerOver = false
            }
        }
        syncPointerMonitor()
        reconcile()
    }

    private func resolverInputs() -> IslandInputs {
        IslandInputs(
            // Read straight from the model as well: the feature loop that calls `setHidden` runs
            // on its own turn, and resolving first would flash the pill as a video goes full screen.
            isHidden: isHidden || model.hidesForFullscreenVideo,
            wantsAssistant: wantsAssistant,
            wantsSettings: wantsSettings,
            assistantRoom: model.assistant.room,
            wantsExpanded: wantsExpanded,
            page: model.panelPage,
            banner: model.banners.current,
            isDragInProgress: isDragInProgress,
            isAnchorTargeted: isAnchorTargeted,
            countdownActive: model.timers.isCountdownActive,
            stopwatchActive: model.timers.isStopwatchActive,
            nowPlayingActive: model.preferences.showNowPlaying && model.media.isActive && !model.demoQuietsMedia,
            lyricsActive: model.lyrics.isUnderNotch,
            recordingActive: model.recorder.isRecording,
            wantsPanelWhileRecording: wantsPanelWhileRecording,
            updateNoticeActive: model.updater.notice != nil,
            meetingActive: model.meetings.ongoing != nil,
            agentWaiting: model.agents.isWaiting,
            agentWorking: model.agents.isWorking,
            wantsQuestion: wantsQuestion,
            shelfCountActive: model.preferences.shelfEnabled && model.preferences.shelfShowsCount
                && !model.shelf.items.isEmpty
        )
    }

    /// Re-arming observation of everything outside the controller that can
    /// change the presentation or the policy. `onChange` fires before the new
    /// value is stored, once per registration, so the recompute runs on the
    /// next main-actor turn — which also coalesces bursts into one pass.
    private func observeInputs() {
        let generation = observationGeneration
        withObservationTracking {
            _ = resolverInputs()
            _ = model.island.isPinned
            _ = model.island.isInteracting
            _ = model.island.isOnLevelSlider
            _ = model.island.isMenuOpen
            _ = model.island.isDropTargeted
            // Only reconcile writes it; any other write is undone on the next turn.
            _ = model.banners.isHeld
            _ = model.timers.countdown
            _ = model.layout
            _ = model.currentLiveItems
        } onChange: { [weak self] in
            Task { @MainActor in self?.observedInputsChanged(generation) }
        }
    }

    private func observedInputsChanged(_ generation: Int) {
        guard isStarted, generation == observationGeneration else { return }
        observeInputs()
        updateLiveItems()
        inputsChanged()
    }

    /// What is going on, for the panel's strip: with the panel open the island grows and shrinks for it.
    func updateLiveItems() {
        let items = model.currentLiveItems
        guard items != model.liveItems else { return }
        let grows = items.count != model.liveItems.count && model.island.presentation.isExpanded
        if grows, items.count < model.liveItems.count, pointerInside { shrankAt = .now }
        withAnimation(grows ? Self.liveAnimation : nil) { model.liveItems = items }
    }

    static let liveAnimation = Animation.spring(duration: 0.38, bounce: 0.12)

    private func presentationChanged(from: IslandPresentation, to: IslandPresentation) {
        // Settings' teardown (its pages, forms and pictures, ~80 ms) once it has closed.
        // After the shrink has started (its first turn at full speed), before the teardown.
        if from.isSettings, !to.isSettings {
            Task {
                try? await Task.sleep(for: .milliseconds(120))
                MainThrift.lowPower(for: 0.6, unattended: true)
            }
        }
        if to.isOpen, !from.isOpen {
            if openWasUserInitiated { model.haptics.play(.open) }
        } else if from.isOpen, !to.isOpen {
            // A menu of the island's goes with it.
            IslandMenus.shared.close()
            model.haptics.play(.close)
            dropLingerTimer.cancel()
            if pointerInside { suppressHoverOpenUntilExit = true }
        }
    }

    // MARK: Policy

    /// Idempotent reconciliation of everything that follows from the current
    /// state: banner hold, the timer banner, hover-open and auto-close. Writes
    /// only on change, so running it from the observation loop cannot loop.
    private func reconcile() {
        let island = model.island
        let banners = model.banners
        let presentation = island.presentation

        watchInteraction()
        let isLevel = banners.current?.isLevel == true
        pointerRest.shows(isPointerSimulated ? nil : banners.current)
        pointerRest.watch(pointerInside && presentation.isBanner && !isLevel)
        let hold = BannerHold.isHeld(
            hasBanner: banners.current != nil,
            isBannerShowing: presentation.isBanner,
            isPointerInside: pointerInside && (isLevel || !pointerRest.isResting),
            isInteracting: island.isInteracting,
            isLevel: isLevel,
            isPointerOnSlider: island.isOnLevelSlider
        )
        if banners.isHeld != hold { banners.isHeld = hold }
        if BannerHold.lingers(hasBanner: banners.current != nil, isBannerShowing: presentation.isBanner,
                              isPointerInside: pointerInside, isLevel: isLevel) {
            banners.linger()
        }

        // "Done" / "+1 min" end the finished state; the banner follows the timer.
        if isCountdownFinished {
            let end = timerBannerEnd ?? .now + .seconds(Self.finishedTimerBanner)
            timerBannerEnd = end
            // Another banner had its place (a volume key, the charger) and has gone: back for what is
            // left of its time, or, that being over, the timer counts as seen as after its own end
            // (`bannerExpired`). Without either the bell stayed in the notch for good.
            if banners.current == nil {
                let left = ContinuousClock.Instant.now.duration(to: end)
                if left > .zero { banners.post(.timerFinished, duration: left / .seconds(1)) } else { model.timers.acknowledge() }
            }
        } else {
            timerBannerEnd = nil
            if banners.current == .timerFinished { banners.dismiss(.timerFinished) }
        }

        if pointerInside, !presentation.isExpanded { armHoverOpen() }

        switch AutoCloseDecision.decide(autoCloseInputs) {
        case .notApplicable, .keepOpen:
            closeTimer.cancel()
            unvisitedTimer.cancel()
        case .closeAfterGrace:
            unvisitedTimer.cancel()
            if !closeTimer.isPending {
                closeTimer.schedule(after: model.preferences.closeDelay) { [weak self] in self?.autoClose() }
            }
        case .closeIfNeverVisited:
            closeTimer.cancel()
            if !unvisitedTimer.isPending {
                // A question is to be read: as long as its card stays by itself.
                let isQuestion = model.island.presentation == .expanded(.agent)
                unvisitedTimer.schedule(after: isQuestion ? max(Self.unvisitedTimeout, model.preferences.agents.duration) : Self.unvisitedTimeout) { [weak self] in self?.autoClose() }
            }
        }
    }

    private var autoCloseInputs: AutoCloseInputs {
        AutoCloseInputs(
            isExpanded: model.island.presentation.isExpanded,
            isPinned: model.island.isPinned,
            isInteracting: model.island.isInteracting,
            isMenuOpen: model.island.isMenuOpen,
            isDropTargeted: model.island.isDropTargeted,
            isLingeringAfterDrop: dropLingerTimer.isPending,
            isPointerInside: pointerInside,
            pointerHasVisited: pointerHasVisited
        )
    }

    private func autoClose() {
        switch AutoCloseDecision.decide(autoCloseInputs) {
        case .closeAfterGrace, .closeIfNeverVisited: close(releasingPin: false)
        case .notApplicable, .keepOpen: break
        }
    }

    private func close(releasingPin: Bool) {
        for timer in [hoverDwell, closeTimer, unvisitedTimer, dropLingerTimer] { timer.cancel() }
        if releasingPin, model.island.isPinned { model.island.isPinned = false }
        guard wantsExpanded else { return }
        wantsExpanded = false
        wantsPanelWhileRecording = false
        (wantsQuestion, shrankAt) = (false, nil)
        inputsChanged()
    }

    /// A slider that disappears mid-drag (its banner replaced, the page switched) never reports the
    /// end of the drag, and a stale `isInteracting` would hold the banner and keep the island open
    /// for good. Drags that start in the panel deliver their mouse-up to this app, so a local
    /// monitor sees every release; it exists only while an interaction is in progress.
    private func watchInteraction() {
        setReleaseMonitor(installed: model.island.isInteracting)
    }

    private func setReleaseMonitor(installed: Bool) {
        if installed, releaseMonitor == nil {
            releaseMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseUp]) { [weak self] event in
                // The control handles this event after the monitor: judge on the next turn, when a
                // live slider has already ended its own drag.
                Task { @MainActor [weak self] in self?.interactionReleased() }
                return event
            }
        } else if !installed, let monitor = releaseMonitor {
            NSEvent.removeMonitor(monitor)
            releaseMonitor = nil
        }
    }

    private func interactionReleased() {
        guard model.island.isInteracting, NSEvent.pressedMouseButtons & 1 == 0 else { return }
        Log.island.notice("interaction ended without its control reporting it; releasing")
        model.island.isInteracting = false
    }

    private func pointerChanged() {
        let inside = pointerInside
        if inside != model.island.isHovering {
            Log.island.info("pointer \(inside ? "entered" : "left", privacy: .public)")
            if inside, model.island.presentation.isExpanded { model.controls.pointerCame() }
        }
        model.island.setHovering(inside)
        if inside {
            pointerHasVisited = true
        } else {
            if let shrankAt, -shrankAt.timeIntervalSinceNow < Self.shrinking { pointerHasVisited = false }
            shrankAt = nil
            suppressHoverOpenUntilExit = false
            hoverDwell.cancel()
            prewarmLook.cancel()
        }
        if model.island.presentation.isAssistant {
            updateAssistantHover()
        } else {
            if model.assistant.isPointerOver { model.assistant.isPointerOver = false }
            reconcile()
        }
    }

    /// Over the assistant's field the suggestions come down; away, the field goes back up.
    ///
    /// "Over" is the real pointer on the assistant's current shape, not the hover region: while the
    /// suggestions fold away the region is still the larger island, and a pointer brought back
    /// quickly re-entered it and opened them again before it reached the field. While the pointer
    /// is in the region but not on the shape, this checks again every 50 ms (no tracking event
    /// comes for moves inside the region).
    private func updateAssistantHover() {
        guard model.island.presentation.isAssistant else {
            assistantHoverCheck.cancel()
            return
        }
        let over = pointerInside && isPointerOverIsland
        if model.assistant.isPointerOver != over {
            model.assistant.isPointerOver = over
            inputsChanged()
        }
        if pointerInside, !over {
            assistantHoverCheck.schedule(after: Self.assistantHoverInterval) { [weak self] in
                self?.updateAssistantHover()
            }
        } else {
            assistantHoverCheck.cancel()
        }
    }

    private func pointerMonitorChanged(_ inside: Bool) {
        // A simulated pointer (`demo/hover`) is not where the real one is: the monitor would close
        // the panel the simulation opened, and the dwell reopen it, over and over.
        guard pointerMonitor.isRunning, !isPointerSimulated else { return }
        monitorInside = inside
        pointerChanged()
    }

    /// Hover and clicks open the island except over a banner with its own controls.
    private var canOpenFromPointer: Bool {
        return switch model.island.presentation {
        case .expanded, .assistant, .settings: false
        case .banner(let kind): !kind.isInteractive
        case .idle, .compact: true
        }
    }

    private func armHoverOpen() {
        let preferences = model.preferences
        // A held button means a window drag or a selection is passing by; file
        // drags open the island through dragEntered instead.
        guard preferences.openOnHover, canOpenFromPointer, !suppressHoverOpenUntilExit,
              !hoverDwell.isPending, NSEvent.pressedMouseButtons == 0 else { return }
        scheduleHoverDwell()
    }

    /// The hover delay is counted from the moment the pointer is over the island as it now is. The
    /// hover region can be larger — while an island closes it still covers the open panel, so a click
    /// on the visibly large island is not lost — and a pointer brought back into that space must not
    /// reopen the island before it actually reaches the notch.
    private func scheduleHoverDwell() {
        let isOverIsland = isPointerOverIsland
        let delay = isOverIsland ? model.preferences.hoverDelay : Self.hoverPollInterval
        hoverDwell.schedule(after: delay) { [weak self] in
            self?.hoverDwellElapsed(wasOverIsland: isOverIsland)
        }
        if isOverIsland { schedulePrewarm(within: delay) }
    }

    /// The pointer rests on the island and the panel opens once the hover delay is up: its page is
    /// built in that delay, hidden (`IslandModel.prewarmPanel`), and the opening only shows it.
    ///
    /// The panel's last page is kept for ten minutes after a close (`IslandContentStack.keepDuration`);
    /// an opening without it (the first one, and any later than that) built the whole page in the
    /// opening's own turn (~55 ms, measured), and the island stood still for it.
    ///
    /// Not at once: a pointer on its way past the notch (to a menu, along the screen's edge) would
    /// have the page built for nothing. It is looked at a little into the delay, and the page built
    /// once it has slowed down (`PanelPrewarm`); gone by then, nothing was done. Nothing either when
    /// the delay is too short to fit it, or when something goes on that has a row or a card of its
    /// own (`hasNotice`).
    private func schedulePrewarm(within delay: TimeInterval) {
        prewarmLook.cancel()
        guard let first = PanelPrewarm.firstLook(delay: delay), wantsPrewarm else { return }
        lookForPrewarm(after: first, from: NSEvent.mouseLocation, at: .now, opensAt: .now + .seconds(delay))
    }

    private var wantsPrewarm: Bool {
        !model.island.presentation.isOpen && !model.island.isPanelKept && !hasNotice
    }

    private func lookForPrewarm(after wait: TimeInterval, from start: CGPoint, at begun: ContinuousClock.Instant,
                                opensAt: ContinuousClock.Instant) {
        prewarmLook.schedule(after: wait) { [weak self] in
            // Whatever ended the hover delay (a click, a drag, Siri) ended this with it.
            guard let self, self.hoverDwell.isPending, self.wantsPrewarm, self.isPointerOverIsland else { return }
            let now = ContinuousClock.now
            let pointer = NSEvent.mouseLocation
            let remaining = now.duration(to: opensAt) / .seconds(1)
            switch PanelPrewarm.decide(moved: hypot(pointer.x - start.x, pointer.y - start.y),
                                       elapsed: begun.duration(to: now) / .seconds(1), remaining: remaining) {
            case .build(let lowered): self.prewarmPanel(lowered: lowered, within: remaining)
            case .lookAgain: self.lookForPrewarm(after: PanelPrewarm.lookInterval, from: pointer, at: now, opensAt: opensAt)
            }
        }
    }

    private func prewarmPanel(lowered: Bool, within delay: TimeInterval) {
        if lowered { MainThrift.lowPower(for: delay * 0.6) }
        // A turn of its own: this one runs at its task's priority whatever the thread's quality of
        // service is.
        let timer = Timer(timeInterval: 0, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated {
                // Something may have opened in between: nothing is built behind it.
                if let self, self.wantsPrewarm { self.model.island.prewarmPanel() }
            }
        }
        RunLoop.main.add(timer, forMode: .common)
    }

    private func hoverDwellElapsed(wasOverIsland: Bool) {
        guard pointerInside, canOpenFromPointer, model.preferences.openOnHover, !suppressHoverOpenUntilExit else { return }
        if wasOverIsland, isPointerOverIsland {
            expand(page: pointerPage, userInitiated: true)
        } else {
            scheduleHoverDwell()
        }
    }

    /// Whether the real pointer is over the island's current shape (the notch, the pill, the banner),
    /// not merely inside the stage's hover region.
    private var isPointerOverIsland: Bool {
        guard !isPointerSimulated, let metrics = model.metrics else { return true }
        let island = StageGeometry.islandFrame(for: model.island.presentation, layout: model.layout, metrics: metrics)
        // One point taller: a pointer pushed against the top of the screen sits on the island's top
        // edge, which `contains` would exclude.
        let region = CGRect(x: island.minX, y: island.minY, width: island.width, height: island.height + 1)
        return region.contains(NSEvent.mouseLocation)
    }

    /// The monitor runs exactly while the island is expanded and a screen exists. Not for the
    /// assistant: the app is active then, and pointer moves outside our windows do not reach global
    /// monitors; the tracking area follows the assistant's field and list instead.
    /// Not while pinned: a pinned island stays open wherever the pointer is, so the monitor's one job
    /// (never leaving the island stuck open) is moot, and it would wake the app on every pointer move
    /// anywhere for as long as the pin lasts. The tracking area covers hover meanwhile, and unpinning
    /// restarts the monitor, which judges the pointer at once.
    private func syncPointerMonitor() {
        let presentation = model.island.presentation
        guard presentation.isExpanded, !model.island.isPinned, let metrics = model.metrics else {
            guard pointerMonitor.isRunning else { return }
            pointerMonitor.stop()
            monitorInside = nil
            model.island.setHovering(pointerInside)
            return
        }
        // Reports synchronously through onChange when the state differs.
        pointerMonitor.start(region: StageGeometry.islandFrame(for: presentation, layout: model.layout, metrics: metrics))
    }

    // MARK: Timer banner

    private var isCountdownFinished: Bool {
        if case .finished = model.timers.countdown { return true }
        return false
    }

    /// A finished-timer banner that times out (30 s) acknowledges the timer, so
    /// the compact bell does not linger forever.
    private func bannerExpired(_ kind: BannerKind) {
        if kind == .timerFinished, isCountdownFinished { model.timers.acknowledge() }
        if kind == .meeting { model.meetings.bannerExpired() }
        if kind == .agentRequest || kind == .agentNotice { model.agents.bannerExpired() }
    }
}
