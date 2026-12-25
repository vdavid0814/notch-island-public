import SwiftUI

/// The island's observable UI state.
///
/// `presentation` changes only through `apply`, which brackets the change with
/// the window hooks: the stage must be grown *before* SwiftUI starts animating
/// towards a bigger island, or the first frames would be clipped.
@Observable final class IslandModel {
    private(set) var presentation: IslandPresentation = .idle {
        didSet {
            let isHidden = !presentation.showsPanel
            if panelHiding.isHidden != isHidden { panelHiding.isHidden = isHidden }
        }
    }
    /// What the kept panel's clocks and pictures wait on, in the same transaction as `presentation`.
    @ObservationIgnored let panelHiding = PanelHiding(true)
    var page: ExpandedPage = .home {
        // Set any other way than `show`, the switch is SwiftUI's to animate.
        didSet { if !isShowingPage { layerSwitchedPage = nil } }
    }
    var isPinned: Bool = false
    private(set) var isHovering: Bool = false
    /// A slider drag or menu inside the island is in progress: never auto-close.
    var isInteracting: Bool = false
    /// The pointer is on a volume or brightness card's slider (`LevelSlider`): the card stays while
    /// it is (`BannerHold`); elsewhere on the card it only goes a little later.
    var isOnLevelSlider: Bool = false
    /// A menu of the app's is open (`IslandController` follows `NSMenu`'s tracking): never auto-close.
    var isMenuOpen: Bool = false
    /// A file drag is currently over the island.
    var isDropTargeted: Bool = false
    /// While the render server moves the island's outline (`IslandOutlineMotion`), the surface is
    /// drawn still, as this hold says; nil when the surface simply is `presentation`'s.
    private(set) var surfaceHold: SurfaceHold?

    /// Moves the outline on the render server; nil leaves every move to SwiftUI's transaction.
    @ObservationIgnored weak var outlineMover: (any IslandOutlineMover)?

    /// Starts the panel's page switch on its items' own layers (`PanelPageMotion`); false, or nil
    /// here, leaves the switch to SwiftUI's animation.
    @ObservationIgnored var startsPageMotion: ((_ from: ExpandedPage, _ to: ExpandedPage) -> Bool)?
    /// The page whose switch the render server carries: SwiftUI animates nothing for it.
    @ObservationIgnored private(set) var layerSwitchedPage: ExpandedPage?
    @ObservationIgnored private var isShowingPage = false

    /// Starts the content's swap on its items' own layers (`ContentSwapMotion`) for a swap of this
    /// length; false, or nil here, leaves it to SwiftUI's animation.
    @ObservationIgnored var startsContentSwap: ((_ from: IslandPresentation, _ to: IslandPresentation, _ duration: TimeInterval) -> Bool)?
    /// While the render server fades a swap: the content that leaves, kept in place until it has
    /// (`IslandContentStack`). nil otherwise.
    private(set) var contentSwap: ContentSwap?
    @ObservationIgnored private var swapEnd = DelayedAction()
    @ObservationIgnored private var nextSwapID = 0

    /// Switches the open panel to `page`, the motion on the render server where it can be.
    func show(_ page: ExpandedPage) {
        guard page != self.page else { return }
        let onLayers = presentation.isExpanded && startsPageMotion?(self.page, page) == true
        isShowingPage = true
        self.page = page
        isShowingPage = false
        // A panel that is not shown has nothing to turn: the page is there as it opens. Animated, it
        // faded in over the opening while the page before it, still opaque, grew out of the notch.
        layerSwitchedPage = onLayers || !presentation.showsPanel ? page : nil
    }

    /// Called synchronously before `presentation` changes (the window controller grows the stage here).
    @ObservationIgnored var willTransition: ((_ from: IslandPresentation, _ to: IslandPresentation) -> Void)?
    /// Called right after `presentation` changed (the window controller arms the settle here).
    @ObservationIgnored var didTransition: ((_ from: IslandPresentation, _ to: IslandPresentation) -> Void)?

