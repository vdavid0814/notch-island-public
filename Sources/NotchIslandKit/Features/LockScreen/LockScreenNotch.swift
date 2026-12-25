import AppKit
import SwiftUI

/// The notch on the Lock Screen: a small window of its own that exists only while the Mac is locked, its screen is on and
/// there is something to show (`LockScreenContent`).
///
/// Not the island raised over the Lock Screen: the island can show files, copied texts, events and Siri, this can not. It
/// never takes the keyboard (`IslandPanel.acceptsKeyboard` stays false), so what is typed goes to macOS's password field,
/// and it is out of the way of the pointer everywhere but on the notch.
@Observable final class LockScreenNotch {
    /// What is shown; nil: no window.
    private(set) var content: LockScreenContent?
    /// The song's card is open.
    private(set) var isOpen = false

    @ObservationIgnored private weak var model: AppModel?
    @ObservationIgnored private var isEnabled = false
    @ObservationIgnored private var isShown = false
    @ObservationIgnored private var isSaverOn = false
    @ObservationIgnored private var demo: LockScreenDemo?
    /// It played while the Mac was locked: paused there, it stays to be played on.
    @ObservationIgnored private var hasPlayed = false
    @ObservationIgnored private var generation = 0
    @ObservationIgnored private var saverRelays: [DistributedNotificationRelay] = []
    @ObservationIgnored private var panel: IslandPanel?
    @ObservationIgnored private var host: IslandHostingView<LockScreenRoot>?
    @ObservationIgnored private var space: LockScreenSpace?
    @ObservationIgnored private var hover: Task<Void, Never>?

    /// The pointer resting on the notch this long opens the card; off it this long closes it.
    static let openDelay: Duration = .milliseconds(120)
    static let closeDelay: Duration = .milliseconds(450)

    /// The setting. Off, nothing of this is left: no observers, no window.
    func setEnabled(_ enabled: Bool, model: AppModel) {
        self.model = model
        guard enabled != isEnabled else { return }
        isEnabled = enabled
        guard enabled else {
            saverRelays.forEach { $0.invalidate() }
            saverRelays = []
            isSaverOn = false
            setShown(false)
            return
        }
        // A screen saver runs over the Lock Screen as well, but under this: it steps aside.
        saverRelays = [
            DistributedNotificationRelay(name: Notification.Name("com.apple.screensaver.didstart")) { [weak self] in self?.setSaver(true) },
            DistributedNotificationRelay(name: Notification.Name("com.apple.screensaver.didstop")) { [weak self] in self?.setSaver(false) },
        ]
    }

    private func setSaver(_ on: Bool) {
        isSaverOn = on
        update()
    }

    /// The Mac is locked and its screen on (`SystemActivity.isLockedAwake`), or no longer.
    func setShown(_ shown: Bool) {
        guard shown != isShown else { return }
        isShown = shown
        if !shown, model?.activity.isLocked != true { hasPlayed = false }
        watch()
    }

    /// `demo/lockscreen`: over the desktop, without locking the Mac; nil: gone again.
    func demo(_ demo: LockScreenDemo?, model: AppModel) {
        self.model = model
        self.demo = demo
        watch()
        if let demo { setOpen(demo.isOpen) }
    }

    // MARK: What it shows

    /// Reads what it shows, again whenever that changes; nothing at all while it is not shown.
    private func watch() {
        generation += 1
        guard isShown || demo != nil else { return update() }
        let current = generation
        withObservationTracking { update() } onChange: { [weak self] in
            Task { @MainActor [weak self] in
                guard let self, self.generation == current else { return }
                self.watch()
            }
        }
    }

    private func update() {
        guard let model, demo != nil || (isShown && !isSaverOn), let metrics = model.metrics else { return show(nil) }
        let media = model.media
        if media.isPlaying { hasPlayed = true }
        let state = LockScreenContent.State(
            countdown: model.timers.isCountdownActive, stopwatch: model.timers.isStopwatchActive,
            song: media.item != nil && (media.isActive || hasPlayed), charging: model.power.state.isCharging
        )
        var settings = model.preferences.lockScreen
        if let demo { settings = demo.settings }
        show(LockScreenContent.resolve(state, settings), metrics: metrics, layout: model.layout)
    }

