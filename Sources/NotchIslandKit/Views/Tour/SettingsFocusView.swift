import AppKit
import SwiftUI

/// What the tour finds on Settings: a step's part on its page, or a page's row in the sidebar.
nonisolated enum TourSpot: Hashable, Sendable {
    case part(TourFocus)
    case pane(IslandSettingsPane)
    /// A widget's card in the Widgets page's gallery.
    case widget(IslandWidgetKind)
    /// An element's tile in a widget's settings.
    case element(IslandWidgetKind, ElementID)
    /// A widget where a board draws it (on the island; the window tells which).
    case onBoard(IslandWidgetKind)
    /// The open island (`TourIslandPanel`).
    case board
    /// A page's symbol in Top Bar mode's pages (`shelfLast` shows where Shelf goes).
    case page(ExpandedPage)
    /// The room of Settings' pages beside the sidebar: the headlines are centred in it.
    case pages
    /// Top Bar mode's two bars, side by side.
    case bars
    /// In Customize: a part where the editor draws it, a row of the panel that sets it, the editor
    /// itself, and the band under it, where the headlines go.
    case editorPart(ElementID)
    case row(ElementID, TourRow)
    case customizeEditor
    case customizeBand

    /// Where a step's part is: an Add step's widget card, an elements step's first tile, any other
    /// step's own anchor.
    static func of(_ focus: TourFocus) -> TourSpot {
        if focus.opensCustomize { return .part(.customizeNowPlaying) }
        if focus.closesCustomize { return .part(.closeNowPlaying) }
        if let look = focus.lookPart { return look.row == .place ? .customizeEditor : .row(look.part, look.row) }
        if let kind = focus.widgetKind { return .widget(kind) }
        if focus.isOnStage { return .part(.pickAll) }
        if let element = focus.elements.first { return .element(element.kind, element.id) }
        return .part(focus)
    }
}

extension View {
    /// Where the tour finds `focus` on its page (`SettingsFocusView`): this view's frame, which the
    /// part brought forward is drawn over.
    func tourAnchor(_ focus: TourFocus) -> some View {
        background { TourAnchor(spot: .part(focus)) }
    }

    /// An element's tile in a widget's settings: an elements step rings it.
    func tourAnchor(element: ElementID, of kind: IslandWidgetKind) -> some View {
        background { TourAnchor(spot: .element(kind, element)) }
    }

    /// A widget's card in the gallery: an Add step brings it forward.
    func tourAnchor(widget kind: IslandWidgetKind) -> some View {
        background { TourAnchor(spot: .widget(kind)) }
    }

    /// The sidebar's row of `pane`: the tour shows it pressed as it goes to that page.
    func tourAnchor(pane: IslandSettingsPane) -> some View {
        background { TourAnchor(spot: .pane(pane)) }
    }

    func tourAnchor(spot: TourSpot) -> some View {
        background { TourAnchor(spot: spot) }
    }
}

private struct TourAnchor: NSViewRepresentable {
    let spot: TourSpot

    func makeNSView(context: Context) -> TourAnchorView { TourAnchorView(spot: spot) }
    // The same view for another part (a text's row, picked another text): found as that one.
    func updateNSView(_ view: TourAnchorView, context: Context) { view.spot = spot }
}

final class TourAnchorView: NSView {
    var spot: TourSpot
    private static var all: [Weak] = []
    private struct Weak { weak var view: TourAnchorView? }

    init(spot: TourSpot) {
        self.spot = spot
        super.init(frame: .zero)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        Self.all.removeAll { $0.view == nil || $0.view === self }
        if window != nil { Self.all.append(Weak(view: self)) }
    }

    /// `focus`'s anchor on the page shown in `window`.
    static func shown(_ focus: TourFocus, in window: NSWindow?) -> TourAnchorView? { shown(.of(focus), in: window) }

    static func shown(_ spot: TourSpot, in window: NSWindow?) -> TourAnchorView? {
        all.compactMap(\.view).first { $0.spot == spot && $0.window === window && !$0.isHiddenOrHasHiddenAncestor }
    }

    /// `spot` on the island (not on Settings' stage), in the screen's points; in `window` alone,
    /// where one is given (the island found, its parts in the same window).
    static func onIsland(_ spot: TourSpot, in window: NSWindow? = nil) -> (rect: CGRect, window: NSWindow)? {
        guard let view = all.compactMap(\.view).first(where: {
                  $0.spot == spot && $0.window is IslandPanel && (window == nil || $0.window === window) && !$0.isHiddenOrHasHiddenAncestor
              }),
              let found = view.window else { return nil }
        return (found.convertToScreen(view.convert(view.bounds, to: nil)), found)
    }
}

/// Over Settings while the tour brings a part forward (`SettingsTour.focus`): the pages under it
/// softly blurred (a filter on their own layer, so all of Settings blurs, the part's own place too),
/// and over them the part itself — live, a little larger — with its headline. A click on the
/// blurred rest only nudges the part; End Tour, in the corner, ends it.
final class SettingsFocusView: NSView {
    private let model: AppModel
    /// The sidebar and the pages, which blur.
    weak var pages: NSView?
    private let host = TourHostView(rootView: AnyView(EmptyView()))
    /// End Tour, at the foot of Settings' sidebar while any step shows (`TourEndButton`).
    private let endButton = NSHostingView(rootView: TourEndButton(end: {}))
    private var shown: TourFocus?
    /// The pages are blurred now.
    private var isBlurred = false
    /// Where a hands-on step's part was last drawn round (`isHandsOn`), and what goes with it:
    /// drawn again as they move.
    private var handsOnRect: CGRect?
    private var handsOnExtra: CGRect?
    private var handsOnClear: [CGRect] = []
    private var handsOnCue: TourHoleLayer.Cue?
    private var handsOnContent: CGRect?
    /// The step whose row has been scrolled into sight in Customize's panel, once.
    private var revealedRow: (TourFocus, CGFloat)?
    /// Where a ringed step's tiles were last drawn (`TourFocus.isRinged`).
    private var ringRects: [CGRect] = []
    /// The headline whose wait has begun (`AppModel.tourHeadlineShown`).
    private var held: TourFocus?
    /// The step drawn now: a layout draws it again (not one still on its way, as while the tour
    /// leads to another page).
    private var placed: TourFocus?
    private var wasSettings = false

    /// How much the rest blurs (points): enough to set the part apart, the page still readable as one;
    /// round a hands-on step's part, which stays clear (it is clicked on), a little only.
    static let blurRadius: CGFloat = 7
    static let softRadius: CGFloat = 1
    /// A hands-on step's blur, over the pages and masked off its part so the part stays exactly as
    /// it is (`TourSoftBlurView`). A filter on the pages themselves softened the part too
    /// (`CIMaskedVariableBlur`); a filter of the app's own, or a layer's `backgroundFilters`, the
    /// window server does not draw.
    private let softView = TourSoftBlurView()
    /// The parts it leaves clear; none: it is off.
    private var softSpared: [CGRect] = []

