import SwiftUI

/// The island: one Liquid Glass silhouette hanging from the top edge of the screen.
///
/// Rules this view exists to keep:
/// * **One glass shape.** Every state is the same `IslandShape` in one `GlassEffectContainer`, so a
///   change of state is a single morph of one surface, never a cross-fade between two.
/// * **Nothing outside the shape.** The window server routes clicks by pixel alpha, so any stray
///   pixel around the island would swallow menu-bar clicks. Content is clipped to the silhouette,
///   including content that is mid-transition.
/// * **No glass at idle.** Glass samples its backdrop continuously; at idle the notch only needs an
///   invisible hover target.
/// * **Everything grows out of the notch.** The glass is inserted at the notch's own size and
///   springs out to its presentation's size; on the way back to idle it shrinks into the notch the
///   same way before it is removed (`NotchEmergence`).
/// * **Sizes come from `IslandLayout`, animation from the transaction.** `IslandModel.apply` sets
///   `presentation` inside `withAnimation(Motion…)`; outline, radii and the content swap all ride
///   that one transaction. No second animation is attached to the size here.
/// * **Shapes move, frames do not.** The island is drawn on a canvas the size of its window, which
///   changes only when the window is re-staged (twice per transition). A morph animates the drawn
///   outline (`IslandSurface`), never a frame: a frame changing every frame re-laid the content out
///   and had the window server allocate new offscreen textures for the glass and the outline
///   mask at every size — ~100 MB per open, ~400 MB for Settings, freed a second later (measured).
struct IslandRootView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Lives as long as the island, so shelf thumbnails survive page switches.
    @State private var thumbnails = ThumbnailCache()
    /// Fade style only: the glass is switched off while the island is a black pill at the notch's
    /// height (it would be sampling a backdrop nobody can see); see `glassRetirement`.
    @State private var glass = GlassRetirement()

    /// An object, read only while the pill asks for it: as a value of this view, its every change had
    /// the whole island gone through once more, at each opening and after each close.
    @Observable final class GlassRetirement {
        /// nil for an island that has just emerged.
        var isRetired: Bool?
    }

    init() {}

    var body: some View {
        ZStack(alignment: .top) {
            island
        }
        .environment(\.islandGlassStyle, model.effectiveGlassStyle)
        .environment(\.islandBlurColor, model.preferences.islandBlurColor?.color)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .ignoresSafeArea()
    }

    @ViewBuilder private var island: some View {
        let presentation = model.island.presentation
        // Read so that `IslandModel.apply`'s catch-up reaches this view.
        let _ = model.island.revision
        // While the render server moves the outline, the surface is drawn still as the hold says,
        // and stays until the outline has landed, also in the notch (`IslandOutlineMotion`).
        let hold = model.island.surfaceHold
        let layout = model.layout
        // At rest with the panel's last page still kept (`IslandContentStack.keptPage`): the
        // content stack stays, unseen, under the rest's own hit target. Taken away at rest, it took
        // the kept page with it: every opening from an empty notch built the whole panel again,
        // the system's page picker too (open 47–53 mJ, eight hover openings in eight seconds
        // 440–480 mJ, where a kept panel measured 31–40 and ~280: October 14).
        // The same while the page is only on its way (`IslandModel.isPrewarmingPanel`): without the
        // stack in place an opening from an empty notch had nowhere to build its page ahead.
        let restsKept = presentation.isIdle && hold == nil
            && (model.island.isPanelKept || model.island.isPrewarmingPanel)
        if presentation.isIdle && hold == nil && !restsKept {
            restTarget(layout)
        } else {
            let surfaceOf = hold?.presentation ?? presentation
            let outline = hold?.outline ?? layout.outline(for: presentation)
            // Settings is a large page: it grows in without the blur (an offscreen pass over the
            // whole page each frame) and on plain black. Live glass the size of the screen under it
            // cost ~40 MB while open and ~300 MB more at its peak (measured) for a surface its own
            // window colour hides; its faint see-through look comes from the system's window
            // vibrancy instead (`SettingsBackdrop`), which the window server draws.
            // Over macOS's own cards (volume, AirPods, noise control) the fade's glass as well: their
            // lines lie on macOS's own, so nothing doubles where it clears (asked for).
            // Volume, brightness and AirPods on Clear: Fade's look (`IslandGlassStyle.onLevelCards`).
            let glassStyle = IslandGlassStyle.drawn(for: surfaceOf, in: model.effectiveGlassStyle)
            let wantsGlass = !glassStyle.blacksNotchPill(isDark: SystemAppearance.shared.glassIsDark)
                || outline.size.height > layout.notch.height + 0.5
            // On battery the content swaps with a plain cross-fade: the blur-replace costs about a
            // seventh of an open's main-thread time (measured). Siri cross-fades always (asked for,
            // Oct 10 2026): blurred on the CPU at every frame across several performance cores, its
            // field, list and gallery leaving cost ~30 % of a gallery's opening and closing (816 →
            // 575 mJ on the charger, measured); the small pills and banners keep the blur.
            let lightContentSwap = model.activity.prefersReducedWork || model.power.isOnBattery
                || presentation.isAssistant
            IslandContentStack(
                presentation: presentation,
                layout: layout,
                crossFades: reduceMotion || lightContentSwap || presentation.isSettings,
                thumbnails: thumbnails
            )
            .transition(IslandSurfaceTransition(surface: IslandSurface(
                size: outline.size,
                // Siri's surface settles at many sizes as it grows (field, rows, list, gallery):
                // there the picture would be drawn again for each, on the CPU (+0.2 s per gallery
                // opening, measured), so it keeps the layers.
                settledSize: surfaceOf.isAssistant ? .zero : outline.size,
                bottomRadius: outline.bottomRadius,
                shoulderRadius: outline.shoulderRadius,
                shoulderDrop: outline.shoulderDrop,
                // Behind every presentation on Clear glass (asked for, October 14).
                wearsNotchBand: !surfaceOf.isSettings,
                notch: IslandOutline(size: layout.notch, bottomRadius: layout.bottomRadius(for: .idle),
                                     shoulderRadius: layout.shoulderRadius(for: .idle)),
                glassStyle: glassStyle,
                blurAmount: model.preferences.islandBlur,
                showsGlass: wantsGlass || (!restsKept && glass.isRetired == false),
                solidDepth: IslandLayout.overdraw + layout.notch.height,
                fadeStretch: IslandLayout.liesOnSystemCard(surfaceOf) ? IslandFade.coveringStretch : 1,
                // Under Reduce Motion the island cross-fades as SwiftUI animates it; otherwise it
                // grows out of the notch on the render server. Between two open presentations the
                // surface follows its outline here (`Motion.surfaceFollowsOutline`).
                isStill: !reduceMotion,
                // Held while the render server moves the outline: drawn once, still, at its size.
                isHeld: hold != nil,
                isHiddenAtRest: restsKept
            )))
            // Kept at rest, nothing of it is drawn: the rest looks as it does without it.
            .opacity(restsKept ? 0 : 1)
            .animation(nil, value: restsKept)
            .overlay(alignment: .top) {
                if restsKept { restTarget(layout) }
            }
            .task(id: wantsGlass) { await glassRetirement(wantsGlass: wantsGlass) }
        }
    }

    /// The notch at rest: alpha > 0 so the window server delivers hover to it; see `hitTargetOpacity`.
    /// (On a screen without a notch the faint line over it is the window's own, outside the outline's
    /// mask: `IslandStageView.showRestLine`.)
    private func restTarget(_ layout: IslandLayout) -> some View {
        IslandShape(
            bottomRadius: layout.bottomRadius(for: .idle),
            shoulderRadius: layout.shoulderRadius(for: .idle)
        )
        .fill(Color.primary.opacity(Metrics.hitTargetOpacity))
        .frame(width: layout.notch.width, height: layout.notch.height)
        .accessibilityHidden(true)
        .onAppear { glass.isRetired = nil }
    }

    /// Glass comes back at once when the island grows past the notch (under the black band, so the
    /// switch is invisible). It goes only once a shrink into the pill has settled, never while a
    /// larger island is still animating down over it.
    private func glassRetirement(wantsGlass: Bool) async {
        if wantsGlass {
            glass.isRetired = false
            return
        }
        if glass.isRetired != nil {
            try? await Task.sleep(for: .seconds(Motion.settleDuration(for: Motion.durationRange.upperBound)))
            guard !Task.isCancelled else { return }
        }
        glass.isRetired = true
    }
}

