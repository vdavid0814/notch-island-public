import SwiftUI

/// The full panel: a header band in the notch's height, then the page.
///
/// The header is shared by every page and stays put; only the page area swaps when the page
/// changes, so switching pages never flickers the controls the pointer is on.
struct ExpandedView: View {
    let page: ExpandedPage
    let thumbnails: ThumbnailCache

    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Asked where something is about to be built or let go; nothing here is drawn from it.
    @Environment(\.panelHiding) private var panelHiding
    /// The pages built so far, kept for as long as the panel is (`IslandContentStack.keptPage`): a
    /// switch only shows one and hides the other. Built at the switch, the new page was one 45–60 ms
    /// turn of the main thread (every widget of it), the first 5–7 frames of its slide lost at
    /// 120 Hz (measured with `NI_TRACE`).
    @State private var built: [ExpandedPage] = []
    @State private var visibility = PageVisibility()
    /// Pages switched away from that fade out where they are; the others wait at their side.
    @State private var leaving: Set<ExpandedPage> = []
    /// The page last switched to (still the old one in the switch's first update).
    @State private var shownPage: ExpandedPage?

    var body: some View {
        let layout = model.layout
        let presentation = IslandPresentation.expanded(page)
        let split = NotchSplit(
            layout: layout,
            presentation: presentation,
            outerInset: Metrics.Expanded.horizontalInset,
            clearance: Metrics.notchClearance
        )
        let scale = layout.factor
        let order = model.pickerPages
        // A page of the user's just removed goes at once: its view, still here with the kept panel, asked
        // for its board again and so made it anew, empty.
        let pages = (built.contains(page) ? built : built + [page]).filter { $0 == page || !$0.isCustom || order.contains($0) }
        let left = shownPage.map { $0 == page ? leaving : leaving.union([$0]) } ?? leaving
        // Its own curve: the new page glides into place rather than blinking in (Reduce Motion: a
        // cross-fade).
        let animation = reduceMotion ? Animation.easeOut(duration: PageSlide.reducedDuration) : PageSlide.animation
        // The render server carries this switch on the items' own layers (`PanelPageMotion`): the
        // change itself is made at once here.
        let onLayers = model.island.layerSwitchedPage == page

        VStack(spacing: 0) {
            ExpandedHeader(split: split, height: layout.notch.height)
                .opacity(model.isPictureScene && !model.pictureShowsWidgets ? 0 : 1)
                // The tour's step on the island: all but Usage by App a little blurred (`TourIslandPanel`).
                .blur(radius: model.tour.focus == .usageEnergy ? TourIslandPanel.islandBlur : 0)
                .opacity(model.tour.focus == .usageEnergy ? TourIslandPanel.islandFade : 1)
            ZStack(alignment: .top) {
                ForEach(pages, id: \.self) { kept in
                    let isShown = kept == page
                    // As the header's picker lists the pages, a hidden one waits on its side of the
                    // shown one and comes in from there. Only the page coming in moves: a moving
                    // page is drawn again in every frame, its glass too (moving both cost half
                    // again as much, measured), so the one left fades out where it is.
                    let offset = isShown || left.contains(kept) || reduceMotion ? 0
                        : Self.side(of: kept, from: page, in: order) * PageSlide.distance * scale
                    pageView(kept, scale: scale)
                        // Its own stretch of the layers, for a swipe's slide (`PanelPageMotion`).
                        .layerMarks(.pageBegin(kept), .pageEnd(kept))
                        .environment(\.panelPageShown, visibility.object(for: kept, shown: isShown))
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                        .offset(x: offset)
                        // A hidden page goes to its side at once.
                        .animation(isShown && !onLayers ? animation : nil, value: offset)
                        // Hidden, it is only transparent: views at opacity 0 take no clicks or hover.
                        .opacity(isShown ? 1 : 0)
                        .animation(onLayers ? nil : animation, value: isShown)
                }
            }
            .layerMarks(.pagesBegin, .pagesEnd)
            // Photographed for Settings' pictures: the island alone, nothing on it.
            .opacity(model.isPictureScene && !model.pictureShowsWidgets ? 0 : 1)
            .padding(.top, Metrics.Expanded.pageTopInset)
            .padding(.bottom, Metrics.Expanded.pageBottomInset)
            .padding(.horizontal, split.contentInset)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            // What is going on, under the widgets: it stays put as the pages turn.
            if page.hasLiveStrip, !model.liveItems.isEmpty {
                LiveStrip(items: model.liveItems).lightClearText()
            }
        }
        // The island, for the tour's step on it to blur the screen round it (`TourIslandPanel`).
        .background { if model.tour.focus == .usageEnergy { Color.clear.tourAnchor(spot: .board) } }
        .controlSize(Metrics.controlSize(forScale: scale))
        .onChange(of: page, initial: true) { old, new in
            if old != new { leaving.insert(old) }
            leaving.remove(new)
            shownPage = new
            if !built.contains(new) { built.append(new) }
            visibility.show(new)
        }
        // Once the switch has settled, the pages left wait at their side again (the motion starts
        // once the shown page has drawn itself, up to 0.15 s in: `PanelPageMotion`).
        .task(id: page) {
            try? await Task.sleep(for: .seconds(0.45))
            guard !Task.isCancelled, !leaving.isEmpty else { return }
            withoutAnimation { leaving.removeAll() }
            // Another page kept in its place, closed (`IslandContentStack.keptPage`).
            if panelHiding?.isHidden == true, !model.island.presentation.isOpen { await letExtrasGo() }
        }
        .background { PanelOpenedOrClosed(opened: buildOthers, closed: letExtrasGo, settings: letOthersGo) }
    }