    init(model: AppModel) {
        self.model = model
        super.init(frame: .zero)
        host.sizingOptions = []
        host.safeAreaRegions = []
        softView.radius = Self.softRadius
        softView.alphaValue = 0
        softView.isHidden = true
        addSubview(softView)
        addSubview(host)
        endButton.rootView = TourEndButton { [weak self] in self?.model.showTour(nil) }
        endButton.safeAreaRegions = []
        endButton.alphaValue = 0
        addSubview(endButton)
        isHidden = true
        observe()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override var isFlipped: Bool { true }

    /// Only what the layer draws takes a click: where it lets them through (a hands-on step's part),
    /// they reach Settings under it.
    override func hitTest(_ point: NSPoint) -> NSView? {
        let hit = super.hitTest(point)
        return hit === self ? nil : hit
    }

    override func layout() {
        super.layout()
        host.frame = bounds
        if softView.frame != bounds {
            softView.frame = bounds
            shapeSoftMask()
        }
        // At the sidebar's foot, where nothing else is (at Settings' right corner it covered Size's
        // Apply to All Pages).
        let size = endButton.fittingSize
        endButton.frame = CGRect(x: bounds.minX + Self.endInset * 2, y: bounds.maxY - size.height - Self.endInset * 2,
                                 width: size.width, height: size.height)
        if let shown, placed == shown { place() }
    }

    private func observe() {
        withObservationTracking {
            _ = model.tour.focus
            _ = SettingsPresence.shared.isShown
            _ = SettingsPresence.shared.isAway
            // A hands-on step goes on once it is done on Settings itself; an Add step once its
            // widget is on the board, by its card's Add or dragged.
            if model.tour.focus?.isHandsOn == true || model.tour.focus?.widgetKind != nil {
                _ = model.tour.pickCount
                _ = model.boards.home.board
                _ = model.preferences.header
                _ = model.tourStore().board
                // Size and Top Bar: the mode the stage edits, the pages' sizes.
                _ = model.studio.mode
                _ = model.studio.pendingMode
                _ = model.preferences.pageSizes
                _ = model.preferences.panel
                // Customize's steps: it opening and closing.
                _ = model.studio.customizing
            }
        } onChange: { [weak self] in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.model.tourProgress()
                // Settings closing ends the tour's focus (not its opening, which comes after the focus is set;
                // nor a step on the island, which closes it; nor the session locking over it).
                let isSettings = SettingsPresence.shared.isShown || SettingsPresence.shared.isAway
                if self.wasSettings, !isSettings, self.model.tour.focus?.pane != nil { self.model.showTour(nil) }
                self.wasSettings = isSettings
                self.update()
                self.observe()
            }
        }
    }

