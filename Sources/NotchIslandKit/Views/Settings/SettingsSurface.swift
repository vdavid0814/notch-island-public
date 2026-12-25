import AppKit
import SwiftUI

/// Settings' page area: the sidebar and the pages, each page in a view graph of its own, and — on
/// demand — one widget's Customize over them, in a graph of its own (`WidgetCustomizeView`).
struct SettingsSurface: NSViewRepresentable {
    let placement: SettingsPlacement
    let model: AppModel
    /// Settings has started to close: the surface fades out with the island's content.
    var isClosing = false

    func makeNSView(context: Context) -> SettingsSurfaceAnchor {
        let anchor = SettingsSurfaceAnchor(model: model, placement: placement)
        return anchor
    }

    func updateNSView(_ anchor: SettingsSurfaceAnchor, context: Context) {
        anchor.placement = placement
        anchor.surface?.update(placement: placement)
        if isClosing { anchor.close() }
    }

    static func dismantleNSView(_ anchor: SettingsSurfaceAnchor, coordinator: ()) {
        anchor.dismantle()
    }
}

/// Where Settings' surface is shown, in the island's SwiftUI: an empty view whose place on the
/// screen Settings' own window (`SettingsWindow`, with the kept surface in it) takes.
final class SettingsSurfaceAnchor: NSView {
    private let model: AppModel
    var placement: SettingsPlacement
    private(set) var surface: SettingsSurfaceView?
    private var isClosing = false

    init(model: AppModel, placement: SettingsPlacement) {
        self.model = model
        self.placement = placement
        super.init(frame: .zero)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override var isFlipped: Bool { true }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        attach()
        if window != nil, surface == nil, !isClosing {
            Log.window.notice("settings anchor in its window without a size yet; waiting for its layout")
        }
    }

    /// Settings' window over this view, once it is in a window with a size. Put into the window
    /// before SwiftUI had sized it, the view was given up on, and Settings grew empty.
    private func attach() {
        guard window != nil, surface == nil, !isClosing, let frame = screenFrame else { return }
        let settings = SettingsWindow.reused(model: model, placement: placement, frame: frame)
        surface = settings.surface
        settings.show()
    }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        place()
    }

    override func setFrameOrigin(_ newOrigin: NSPoint) {
        super.setFrameOrigin(newOrigin)
        place()
    }

    override func layout() {
        super.layout()
        place()
    }

    /// This view's place on the screen.
    private var screenFrame: CGRect? {
        guard let window else { return nil }
        let frame = window.convertToScreen(convert(bounds, to: nil)).integral
        guard frame.width > 0, frame.height > 0 else { return nil }
        // Where the island is: centred under the notch, from the screen's top. Taken from this
        // view's place in the island's window, it was off by hundreds of points for the first
        // frames of the growth while that window was being enlarged, and the pages, now shown
        // from the start of it (`IslandSettingsView.pagesJoinShare`), stood beside the island
        // until they jumped into place (seen on video, Dec 14).
        guard let metrics = model.metrics else { return frame }
        return SettingsWindow.frame(size: frame.size, metrics: metrics)
    }

    /// Settings' window over this view's place.
    func place() {
        guard surface != nil else { return attach() }
        guard !isClosing, let frame = screenFrame else { return }
        SettingsWindow.current?.place(frame)
    }

    /// Settings starts to close: gone from sight with the island's content.
    func close() {
        guard !isClosing else { return }
        isClosing = true
        guard surface != nil else { return }
        // Back into the notch the pages are seen most of the way, shrinking with the outline
        // (`IslandRevealMotion`), and fade as the island's own content does.
        if IslandPresentation.notchGrowth(from: .settings, to: model.island.presentation) == false,
           ProcessInfo.processInfo.environment["NI_LAYER_MOTION"] != "0",
           !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            SettingsWindow.current?.hide(fade: model.preferences.animationDuration * IslandRevealMotion.leaveShare,
                                         timing: IslandRevealMotion.leaveTiming)
        } else {
            SettingsWindow.current?.hide(fade: model.island.presentation.isIdle ? 0.1 : 0.18)
        }
    }

    func dismantle() {
        // Settings closing: the island lets go of this view at once, and hidden then without a
        // fade, the pages were gone before the island had started to shrink with them (seen on
        // video, Dec 14). They fade out as a close does (`close`), and that fade is left to finish.
        let closesWithIsland = !model.island.presentation.isSettings
        if closesWithIsland { close() }
        isClosing = true
        guard surface != nil else { return }
        if !closesWithIsland { SettingsWindow.current?.hide(fade: nil) }
        self.surface = nil
    }
}