    /// The panel's other pages built, hidden, once it has opened and settled: one a turn, each in a
    /// turn of its own on the efficiency cores (`MainThrift.lowPowerTurn`), so that the first switch
    /// to any of them only shows it.
    private func buildOthers() async {
        try? await Task.sleep(for: .seconds(0.8))
        for other in model.pickerPages where !built.contains(other) {
            guard !Task.isCancelled, panelHiding?.isHidden != true else { return }
            MainThrift.lowPowerTurn {
                guard panelHiding?.isHidden != true, !built.contains(other) else { return }
                withoutAnimation { built.append(other) }
            }
            try? await Task.sleep(for: .seconds(0.15))
        }
    }

    /// Closed: the picker's pages stay with the panel (let go a second after each close, they were
    /// built again 0.8 s into each opening: ~170 ms of main thread every time, measured). The ones
    /// it does not have (What's New, a page taken out of the bar) go.
    private func letExtrasGo() async {
        try? await Task.sleep(for: .seconds(1))
        guard !Task.isCancelled, built.contains(where: isExtra) else { return }
        MainThrift.lowPowerTurn(unattended: true) {
            guard panelHiding?.isHidden == true else { return }
            withoutAnimation {
                built.removeAll(where: isExtra)
                leaving.removeAll()
            }
            visibility.keep(only: built + [page])
        }
    }

    /// Settings is open: the other pages go. Each step of a slider there (Scale, Size, a widget's own)
    /// is drawn by every page built; they are built again once the panel has next been opened.
    private func letOthersGo() async {
        try? await Task.sleep(for: .seconds(1.5))
        guard !Task.isCancelled, built != [page] else { return }
        MainThrift.lowPowerTurn {
            guard panelHiding?.isHidden == true, model.island.presentation.isSettings else { return }
            withoutAnimation {
                built = [page]
                leaving.removeAll()
            }
            visibility.keep(only: built)
        }
    }

    private func isExtra(_ built: ExpandedPage) -> Bool { built != page && !model.pickerPages.contains(built) }

    /// +1: `page` waits on the trailing side of `shown` (after it in the header's order), -1: the leading.
    private static func side(of page: ExpandedPage, from shown: ExpandedPage, in order: [ExpandedPage]) -> CGFloat {
        (order.firstIndex(of: page) ?? 0) >= (order.firstIndex(of: shown) ?? 0) ? 1 : -1
    }

    @ViewBuilder private func pageView(_ page: ExpandedPage, scale: CGFloat) -> some View {
        switch page {
        // Its files' names black on Clear in Light Mode (`lightClearText`).
        case .shelf: ShelfPage(scale: scale, thumbnails: thumbnails).lightClearText()
        case .whatsNew: WhatsNewPage()
        case .appInfo: AppInfoPage()
        // Home, the timer's, the battery's and the user's: each a board of widgets.
        default: HomePage(page: page).environment(\.shelfThumbnails, thumbnails)
        }
    }
}

/// Runs `opened` as the panel is shown, `closed` as it is hidden and `settings` as Settings opens over
/// it, the one still under way cancelled. A view of its own, so nothing of the panel is evaluated
/// again for it.
private struct PanelOpenedOrClosed: View {
    let opened: () async -> Void
    let closed: () async -> Void
    let settings: () async -> Void
    @Environment(AppModel.self) private var model
    @Environment(\.panelHiding) private var panelHiding