    private func update() {
        // Settings' steps only (the welcome is over the screen).
        let focus = SettingsPresence.shared.isShown || SettingsPresence.shared.isAway ? model.tour.focus.flatMap { $0.pane != nil ? $0 : nil } : nil
        guard focus != shown else { return }
        let before = shown
        shown = focus
        placed = nil
        if focus == nil { held = nil }
        // To another page of Settings: its row in the sidebar is shown pressed first.
        if let focus, let pane = focus.pane, before?.pane != nil, model.settingsPane != pane {
            return lead(to: focus, pane: pane)
        }
        if let focus {
            // Onto another page of Settings: the blur clears while the page changes, so the move is seen.
            let changesPage = before.flatMap(\.pane) != nil && before?.pane != focus.pane
            if changesPage, isBlurred { blur(false) }
            // The step before fades out.
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.25
                context.timingFunction = CAMediaTimingFunction(name: .easeOut)
                host.animator().alphaValue = 0
            }
            // Once the page has shown and laid the part out: brought into sight, then forward.
            // A ringed part in a widget's settings waits for them to rise into place.
            let settle = changesPage ? Self.pageChangeTime : focus.isRinged ? 0.9 : 0.35
            DispatchQueue.main.asyncAfter(deadline: .now() + settle) { [weak self] in
                guard let self, self.shown == focus else { return }
                self.host.rootView = AnyView(EmptyView())
                self.host.alphaValue = 1
                let anchor = focus.hold == nil ? TourAnchorView.shown(focus, in: self.window) : nil
                let wasBlurred = self.isBlurred
                // Blurred under the step (a hands-on one clear, only dimmed), and the step drawn.
                let show = { [weak self] in
                    guard let self, self.shown == focus else { return }
                    self.isHidden = false
                    self.showEndButton()
                    if focus.isHandsOn {
                        // A little, all but its part, once the part is found (`placeHandsOn`).
                        if self.isBlurred { self.blur(false) }
                    } else {
                        self.soften(sparing: [])
                        if !self.isBlurred { self.blur(true) }
                    }
                    self.place()
                }
                if let anchor, self.needsScroll(anchor) {
                    // The page scrolls clear, so it is seen going to the next part; blurred again there.
                    if wasBlurred { self.blur(false) }
                    DispatchQueue.main.asyncAfter(deadline: .now() + (wasBlurred ? 0.3 : 0)) { [weak self] in
                        guard let self, self.shown == focus else { return }
                        self.reveal(anchor)
                        DispatchQueue.main.asyncAfter(deadline: .now() + Self.scrollTime + 0.15) { show() }
                    }
                } else {
                    show()
                }
            }
        } else {
            // The tour ends: the step and End Tour fade as the blur clears, then the layer goes.
            host.passes = nil
            if isBlurred { blur(false) }
            soften(sparing: [])
            NSAnimationContext.runAnimationGroup { context in
                context.duration = Self.clearTime
                context.timingFunction = CAMediaTimingFunction(name: .easeOut)
                host.animator().alphaValue = 0
                endButton.animator().alphaValue = 0
            } completionHandler: { [weak self] in
                MainActor.assumeIsolated {
                    guard let self, self.shown == nil else { return }
                    self.isHidden = true
                    self.host.rootView = AnyView(EmptyView())
                    self.host.alphaValue = 1
                }
            }
        }
    }

    /// End Tour shows with the tour's first step on Settings, and stays till the tour ends.
    private func showEndButton() {
        guard endButton.alphaValue < 1 else { return }
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.4
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            endButton.animator().alphaValue = 1
        }
    }

    /// From Settings' corner to End Tour.
    static let endInset: CGFloat = 16

    /// The way to another page shown: the page clears, all but the page's row in the sidebar dims,
    /// a ring goes round the row, and the step waits for a click on it (the page changes as any
    /// click on the row changes it); it blurs again under the step once the new page has shown
    /// clear for a moment.
    private func lead(to focus: TourFocus, pane: IslandSettingsPane) {
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.25
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            host.animator().alphaValue = 0
        }
        if isBlurred { blur(false) }
        soften(sparing: [])
        host.passes = nil
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
            guard let self, self.shown == focus else { return }
            guard let row = TourAnchorView.shown(.pane(pane), in: self.window) else {
                self.model.settingsPane = pane
                return self.arrive(at: focus)
            }
            let rect = row.convert(row.bounds, to: self.host)
            self.isHidden = false
            self.showEndButton()
            self.host.alphaValue = 1
            self.host.passes = rect.insetBy(dx: -4, dy: -4)
            self.host.rootView = AnyView(TourPaneLayer(row: rect, title: pane.title).id(pane))
            self.awaitPane(pane, for: focus)
        }
    }

    /// The row clicked (its page shown): on to the step there.
    private func awaitPane(_ pane: IslandSettingsPane, for focus: TourFocus) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
            guard let self, self.shown == focus else { return }
            guard self.model.settingsPane == pane else { return self.awaitPane(pane, for: focus) }
            self.host.passes = nil
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.25
                context.timingFunction = CAMediaTimingFunction(name: .easeOut)
                self.host.animator().alphaValue = 0
            }
            self.arrive(at: focus)
        }
    }

    /// On the new page, once it has shown clear for a moment: blurred, the step drawn.
    private func arrive(at focus: TourFocus) {
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.pageChangeTime) { [weak self] in
            guard let self, self.shown == focus else { return }
            self.host.rootView = AnyView(EmptyView())
            self.host.alphaValue = 1
            self.isHidden = false
            self.showEndButton()
            self.blur(true)
            self.place()
        }
    }

    /// From the part's edges to the page's, as it is brought into sight: room over it for the
    /// headline, under it for the part grown larger.
    static let sightRoom: CGFloat = 90
    /// How long the new page shows clear before it blurs again.
    static let pageChangeTime: TimeInterval = 0.9
    static let scrollTime: TimeInterval = 0.35
    /// How long the blur takes to come, and to clear (and the step to fade as it clears).
    static let blurTime: TimeInterval = 0.6
    static let clearTime: TimeInterval = 0.45

    /// The part is out of sight, or too near the page's edge for its headline and its larger card.
    private func needsScroll(_ anchor: NSView) -> Bool {
        guard let scroll = anchor.enclosingScrollView, let document = scroll.documentView else { return false }
        let wanted = anchor.convert(anchor.bounds, to: document).insetBy(dx: 0, dy: -Self.sightRoom)
        let shownRect = scroll.contentView.bounds
        return wanted.minY < shownRect.minY || wanted.maxY > shownRect.maxY
    }

    /// The page scrolled so the part's middle is in the middle (`needsScroll`).
    private func reveal(_ anchor: NSView) {
        guard let scroll = anchor.enclosingScrollView, let document = scroll.documentView else { return }
        let clip = scroll.contentView
        let rect = anchor.convert(anchor.bounds, to: document)
        let shownRect = clip.bounds
        // Its middle in the middle (the same sum whichever way the document counts).
        let range = scroll.originRange
        let y = min(max(rect.midY - shownRect.height / 2, range.lowerBound), range.upperBound)
        NSAnimationContext.runAnimationGroup { context in
            context.duration = Self.scrollTime
            context.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            clip.animator().setBoundsOrigin(NSPoint(x: shownRect.minX, y: y))
        } completionHandler: {
            MainActor.assumeIsolated { scroll.reflectScrolledClipView(clip) }
        }
    }

    /// The room of Settings' pages beside the sidebar, in the layer's points: headlines are
    /// centred in it.
    private var content: CGRect {
        TourAnchorView.shown(.pages, in: window).map { $0.convert($0.bounds, to: host) } ?? bounds
    }

    /// The part drawn over its place on the page.
    private func place() {
        guard let focus = shown else { return }
        if focus.isHandsOn { return placeHandsOn(focus) }
        host.passes = nil
        // A headline alone has no part (and a click on it goes on); a part's click round it ends the tour.
        let rect: CGRect?
        if focus.hold == nil {
            guard let anchor = TourAnchorView.shown(focus, in: window) else {
                // Not laid out yet (Settings still being built, just after a launch): again shortly.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
                    guard let self, self.shown == focus, self.placed != focus else { return }
                    self.place()
                }
                return
            }
            rect = anchor.convert(anchor.bounds, to: host)
        } else {
            rect = nil
        }
        // A headline's wait begins as it shows.
        if focus.hold != nil, held != focus {
            held = focus
            model.tourHeadlineShown(focus)
        }
        if focus.isRinged { return placeRings(focus) }
        placed = focus
        host.rootView = AnyView(
            SettingsFocusLayer(focus: focus, anchor: rect, room: bounds.size, content: content) { [weak self] in
                self?.model.showTour(focus.next)
            }
                // Each part grows out of its place afresh.
                .id(focus)
                .environment(model)
        )
    }

    /// An elements step: its tiles ringed where they are in the widget's settings, drawn again
    /// wherever they move (the settings rising into place).
    private func placeRings(_ focus: TourFocus) {
        let rings = focus.elements.compactMap { element in
            TourAnchorView.shown(.element(element.kind, element.id), in: window).map { (element, $0.convert($0.bounds, to: host)) }
        }
        let rects = rings.map(\.1)
        if placed != focus || rects != ringRects {
            ringRects = rects
            placed = focus
            host.rootView = AnyView(
                TourRingLayer(focus: focus, rings: rings.map { TourRingLayer.Ring(element: $0.0, rect: $0.1) },
                              room: bounds.size, content: content)
                .id(focus)
                .environment(model)
            )
        }
        followRing(focus)
    }

    private func followRing(_ focus: TourFocus) {
        follow(focus, after: 0.25) { $0.place() }
    }

    /// The next look at where a step's part is. One at a time: every layout places afresh, and with
    /// a look of its own each time, the looks at one step multiplied for as long as it was up.
    private var nextLook: DispatchWorkItem?

    private func follow(_ focus: TourFocus, after delay: TimeInterval, _ look: @escaping (SettingsFocusView) -> Void) {
        nextLook?.cancel()
        let next = DispatchWorkItem { [weak self] in
            guard let self, self.shown == focus, self.placed == focus else { return }
            look(self)
        }
        nextLook = next
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: next)
    }

    /// A hands-on step: Settings dimmed round its part, clicks let through to it, its headline beside
    /// it. Followed as the part moves or appears (the picked widgets' settings rise under the stage).
    private func placeHandsOn(_ focus: TourFocus) {
        // Followed even once it is done (its ring gone then: the "+" moves aside for the page it
        // made, the mode bar down as the stage unfolds into Size).
        var part = TourAnchorView.shown(focus, in: window)
        // A row of Customize's panel shows once its part is picked: until then, the part.
        let picking = part == nil ? focus.lookPart?.part : nil
        if let picking { part = TourAnchorView.shown(.editorPart(picking), in: window) }
        // Into sight, again when it grows (the colour mixer opening in it).
        if picking == nil, let part, focus.lookPart != nil, revealedRow?.0 != focus || revealedRow?.1 != part.bounds.height, needsScroll(part) {
            revealedRow = (focus, part.bounds.height)
            reveal(part)
        }
        let rect = part.map { $0.convert($0.bounds, to: host).insetBy(dx: -8, dy: -8) }
        // A second part to click: Button Colour's box, for the one button picked above it.
        let extra = focus == .colourOne
            ? TourAnchorView.shown(.part(.colourAll), in: window).map { $0.convert($0.bounds, to: host).insetBy(dx: -8, dy: -8) } : nil
        // Left clear, not ringed, to see what the step changes: the colour steps' bars and stage.
        // In Customize, the editor, but for a part in it being picked (one even-odd path: a hole inside a
        // hole would be dimmed).
        let shows: [TourSpot] = focus == .colourAll || focus == .colourOne ? [.bars, .part(.pickAll)]
            : focus.isInCustomize && picking == nil && focus.lookPart?.row != .place ? [.customizeEditor] : []
        var clear = shows.compactMap { TourAnchorView.shown($0, in: window).map { $0.convert($0.bounds, to: host).insetBy(dx: -4, dy: -4) } }
        // The stage's place reaches under the bars in Top Bar mode: only what is over them.
        if clear.count == 2, clear[1].maxY > clear[0].minY {
            clear[1].size.height = max(0, clear[0].minY - 8 - clear[1].minY)
        }
        let cue = self.cue(for: focus)
        // In Customize the headline has the band under the editor.
        // (A button's symbol is set in the band: the headline at the top of the editor then.)
        let words: TourSpot? = !focus.isInCustomize ? nil : focus.lookPart?.row == .symbolSize ? .customizeEditor : .customizeBand
        let content = words.flatMap { TourAnchorView.shown($0, in: window) }.map { $0.convert($0.bounds, to: host) } ?? self.content
        if rect != handsOnRect || extra != handsOnExtra || clear != handsOnClear || cue != handsOnCue || content != handsOnContent
            || placed != focus {
            handsOnRect = rect
            handsOnContent = content
            handsOnExtra = extra
            handsOnClear = clear
            handsOnCue = cue
            placed = focus
            // A headline that goes on by itself has nothing to click in its part.
            // The clear parts take clicks too (the one button picked in its bar).
            host.through = focus.hold == nil ? [rect, extra].compactMap { $0 } + clear : []
            let stage = TourAnchorView.shown(.part(.pickAll), in: window).map { $0.convert($0.bounds, to: host) }
            host.rootView = AnyView(TourHoleLayer(focus: focus, hole: rect, extra: extra, clear: clear, content: content, stage: stage,
                                                  cue: cue) { [weak self] in
                self?.model.showTour(focus.next)
            }.environment(model))
            // The rest a little blurred round it (once it is there: before, it could be anywhere).
            soften(sparing: rect.map { [$0] + [extra].compactMap { $0 } + clear } ?? [])
        }
        // Its wait begins once it shows.
        if focus.hold != nil, rect != nil, held != focus {
            held = focus
            model.tourHeadlineShown(focus)
        }
        follow(focus, after: 0.3) { $0.placeHandsOn(focus) }
    }

    /// Where Shelf goes (`shelfLast`): from its symbol to the far end of the pages.
    private func cue(for focus: TourFocus) -> TourHoleLayer.Cue? {
        guard focus == .shelfLast, !model.tour.hasChosen,
              let chip = TourAnchorView.shown(.page(.shelf), in: window).map({ $0.convert($0.bounds, to: host) }),
              let group = TourAnchorView.shown(.part(.shelfLast), in: window).map({ $0.convert($0.bounds, to: host) }),
              group.maxX - chip.maxX > chip.width else { return nil }
        let inset = chip.minY - group.minY
        return TourHoleLayer.Cue(from: chip, to: chip.offsetBy(dx: group.maxX - inset - chip.maxX, dy: 0), symbol: ExpandedPage.shelf.systemImage)
    }

    private func blur(_ on: Bool) {
        isBlurred = on
        guard let layer = pages?.layer else { return }
        pages?.layerUsesCoreImageFilters = true
        let from = (layer.presentation()?.value(forKeyPath: "filters.tourBlur.inputRadius") as? CGFloat) ?? (on ? 0 : Self.blurRadius)
        let to: CGFloat = on ? Self.blurRadius : 0
        let filter = CIFilter(name: "CIGaussianBlur", parameters: [kCIInputRadiusKey: to])
        filter?.name = "tourBlur"
        CATransaction.begin()
        CATransaction.setCompletionBlock { [weak self, weak layer] in
            // Gone once it is clear again: a filter left at 0 would still cost every frame.
            MainActor.assumeIsolated { if self?.isBlurred == false { layer?.filters = nil } }
        }
        layer.filters = filter.map { [$0] }
        Self.animate(layer, "filters.tourBlur.inputRadius", from: from, to: to)
        CATransaction.commit()
    }

    /// A hands-on step's light blur round `spared` (none: gone), fading as the full one comes and goes.
    private func soften(sparing spared: [CGRect]) {
        guard spared != softSpared else { return }
        let wasOn = !softSpared.isEmpty
        softSpared = spared
        if !spared.isEmpty { shapeSoftMask() }
        let on = !spared.isEmpty
        guard on != wasOn else { return }
        if on { softView.isHidden = false }
        NSAnimationContext.runAnimationGroup { context in
            context.duration = on ? Self.blurTime : Self.clearTime
            context.timingFunction = on ? CAMediaTimingFunction(controlPoints: 0.22, 0.61, 0.36, 1)
                                        : CAMediaTimingFunction(controlPoints: 0.4, 0, 0.2, 1)
            softView.animator().alphaValue = on ? 1 : 0
        } completionHandler: { [weak self] in
            // Gone once it is clear again: a blur left at nothing would still cost every frame.
            MainActor.assumeIsolated { if let self, self.softSpared.isEmpty { self.softView.isHidden = true } }
        }
    }

    /// The light blur over all the pages but the part it spares.
    private func shapeSoftMask() {
        guard !softSpared.isEmpty, bounds.width > 0, bounds.height > 0 else { return }
        let size = bounds.size
        let holes = softSpared.map { convert($0, from: host) }
        let flipped = isFlipped
        softView.maskImage = NSImage(size: size, flipped: flipped) { _ in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            context.setFillColor(gray: 0, alpha: 1)
            context.fill(CGRect(origin: .zero, size: size))
            context.setBlendMode(.clear)
            for hole in holes {
                context.addPath(CGPath(roundedRect: hole, cornerWidth: 18, cornerHeight: 18, transform: nil))
            }
            context.fillPath()
            return true
        }
    }

    /// A blur's radius from `from` to `to`: coming, quick at first and settling softly; clearing,
    /// gently away (the step fades with it).
    private static func animate(_ layer: CALayer, _ keyPath: String, from: CGFloat, to: CGFloat) {
        let animation = CABasicAnimation(keyPath: keyPath)
        animation.fromValue = from
        animation.toValue = to
        let coming = to > from
        animation.duration = coming ? blurTime : clearTime
        animation.timingFunction = coming ? CAMediaTimingFunction(controlPoints: 0.22, 0.61, 0.36, 1)
                                          : CAMediaTimingFunction(controlPoints: 0.4, 0, 0.2, 1)
        layer.add(animation, forKey: keyPath)
    }
}