    /// Bumped a turn after each move on the render server; the island's root reads it, so a missed
    /// update of `presentation` is caught up then (see `apply`).
    private(set) var revision = 0
    /// While true, a transition's hooks are running; see `apply`.
    @ObservationIgnored private var isApplying = false
    /// The latest request made from inside a transition's hooks.
    @ObservationIgnored private var deferred: (presentation: IslandPresentation, animation: Animation?, spring: Spring?,
                                               surfaceFollows: Bool)?

    /// No-op if equal. A request made from inside a transition (a hook that ends up here again) is
    /// not nested into it: it runs on the next main-actor turn, latest request winning, so every
    /// transition's hooks stay strictly bracketed and a window re-stage never happens in the middle
    /// of another one, or inside the display pass a hook may have triggered.
    ///
    /// With a `spring` and an outline mover, the outline follows the spring on the render server and
    /// SwiftUI draws the surface once, still (`surfaceHold`), instead of every frame: the per-frame
    /// SwiftUI work was about half of an open's CPU (measured). Only the content's own short swap
    /// is animated here then (`Motion.contentSwap`).
    ///
    /// `surfaceFollows` (`Motion.surfaceFollowsOutline`): the surface rides `animation` instead,
    /// starting where a move on the render server has got to.
    func apply(_ next: IslandPresentation, animation: Animation?, spring: Spring? = nil, surfaceFollows: Bool = false) {
        guard !isApplying else {
            let isFirst = deferred == nil
            deferred = (next, animation, spring, surfaceFollows)
            Log.island.notice("deferred re-entrant transition to \(String(describing: next), privacy: .public)")
            if isFirst { Task { [weak self] in self?.applyDeferred() } }
            return
        }
        // A direct request is newer than anything deferred.
        deferred = nil
        guard next != presentation else { return }
        let from = presentation
        Log.island.info("transition \(String(describing: from), privacy: .public) → \(String(describing: next), privacy: .public)")
        isApplying = true
        defer { isApplying = false }
        willTransition?(from, next)
        if let spring, surfaceFollows {
            // A move on the render server stops where it is; the surface is drawn there, then
            // springs on from it with SwiftUI.
            if let live = outlineMover?.handOff(from: from, to: next, spring: spring) {
                withoutAnimation { surfaceHold = live }
            }
            if contentSwap != nil { withTransaction(Transaction(animation: nil)) { contentSwap = nil } }
            withAnimation(animation) {
                surfaceHold = nil
                presentation = next
            }
        } else if let spring, let hold = outlineMover?.move(from: from, to: next, spring: spring) {
            withoutAnimation { surfaceHold = hold }
            if let duration = Motion.contentSwapDuration(from: from, to: next), startsContentSwap?(from, next, duration) == true {
                // The render server fades the swap (`ContentSwapMotion`): the change itself at
                // once, what leaves kept until its fade is over.
                // No animation of the transaction's — but not `withoutAnimation`: what the views
                // animate on their own in this update (Liquid Glass's black coming in over a
                // close: `IslandSurface`) goes on.
                nextSwapID += 1
                let swap = ContentSwap(id: nextSwapID, leaving: from.showsPanel || from.isIdle ? nil : from)
                withTransaction(Transaction(animation: nil)) {
                    contentSwap = swap
                    presentation = next
                }
                swapEnd.schedule(after: duration + ContentSwap.margin) { [weak self] in
                    guard let self, self.contentSwap == swap else { return }
                    withTransaction(Transaction(animation: nil)) { self.contentSwap = nil }
                }
                Task { @MainActor [weak self] in
                    withTransaction(Transaction(animation: nil)) { self?.revision &+= 1 }
                }
                didTransition?(from, next)
                return
            }
            if contentSwap != nil { withTransaction(Transaction(animation: nil)) { contentSwap = nil } }
            withAnimation(Motion.contentSwap(from: from, to: next)) {
                presentation = next
            }
            // The new presentation once more, a turn later: SwiftUI now and then drew the island
            // between the hold and the presentation above (with the old content) and then missed
            // the presentation's change, and the old content stayed until the outline landed half a
            // second later (the panel's widgets on Settings' growing island; traced, v0.4.2 too).
            Task { @MainActor [weak self] in
                withAnimation(Motion.contentSwap(from: from, to: next)) { self?.revision &+= 1 }
            }
        } else {
            if contentSwap != nil { withTransaction(Transaction(animation: nil)) { contentSwap = nil } }
            withAnimation(animation) {
                presentation = next
            }
        }
        didTransition?(from, next)
    }