final class SettingsSurfaceView: NSView {
    private let model: AppModel
    private var placement: SettingsPlacement
    /// Each page in a view graph of its own, kept, the shown one visible.
    let deck: SettingsPageDeckView
    /// The sidebar and the deck beside it.
    private let pagesHost = SettingsPagesView()
    /// The sidebar and the pages, as one view (what fades in when Settings opens).
    var pagesView: NSView { pagesHost }
    /// Widgets' scroller, in the gap between the pages' room and the island's side.
    private let edgeScroller = SettingsEdgeScroller()
    /// The sidebar (SwiftUI), under the deck.
    let sidebarHost: DeferringHostingView<AnyView>
    /// Customize while it is open or on its way out; built as it opens, gone once it has closed.
    private var customizeHost: NSHostingView<AnyView>?
    private var customizePresentation: CustomizePresentation?
    private var customizeRemoval: Timer?
    private let closeBand: NSHostingView<AnyView>
    /// Storage's measuring round the notch (`StorageLoadingBand`): over the band and the gap under
    /// it, taking no clicks.
    private let loadingBand: PassThroughHostingView
    /// The tour's part of a page brought forward, the rest blurred (`SettingsFocusView`).
    private let focusView: SettingsFocusView

    /// `showsPage` false: built ahead, the surface starts with its sidebar alone and its pages
    /// follow one a step (`SettingsWindow.prepare`).
    init(model: AppModel, placement: SettingsPlacement, showsPage: Bool = true) {
        self.model = model
        self.placement = placement
        deck = SettingsPageDeckView(model: model)
        sidebarHost = DeferringHostingView(rootView: AnyView(EmptyView()))
        closeBand = NSHostingView(rootView: AnyView(SettingsCloseBand().environment(model).environment(\.colorScheme, .dark)))
        loadingBand = PassThroughHostingView(rootView: AnyView(StorageLoadingBand().environment(model)))
        focusView = SettingsFocusView(model: model)
        super.init(frame: .zero)
        wantsLayer = true
        sidebarHost.sizingOptions = []
        sidebarHost.safeAreaRegions = []
        sidebarHost.rootView = pagesRoot
        pagesHost.addSubview(sidebarHost)
        pagesHost.addSubview(deck)
        pagesHost.addSubview(edgeScroller)
        edgeScroller.source = { [weak deck] in deck?.edgeScroll }
        addSubview(pagesHost)
        closeBand.sizingOptions = []
        closeBand.safeAreaRegions = []
        addSubview(closeBand)
        loadingBand.sizingOptions = []
        loadingBand.safeAreaRegions = []
        addSubview(loadingBand)
        focusView.pages = pagesHost
        addSubview(focusView)
        if showsPage { deck.show(model.settingsPane) }
        followScroll()
        observePane()
        observeCustomizing()
        // Named before Settings was built (a step of the tour opened by its link, just after a launch).
        if let id = model.studio.customizing { openCustomize(id) }
    }

    /// Settings opens again with the kept pages: as a new surface would have started.
    func reattach(placement: SettingsPlacement) {
        update(placement: placement)
    }

    /// Settings is shown: the page it shows starts afresh, fading in on the render server.
    func show() {
        layer?.removeAnimation(forKey: Self.hideKey)
        alphaValue = 1
        deck.show(model.settingsPane)
        deck.reopen()
        followScroll()
        // Left faded by a Customize that closed with Settings.
        pagesHost.alphaValue = 1
        pagesHost.fadeInOnRenderServer(duration: IslandSettingsView.pagesFadeIn)
    }