/// The part brought forward and its headline, over the blurred page: dimmed round it, the part a
/// little larger than on the page, growing out of its place.
private struct SettingsFocusLayer: View {
    let focus: TourFocus
    /// The part's anchor on the page, in this layer's points; nil: a headline alone, in the middle.
    let anchor: CGRect?
    /// Settings' size: the part, larger, stays inside it.
    let room: CGSize
    /// Settings' pages beside the sidebar: a headline alone is centred in them.
    let content: CGRect
    /// A click on a headline alone: on to the next step.
    let tapped: () -> Void

    @Environment(AppModel.self) private var model
    @State private var lifted = false
    /// Clicks beside the part: each nudges it (`TourNudge`), the tour stays.
    @State private var nudges = 0

    /// How much larger than on the page: a wide part a little, a small one (a widget's card) more;
    /// a ringed one (`isRinged`) not at all.
    private func zoom(_ anchor: CGRect) -> CGFloat {
        focus.isRinged ? 1 : anchor.width < 520 ? 1.4 : 1.06
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            Color.black.opacity(lifted ? 0.28 : 0)
                .contentShape(.rect)
                .onTapGesture { if anchor == nil { tapped() } else { nudges += 1 } }
            if let anchor {
                part
                    .frame(width: anchor.width)
                    .scaleEffect(lifted ? zoom(anchor) : 1)
                    .tourNudge(nudges)
                    // Over and under the part as it is drawn, larger: not scaled with it. The headline
                    // over it, or under it (over the pill) where the page has no room over it.
                    .overlay(alignment: .top) {
                        let middle = anchor.midX + inside(anchor), width = room.width
                        // Always laid out (an `if` here lost the guide): shown where there is room.
                        TourHeadline(focus: focus, size: 40)
                            .alignmentGuide(.top) { $0[.bottom] + 26 + grown(anchor) }
                            .alignmentGuide(HorizontalAlignment.center) { Self.kept($0, middle: middle, room: width) }
                            .opacity(lifted && headlineAbove(anchor) ? 1 : 0)
                            .offset(y: lifted ? 0 : 10)
                    }
                    .overlay(alignment: .bottom) {
                        let middle = anchor.midX + inside(anchor), width = room.width
                        VStack(spacing: 18) {
                            if !headlineAbove(anchor) {
                                TourHeadline(focus: focus, size: 40)
                                    .opacity(lifted ? 1 : 0)
                                    .offset(y: lifted ? 0 : -10)
                            }
                            // What was just picked, and what comes next.
                            if let choice = model.tour.choice {
                                TourChoicePill(choice: choice, next: focus.next)
                                    .transition(.scale(scale: 0.85).combined(with: .opacity))
                            }
                        }
                        .alignmentGuide(.bottom) { $0[.top] - 24 - grown(anchor) }
                        .alignmentGuide(HorizontalAlignment.center) { Self.kept($0, middle: middle, room: width) }
                    }
                    .animation(.spring(duration: 0.45, bounce: 0.3), value: model.tour.choice)
                    .shadow(color: .black.opacity(lifted && !focus.isRinged ? 0.55 : 0), radius: 30, y: 14)
                    .offset(x: anchor.minX + (lifted ? inside(anchor) : 0), y: anchor.minY + (lifted ? up(anchor) : 0))
            } else {
                TourHeadline(focus: focus, size: 52)
                    .scaleEffect(lifted ? 1 : 0.92)
                    .opacity(lifted ? 1 : 0)
                    .frame(width: content.width, height: content.height)
                    .offset(x: content.minX, y: content.minY)
                    .allowsHitTesting(false)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .environment(\.colorScheme, .dark)
        // An Add step's card dragged, as onto the stage, and let go anywhere: added as its Add adds it.
        .onDrop(of: [.plainText], isTargeted: nil) { _ in
            guard let kind = focus.widgetKind, model.studio.draggedKind == kind else { return false }
            model.studio.draggedKind = nil
            model.tourPlace(kind, on: focus)
            return true
        }
        .onAppear {
            withAnimation(.spring(duration: 0.6, bounce: 0.18)) { lifted = true }
        }
    }

    /// How far the larger part moves in to keep its card (outside the anchor by the row's inset)
    /// clear of Settings' edges.
    /// The headline's room over the part: where the page has less (a part at its top, the stage),
    /// the headline goes under it.
    static let headlineRoom: CGFloat = 120

    private func headlineAbove(_ anchor: CGRect) -> Bool {
        anchor.minY - grown(anchor) - 26 - Self.headlineRoom > 0
    }

    /// How far the larger part reaches out of its place, over and under it.
    private func grown(_ anchor: CGRect) -> CGFloat {
        (anchor.height / 2 + SettingsForm.inset) * (zoom(anchor) - 1)
    }

    private func inside(_ anchor: CGRect) -> CGFloat {
        let half = (anchor.width / 2 + SettingsForm.inset) * zoom(anchor)
        let right = room.width - Self.edge - (anchor.midX + half)
        let left = anchor.midX - half - Self.edge
        return right < 0 ? max(right, -max(0, left)) : 0
    }

    /// What is centred over the part — its headline, the pill — moved in from an edge of Settings
    /// it would cross (a card in the gallery's last column).
    /// `middle`: the part's, across Settings; `room`: Settings' width.
    nonisolated private static func kept(_ size: ViewDimensions, middle: CGFloat, room: CGFloat) -> CGFloat {
        let half = size.width / 2
        let wanted = min(max(middle, edge + half), room - edge - half)
        return size[HorizontalAlignment.center] - (wanted - middle)
    }

    /// From Settings' edge to the part's card.
    static let edge: CGFloat = 22
    /// Under the card: the pill a choice brings (`TourChoicePill`) and its gap.
    static let pillRoom: CGFloat = 84

    /// How far the larger part rises to leave room under it for the pill (a part at the page's
    /// foot, as Theme is, the page scrolled as far as it goes).
    private func up(_ anchor: CGRect) -> CGFloat {
        let bottom = anchor.midY + (anchor.height / 2 + SettingsForm.inset) * zoom(anchor) + Self.pillRoom
        return min(0, room.height - Self.edge - bottom)
    }

    @ViewBuilder private var part: some View {
        switch focus {
        case .appearance: AppearanceFocus()
        case .size: SizeFocus()
        case .animation: AnimationFocus()
        case .theme: ThemeFocus()
        case .addNowPlaying, .addTimer, .addRecording, .addSystem,
             .addBatteryChart, .addDailyUsage, .addAppUsage, .addBatteryLevel, .addBatteryHealth:
            if let kind = focus.widgetKind { AddWidgetFocus(focus: focus, kind: kind) }
        case .nowPlayingSeek: EmptyView()
        case .welcome, .basics, .widgets, .pickAll, .plate, .newPage, .resizeChart, .moveBattery, .usageEnergy, .batteryParts: EmptyView()
        case .openSize, .resizeIsland, .resizeWider, .applyAllPages, .resetSize, .openTopBar, .removeSiri, .shelfLast,
             .timeShown, .colourAll, .colourOne: EmptyView()
        case .customizeNowPlaying, .coverFit, .titleColour, .artistBold, .progressColour, .playPlace, .closeNowPlaying,
             .customizeTimer, .timerElements, .cancelSize, .closeTimer,
             .customizeRecording, .recordingColour, .recordingSymbol, .closeRecording: EmptyView()
        }
    }
}

/// A step's headline in What's New's look: its words, the highlight in What's New's colours, and
/// its line under them.
struct TourHeadline: View {
    let focus: TourFocus
    var size: CGFloat = 40