/// What the island shows, at the presentation's own size, top-centred on the island's canvas (its
/// window). Nothing here changes while the island moves: the outline, glass and shade around it are
/// `IslandSurface`'s, so a morph never re-evaluates or re-lays out the content.
private struct IslandContentStack: View {
    let presentation: IslandPresentation
    let layout: IslandLayout
    /// Cross-fade the content instead of the blur-replace.
    let crossFades: Bool
    let thumbnails: ThumbnailCache

    @Environment(AppModel.self) private var model

    /// The panel's last page, kept alive (hidden) while the island shows something else: opening
    /// the panel again only shows it, instead of building every view of the page (~25–40 ms in
    /// one burst, the largest part of an open's energy, measured).
    @State private var keptPage: ExpandedPage?
    /// How long a closed panel is kept for the next open. Ten minutes: an opening 35 s after the
    /// last close cost 50 mJ with the page let go after 10 s, 16 mJ with it kept; kept, a volume
    /// banner costs ~4 mJ more (its update goes over the hidden page too) and the rest nothing
    /// (measured, October 14) — one opening pays for seven banners.
    static let keepDuration: Duration = .seconds(600)

    private struct Kept: Equatable { var page: ExpandedPage?, isClosed: Bool }

    var body: some View {
        // The recording card is no page of the panel: it swaps in as the pill and the banners do.
        let shownPage: ExpandedPage? = if case .expanded(let page) = presentation, !page.isNoticeCard { page } else { nil }
        // On a canvas-sized base, as an overlay: the kept panel is larger than a small island's
        // window, and as the stack's own size it grew the root past the window, which then sat
        // the pill 67 pt above the screen for as long as the panel was kept (seen, measured).
        Color.clear.overlay(alignment: .top) { ZStack(alignment: .top) {
            if let page = shownPage ?? keptPage {
                let isShown = shownPage != nil
                // Hidden, it is only transparent: views at opacity 0 take no clicks or hover, and it
                // lies under whatever the island shows instead. (Moved out of the way, the timer's
                // lazy ruler was rebuilt at every open; switching hit testing or accessibility off
                // and on re-derived the whole page: ~15 ms per open each, measured.)
                content(for: .expanded(page))
                    // Hidden, what changes in it (the battery as the charger goes in, the next track) is
                    // there at once: animated unseen, it was drawn anew every frame, all through the
                    // card shown meanwhile (26 turns of the main thread against 3, logged, Dec 24).
                    .transaction { [hiding = model.island.panelHiding] transaction in
                        guard hiding.isHidden else { return }
                        transaction.animation = nil
                        transaction.disablesAnimations = true
                    }
                    .layerMarks(.panelBegin, .panelEnd)
                    // The panel's content leaves in a tenth of a second and the glass shrinks alone:
                    // riding the whole close spring, every frame re-rendered the content too.
                    // (Where the render server fades the swap, it fades this too, as long:
                    // `ContentSwapMotion.panelFade`.)
                    .opacity(isShown ? 1 : 0)
                    // Into Settings the render server cross-fades the whole content instead
                    // (`IslandWindowController.crossFadeToSettings`).
                    .animation(isShown || presentation.isSettings || model.island.contentSwap != nil ? nil : .easeOut(duration: 0.1), value: isShown)
                    .environment(\.panelHiding, model.island.panelHiding)
                    .modifier(ContentGlass(style: IslandGlassStyle.drawn(for: .expanded(page), in: model.effectiveGlassStyle)))
                    // The glass is round all of the island's content, and a volume card has another
                    // material: at its coming and going, unseen, the kept panel was drawn anew and its
                    // views measured again. Behind a geometry group fewer are (a volume card: ~6 % less
                    // energy, measured).
                    .geometryGroup()
            }
            // What the island shows in the panel's place — and, while the render server fades a
            // swap (`ContentSwapMotion`), what it showed before, kept until that has faded out. In
            // a stack of their own between two marks, so their layers can be told from the panel's.
            let leaving = model.island.contentSwap?.leaving.flatMap { old in
                shownPage == nil && old.surfaceKey == presentation.surfaceKey ? nil : old
            }
            ZStack(alignment: .top) {
                ForEach((leaving.map { [$0] } ?? []) + (shownPage == nil ? [presentation] : []), id: \.surfaceKey) { shown in
                    content(for: shown)
                        .modifier(ContentGlass(style: IslandGlassStyle.drawn(for: shown, in: model.effectiveGlassStyle)))
                        // What is leaving is there for its layers' sake only: unseen as SwiftUI has
                        // it (and so taking no clicks), faded out by the render server.
                        .opacity(shown == presentation ? 1 : 0)
                        .transition(shown.isSettings ? .identity : .islandContent(reduceMotion: crossFades))
                }
            }
            .layerMarks(.contentBegin, .contentEnd)
        } }
        .onChange(of: shownPage, initial: true) { _, page in if let page { keptPage = page } }
        .onChange(of: keptPage != nil, initial: true) { _, kept in model.island.isPanelKept = kept }
        // The panel is about to open: its page is built now, hidden, so the opening only shows it.
        // A view of its own reads the request, so the stack's body is not evaluated again for it.
        .background {
            PanelPrewarmTrigger { page in
                guard shownPage == nil, keptPage == nil, !presentation.isOpen else { return }
                withoutAnimation { keptPage = page }
            }
        }
        // Kept for a while (`keepDuration`): hidden, it is part of every other update the island
        // makes (a volume banner ~4 mJ more, measured), and ~6 MB.
        .task(id: Kept(page: shownPage == nil ? keptPage : nil, isClosed: !presentation.isOpen)) {
            guard shownPage == nil, let page = keptPage else { return }
            // Closed on a page no opening comes back to (What's New): the one the next opening shows is kept in its place.
            // It stayed for all of the ten minutes otherwise, ~15 MB (measured, Dec 26).
            if !presentation.isOpen, let next = model.controller.pageOpenedNext, next != page {
                try? await Task.sleep(for: .seconds(1.5))
                guard !Task.isCancelled else { return }
                return MainThrift.lowPowerTurn(unattended: true) {
                    guard model.island.panelHiding.isHidden, !model.island.presentation.isOpen, keptPage == page else { return }
                    withoutAnimation { keptPage = next }
                }
            }
            try? await Task.sleep(for: Self.keepDuration, tolerance: .seconds(1))
            guard !Task.isCancelled else { return }
            withoutAnimation { keptPage = nil }
        }
        // The island's panel never becomes key (it must not steal focus), so by default every
        // control in it would draw in the inactive, desaturated style of a background window.
        // Like Control Center, it is a surface the user operates directly: draw controls active.
        .environment(\.appearsActive, true)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}

/// The style a presentation is drawn in, for its own content. Set on each content and not on the surface
/// they share: there it changed with every presentation (a volume card is in another style, the notch at
/// rest has no band), and what reads it in the kept panel, unseen, was drawn again each time (its page
/// picker: ~30 ms as the island opened and once more after it had closed, measured).
private struct ContentGlass: ViewModifier {
    let style: IslandGlassStyle