    private func applyDeferred() {
        guard let deferred else { return }
        apply(deferred.presentation, animation: deferred.animation, spring: deferred.spring,
              surfaceFollows: deferred.surfaceFollows)
    }

    /// The outline has landed: the surface is drawn as `presentation`'s again.
    func releaseSurface(_ hold: SurfaceHold) {
        guard surfaceHold == hold else { return }
        withoutAnimation { surfaceHold = nil }
    }

    /// Bumped when the panel is about to open (the pointer rests on the notch): the island builds
    /// the panel's page hidden ahead of the opening (`IslandController.schedulePrewarm`).
    private(set) var panelPrewarm = 0

    /// Asked for and not there yet. At rest without a kept page the island has no content stack to
    /// build it in: its root puts one in for this, as unseen as with a page kept (`restsKept`).
    private(set) var isPrewarmingPanel = false

    func prewarmPanel() {
        if !isPanelKept { isPrewarmingPanel = true }
        panelPrewarm &+= 1
    }

    /// The panel's page is alive, shown or kept hidden (`IslandContentStack.keptPage`): nothing to
    /// prewarm. Plain storage: nothing draws from it.
    @ObservationIgnored var isPanelKept = false {
        // From here on the kept page keeps the content stack.
        didSet { if isPanelKept, isPrewarmingPanel { isPrewarmingPanel = false } }
    }

    func setHovering(_ hovering: Bool) {
        guard hovering != isHovering else { return }
        isHovering = hovering
    }
}

/// A content swap the render server fades (`ContentSwapMotion`).
nonisolated struct ContentSwap: Equatable, Sendable {
    let id: Int
    /// What was shown before, kept in place until it has faded; nil when that was the panel (kept
    /// anyway, hidden) or nothing.
    let leaving: IslandPresentation?
    /// How long past the fade's end the content that left is taken away.
    static let margin: TimeInterval = 0.05
}

/// How the island's surface is drawn while its outline moves on the render server: still, at an
/// outline that covers the whole move (the larger end, with the open's overshoot), in the style of
/// the presentation it belongs to.
nonisolated struct SurfaceHold: Equatable, Sendable {
    let id: Int
    let outline: IslandOutline
    /// Whose surface this is (its glass style): the one arriving, or the one leaving on a close.
    let presentation: IslandPresentation
}

/// Moves the island's drawn outline from one presentation to another along a spring, off the main
/// thread's frames (`IslandOutlineMotion`).
@MainActor protocol IslandOutlineMover: AnyObject {
    /// Starts the move and says how to draw the surface meanwhile; nil when the move is left to
    /// SwiftUI. Releases the hold (`IslandModel.releaseSurface`) once the outline has landed.
    func move(from: IslandPresentation, to: IslandPresentation, spring: Spring) -> SurfaceHold?

    /// The outline moves with SwiftUI this time (`Motion.surfaceFollowsOutline`): a move under way
    /// on the render server stops, and the hold returned is its outline at this moment, for SwiftUI
    /// to start from (nil when none was under way). The move is remembered, so one that follows it
    /// on the render server starts where it is.
    func handOff(from: IslandPresentation, to: IslandPresentation, spring: Spring) -> SurfaceHold?
}