    /// What's New's title colours.
    static let gradient = LinearGradient(colors: [.cyan, .blue, .purple], startPoint: .leading, endPoint: .trailing)

    var body: some View {
        let headline = focus.headline
        VStack(spacing: size * 0.3) {
            Text("\(headline.lead) \(Text(headline.highlight).foregroundStyle(Self.gradient))")
                .font(.system(size: size, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
            if let line = headline.line {
                Text(line)
                    .font(.system(size: size * 0.38, weight: .medium))
                    .foregroundStyle(.white.opacity(0.75))
            }
        }
        .multilineTextAlignment(.center)
        .shadow(color: .black.opacity(0.6), radius: 14)
        .fixedSize()
        .environment(\.colorScheme, .dark)
    }
}

/// General ▸ Appearance as the page has it — the styles' pictures on their card — live: a click on
/// one picks it.
private struct AppearanceFocus: View {
    @Environment(AppModel.self) private var model
    @AppStorage(DesktopBackdropStyle.key) private var wallpaper: DesktopBackdropStyle = DesktopBackdropStyle.defaultStyle

    var body: some View {
        let preferences = model.preferences
        // A pick, the one already picked too, goes on to the tour's next part.
        let style = Binding(get: { preferences.glassStyle }, set: { style in
            // One pick: once the tour has gone on, the part takes no other.
            guard model.tour.focus == .appearance, !model.tour.hasChosen else { return }
            preferences.glassStyle = style
            model.tourChoiceMade(on: .appearance, picked: style.title)
        })
        SurfacePicker(selection: style, scale: preferences.scale, desktop: wallpaper)
            .tourCard()
    }
}

/// General ▸ Size when open as the page has it, live: a click on a size picks it, every page's.
private struct SizeFocus: View {
    @Environment(AppModel.self) private var model
    @AppStorage(DesktopBackdropStyle.key) private var wallpaper: DesktopBackdropStyle = DesktopBackdropStyle.defaultStyle

    var body: some View {
        let preferences = model.preferences
        // One pick, as on Appearance.
        let scale = Binding(get: { preferences.scale }, set: { scale in
            guard model.tour.focus == .size, !model.tour.hasChosen else { return }
            model.setScaleEverywhere(scale)
            model.tourChoiceMade(on: .size, picked: scale.title)
        })
        SizePicker(selection: scale, style: preferences.glassStyle, desktop: wallpaper)
            .tourCard()
    }
}

private extension View {
    /// On a card as the page has it, outlined in What's New's colours: the card reaches the row's
    /// inset out of the part, as on the page.
    func tourCard() -> some View {
        padding(SettingsForm.inset)
            .background(SettingsPalette.card, in: .rect(cornerRadius: SettingsForm.cardRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: SettingsForm.cardRadius, style: .continuous)
                    .strokeBorder(TourHeadline.gradient, lineWidth: 2)
            }
            .padding(-SettingsForm.inset)
    }
}

/// Under the part once a choice is made: what was picked, and the step after it.
struct TourChoicePill: View {
    let choice: String
    let next: TourFocus?

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(.green)
                .symbolEffect(.bounce, value: choice)
            Text(choice).fontWeight(.bold)
            Circle().fill(.white.opacity(0.35)).frame(width: 4, height: 4)
            if let next {
                HStack(spacing: 6) {
                    Text("Next: \(next.title)")
                    Image(systemName: "arrow.right")
                }
                .foregroundStyle(TourHeadline.gradient)
                .fontWeight(.semibold)
            } else {
                Text("Done").fontWeight(.semibold).foregroundStyle(.white.opacity(0.8))
            }
        }
        .font(.system(size: 17))
        .foregroundStyle(.white)
        .padding(.horizontal, 20)
        .padding(.vertical, 11)
        .background(Color(white: 0.12), in: .capsule)
        .overlay { Capsule().strokeBorder(TourHeadline.gradient, lineWidth: 1.5) }
        .shadow(color: .black.opacity(0.5), radius: 16, y: 6)
        .fixedSize()
    }
}

/// How fast the island opens, as speeds to pick from (the page's slider has no choices to click):
/// each the island growing out of the notch at it, as photographed in the style and size in use.
private struct AnimationFocus: View {
    @Environment(AppModel.self) private var model

    static let speeds: [(title: String, duration: Double)] = [
        (String(localized: "Relaxed"), 0.7), (String(localized: "Standard"), Motion.defaultDuration),
        (String(localized: "Quick"), 0.3), (String(localized: "Snappy"), 0.2),
    ]

    var body: some View {
        let preferences = model.preferences
        // The speed in use is the one nearest it.
        let shown = preferences.animationDuration
        let nearest = Self.speeds.min { abs($0.duration - shown) < abs($1.duration - shown) }?.duration ?? shown
        let speed = Binding(get: { nearest }, set: { duration in
            guard model.tour.focus == .animation, !model.tour.hasChosen else { return }
            preferences.animationDuration = duration
            model.tourChoiceMade(on: .animation, picked: Self.title(duration))
        })
        PictureChoice(options: Self.speeds.map(\.duration), selection: speed, title: { "\(Self.title($0)) · \(Self.seconds($0))" },
                      filling: IslandPhoto.size) { duration in
            GrowthPicture(duration: duration)
        }
        .tourCard()
    }