    func body(content: Content) -> some View {
        let appearance = SystemAppearance.shared
        content
            // A faint edge round the grey bars on Liquid Glass in Light Mode (`IslandGlassStyle.grayEdge`).
            .environment(\.outlinesIslandText, style.outlinesText(isDark: appearance.glassIsDark))
            // Also for a pill, where no band is drawn: its content is on black all the same.
            .environment(\.headerOnNotchBand, style == .liquidGlass)
            .environment(\.islandGlassStyle, style)
            .environment(\.widgetsOnCenterGlass, style.widgetsOnCenterGlass(isDark: appearance.glassIsDark, tint: appearance.glassTint))
    }
}

/// Builds the panel's page ahead of an opening when asked (`IslandModel.panelPrewarm`), also when the
/// stack itself was put in for it (`isPrewarmingPanel`).
private struct PanelPrewarmTrigger: View {
    let prewarm: (ExpandedPage) -> Void
    @Environment(AppModel.self) private var model

    var body: some View {
        Color.clear
            .onChange(of: model.island.panelPrewarm, initial: true) {
                if model.island.isPrewarmingPanel { prewarm(model.panelPage) }
            }
    }
}

extension IslandContentStack {
    /// One presentation's content at its own size, top-centred on the canvas.
    @ViewBuilder func content(for presentation: IslandPresentation) -> some View {
        let contentSize = layout.size(for: presentation)
        // Each content view is laid out at its own presentation's size, so while the outline
        // springs between two sizes neither the outgoing nor the incoming content reflows.
        IslandContent(presentation: presentation, thumbnails: thumbnails)
            .frame(width: contentSize.width, height: contentSize.height, alignment: .top)
            // Where the glass shows through, text and symbols keep a soft dark halo, so they
            // stay readable over a bright desktop without darkening the glass itself.
            // Not on Settings: it sits on solid ground (`IslandRootView`'s opaque page). The surface's
            // black style does not reach this far (the content keeps the root's environment through
            // the surface transition), and the halo's shadow pass spanned the whole near-screen-sized
            // page: every frame of any animation in it re-rendered and blurred all of Settings in
            // the window server (0.25–0.75 W while General's animation picture ran, measured).
            .modifier(GlassLegibility(isInNotchBand: presentation.isPillShaped, isOnSolidGround: presentation.isSettings))
            // Concentric corners inside (the artwork) follow the island they belong to.
            .containerShape(IslandShape(bottomRadius: layout.bottomRadius(for: presentation),
                                        shoulderRadius: layout.shoulderRadius(for: presentation)))
            // Every child fills the canvas, so the stack's size never changes: sized by its
            // children, it grew from the old content's size to the new one's with the spring,
            // and every frame re-laid out and re-placed the whole content inside it (measured:
            // most of an open's CPU) although nothing on screen moved.
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            // The content takes its new size at once: grown or shrunk along the spring, it was
            // laid out again at every size (Siri's gallery reflowed its grid every frame). The
            // outline around it reveals or hides it; what swaps inside animates on its own.
            .transaction(value: contentSize) { $0.animation = nil }
    }
}

/// A faint dark halo around the island's content on see-through styles (none on solid black).
///
/// Just enough to lift white text off a bright spot behind the glass: at 0.55 / 2.5 pt it read as
/// a glow around every word and tile, so it is a whisper now — tight and light. The fade style's
/// black under the content does most of the work.
struct GlassLegibility: ViewModifier {
    /// The content lies within the notch band (the pills). The fade style's band is solid black
    /// under it in every frame, also over a larger island held during a move (`FadeShadeMask`), and
    /// a dark halo on solid black changes no pixel: none is asked for there, as on solid black.
    let isInNotchBand: Bool
    /// Settings: no halo at all (and no shadow pass for it).
    var isOnSolidGround = false