    private func show(_ new: LockScreenContent?, metrics: NotchMetrics? = nil, layout: IslandLayout? = nil) {
        guard let new, let metrics, let layout else { return takeDown() }
        let animates = content != nil
        withAnimation(animates ? Motion.morph : nil) {
            if new != content { content = new }
            if !new.hasSong, isOpen { isOpen = false }
        }
        guard let panel = panel ?? makePanel() else { return }
        panel.stage(LockScreenLayout.window(layout, notch: metrics.notchRect, screen: metrics.screenFrame))
        place(layout)
    }

    private func makePanel() -> IslandPanel? {
        guard let model, let space = LockScreenSpace() else {
            Log.window.notice("lock screen: no space above it")
            return nil
        }
        let panel = IslandPanel(contentRect: .zero)
        let host = IslandHostingView(rootView: LockScreenRoot(model: model))
        host.unregisterDraggedTypes()
        host.acceptsDrop = { false }
        host.onPointerEntered = { [weak self] in self?.pointer(inside: true) }
        host.onPointerExited = { [weak self] in self?.pointer(inside: false) }
        host.onClick = { [weak self] in self?.click() }
        panel.contentView = host
        (self.panel, self.host, self.space) = (panel, host, space)
        if let metrics = model.metrics {
            panel.stage(LockScreenLayout.window(model.layout, notch: metrics.notchRect, screen: metrics.screenFrame))
        }
        panel.orderFrontRegardless()
        space.take(panel)
        Log.window.notice("lock screen: shown")
        return panel
    }

    private func takeDown() {
        hover?.cancel()
        hover = nil
        if isOpen { isOpen = false }
        if content != nil { content = nil }
        guard let panel else { return }
        // A line held as the Mac was unlocked: the island is not to wait for its release.
        model?.island.isInteracting = false
        panel.orderOut(nil)
        panel.contentView = nil
        space?.close()
        (self.panel, host, space) = (nil, nil, nil)
        Log.window.notice("lock screen: gone")
    }

    // MARK: Pointer

    /// Where the pointer counts as on it: on the pill or the card, as large as it is.
    private func place(_ layout: IslandLayout) {
        guard let host, let content else { return }
        let size = LockScreenLayout.size(layout, pill: content.pill, isOpen: isOpen), bounds = host.bounds
        host.islandRect = CGRect(x: bounds.midX - size.width / 2, y: bounds.height - size.height, width: size.width, height: size.height)
    }

    private func pointer(inside: Bool) {
        hover?.cancel()
        guard inside ? content?.hasSong == true && !isOpen : isOpen && demo?.isOpen != true else { return }
        hover = Task { [weak self] in
            try? await Task.sleep(for: inside ? Self.openDelay : Self.closeDelay)
            // The line held past the card's edge: once it is let go.
            while !inside, !Task.isCancelled, self?.model?.island.isInteracting == true {
                try? await Task.sleep(for: Self.closeDelay)
            }
            guard !Task.isCancelled else { return }
            self?.setOpen(inside)
        }
    }

    private func click() {
        guard let model, let content else { return }
        if model.timers.countdown.isFinished, content.pill == .countdown {
            model.timers.acknowledge()
        } else if content.hasSong {
            setOpen(true)
        }
    }

    /// A press on one of the card's controls.
    func press(_ command: MediaCommand) {
        guard let model else { return }
        Log.window.notice("lock screen: pressed")
        model.media.send(command)
    }

    private func setOpen(_ open: Bool) {
        guard let model, let content, open != isOpen, !open || content.hasSong else { return }
        hover?.cancel()
        Log.window.notice("lock screen: card \(open ? "open" : "closed", privacy: .public)")
        withAnimation(model.activity.reduceMotion ? Motion.reduced : open ? Motion.open : Motion.close) { isOpen = open }
        place(model.layout)
        if open { model.media.refreshPosition() }
    }
}

/// `demo/lockscreen?show=song,timer,charge&open=1`: what it shows of what there is, without locking the Mac.
nonisolated struct LockScreenDemo: Equatable, Sendable {
    var settings = LockScreenSettings()
    var isOpen = false

    init?(_ query: [String: String]) {
        isOpen = query["open"] == "1"
        guard let shown = query["show"] else { return }
        let parts = Set(shown.split(separator: ",").map(String.init))
        guard !parts.isEmpty, parts.isSubset(of: ["song", "timer", "charge"]) else { return nil }
        settings.showsSong = parts.contains("song")
        settings.showsTimer = parts.contains("timer")
        settings.showsCharge = parts.contains("charge")
    }
}