    static func title(_ duration: Double) -> String { speeds.first { $0.duration == duration }?.title ?? seconds(duration) }
    static func seconds(_ duration: Double) -> String { duration.formatted(.number.precision(.fractionLength(1))) + " s" }
}

/// The island's colour as swatches to pick from: the user's own mix first, where there is one, so
/// it can be kept; then the paints.
private struct ThemeFocus: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let preferences = model.preferences
        let current = preferences.theme
        let paints = IslandTheme.Preset.allCases.filter { $0 != .custom }.map { IslandTheme(preset: $0) }
        let options = (current.preset == .custom ? [current] : []) + paints
        HStack(spacing: 0) {
            ForEach(options.indices, id: \.self) { index in
                let theme = options[index]
                let isPicked = theme == preferences.theme
                Button {
                    guard model.tour.focus == .theme, !model.tour.hasChosen else { return }
                    withAnimation(.spring(duration: 0.3, bounce: 0.2)) { preferences.theme = theme }
                    model.tourChoiceMade(on: .theme, picked: Self.title(theme))
                } label: {
                    VStack(spacing: 8) {
                        Circle()
                            .fill(theme.color)
                            .overlay { Circle().strokeBorder(.white.opacity(0.25), lineWidth: 1) }
                            .frame(width: 34, height: 34)
                            .shadow(color: theme.color.opacity(isPicked ? 0.8 : 0), radius: 8)
                            .padding(4)
                            .overlay { Circle().strokeBorder(isPicked ? Color.white : .clear, lineWidth: 2.5) }
                        Text(Self.title(theme))
                            .font(.system(size: 11, weight: isPicked ? .semibold : .regular))
                            .foregroundStyle(isPicked ? .primary : SettingsPalette.secondary)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.vertical, 6)
        .tourCard()
    }

    static func title(_ theme: IslandTheme) -> String {
        theme.preset == .custom ? String(localized: "Your Mix") : theme.preset.title
    }
}

/// The way to another page: all but its row in the sidebar dimmed, a ring round the row softly
/// beating and, beside it, what to click; the row takes the click (`TourHostView.passes`), a click
/// anywhere else nudges the ring.
private struct TourPaneLayer: View {
    /// The row, in this layer's points.
    let row: CGRect
    let title: String

    @State private var lifted = false
    @State private var beat = false
    @State private var nudges = 0

    var body: some View {
        let ring = row.insetBy(dx: -4, dy: -4)
        let shape = RoundedRectangle(cornerRadius: 13, style: .continuous)
        ZStack(alignment: .topLeading) {
            // Dimmed, but for the row.
            Color.black.opacity(lifted ? 0.5 : 0)
                .mask {
                    Rectangle()
                        .overlay(alignment: .topLeading) {
                            shape.frame(width: ring.width, height: ring.height)
                                .offset(x: ring.minX, y: ring.minY)
                                .blendMode(.destinationOut)
                        }
                        .compositingGroup()
                }
                .contentShape(.rect)
                .onTapGesture { nudges += 1 }
            shape
                .strokeBorder(TourHeadline.gradient, lineWidth: 2.5)
                .shadow(color: .purple.opacity(beat ? 0.9 : 0.5), radius: beat ? 16 : 9)
                .frame(width: ring.width, height: ring.height)
                .scaleEffect(lifted ? 1 : 1.15)
                .tourNudge(nudges)
                .opacity(lifted ? 1 : 0)
                .offset(x: ring.minX, y: ring.minY)
                .allowsHitTesting(false)
            // Beside the row: what to do.
            HStack(spacing: 7) {
                Image(systemName: "hand.point.left.fill")
                Text("Click \(title)")
            }
            .font(.system(size: 15, weight: .bold))
            .foregroundStyle(.white)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(TourHeadline.gradient, in: .capsule)
            .shadow(color: .black.opacity(0.4), radius: 10, y: 4)
            .fixedSize()
            .offset(x: ring.maxX + (lifted ? 16 : 4) + (beat ? 0 : 5), y: ring.midY - 17)
            .opacity(lifted ? 1 : 0)
            .allowsHitTesting(false)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .environment(\.colorScheme, .dark)
        .onAppear {
            withAnimation(.spring(duration: 0.5, bounce: 0.25)) { lifted = true }
            withAnimation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true).delay(0.5)) { beat = true }
        }
    }
}

/// An Add step's widget card as the gallery has it, live: its Add puts the widget on Home where
/// the tour's island has it (`AppModel.tourPlace`).
private struct AddWidgetFocus: View {
    let focus: TourFocus
    let kind: IslandWidgetKind

    @Environment(AppModel.self) private var model

    var body: some View {
        GalleryCard(kind: kind, grid: model.tourStore(for: focus).board.grid, isAdded: model.tour.hasChosen, showsSizes: false,
                    add: { _ in model.tourPlace(kind, on: focus) }, open: {})
            .overlay {
                RoundedRectangle(cornerRadius: GalleryCard.radius, style: .continuous)
                    .strokeBorder(TourHeadline.gradient, lineWidth: 2)
            }
    }
}


/// The focus layer's hosting view: it lets clicks through where a hands-on step's part is.
final class TourHostView: NSHostingView<AnyView> {
    /// In this view's points; nil: it takes every click.
    var passes: CGRect? {
        get { through.first }
        set { through = newValue.map { [$0] } ?? [] }
    }
    /// Every place it lets clicks through (a step with a second part: `TourHoleLayer.extra`).
    var through: [CGRect] = []

    override func hitTest(_ point: NSPoint) -> NSView? {
        if let superview, through.contains(where: { $0.contains(convert(point, from: superview)) }) { return nil }
        return super.hitTest(point)
    }
}

/// A hands-on step over Settings: everything dimmed but its part, a ring round the part, its
/// headline centred in Settings' pages — over the part or under it, inside it (the stage in Size
/// mode, tall, the island at its top), or in the stage's free room for Size's buttons under it —
/// and once it is done the pill.
private struct TourHoleLayer: View {
    /// Something to drag shown going where it goes (Shelf to the end of the pages).
    struct Cue: Equatable {
        let from: CGRect
        let to: CGRect
        let symbol: String
    }

    let focus: TourFocus
    /// The part, in this layer's points; nil: not there yet (the picked widgets' settings).
    let hole: CGRect?
    /// A second part, left clear and ringed too (Button Colour's box, for the button picked above it).
    var extra: CGRect?
    /// Parts left clear but not ringed: where what the step changes is seen (the bars' colours).
    var clear: [CGRect] = []
    /// Settings' pages beside the sidebar, and the stage.
    let content: CGRect
    let stage: CGRect?
    var cue: Cue?
    /// A click beside the part of a headline that goes on by itself: on at once.
    let next: () -> Void

    @Environment(AppModel.self) private var model
    @State private var lifted = false
    @State private var nudges = 0

    private enum Place { case above, below, inside, onStage, band }

    /// Where its headline goes: in the clear room by its part, the same for steps alike.
    private func place(_ hole: CGRect) -> Place {
        if focus.isInCustomize { return .band }
        switch focus {
        case .resizeIsland, .resizeWider: return .inside
        case .applyAllPages, .resetSize, .colourAll, .colourOne: return stage == nil ? .above : .onStage
        case .pickAll, .plate, .resizeChart, .moveBattery, .timeShown: return .below
        default: return hole.minY - content.minY > Self.headlineRoom ? .above : .below
        }
    }