    @Environment(\.islandGlassStyle) private var style

    static let opacity: Double = 0.18
    static let radius: CGFloat = 1.2

    func body(content: Content) -> some View {
        let isSeen = style.hasGlassSurface && !(isInNotchBand && style == .fade)
        if isOnSolidGround {
            content
        } else {
            content.shadow(color: .black.opacity(isSeen ? Self.opacity : 0), radius: Self.radius)
        }
    }
}

private struct IslandContent: View {
    let presentation: IslandPresentation
    let thumbnails: ThumbnailCache

    @Environment(AppModel.self) private var model

    var body: some View {
        switch presentation {
        case .idle:
            Color.clear
        case .compact(let activity):
            CompactView(activity: activity)
        case .banner(let kind):
            BannerView(kind: kind)
        case .expanded(.recording):
            RecordingCard()
        case .expanded(.update):
            UpdateCard()
        case .expanded(.meeting):
            MeetingCard()
        case .expanded(.agent):
            AgentCard(presentation: presentation)
        case .expanded(let page):
            // The camera grown into the island lies over the panel it grew from, which waits under
            // it unseen (its board as it was, the widget's view of the camera kept): yellow and red
            // only show it again.
            let isCamera = page.isCamera
            ExpandedView(page: isCamera ? model.camera.returnPage : page, thumbnails: thumbnails)
                .opacity(isCamera ? 0 : 1)
                .allowsHitTesting(!isCamera)
                .overlay {
                    if isCamera {
                        CameraStageView(page: page)
                            // Out of the notch, as the island's content opens: from the top, larger.
                            .transition(.asymmetric(insertion: .opacity.combined(with: .scale(scale: 0.86, anchor: .top)),
                                                    removal: .opacity.combined(with: .scale(scale: 0.92, anchor: .top))))
                    }
                }
                .animation(Motion.content, value: isCamera)
        case .assistant:
            AssistantView()
                // Its text black on Clear in Light Mode (`lightClearText`).
                .lightClearText()
        case .settings:
            IslandSettingsView()
        }
    }
}

extension IslandPresentation {
    /// Identity of the island's content for the swap transition. All expanded pages share one
    /// surface (the header stays put) and swap only their page area; everything else follows
    /// `contentKey`.
    nonisolated var surfaceKey: String {
        if case .expanded(let page) = self, page.isNoticeCard { return contentKey }
        return isExpanded ? "expanded" : contentKey
    }
}

/// The island's surface around its content: outline, shade, glass — and its motion.
///
/// Size and radii ride the transaction's spring (they are animatable data), and so does the
/// emergence: as a transition, the island is inserted at the notch (0) and grows to its
/// presentation (1), and shrinks back into the notch when it is removed. The spring may carry
/// either past its end, which is the open's overshoot. Everything that changes per frame is drawn
/// here, around the content, so the content itself never re-renders while the island moves.
///
/// One glass container holds the island and every glass control on it. The outline clip sits
/// outside it, and cuts the content with it: a container renders its glass past any clip inside
/// it (the rim would show), and a second clip on the content alone only cost per-frame work.
nonisolated private struct IslandSurfaceTransition: Transition {
    let surface: IslandSurface

    func body(content: Content, phase: TransitionPhase) -> some View {
        var surface = surface
        surface.emergence = phase.isIdentity || surface.isStill ? 1 : 0
        return content.modifier(surface)
    }
}

nonisolated private struct IslandSurface: ViewModifier, Animatable {
    var size: CGSize
    /// The size the surface comes to rest at (`size` is where a SwiftUI animation has it this frame);
    /// `.zero`: the fade's black stays layers throughout (`islandSurfaceShade`).
    let settledSize: CGSize
    var bottomRadius: CGFloat
    var shoulderRadius: CGFloat
    let shoulderDrop: CGFloat
    /// On Liquid Glass the notch's black runs out beside it (`IslandNotchBand`): every presentation
    /// but Settings (black anyway) and a pill at the notch's height (all black).
    let wearsNotchBand: Bool
    /// The idle outline, where an emerging island starts.
    let notch: IslandOutline
    let glassStyle: IslandGlassStyle
    /// Settings' Background blur (`Preferences.islandBlur`), for the glass under Clear in Dark Mode.
    let blurAmount: Double
    let showsGlass: Bool
    /// The shade's solid black from the top (fade style).
    let solidDepth: CGFloat
    /// The fade style's fade runs this much longer (`IslandFade`).
    var fadeStretch: CGFloat = 1
    /// The island is inserted and removed at its presentation: the render server grows it out of the
    /// notch and back (`IslandOutlineMotion`).
    let isStill: Bool
    /// 0 in the notch, 1 at the presentation.
    var emergence: Double = 1
    /// Drawn still at the hold's outline (`SurfaceHold`): its shade is a picture, as a settled one.
    var isHeld = false
    /// At rest with the panel kept (`restsKept`): nothing of the surface is drawn. The opacity
    /// round the content stack did not reach what the glass container draws, so the pill's black
    /// stayed at the notch's size — unseen under a real notch, a black notch on a monitor.
    var isHiddenAtRest = false

    var animatableData: AnimatablePair<AnimatablePair<CGFloat, CGFloat>, AnimatablePair<AnimatablePair<CGFloat, CGFloat>, Double>> {
        // Always the real values: a move on the render server changes them only in transactions
        // that animate nothing (`IslandModel.apply`), while one SwiftUI animates
        // (`Motion.surfaceFollowsOutline`) springs them frame by frame.
        get {
            AnimatablePair(AnimatablePair(size.width, size.height),
                           AnimatablePair(AnimatablePair(bottomRadius, shoulderRadius), emergence))
        }
        set {
            size = CGSize(width: newValue.first.first, height: newValue.first.second)
            bottomRadius = newValue.second.first.first
            shoulderRadius = newValue.second.first.second
            emergence = newValue.second.second
        }
    }

    func body(content: Content) -> some View {
        // The outline the presentations morph between, and the one drawn: pulled into the notch
        // while the island emerges.
        let frame = IslandOutline(size: size, bottomRadius: bottomRadius, shoulderRadius: shoulderRadius, shoulderDrop: shoulderDrop)
        let drawn = notch.mixed(with: frame, by: emergence)
        let reveal = min(max(emergence, 0), 1)
        // The glass's outline, `overdraw` taller at the top (above the screen edge), and the surface
        // it is drawn on: larger by the style's rim inset, so the rim light on its edge lies outside
        // the outline and is clipped (see `IslandGlassStyle.rimInset`).
        let surface = drawn.withTopInset(IslandLayout.overdraw).inset(by: -glassStyle.rimInset)
        // Fade: the glass is off whenever the outline, as drawn this frame, is no taller than the
        // notch band — the pill is all black there, and the glass would only add its edge light
        // around it. `showsGlass` alone held the glass for up to ~2.8 s after a shrink had landed
        // (`IslandRootView.glassRetirement` waits for the slowest spring), and the rim lit the
        // pill's edge all that time. Per frame, it goes the moment the outline reaches the band
        // on the way down and returns the moment it leaves it on the way up.
        let isPill = drawn.size.height <= notch.size.height + 1
        let glassOn = showsGlass && !isHiddenAtRest
            && (!glassStyle.blacksNotchPill(isDark: SystemAppearance.shared.glassIsDark) || !isPill)
        // Liquid Glass: a pill at the notch's height is solid black, as Fade's and Black's are, in
        // Light Mode too (asked for, October 13); Fade's own shade does that for Fade. Only once it
        // is there: while the island opens and closes it stays the style's own material, Clear
        // clear to the end (asked for, Dec 10 — the black used to fade in over the whole close).
        let pillScheme = glassStyle == .liquidGlass && isPill
        let pillBlack = glassStyle == .liquidGlass && isPill && !isHiddenAtRest
        let parksGlass = isStill
        let showsBand = glassStyle == .liquidGlass && wearsNotchBand && !isPill && !isHiddenAtRest
        GlassEffectContainer {
            content
                // (The style its content is drawn for is set on the content: `ContentGlass`.)
                // Under Reduce Motion the island fades in and out as it grows out of the notch and
                // back into it; otherwise it is always whole (`isStill`).
                .opacity(reveal)
                // The glass extends `overdraw` above the window, where the window edge clips it, so
                // its top edge (and the rim light that comes with an edge) is never on screen.
                .padding(.top, IslandLayout.overdraw)
                .islandSurfaceShade(glassStyle, solidDepth: solidDepth,
                                    size: CGSize(width: size.width, height: size.height + IslandLayout.overdraw),
                                    fadeStretch: fadeStretch,
                                    isSettled: size == settledSize || isHeld,
                                    isHidden: isHiddenAtRest,
                                    in: surface.inset(by: -IslandGlassStyle.shadeBleed))
                .background(alignment: .top) {
                    IslandNotchBand(width: size.width + 2 * IslandGlassStyle.shadeBleed, notchWidth: notch.size.width,
                                    depth: IslandLayout.overdraw + notch.size.height, notchHeight: notch.size.height)
                        .opacity(showsBand ? 1 : 0)
                }
                .background {
                    surface.inset(by: -IslandGlassStyle.shadeBleed).fill(.black)
                        .opacity(pillBlack ? 1 : 0)
                        // Landed in the pill, the black comes in a little after (no pop on the
                        // pill's wings beside the notch); leaving it, it goes at once.
                        .animation(pillBlack ? .easeOut(duration: 0.2) : nil, value: pillBlack)
                }
                // Off, the glass is parked out of sight rather than taken down (`IslandGlassBody`);
                // while SwiftUI animates the surface (Reduce Motion) it goes, as a parked glass
                // would slide along the transaction.
                .islandGlass(in: IslandGlassBody(outline: surface, isParked: !glassOn && parksGlass),
                             style: glassStyle, isEnabled: glassOn || parksGlass)
                .background {
                    // The shoulders beside the glass body, in the glass's colour (`IslandGlassBody`).
                    IslandShoulders(outline: surface)
                        .fill(glassOn ? glassStyle.shoulderFill : .clear, style: FillStyle(eoFill: true))
                }
                .environment(\.islandBlurAmount, blurAmount)
                .padding(.top, -IslandLayout.overdraw)
        }
        // The glass and its content in the Mac's appearance where the glass is Liquid Glass
        // (`IslandGlassStyle.appearsLight`), as the system draws its own.
        // A black pill at the notch's height keeps the dark appearance (white content on it).
        .environment(\.colorScheme, glassStyle.appearsLight(isDark: SystemAppearance.shared.glassIsDark) && !pillScheme ? .light : .dark)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .overlay {
            // Liquid Glass's clear glass in Light Mode: a thin black edge round the island
            // (`IslandGlassStyle.hasEdge`), on the clip's own outline so the clip keeps its inner
            // half. Kept in place, clear, where it is off.
            let edged = glassStyle.hasEdge(isDark: SystemAppearance.shared.glassIsDark, tint: SystemAppearance.shared.glassTint)
                && !isHiddenAtRest
            drawn.stroke(.black.opacity(edged ? IslandGlassStyle.edgeOpacity : 0), lineWidth: IslandGlassStyle.edgeWidth * 2)
                .allowsHitTesting(false)
        }
        .clipShape(drawn)
    }
}


extension AnyTransition {
    /// Content swaps inside the island: a blur-replace, or a plain cross-fade under Reduce Motion (and
    /// on battery, see `IslandRootView`).
    static func islandContent(reduceMotion: Bool) -> AnyTransition {
        reduceMotion ? .opacity : AnyTransition(.blurReplace)
    }
}