    /// Settings closes: faded out over `fade` (at once without), its pages standing still
    /// (clocks, readings, looping pictures) until shown again.
    func hide(fade: TimeInterval?, timing: CAMediaTimingFunction = CAMediaTimingFunction(name: .easeOut)) {
        deck.closed()
        // Customize goes with Settings (the pages stay faded until Settings shows them again).
        // Not a step of the user's: a swipe back after Settings opens again does not reopen it.
        if model.studio.customizing != nil { model.settingsHistory.withoutRecording { model.studio.customizing = nil } }
        tearDownCustomize(restoresPages: false)
        guard let fade, let layer, alphaValue > 0 else {
            layer?.removeAnimation(forKey: Self.hideKey)
            alphaValue = 0
            return
        }
        let animation = CABasicAnimation(keyPath: "opacity")
        animation.fromValue = layer.presentation()?.opacity ?? 1
        animation.toValue = 0
        animation.duration = fade
        animation.timingFunction = timing
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        alphaValue = 0
        layer.add(animation, forKey: Self.hideKey)
        CATransaction.commit()
    }

    static let hideKey = "settingsHide"

    /// What decides whether the pages can be seen, for the log (`SettingsWindow.verifyShown`).
    var visibilityDescription: String {
        let page = deck.shown.map { "\($0)" } ?? "none"
        return "surface alpha \(alphaValue) opacity \(layer?.opacity ?? -1) frame \(frame.size); "
            + "pages hidden \(pagesHost.isHidden) alpha \(pagesHost.alphaValue) opacity \(pagesHost.layer?.opacity ?? -1) "
            + "animations \(pagesHost.layer?.animationKeys() ?? []); deck \(page), \(deck.subviews.filter { !$0.isHidden }.count) shown"
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override var isFlipped: Bool { true }

    override func layout() {
        super.layout()
        pagesHost.frame = bounds
        // The room reaches the screen's top; all else starts under the band at the notch's height.
        let band = model.layout.notch.height
        sidebarHost.frame = CGRect(x: 0, y: band, width: bounds.width, height: max(0, bounds.height - band))
        closeBand.frame = CGRect(x: 0, y: 0, width: bounds.width, height: band)
        loadingBand.frame = CGRect(x: 0, y: 0, width: bounds.width, height: band + IslandSettingsView.sidebarTop)
        // Beside the sidebar, as `SettingsPages` leaves room for it.
        let leading = placement.leading + SettingsPlacement.sidebarWidth
        // The pages' room is a box as the sidebar is one: as far from it, from the island's own
        // side (the window is a shoulder wider than the island at each side) and from its foot as
        // the sidebar is from its side and its foot. What a page has at the room's edge — Widgets'
        // cards, its scroller — is cut there, round the lower corners, and never stands out of the
        // island's own corner.
        let shoulder = max(0, placement.leading - placement.gap)
        let x = leading + placement.gap
        let deckFrame = CGRect(x: x, y: 0, width: max(0, bounds.width - x - shoulder - placement.gap),
                               height: max(0, bounds.height - placement.gap))
        if deck.frame != deckFrame { deck.frame = deckFrame }
        deck.footRadius = placement.outerRadius
        // Over the room and the gap beside it, down to the island's foot: its corner is the island's.
        let scrollerFrame = CGRect(x: deckFrame.minX, y: 0, width: deckFrame.width + placement.gap, height: bounds.height)
        if edgeScroller.frame != scrollerFrame { edgeScroller.frame = scrollerFrame }
        edgeScroller.gap = placement.gap
        edgeScroller.islandRadius = model.layout.bottomRadius(for: .settings)
        edgeScroller.refresh()
        customizeHost?.frame = sidebarHost.frame
        focusView.frame = bounds
    }

    /// The scroller in the gap follows the page shown — now, and once more a moment later: a page
    /// shown for the first time has its scroll view only after it is laid out.
    private func followScroll() {
        edgeScroller.refresh()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in self?.edgeScroller.refresh() }
    }

    /// The deck shows the pane the sidebar (or a link) picks.
    private func observePane() {
        withObservationTracking {
            _ = model.settingsPane
        } onChange: { [weak self] in
            Task { @MainActor [weak self] in
                guard let self else { return }
                if self.window?.isVisible == true { self.deck.show(self.model.settingsPane) }
                self.followScroll()
                self.observePane()
            }
        }
    }

    // MARK: Customize

    /// Customize opens for the widget `WidgetStudio.customizing` names, and closes when it is nil.
    private func observeCustomizing() {
        withObservationTracking {
            _ = model.studio.customizing
        } onChange: { [weak self] in
            Task { @MainActor [weak self] in
                guard let self else { return }
                if let id = self.model.studio.customizing { self.openCustomize(id) } else { self.closeCustomize() }
                self.observeCustomizing()
            }
        }
    }