    /// What a headline with its line takes over its part, with the gap.
    static let headlineRoom: CGFloat = 150
    static let gap: CGFloat = 26

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
        ZStack(alignment: .topLeading) {
            Color.black.opacity(lifted ? 0.55 : 0)
                .contentShape(.rect)
                .onTapGesture { if focus.hold != nil { next() } else { nudges += 1 } }
                // One path with the parts cut out of it: as a shape each in an overlay, with more
                // than one part a hole was drawn lower down, a band of the list left clear.
                .mask {
                    Path { path in
                        path.addRect(CGRect(x: -10_000, y: -10_000, width: 40_000, height: 40_000))
                        for part in [hole, extra].compactMap({ $0 }) + clear {
                            path.addRoundedRect(in: part, cornerSize: CGSize(width: 18, height: 18), style: .continuous)
                        }
                    }
                    .fill(style: FillStyle(eoFill: true))
                }
            if let hole {
                ForEach(Array([hole, extra].compactMap { $0 }.enumerated()), id: \.offset) { _, part in
                    shape
                        .strokeBorder(TourHeadline.gradient, lineWidth: 2.5)
                        .shadow(color: .purple.opacity(0.7), radius: 12)
                        .frame(width: part.width, height: part.height)
                        .tourNudge(nudges, by: 1.02)
                        .offset(x: part.minX, y: part.minY)
                        // Done: nothing more to click there (and what moves into its place is not the step's).
                        .opacity(model.tour.hasChosen ? 0 : 1)
                        .allowsHitTesting(false)
                }
                if let cue, !model.tour.hasChosen {
                    TourDragCue(cue: cue)
                        .allowsHitTesting(false)
                }
                let place = place(hole)
                // The band under Customize's editor, empty for its headline: what it holds is not the step's.
                if place == .band, focus.lookPart?.row != .symbolSize {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(.black)
                        .frame(width: content.width, height: content.height)
                        .offset(x: content.minX, y: content.minY)
                        .allowsHitTesting(false)
                }
                words
                    .frame(width: content.width)
                    .offset(x: content.minX)
                    .alignmentGuide(.top) { size in
                        switch place {
                        case .inside: -(hole.minY + hole.height * 0.5)
                        case .band: focus.lookPart?.row == .symbolSize ? -(content.minY + 10) : -content.midY + size.height / 2
                        // Under the island: in Size mode the stage is tall, in Top Bar mode short.
                        case .onStage: -((stage?.minY ?? 0) + (stage?.height ?? 0) * (focus.pane == .widgets && stage.map { $0.height < 300 } == true
                                                                                     ? 0.76 : 0.62)) + size.height / 2
                        case .above: size.height - hole.minY + Self.gap
                        case .below: -(hole.maxY + Self.gap)
                        }
                    }
            } else {
                TourHeadline(focus: focus, size: 34)
                    .frame(width: content.width, height: content.height)
                    .offset(x: content.minX, y: content.minY)
                    .allowsHitTesting(false)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .animation(.spring(duration: 0.45, bounce: 0.3), value: model.tour.choice)
        .animation(.spring(duration: 0.4), value: hole)
        .environment(\.colorScheme, .dark)
        .onAppear { withAnimation(.easeOut(duration: 0.45)) { lifted = true } }
    }

    /// The headline, its second way on (Skip This Step) and, once a choice is made, the pill.
    private var words: some View {
        VStack(spacing: 14) {
            TourHeadline(focus: focus, size: 34)
                .allowsHitTesting(false)
            if let skip = focus.skipTitle, !model.tour.hasChosen {
                Button { model.tourSkip() } label: {
                    HStack(spacing: 6) {
                        Text(skip)
                        Image(systemName: "arrow.right")
                    }
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .contentShape(.capsule)
                }
                .buttonStyle(.plain)
                .glassEffect(.regular.interactive(), in: .capsule)
                .transition(.scale(scale: 0.85).combined(with: .opacity))
            }
            if let choice = model.tour.choice {
                TourChoicePill(choice: choice, next: focus.next)
                    .transition(.scale(scale: 0.85).combined(with: .opacity))
                    .allowsHitTesting(false)
            }
        }
        // Readable over what is under it (Size's sliders, the bars' cards): a soft dark glow.
        .background {
            RoundedRectangle(cornerRadius: 40, style: .continuous)
                .fill(.black.opacity(lifted ? 0.5 : 0))
                .padding(-18)
                .blur(radius: 22)
                .allowsHitTesting(false)
        }
    }
}

/// Where a step in Customize wants a part moved and sized: outlined in the editor, softly beating.
struct TourPartOutline: View {
    let size: CGSize

    @State private var beat = false

    var body: some View {
        RoundedRectangle(cornerRadius: min(8, min(size.width, size.height) / 2), style: .continuous)
            .fill(Color.purple.opacity(beat ? 0.2 : 0.08))
            .overlay {
                RoundedRectangle(cornerRadius: min(8, min(size.width, size.height) / 2), style: .continuous)
                    .strokeBorder(TourHeadline.gradient, style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
            }
            .frame(width: size.width, height: size.height)
            .onAppear { withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) { beat = true } }
    }
}

/// Where something is dragged to, shown: its symbol in a dashed circle fading in where it is,
/// gliding to where it goes and resting there, again and again.
private struct TourDragCue: View {
    let cue: TourHoleLayer.Cue

    var body: some View {
        Image(systemName: cue.symbol)
            .font(.system(size: cue.from.height * 0.42, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: cue.from.width, height: cue.from.height)
            .background(Color.purple.opacity(0.45), in: .circle)
            .overlay { Circle().strokeBorder(TourHeadline.gradient, style: StrokeStyle(lineWidth: 2, dash: [4, 3])) }
            .shadow(color: .purple.opacity(0.8), radius: 8)
            .tourTravel(from: cue.from.origin, to: cue.to.origin)
    }
}

/// An elements step over the blurred page: each of its tiles, live, ringed where it is in the
/// widget's settings — neither larger nor lifted — the headline over them in the middle of
/// Settings, the pill under them once each is switched.
private struct TourRingLayer: View {
    struct Ring {
        let element: TourFocus.Element
        /// In this layer's points.
        let rect: CGRect
    }

    let focus: TourFocus
    let rings: [Ring]
    let room: CGSize
    /// Settings' pages beside the sidebar: the headline is centred in them.
    let content: CGRect

    @Environment(AppModel.self) private var model
    @State private var lifted = false
    @State private var nudges = 0

    /// Room over the parts for the headline: with less (a title at the stage's top), it goes under them.
    static let headlineRoom: CGFloat = 170