    private enum Panel { case shown, hidden, behindSettings }

    var body: some View {
        let panel: Panel = panelHiding?.isHidden != true ? .shown : model.island.presentation.isSettings ? .behindSettings : .hidden
        Color.clear.task(id: panel) {
            switch panel {
            case .shown: await opened()
            case .hidden: await closed()
            case .behindSettings: await settings()
            }
        }
    }
}

/// Each built page's `PanelPageShown`, made with the page and kept with it.
private final class PageVisibility {
    private var objects: [ExpandedPage: PanelPageShown] = [:]

    func object(for page: ExpandedPage, shown: Bool) -> PanelPageShown {
        if let object = objects[page] { return object }
        let object = PanelPageShown(shown)
        objects[page] = object
        return object
    }

    func show(_ page: ExpandedPage) {
        for (each, object) in objects where object.isShown != (each == page) { object.isShown = each == page }
    }

    func keep(only pages: [ExpandedPage]) {
        objects = objects.filter { pages.contains($0.key) }
    }
}

/// How a page of the panel comes in: it slides a short way in from its side of the header's order
/// as it fades in, the one left fades out where it is. No blur of either page (the island's content
/// swap blurs both every frame).
enum PageSlide {
    /// How far the new page travels, at the island's scale 1.
    static let distance: CGFloat = 22
    /// Quick out of the start, long and soft into place, about as short as the cross-fade it
    /// replaces. The same curve and time as a SwiftUI animation (where the items' layers cannot be
    /// found) and for the render server (`PanelPageMotion`).
    static let curve: (Double, Double, Double, Double) = (0.25, 0.8, 0.25, 1)
    static let duration: TimeInterval = 0.24
    static let animation = Animation.timingCurve(curve.0, curve.1, curve.2, curve.3, duration: duration)
    /// Reduce Motion: a cross-fade, eased out.
    static let reducedDuration: TimeInterval = 0.18

    /// A page turned by two fingers (Dec 14, asked for: a real page turn that clicks over, the
    /// next page's widgets already seen as the fingers move, as if one row were scrolled): the shown
    /// page follows the fingers one to one with the neighbour beside it, a page's width away; at
    /// the turn the trackpad clicks (`Haptics.Event.pageTurn`) and both pages slide the rest of the
    /// way on a spring that overshoots a little — all on the items' own layers (`PanelPageMotion`),
    /// both pages seen the whole way, no fade. The page left moving costs its redraws for that
    /// half second; the picker's switch keeps it still.
    enum Swipe {
        /// Quick off the mark, then an overshoot that follows Settings ▸ General ▸ Bounce: at its
        /// top the one first approved (stiffness 300, damping 24: ~4.9 % of the slide; "this is the
        /// maximum", Dec 14), less in a straight line below, none at 0.
        static var spring: PanelPageMotion.Spring { spring(level: Motion.openBounceLevel) }

        static func spring(level: Double) -> PanelPageMotion.Spring {
            let stiffness: CGFloat = 300
            let level = min(max(level, Motion.bounceLevelRange.lowerBound), Motion.bounceLevelRange.upperBound)
            let overshoot = maxOvershoot * level
            // The damping ratio that overshoots that far: ζ = −ln(o) / √(π² + ln²(o)); none at all, 1.
            let ratio = overshoot > 0 ? -log(overshoot) / (Double.pi * Double.pi + log(overshoot) * log(overshoot)).squareRoot() : 1
            return PanelPageMotion.Spring(stiffness: stiffness, damping: 2 * CGFloat(ratio) * stiffness.squareRoot())
        }

        /// How far past its place the top spring (stiffness 300, damping 24) goes, as a share of the move.
        static let maxOvershoot = Motion.overshoot(bounce: 1 - 24 / (2 * 300.0.squareRoot()))
        /// The same feel as a timing curve, for pictures of it (What's New): a little past, then back.
        static let duration: TimeInterval = 0.42
        static let curve: (Double, Double, Double, Double) = (0.3, 1.25, 0.5, 1)
        /// How far the page goes with the fingers where there is no page beyond (rubber-banded),
        /// at the island's scale 1.
        static let fingers: CGFloat = 40

        /// The page's offset for `travel` points of the fingers: one to one at first, easing
        /// towards `fingers`.
        static func follow(_ travel: CGFloat, scale: CGFloat) -> CGFloat {
            let reach = fingers * scale
            return (travel < 0 ? -1 : 1) * reach * (1 - exp(-abs(travel) / reach))
        }
    }
}