    /// Comes in over the pages, which fade out behind it.
    private func openCustomize(_ id: WidgetID) {
        customizeRemoval?.invalidate()
        customizeRemoval = nil
        tearDownCustomize()
        let presentation = CustomizePresentation()
        let host = NSHostingView(rootView: customizeRoot(id, presentation))
        host.sizingOptions = []
        host.safeAreaRegions = []
        host.frame = sidebarHost.frame
        // Under the tour's layer: its steps go on in Customize too.
        addSubview(host, positioned: .below, relativeTo: focusView)
        customizeHost = host
        customizePresentation = presentation
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.25
            pagesHost.animator().alphaValue = 0
        } completionHandler: { [weak self] in
            MainActor.assumeIsolated {
                // Faded out behind Customize, the pages are hidden too: unseen but not hidden, the
                // Widgets page went on following every change made in Customize — laid out and
                // drawn again, its stage's wallpaper with it (about half of each step of a drag,
                // measured). Hidden, they do nothing (`DeferringHostingView`) until it closes.
                guard let self, self.customizeHost === host else { return }
                self.pagesHost.isHidden = true
            }
        }
        // It comes in in steps of its own as it appears (`WidgetCustomizeView`).
        presentation.isShown = true
    }

    private func customizeRoot(_ id: WidgetID, _ presentation: CustomizePresentation) -> AnyView {
        AnyView(WidgetCustomizeView(id: id, placement: placement, presentation: presentation,
                                    close: { [weak self] in self?.model.studio.customizing = nil })
            .environment(model)
            .environment(\.colorScheme, .dark)
            .environment(\.appearsActive, true)
            .toggleStyle(.islandSwitch)
            .buttonStyle(.bordered)
            .buttonBorderShape(.capsule))
    }

    /// Goes out; the pages come back.
    private func closeCustomize() {
        guard let presentation = customizePresentation else { return }
        // What is still being typed is set as it goes (Done takes no keyboard from a field), so the widget
        // goes back with it.
        if let host = customizeHost, let editor = window?.firstResponder as? NSText, editor.isDescendant(of: host) {
            window?.makeFirstResponder(nil)
        }
        presentation.isShown = false
        pagesHost.isHidden = false
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.3
            pagesHost.animator().alphaValue = 1
        }
        // Taken away once it has gone out, on the efficiency cores: torn down at the main thread's
        // own priority, its graph's teardown was most of a close (~150 ms on the performance cores,
        // Energy Impact ~200, measured). A run-loop timer, so the lowered priority holds for the turn.
        let removal = Timer(timeInterval: WidgetCustomizeView.outDuration, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.customizeRemoval = nil
                MainThrift.lowPower(for: 0.5)
                self.tearDownCustomize()
            }
        }
        RunLoop.main.add(removal, forMode: .common)
        customizeRemoval = removal
    }

    private func tearDownCustomize(restoresPages: Bool = true) {
        customizeRemoval?.invalidate()
        customizeRemoval = nil
        customizeHost?.removeFromSuperview()
        customizeHost = nil
        customizePresentation = nil
        if pagesHost.isHidden { pagesHost.isHidden = false }
        if restoresPages, pagesHost.alphaValue != 1 { pagesHost.alphaValue = 1 }
    }

    func update(placement: SettingsPlacement) {
        guard placement != self.placement else { return }
        self.placement = placement
        needsLayout = true
        sidebarHost.rootView = pagesRoot
        if let id = model.studio.customizing, let presentation = customizePresentation {
            customizeHost?.rootView = customizeRoot(id, presentation)
        }
    }

    private var pagesRoot: AnyView {
        AnyView(SettingsPages(placement: placement)
            .environment(model)
            .environment(\.colorScheme, .dark)
            .environment(\.appearsActive, true))
    }
}

/// The sidebar and the deck: one layer to sink back and fade.
final class SettingsPagesView: NSView {
    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override var isFlipped: Bool { true }
}

/// A hosting view that draws and never takes a click: what lies under it gets them.
final class PassThroughHostingView: NSHostingView<AnyView> {
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}