    var body: some View {
        let rects = rings.map(\.rect)
        let top = rects.map(\.minY).min() ?? room.height / 2
        let bottom = rects.map(\.maxY).max() ?? room.height / 2
        let above = top > Self.headlineRoom
        ZStack(alignment: .topLeading) {
            Color.black.opacity(lifted ? 0.28 : 0)
                .contentShape(.rect)
                .onTapGesture { nudges += 1 }
            ForEach(rings.indices, id: \.self) { index in
                tile(rings[index])
            }
            VStack(spacing: 18) {
                if !above { headline }
                if let choice = model.tour.choice {
                    TourChoicePill(choice: choice, next: focus.next)
                        .transition(.scale(scale: 0.85).combined(with: .opacity))
                }
            }
            .frame(width: content.width)
            .offset(x: content.minX)
            .alignmentGuide(.top) { _ in -(bottom + (above ? 22 : 30)) }
            .allowsHitTesting(false)
            if above {
                headline
                    .frame(width: content.width)
                    .offset(x: content.minX)
                    .alignmentGuide(.top) { $0[.bottom] - top + 30 }
                    .allowsHitTesting(false)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .animation(.spring(duration: 0.45, bounce: 0.3), value: model.tour.choice)
        .environment(\.colorScheme, .dark)
        .onAppear { withAnimation(.spring(duration: 0.6, bounce: 0.18)) { lifted = true } }
    }

    private var headline: some View {
        TourHeadline(focus: focus, size: 40)
            .opacity(lifted ? 1 : 0)
            .offset(y: lifted ? 0 : 10)
    }

    @ViewBuilder private func tile(_ ring: Ring) -> some View {
        let widget = model.tourStore(for: focus).board.first(of: ring.element.kind)
        let isOn = widget?.shows(ring.element.id) ?? false
        // Each tile says what to do with it, every step alike: red "Turn Off", green "Turn On",
        // then green "✓ Off" / "✓ On" once it is as the step wants it.
        let isDone = isOn == ring.element.on
        let tint: Color = isDone || ring.element.on ? .green : .red
        let wanted = ring.element.on ? String(localized: "On") : String(localized: "Off")
        if let spec = ring.element.kind.spec.element(ring.element.id) {
            ElementTile(element: spec, isOn: isOn) { on in
                model.tourSetElement(ring.element, on)
            }
            .overlay {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(tint, lineWidth: 2.5)
                    .shadow(color: tint.opacity(0.7), radius: 10)
                    .padding(-5)
                    .allowsHitTesting(false)
            }
            .overlay(alignment: .top) {
                Label(isDone ? wanted : ring.element.on ? String(localized: "Turn On") : String(localized: "Turn Off"),
                      systemImage: isDone ? "checkmark" : "power")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(tint.gradient, in: .capsule)
                    .shadow(color: .black.opacity(0.4), radius: 4, y: 2)
                    .fixedSize()
                    .offset(y: -16)
                    .contentTransition(.opacity)
                    .allowsHitTesting(false)
            }
            .animation(.spring(duration: 0.35), value: isDone)
            .frame(width: ring.rect.width, height: ring.rect.height)
            .tourNudge(nudges)
            .offset(x: ring.rect.minX, y: ring.rect.minY)
            .opacity(lifted ? 1 : 0)
        }
    }
}

/// On the stage, where a stage step wants its widget (`TourBlueprint.goal`): the place outlined in
/// the headline's colours, softly beating, its size on it — what to make the chart, where to put
/// Battery. For a move, the outline starts on the widget and glides to the place, again and again.
struct TourGoalOutline: View {
    let frame: CGRect
    let rect: GridRect
    /// Where the widget to move is now.
    var from: CGRect?

    @State private var beat = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: min(WidgetMetrics.cornerRadius, frame.height / 2), style: .continuous)
        let outline = shape
            .fill(Color.purple.opacity(beat ? 0.16 : 0.07))
            .overlay {
                shape.strokeBorder(TourHeadline.gradient, style: StrokeStyle(lineWidth: 2.5, dash: [7, 5]))
                    .shadow(color: .purple.opacity(beat ? 0.8 : 0.35), radius: 10)
            }
            // In the corner a resize drags (the widget covers the rest), in the middle of a place.
            .overlay(alignment: rect.width * rect.height > 2 ? .bottomTrailing : .center) {
                Text("\(rect.width) × \(rect.height)")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(TourHeadline.gradient, in: .capsule)
                    .padding(rect.width * rect.height > 2 ? 8 : 0)
            }
            .frame(width: frame.width, height: frame.height)
            .allowsHitTesting(false)
            .onAppear { withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) { beat = true } }
        if let from {
            outline.tourTravel(from: from.origin, to: frame.origin)
        } else {
            outline.offset(x: frame.minX, y: frame.minY)
        }
    }
}

/// How a `tourTravel` stands at a moment of its round.
private struct TourTravelStep {
    var opacity: Double = 0
    var progress: CGFloat = 0
    var scale: CGFloat = 1
}

extension View {
    /// Shown going from `from` to `to` (top-left corners, in its container's points): fading in
    /// where it starts, lifted a little, gliding over, settling and resting there, then again.
    func tourTravel(from: CGPoint, to: CGPoint) -> some View {
        keyframeAnimator(initialValue: TourTravelStep(), repeating: true) { content, step in
            content
                .scaleEffect(step.scale)
                .opacity(step.opacity)
                .offset(x: from.x + (to.x - from.x) * step.progress, y: from.y + (to.y - from.y) * step.progress)
        } keyframes: { _ in
            KeyframeTrack(\.opacity) {
                LinearKeyframe(0, duration: 0.01)
                LinearKeyframe(1, duration: 0.3)
                LinearKeyframe(1, duration: 1.75)
                LinearKeyframe(0, duration: 0.35)
                LinearKeyframe(0, duration: 0.3)
            }
            KeyframeTrack(\.progress) {
                LinearKeyframe(0, duration: 0.55)
                SpringKeyframe(1, duration: 0.85, spring: .smooth)
                LinearKeyframe(1, duration: 1.31)
            }
            KeyframeTrack(\.scale) {
                LinearKeyframe(1, duration: 0.3)
                SpringKeyframe(1.1, duration: 0.25, spring: .snappy)
                LinearKeyframe(1.1, duration: 0.85)
                SpringKeyframe(1, duration: 0.3, spring: .bouncy)
                LinearKeyframe(1, duration: 1.01)
            }
        }
    }
}

/// End Tour, in Settings' corner while the tour shows there: the one way to leave it before its
/// end (a click beside a step's part ended it, mid-step, when it was a stray one).
struct TourEndButton: View {
    let end: () -> Void

    var body: some View {
        Button(action: end) {
            Label("End Tour", systemImage: "xmark")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white.opacity(0.9))
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: .capsule)
        .fixedSize()
        .environment(\.colorScheme, .dark)
    }
}

private extension View {
    /// A click beside a step's part: the part swells a little and settles, to show where the step
    /// is (each new count of `nudges` once).
    func tourNudge(_ nudges: Int, by scale: CGFloat = 1.05) -> some View {
        keyframeAnimator(initialValue: CGFloat(1), trigger: nudges) { content, value in
            content.scaleEffect(value)
        } keyframes: { _ in
            KeyframeTrack {
                SpringKeyframe(scale, duration: 0.14, spring: .snappy)
                SpringKeyframe(1, duration: 0.45, spring: .bouncy)
            }
        }
    }
}

/// In Size mode, the island as the tour's sizing step wants it — a row taller, or wider — outlined
/// in the headline's colours, what it gains softly beating, its cells on it: where a handle goes.
struct TourIslandOutline: View {
    let size: CGSize
    /// The island as it is now, centred under the same top: only the rest is filled (the row it
    /// gains, or the columns at its sides).
    let covered: CGSize
    let label: String

    @State private var beat = false

    var body: some View {
        let shape = UnevenRoundedRectangle(bottomLeadingRadius: 24, bottomTrailingRadius: 24, style: .continuous)
        shape
            .fill(Color.purple.opacity(beat ? 0.2 : 0.07))
            .mask {
                Rectangle()
                    .overlay(alignment: .top) {
                        Rectangle().frame(width: covered.width, height: covered.height).blendMode(.destinationOut)
                    }
                    .compositingGroup()
            }
            .overlay {
                shape.strokeBorder(TourHeadline.gradient, style: StrokeStyle(lineWidth: 2.5, dash: [7, 5]))
                    .shadow(color: .purple.opacity(beat ? 0.8 : 0.35), radius: 10)
            }
            .overlay(alignment: .bottomTrailing) {
                Text(label)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(TourHeadline.gradient, in: .capsule)
                    .padding(10)
            }
            .frame(width: size.width, height: size.height)
            .allowsHitTesting(false)
            .onAppear { withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) { beat = true } }
    }
}

/// The tour's light blur over Settings round a hands-on part: the system's within-window blur
/// with its radius turned down (its backdrop's own Gaussian, the one filter kept, at the screen's
/// pixels) and its fill and tints taken off; masked off the part (`maskImage`). It takes no clicks.
final class TourSoftBlurView: NSVisualEffectView {
    var radius: CGFloat = 3 { didSet { tune() } }

    override init(frame: NSRect) {
        super.init(frame: frame)
        blendingMode = .withinWindow
        material = .hudWindow
        state = .active
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    // The view sets its layers up again as it lays out and as the appearance changes.
    override func layout() {
        super.layout()
        tune()
    }

    override func updateLayer() {
        super.updateLayer()
        tune()
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        tune()
    }

    private func tune() {
        guard let root = layer else { return }
        var layers = [root]
        while let layer = layers.popLast() {
            layers += layer.sublayers ?? []
            switch layer.name {
            case "backdrop":
                let blur = (layer.filters ?? []).filter { (($0 as AnyObject).value(forKey: "name") as? String) == "gaussianBlur" }
                guard let filter = blur.first as AnyObject? else { continue }
                if layer.filters?.count != 1 { layer.filters = blur }
                if (filter.value(forKey: "inputRadius") as? CGFloat) != radius {
                    layer.setValue(radius, forKeyPath: "filters.gaussianBlur.inputRadius")
                }
                // It samples what is under it at an eighth of its pixels: a light blur of that
                // was blocks.
                if (layer.value(forKey: "scale") as? CGFloat) != 1 { layer.setValue(1, forKey: "scale") }
            case "fill", "tone", "desktop tint":
                if !layer.isHidden { layer.isHidden = true }
            default:
                break
            }
        }
    }
}
