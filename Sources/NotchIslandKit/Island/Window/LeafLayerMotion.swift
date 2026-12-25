import AppKit
import QuartzCore
import SwiftUI

/// A place in the island's SwiftUI content, found again as a layer.
///
/// SwiftUI draws the island's content as one flat list of layers, an item each (a text, a plate, a
/// glass button), in drawing order inside one container layer: no layer stands for a page or a
/// pill. Two marks — an empty view before a piece of content and one after it — bound that
/// piece's stretch of the list (`LeafLayers.between`), so the render server can be told to move or
/// fade exactly those items.
struct LayerMark: NSViewRepresentable {
    enum Slot: Hashable, Sendable {
        case pagesBegin, pagesEnd, panelBegin, panelEnd, contentBegin, contentEnd
        /// One page of the panel's (a two-finger swipe moves the shown page and its neighbour).
        case pageBegin(ExpandedPage), pageEnd(ExpandedPage)
    }
    let slot: Slot

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        view.wantsLayer = true
        LeafLayers.marks[slot] = Weak(view)
        return view
    }

    func updateNSView(_ view: NSView, context: Context) {
        if LeafLayers.marks[slot]?.view !== view { LeafLayers.marks[slot] = Weak(view) }
    }

    final class Weak {
        weak var view: NSView?
        init(_ view: NSView) { self.view = view }
    }
}

extension View {
    /// `first` drawn before this view's content and `last` after it: its stretch of the island's layers.
    func layerMarks(_ first: LayerMark.Slot, _ last: LayerMark.Slot) -> some View {
        background(alignment: .topLeading) { LayerMark(slot: first).frame(width: 1, height: 1).allowsHitTesting(false) }
            .overlay(alignment: .topLeading) { LayerMark(slot: last).frame(width: 1, height: 1).allowsHitTesting(false) }
    }
}

@MainActor enum LeafLayers {
    static var marks: [LayerMark.Slot: LayerMark.Weak] = [:]

    /// The item layers SwiftUI drew between two marks, in drawing order (the marks' own left out);
    /// nil when the marks are not both in a window or not in one list.
    static func between(_ first: LayerMark.Slot, _ last: LayerMark.Slot) -> [CALayer]? {
        guard let a = marks[first]?.view, let b = marks[last]?.view, a.window != nil, a.window === b.window,
              let start = a.layer, let end = b.layer else { return nil }
        // The lowest layer both marks are under holds the list; each mark's branch of it is an item.
        var ancestors: [CALayer] = []
        var layer: CALayer? = start
        while let current = layer {
            ancestors.append(current)
            layer = current.superlayer
        }
        var branch = end
        while let parent = branch.superlayer {
            if let index = ancestors.firstIndex(where: { $0 === parent }) {
                guard index > 0, let items = parent.sublayers,
                      let from = items.firstIndex(where: { $0 === ancestors[index - 1] }),
                      let to = items.firstIndex(where: { $0 === branch }), from < to else { return nil }
                return Array(items[(from + 1)..<to])
            }
            branch = parent
        }
        return nil
    }
}

/// The panel's page switch, moved by the render server.
///
/// A switch shows one page and hides another: SwiftUI sets the opacity of each of their items and
/// moves the incoming page's from its side into place. Animated by SwiftUI those were ~100 turns
/// of the main thread for six switches (83–98 ms a switch, measured), and a main thread busy with
/// anything else held the slide still. Here SwiftUI makes the change at once, and each item's own
/// layer carries it, on the same curve for the same time: an animation from where the item was to
/// wherever SwiftUI has put it (no end value: Core Animation takes the layer's own). The items,
/// their order and what takes a click are SwiftUI's as before — only who draws the frames in
/// between has changed.
///
/// In two steps, as SwiftUI's own animation went. A page draws some of its items only once it is
/// shown (the battery's charts: 60–80 ms of the main thread, over two or three updates), and
/// SwiftUI's animation, driven by that same thread, stood still meanwhile. So until the shown page
/// has stopped getting items every item is held as it was (`hold`): the old page whole, the new
/// one unseen. Then all of them start together (`start`). An item that comes later still joins
/// where the others have got to.
@MainActor final class PanelPageMotion {
    static let shared = PanelPageMotion()
    static let key = "ni.pageSwitch"
    /// The longest the items are held waiting for SwiftUI's update.
    static let patience: TimeInterval = 0.15

    private struct Flight {
        let id: Int
        let duration: CFTimeInterval
        let timing: CAMediaTimingFunction
        /// How far from its place the incoming page waits, sideways.
        let glide: CGFloat
        /// A swipe's turn: both pages slide a page's width, on a spring, the whole way seen.
        let carousel: Carousel?
        /// A swipe's turn: the page left's items, on their way out.
        var exiting: Set<ObjectIdentifier> = []
        /// A swipe's turn: the new page's items, on their way in, with the place each is sent to
        /// (where SwiftUI puts it after its update, unless the page was not waiting at its side).
        var entering: [ObjectIdentifier: CGPoint] = [:]
        /// The items there when the switch began: how each looked and where it stood.
        var before: [ObjectIdentifier: (opacity: Float, position: CGPoint, glides: Bool)]
        /// Items that came with SwiftUI's update, held unseen until the start.
        var arrived: Set<ObjectIdentifier> = []
        /// SwiftUI has updated the pages at least once.
        var isUpdated = false
        /// When the items started moving; nil while they are held.
        var started: CFTimeInterval?
    }

    private var flight: Flight?
    private var nextID = 0
    private var settling: Timer?
    /// How long after the last update that brought the shown page items the motion starts: a
    /// frame, in which a further update would have begun.
    static let settle: TimeInterval = 0.012

    /// Holds the pages' items as they are now, to start the switch's motion once SwiftUI has made
    /// the change; false when they cannot be found (SwiftUI then animates the switch itself, as it
    /// did). Call before the page changes. `glide`: where the incoming page waits, in points to
    /// the right of its place.
    ///
    /// No transaction of its own here or below: committed from inside SwiftUI's update, one sent
    /// what was drawn so far to the screen at once.
    func begin(duration: CFTimeInterval, timing: CAMediaTimingFunction, glide: CGFloat, carousel: Carousel? = nil) -> Bool {
        wasSwipeTurn = carousel != nil
        guard let items = LeafLayers.between(.pagesBegin, .pagesEnd), !items.isEmpty else { return false }
        nextID += 1
        var flight = Flight(id: nextID, duration: carousel?.spring.settling ?? duration, timing: timing, glide: glide,
                            carousel: carousel, before: [:])
        let leaving = carousel.flatMap { Self.ids(of: $0.from) } ?? []
        let coming = carousel.flatMap { Self.ids(of: $0.to) } ?? []
        for item in items {
            // Where a switch still under way, or the fingers, have the item now.
            let isMoving = item.animation(forKey: Self.key) != nil || item.animation(forKey: Self.fingersKey) != nil
            let shown = isMoving ? item.presentation() ?? item : item
            let state = (opacity: shown.opacity, position: shown.position, glides: item.opacity == 0 || isMoving)
            let id = ObjectIdentifier(item)
            flight.before[id] = state
            letGo(item)
            if let carousel {
                // A swipe moves at once, without waiting for SwiftUI to draw the new page (that
                // wait was a stop in the middle of the move): the shown page slides a page's width
                // on the fingers' way, the new one — already in view beside it, or from a page's
                // width away — into its place. Both seen the whole way: no fade.
                if leaving.contains(id), state.opacity > 0 {
                    item.add(slide(from: state.position, to: CGPoint(x: item.position.x - carousel.side * carousel.width,
                                                                       y: item.position.y),
                                   opacity: state.opacity, carousel: carousel), forKey: Self.key)
                    flight.exiting.insert(id)
                } else if coming.contains(id) {
                    // It waits `glide` to the side of its place.
                    let place = CGPoint(x: item.position.x - glide, y: item.position.y)
                    let from = state.opacity > 0 ? state.position
                        : CGPoint(x: place.x + carousel.side * carousel.width, y: place.y)
                    item.add(slide(from: from, to: place, opacity: 1, carousel: carousel), forKey: Self.key)
                    flight.entering[id] = place
                }
                continue
            }
            hold(item, opacity: state.opacity, position: state.glides ? state.position : nil)
        }
        fingers = nil
        if carousel != nil {
            flight.started = CACurrentMediaTime()
            self.flight = flight
            return true
        }
        self.flight = flight
        if PerfTrace.isOn { PerfTrace.mark("page motion: \(items.count) items held") }
        // Should SwiftUI's update not come: the items go on from where they are. (While the page's
        // items are still coming, `settle` decides — up to `patience` three times over.)
        let id = flight.id
        for (delay, always) in [(Self.patience, false), (Self.patience * 3, true)] {
            let timer = Timer(timeInterval: delay, repeats: false) { _ in
                MainActor.assumeIsolated {
                    if always || PanelPageMotion.shared.settling == nil { PanelPageMotion.shared.start(id) }
                }
            }
            RunLoop.main.add(timer, forMode: .common)
        }
        return true
    }

    /// A swipe's turn: which pages, which way, how far, on what spring.
    struct Carousel {
        let from: ExpandedPage
        let to: ExpandedPage
        /// +1 when the new page comes from the right (the fingers go left), −1 the other way.
        let side: CGFloat
        /// A page's width: how far each page slides.
        let width: CGFloat
        let spring: Spring
    }

    /// One page's items (its marks bound them), as identities.
    private static func ids(of page: ExpandedPage) -> Set<ObjectIdentifier>? {
        LeafLayers.between(.pageBegin(page), .pageEnd(page)).map { Set($0.map(ObjectIdentifier.init)) }
    }

    /// A swipe's slide: the place on the spring, the opacity held as given meanwhile.
    private func slide(from: CGPoint, to: CGPoint, opacity: Float, carousel: Carousel) -> CAAnimationGroup {
        let place = CASpringAnimation(keyPath: "position")
        place.mass = 1
        place.stiffness = carousel.spring.stiffness
        place.damping = carousel.spring.damping
        place.fromValue = NSValue(point: from)
        place.toValue = NSValue(point: to)
        let duration = carousel.spring.settling
        place.duration = duration
        let seen = CABasicAnimation(keyPath: "opacity")
        seen.fromValue = opacity
        seen.toValue = opacity
        seen.duration = duration
        let group = CAAnimationGroup()
        group.animations = [place, seen]
        group.duration = duration
        return group
    }

    // MARK: The fingers

    static let fingersKey = "ni.pageFingers"
    /// Holds the neighbour's items drawn whole while the fingers have them (hidden, they are transparent).
    static let seenKey = "ni.pageFingers.seen"
    /// Set by a two-finger swipe right before the page turn it makes (`IslandController`): that
    /// switch is the swipe's (`IslandWindowController` reads it, once).
    var isSwipeTurn = false
    /// Whether the last switch was a swipe's: the header's bar then shows the new page at once.
    private(set) var wasSwipeTurn = false

    /// A swipe's spring.
    struct Spring {
        var stiffness: CGFloat
        var damping: CGFloat

        var settling: CFTimeInterval {
            let spring = CASpringAnimation()
            spring.mass = 1
            spring.stiffness = stiffness
            spring.damping = damping
            return spring.settlingDuration
        }
    }

    /// The fingers' offset as the items last set off: from `from` to `to` in `duration` from
    /// `start` (the render server's clock).
    private struct Fingers {
        var from: CGFloat
        var to: CGFloat
        var start: CFTimeInterval
        var duration: CFTimeInterval
        /// The shown page, and the neighbour seen beside it with how far from its waiting place.
        var page: ExpandedPage
        var peek: Peek?
        /// Their items, looked up again only once SwiftUI has laid the island out anew (`follow()`):
        /// the fingers send up to 120 steps a second.
        var items: [CALayer]
        var peekItems: [CALayer]
        var isStale = false

        func value(at now: CFTimeInterval) -> CGFloat {
            let t = duration > 0 ? min(1, max(0, (now - start) / duration)) : 1
            return from + (to - from) * (1 - (1 - t) * (1 - t))
        }
    }

    /// The page beside the shown one while the fingers move: `base` points from where it waits.
    struct Peek: Equatable {
        let page: ExpandedPage
        let base: CGFloat
    }

    private var fingers: Fingers?
    /// How long the items take to reach where the latest scroll event puts them: the events come
    /// unevenly, and an offset set at each was a step at each (felt as a stutter).
    static let fingersCatchUp: CFTimeInterval = 0.07

    /// While two fingers swipe sideways and before they turn the page: the shown page follows them
    /// by `offset` points, and the page they bring in (`peek`) is seen beside it, a page's width
    /// away, as if the pages were one row scrolled — additive offsets on the items' own layers,
    /// gliding to each new one. The render server draws it; SwiftUI is not asked for anything.
    func followFingers(_ offset: CGFloat, page: ExpandedPage, peek: Peek?) {
        let now = CACurrentMediaTime()
        let last = fingers
        let current = last.map { $0.page == page ? $0.value(at: now) : 0 } ?? 0
        let isNewPeek = last?.peek != peek
        let isLookedUp = last.map { $0.page != page || $0.isStale } ?? true
        if isNewPeek { last?.peekItems.forEach(letGo) }
        let items = isLookedUp ? Self.items(of: page) : last?.items ?? []
        let peekItems = isLookedUp || isNewPeek ? peek.map { Self.items(of: $0.page) } ?? [] : last?.peekItems ?? []
        fingers = Fingers(from: current, to: offset, start: now, duration: Self.fingersCatchUp, page: page, peek: peek,
                          items: items, peekItems: peekItems)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        // One animation for all of a page's items: made for each (three objects for each of the
        // neighbour's), they were a quarter of the turn's main thread (sampled, Dec 24).
        let glide = glide(from: current, to: offset)
        for item in items { item.add(glide, forKey: Self.fingersKey) }
        if let peek {
            let glide = self.glide(from: peek.base + (isNewPeek ? offset : current), to: peek.base + offset)
            for item in peekItems { item.add(glide, forKey: Self.fingersKey) }
            if isLookedUp || isNewPeek {
                let seen = seen(for: 1_000)
                for item in peekItems { item.add(seen, forKey: Self.seenKey) }
            }
        }
        CATransaction.commit()
    }

    /// One page's items (its marks bound them).
    private static func items(of page: ExpandedPage) -> [CALayer] {
        LeafLayers.between(.pageBegin(page), .pageEnd(page)) ?? []
    }

    /// The item without what the fingers gave it.
    private func letGo(_ item: CALayer) {
        item.removeAnimation(forKey: Self.fingersKey)
        item.removeAnimation(forKey: Self.seenKey)
    }

    /// An additive glide sideways, held at its end.
    private func glide(from: CGFloat, to: CGFloat) -> CAAnimation {
        let glide = CABasicAnimation(keyPath: "position")
        glide.isAdditive = true
        glide.fromValue = NSValue(point: CGPoint(x: from, y: 0))
        glide.toValue = NSValue(point: CGPoint(x: to, y: 0))
        glide.duration = Self.fingersCatchUp
        glide.timingFunction = CAMediaTimingFunction(name: .easeOut)
        glide.fillMode = .forwards
        glide.isRemovedOnCompletion = false
        return glide
    }

    /// The item drawn whole for `duration`, whatever its layer is set to (a hidden page's).
    private func seen(for duration: CFTimeInterval) -> CAAnimation {
        let seen = CABasicAnimation(keyPath: "opacity")
        seen.fromValue = 1
        seen.toValue = 1
        seen.duration = duration
        return seen
    }

    /// The fingers let go without turning the page: the shown page springs back to its place, the
    /// neighbour back out of sight.
    func releaseFingers() {
        guard let held = fingers else { return }
        fingers = nil
        let offset = held.value(at: CACurrentMediaTime())
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        let back = { (items: [CALayer], from: CGFloat, to: CGFloat, shows: Bool) in
            let spring = CASpringAnimation(keyPath: "position")
            spring.isAdditive = true
            spring.fromValue = NSValue(point: CGPoint(x: from, y: 0))
            spring.toValue = NSValue(point: CGPoint(x: to, y: 0))
            spring.mass = 1
            spring.stiffness = 260
            spring.damping = 24
            spring.duration = spring.settlingDuration
            let seen = shows ? self.seen(for: spring.duration) : nil
            for item in items {
                item.add(spring, forKey: Self.fingersKey)
                if let seen { item.add(seen, forKey: Self.seenKey) }
            }
        }
        back(held.isStale ? Self.items(of: held.page) : held.items, offset, 0, false)
        if let peek = held.peek {
            back(held.isStale ? Self.items(of: peek.page) : held.peekItems, peek.base + offset, peek.base, true)
        }
        CATransaction.commit()
    }

    /// The item drawn as given whatever its layer is set to meanwhile.
    private func hold(_ item: CALayer, opacity: Float, position: CGPoint?) {
        let fade = CABasicAnimation(keyPath: "opacity")
        fade.fromValue = opacity
        fade.toValue = opacity
        var animations: [CAAnimation] = [fade]
        if let position {
            let place = CABasicAnimation(keyPath: "position")
            place.fromValue = NSValue(point: position)
            place.toValue = NSValue(point: position)
            animations.append(place)
        }
        let group = CAAnimationGroup()
        group.animations = animations
        group.duration = Self.patience * 3 + 1
        item.add(group, forKey: Self.key)
    }

    /// After each of SwiftUI's updates while a switch runs (`IslandHostingView.layout`): the shown
    /// page's new items are held unseen until the start, or, after it, start where the others are.
    func follow() {
        fingers?.isStale = true
        guard var flight else { return }
        if let started = flight.started, CACurrentMediaTime() >= started + flight.duration {
            self.flight = nil
            return
        }
        guard let items = LeafLayers.between(.pagesBegin, .pagesEnd) else { return }
        if let carousel = flight.carousel {
            followCarousel(items, carousel: carousel, flight: &flight)
            self.flight = flight
            return
        }
        var arrivals = 0
        for item in items {
            let id = ObjectIdentifier(item)
            guard flight.before[id] == nil, !flight.arrived.contains(id) else { continue }
            flight.arrived.insert(id)
            // Only the shown page's: a hidden page's new items are not seen.
            guard item.opacity > 0 else { continue }
            arrivals += 1
            if let started = flight.started {
                item.add(motion(from: 0, position: CGPoint(x: item.position.x + flight.glide, y: item.position.y),
                                flight: flight, beginTime: item.convertTime(started, from: nil)), forKey: Self.key)
            } else {
                hold(item, opacity: 0, position: nil)
            }
        }
        // The start waits for the shown page to finish drawing: `settle` after the last update that
        // brought it items (the charts come an update or two after the labels), `patience` at most.
        if flight.started == nil, arrivals > 0 || !flight.isUpdated {
            flight.isUpdated = true
            let id = flight.id
            settling?.invalidate()
            let timer = Timer(timeInterval: Self.settle, repeats: false) { _ in
                MainActor.assumeIsolated { PanelPageMotion.shared.start(id) }
            }
            RunLoop.main.add(timer, forMode: .common)
            settling = timer
        }
        self.flight = flight
    }

    /// Every held item starts from how it was held towards what SwiftUI has made of it.
    private func start(_ id: Int) {
        guard var flight, flight.id == id, flight.started == nil else { return }
        settling?.invalidate()
        settling = nil
        flight.started = CACurrentMediaTime()
        self.flight = flight
        guard let items = LeafLayers.between(.pagesBegin, .pagesEnd) else { return }
        var moved = 0
        for item in items {
            let id = ObjectIdentifier(item)
            if let before = flight.before[id] {
                item.add(motion(from: before.opacity, position: before.glides ? before.position : nil, flight: flight, beginTime: 0),
                         forKey: Self.key)
            } else if flight.arrived.contains(id), item.opacity > 0 {
                item.add(motion(from: 0, position: CGPoint(x: item.position.x + flight.glide, y: item.position.y),
                                flight: flight, beginTime: 0), forKey: Self.key)
            } else {
                continue
            }
            moved += 1
        }
        if PerfTrace.isOn { PerfTrace.mark("page motion: \(moved) items start") }
    }

    /// From the given opacity and place to the layer's own.
    private func motion(from opacity: Float, position: CGPoint?, flight: Flight, beginTime: CFTimeInterval) -> CAAnimationGroup {
        let fade = CABasicAnimation(keyPath: "opacity")
        fade.fromValue = opacity
        var animations: [CAAnimation] = [fade]
        if let position {
            let glide = CABasicAnimation(keyPath: "position")
            glide.fromValue = NSValue(point: position)
            animations.append(glide)
        }
        let group = CAAnimationGroup()
        group.animations = animations
        group.duration = flight.duration
        group.timingFunction = flight.timing
        group.beginTime = beginTime
        return group
    }

    /// A swipe's turn after SwiftUI's update: a new item of the shown page fades in where it is;
    /// an item of the new page whose place is not where it was sent (the page had not gone back
    /// to its side yet) goes on from where it is to its place.
    private func followCarousel(_ items: [CALayer], carousel: Carousel, flight: inout Flight) {
        for item in items {
            let id = ObjectIdentifier(item)
            if let sent = flight.entering[id] {
                guard item.opacity > 0, abs(sent.x - item.position.x) > 0.5 || abs(sent.y - item.position.y) > 0.5 else { continue }
                let now = item.presentation()?.position ?? item.position
                item.add(slide(from: now, to: item.position, opacity: 1, carousel: carousel), forKey: Self.key)
                flight.entering[id] = item.position
            } else if flight.before[id] == nil, !flight.arrived.contains(id) {
                flight.arrived.insert(id)
                guard item.opacity > 0 else { continue }
                let fade = CABasicAnimation(keyPath: "opacity")
                fade.fromValue = 0
                fade.duration = 0.15
                item.add(fade, forKey: Self.key)
            }
        }
    }
}

/// The island's content swap — a pill into the panel, a banner over a pill, the panel back into its
/// pill — faded by the render server.
///
/// Where the swap is a plain cross-fade (on battery, in Low Power Mode, into and out of Siri:
/// `IslandRootView`), SwiftUI faded the content that left and the content that came frame by
/// frame for 0.1–0.18 s: about half the main thread's work of a hover's opening and closing
/// (~40 updates of the island, measured). Here SwiftUI makes the swap at once, keeping what leaves
/// in place, unseen, for as long as the fade takes (`IslandModel.contentSwap`), and the items' own
/// layers fade from how they were drawn to what SwiftUI has made of them, each as SwiftUI faded it: what leaves to nothing, what comes from nothing, the panel's
/// kept page out in a tenth of a second. The panel coming in is simply there where its page was
/// kept or built ahead, and fades in with the rest where this swap builds it — both as before.
@MainActor final class ContentSwapMotion {
    static let shared = ContentSwapMotion()
    static let key = "ni.contentSwap"
    /// How long the panel's kept page takes to leave, whatever the swap's own length (`IslandContentStack`).
    static let panelFade: CFTimeInterval = 0.1

    private struct Flight {
        let id: Int
        let duration: CFTimeInterval
        /// The content's items when the swap began, each with the opacity it was drawn at.
        let content: [ObjectIdentifier: Float]
        /// The panel's items seen when it began, with their opacity.
        let panel: [ObjectIdentifier: Float]
        /// The panel's page was not there at all when it began (not kept from an earlier opening,
        /// not built ahead in the hover's delay): it is put in by this swap, and fades in with it
        /// as what SwiftUI puts in did.
        let panelIsNew: Bool
        var arrived: Set<ObjectIdentifier> = []
        /// When SwiftUI's update of the swap went to the render server; nil until then.
        var started: CFTimeInterval?
    }

    private var flight: Flight?
    private var nextID = 0

    /// Notes what is shown now, to fade it out and the new content in once SwiftUI has made the
    /// swap; false when the island's items cannot be found (SwiftUI animates the swap itself
    /// then). Call before the presentation changes.
    func begin(duration: CFTimeInterval) -> Bool {
        guard let content = LeafLayers.between(.contentBegin, .contentEnd),
              let panel = LeafLayers.between(.panelBegin, .panelEnd) ?? Optional([]) else { return false }
        nextID += 1
        flight = Flight(id: nextID, duration: duration,
                        content: Dictionary(content.map { (ObjectIdentifier($0), ($0.presentation() ?? $0).opacity) },
                                            uniquingKeysWith: { first, _ in first }),
                        panel: Dictionary(panel.filter { $0.opacity > 0 }.map { (ObjectIdentifier($0), ($0.presentation() ?? $0).opacity) },
                                          uniquingKeysWith: { first, _ in first }),
                        panelIsNew: panel.isEmpty)
        // Should SwiftUI's update not come, nothing is left waiting.
        let id = nextID
        let timer = Timer(timeInterval: 0.3, repeats: false) { _ in
            MainActor.assumeIsolated {
                if ContentSwapMotion.shared.flight?.id == id, ContentSwapMotion.shared.flight?.started == nil {
                    ContentSwapMotion.shared.flight = nil
                }
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        return true
    }

    /// After each of SwiftUI's updates (`IslandHostingView.layout`): at the first one of a swap its
    /// fades start, with that update's own frame; what comes later joins where they are.
    func follow() {
        guard var flight else { return }
        if let started = flight.started, CACurrentMediaTime() >= started + flight.duration {
            self.flight = nil
            return
        }
        let timing = CAMediaTimingFunction(name: .easeOut)
        let isFirst = flight.started == nil
        for item in LeafLayers.between(.contentBegin, .contentEnd) ?? [] {
            let id = ObjectIdentifier(item)
            let fade = CABasicAnimation(keyPath: "opacity")
            if let shown = flight.content[id] {
                // There before: what leaves is kept by SwiftUI, unseen, until the fade is over
                // (`IslandModel.contentSwap`); what was leaving and is shown again comes back.
                guard isFirst, item.opacity != shown else { continue }
                fade.fromValue = shown
            } else {
                guard !flight.arrived.contains(id) else { continue }
                flight.arrived.insert(id)
                guard item.opacity > 0 else { continue }
                fade.fromValue = 0
                if let started = flight.started { fade.beginTime = item.convertTime(started, from: nil) }
            }
            fade.duration = flight.duration
            fade.timingFunction = timing
            item.add(fade, forKey: Self.key)
        }
        for item in LeafLayers.between(.panelBegin, .panelEnd) ?? [] {
            let id = ObjectIdentifier(item)
            if let shown = flight.panel[id] {
                // The panel's page hidden by this swap (kept for the next opening).
                guard isFirst, item.opacity == 0 else { continue }
                let fade = CABasicAnimation(keyPath: "opacity")
                fade.fromValue = shown
                fade.duration = Self.panelFade
                fade.timingFunction = timing
                item.add(fade, forKey: Self.key)
            } else if flight.panelIsNew, !flight.arrived.contains(id) {
                flight.arrived.insert(id)
                guard item.opacity > 0 else { continue }
                let fade = CABasicAnimation(keyPath: "opacity")
                fade.fromValue = 0
                fade.duration = flight.duration
                fade.timingFunction = timing
                if let started = flight.started { fade.beginTime = item.convertTime(started, from: nil) }
                item.add(fade, forKey: Self.key)
            }
        }
        if isFirst { flight.started = CACurrentMediaTime() }
        self.flight = flight
    }
}

/// The island's content growing out of the notch as it opens, and drawing back into it as it closes,
/// moved by the render server — as the iPhone's island does it (a video of Music's, Dec 10).
///
/// The outline alone used to carry the opening: the panel was simply there and the growing outline
/// uncovered it, and closing, the widgets faded in a tenth of a second while the glass shrank
/// alone. Here the content is one picture with the island: every item layer is scaled about the
/// island's top centre by the outline's own width over the open one's, frame for frame with the
/// outline's path (`IslandOutlineMotion` hands it over), overshoot and all. Opening it comes in
/// blurred and sharpens; closing it blurs and fades on its way into the notch, and is seen most
/// of the way. Only Core Animation's additive animations on the items' own layers (and a blur
/// filter on them for the move): nothing of SwiftUI's runs for it, and no frame is dropped.
@MainActor final class IslandRevealMotion {
    static let shared = IslandRevealMotion()
    static let key = "ni.reveal"
    /// Into Siri (no outline handed over): the items' size at the start, as a share of theirs.
    static let openScale: CGFloat = 0.9
    /// How blurred the content is at the notch, in points (`NI_REVEAL_BLUR=0`: none).
    static let blurRadius: Double = ProcessInfo.processInfo.environment["NI_REVEAL_BLUR"] == "0" ? 0 : 9
    static let blurName = "niReveal"
    /// Opening: how long the content takes to sharpen, and to come in, as shares of the open's length.
    static let sharpenShare: Double = 0.75
    static let appearShare: Double = 0.2
    /// Closing: how long it takes to blur and fade out, as a share of the close's length.
    static let leaveShare: Double = 0.65
    /// Closing: the fade's pace (also Settings' surface, `SettingsSurfaceView.hide`).
    static var leaveTiming: CAMediaTimingFunction { CAMediaTimingFunction(controlPoints: 0.4, 0, 0.8, 0.6) }

    /// The outline's move out of the notch or into it: its widths at `keyTimes`, from `start`.
    struct Track {
        let start: CFTimeInterval
        let duration: CFTimeInterval
        let keyTimes: [NSNumber]
        let widths: [Double]
        /// The open island's width: the content's own size.
        let openWidth: Double
        let opening: Bool
        /// How much the render server stretches the whole content meanwhile (`IslandOutlineMotion`'s
        /// overshoot), at each key time; nil for none.
        var stretches: [Double]? = nil
        /// The outline's layer: its animation's own start, once committed, is the content's too.
        weak var clock: CALayer?

        /// When the outline's animation began, in `layer`'s time; 0 while it is not committed yet
        /// (then the content's begins with it, in the same transaction). SwiftUI may draw the panel
        /// a few frames after the move was set up: timed from the set-up, the content ran ahead.
        func begin(in layer: CALayer) -> CFTimeInterval {
            guard let clock, let animation = clock.animation(forKey: IslandOutlineMotion.animationKey),
                  animation.beginTime > 0 else { return 0 }
            return layer.convertTime(clock.convertTime(animation.beginTime, to: nil), from: nil)
        }

        /// The content's scale at each key time, within the stretched content.
        var scales: [Double] {
            let scales = widths.map { $0 / max(openWidth, 1) }
            guard let stretches, stretches.count == scales.count else { return scales }
            return zip(scales, stretches).map { $0 / $1 }
        }
    }

    private struct Flight {
        let start: CFTimeInterval
        let duration: CFTimeInterval
        var track: Track?
    }

    private var flight: Flight?
    /// A close announced (`close`), waiting for its outline (the same turn of the run loop).
    private var closing: (at: CFTimeInterval, duration: CFTimeInterval)?
    /// Layers given the blur, to take it off once the move is over.
    private var blurred: [Weak] = []
    private let unblurring = DelayedAction()
    /// Where the items converge: the island's top centre, in the hosting view's layer.
    weak var hostingLayer: CALayer?

    private struct Weak { weak var layer: CALayer? }

    /// The island opens: the items SwiftUI draws in this update (and those it adds while the spring
    /// runs) grow out of the notch. `duration`: the user's open length.
    func open(duration: CFTimeInterval) {
        closing = nil
        flight = Flight(start: CACurrentMediaTime(), duration: duration)
    }

    /// The island closes: what is shown now shrinks into the notch with the outline about to be
    /// handed over (`follow(_:)`).
    func close(duration: CFTimeInterval) {
        flight = nil
        closing = (CACurrentMediaTime(), duration)
    }

    /// The outline's move (`IslandOutlineMotion.move`), right after `open` or `close`.
    func follow(_ track: Track) {
        if track.opening {
            flight?.track = track
            lookAgain()
            return
        }
        guard let closing, CACurrentMediaTime() - closing.at < 0.1 else { return }
        self.closing = nil
        let items = (LeafLayers.between(.panelBegin, .panelEnd) ?? []) + (LeafLayers.between(.contentBegin, .contentEnd) ?? [])
        let leave = closing.duration * Self.leaveShare
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for item in items where item.opacity > 0 {
            guard shrink(item, along: track) else { continue }
            // Seen while it shrinks, gone before the island is in the notch. SwiftUI hides the
            // items at once (or in its short fade): additive, this holds them over that.
            let fade = CABasicAnimation(keyPath: "opacity")
            fade.isAdditive = true
            fade.fromValue = 1
            fade.toValue = 0
            fade.duration = leave
            fade.timingFunction = Self.leaveTiming
            fade.beginTime = track.begin(in: item)
            fade.fillMode = .both
            item.add(Self.frozen(fade), forKey: Self.key + ".fade")
            blur(item, from: 0, to: Self.blurRadius, duration: leave, begin: track.begin(in: item),
                 timing: CAMediaTimingFunction(controlPoints: 0.4, 0, 0.6, 1))
        }
        CATransaction.commit()
        unblur(after: track.start + track.duration + 0.15)
    }

    /// SwiftUI may draw the new content without laying the hosting view out again (one opening of
    /// the volume banner in six, logged, Dec 14): its items are looked for at the next few frames
    /// too, until they are found (`follow()` ends the flight then).
    private func lookAgain() {
        for frame in 1...Self.lookAgainFrames {
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(frame) / 60) { [weak self] in
                MainActor.assumeIsolated { self?.follow() }
            }
        }
    }

    static let lookAgainFrames = 12

    /// After each of SwiftUI's updates (`IslandHostingView.layout`), while an opening runs.
    func follow() {
        // Only the items of the opening's first update: SwiftUI replaces some layers in later ones
        // (a text redrawn, the pill's blur-replace), and each new one starting its fade again from
        // nothing flickered (seen, Nov 24).
        guard let flight else { return }
        if CACurrentMediaTime() > flight.start + flight.duration * 0.5 {
            self.flight = nil
            return
        }
        let items = (LeafLayers.between(.panelBegin, .panelEnd) ?? []) + (LeafLayers.between(.contentBegin, .contentEnd) ?? [])
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for item in items where item.opacity > 0 {
            if let track = flight.track {
                guard shrink(item, along: track) else { continue }
                blur(item, from: Self.blurRadius, to: 0, duration: flight.duration * Self.sharpenShare, begin: track.begin(in: item),
                     timing: CAMediaTimingFunction(controlPoints: 0.3, 0, 0.4, 1))
            } else {
                guard grow(item, duration: flight.duration) else { continue }
            }
            // Faded in — unless the content swap's own fade is on it (`ContentSwapMotion`).
            if item.animation(forKey: ContentSwapMotion.key) == nil {
                // Additive, so whatever SwiftUI does to the item's opacity meanwhile (its own fades)
                // is kept rather than overridden.
                let fade = CABasicAnimation(keyPath: "opacity")
                fade.isAdditive = true
                fade.fromValue = -1
                fade.toValue = 0
                fade.duration = flight.duration * (flight.track == nil ? 0.55 : Self.appearShare)
                fade.timingFunction = CAMediaTimingFunction(controlPoints: 0.2, 0, 0.2, 1)
                item.add(Self.frozen(fade), forKey: Self.key + ".fade")
            }
        }
        CATransaction.commit()
        // Off as soon as it is sharp, while the content still moves: left on (at radius 0) over the
        // outline's landing, the redrawn island shifted the text by a pixel or two until it came
        // off (seen on video, Dec 10).
        if flight.track != nil { unblur(after: CACurrentMediaTime() + flight.duration * Self.sharpenShare) }
        let found = items.contains { $0.opacity > 0 }
        if found { Log.island.info("reveal: \(items.count, privacy: .public) items grow out of the notch") }
        self.flight = found ? nil : flight
    }

    /// `item` scaled with the outline: by its width over the open one's, about the island's top
    /// centre, in step with the outline's own keyframes.
    private func shrink(_ item: CALayer, along track: Track, about given: CGPoint? = nil) -> Bool {
        guard let anchor = given ?? anchor(for: item) else { return false }
        let scales = track.scales
        let begin = track.begin(in: item)
        let scale = CAKeyframeAnimation(keyPath: "transform.scale")
        scale.values = scales.map { $0 - 1 }
        let pull = CGPoint(x: anchor.x - item.position.x, y: anchor.y - item.position.y)
        let move = CAKeyframeAnimation(keyPath: "position")
        move.values = scales.map { NSValue(point: CGPoint(x: pull.x * (1 - $0), y: pull.y * (1 - $0))) }
        for animation in [scale, move] {
            animation.keyTimes = track.keyTimes
            animation.duration = track.duration
            animation.calculationMode = .linear
            animation.isAdditive = true
            animation.beginTime = begin
            animation.fillMode = .both
        }
        item.add(Self.frozen(scale), forKey: Self.key + ".scale")
        item.add(Self.frozen(move), forKey: Self.key + ".move")
        return true
    }

    /// Settings' pages, in a window of their own over the island (`SettingsWindow`): grown out of
    /// the notch and drawn back into it with the outline, as the island's own content is. `anchor`:
    /// the island's top centre in `layer`'s superlayer; `length`: the user's open length. Opening
    /// the pages' own fade brings them in (`SettingsSurfaceView.show`); closing, the surface's
    /// (`hide`, as long as `leaveShare` of it). The blur only on what holds no glass.
    func reveal(_ layer: CALayer, about anchor: CGPoint, along track: Track, length: CFTimeInterval) {
        guard ProcessInfo.processInfo.environment["NI_LAYER_MOTION"] != "0",
              !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        _ = shrink(layer, along: track, about: anchor)
        let begin = track.begin(in: layer)
        for target in Self.blurTargets(in: layer) {
            if track.opening {
                blur(target, from: Self.blurRadius, to: 0, duration: length * Self.sharpenShare, begin: begin,
                     timing: CAMediaTimingFunction(controlPoints: 0.3, 0, 0.4, 1))
            } else {
                blur(target, from: 0, to: Self.blurRadius, duration: length * Self.leaveShare, begin: begin,
                     timing: CAMediaTimingFunction(controlPoints: 0.4, 0, 0.6, 1))
            }
        }
        CATransaction.commit()
        unblur(after: track.opening ? track.start + length * Self.sharpenShare : track.start + track.duration + 0.15)
    }

    /// The layers under `layer` (itself if it can) to blur: the largest that hold no glass. A few at
    /// most: past that, none (each blur is drawn offscreen).
    private static func blurTargets(in layer: CALayer, depth: Int = 0) -> [CALayer] {
        guard holdsGlass(layer) else { return [layer] }
        guard depth < 4 else { return [] }
        let found = (layer.sublayers ?? []).filter { !$0.isHidden && $0.opacity > 0 }
            .flatMap { blurTargets(in: $0, depth: depth + 1) }
        return depth == 0 && found.count > 8 ? [] : found
    }

    /// Into Siri: the items start a little smaller, pulled towards the island's top centre, and
    /// spring into place.
    private func grow(_ item: CALayer, duration: CFTimeInterval) -> Bool {
        guard let anchor = anchor(for: item) else { return false }
        let factor = 1 - Self.openScale
        let pull = CGPoint(x: (anchor.x - item.position.x) * factor, y: (anchor.y - item.position.y) * factor)
        let scale = CASpringAnimation(perceptualDuration: duration, bounce: 0.18)
        scale.keyPath = "transform.scale"
        scale.fromValue = Self.openScale - 1
        scale.toValue = 0
        let move = CASpringAnimation(perceptualDuration: duration, bounce: 0.18)
        move.keyPath = "position"
        move.fromValue = NSValue(point: pull)
        move.toValue = NSValue(point: .zero)
        for animation in [scale, move] {
            animation.duration = animation.settlingDuration
            animation.isAdditive = true
        }
        item.add(Self.frozen(scale), forKey: Self.key + ".scale")
        item.add(Self.frozen(move), forKey: Self.key + ".move")
        return true
    }

    /// A Gaussian blur over `item` for the move, its radius animated; only on layers without
    /// filters of their own, and taken off again once the move is over (`unblur`).
    private func blur(_ item: CALayer, from: Double, to: Double, duration: CFTimeInterval, begin: CFTimeInterval,
                      timing: CAMediaTimingFunction) {
        guard Self.blurRadius > 0 else { return }
        // Not over the glass: a filter over a backdrop (Liquid Glass widgets, the glass behind
        // them) takes away what it shows through, and taking the filter off again made the glass
        // click back in once the island had landed (seen on video, Dec 10).
        guard !Self.holdsGlass(item) else { return }
        if !Self.isOurs(item.filters) {
            guard (item.filters ?? []).isEmpty, let filter = Self.revealFilter() else { return }
            item.filters = [filter]
            blurred.append(Weak(layer: item))
        }
        let animation = CABasicAnimation(keyPath: "filters.\(Self.blurName).inputRadius")
        animation.fromValue = from
        animation.toValue = to
        animation.duration = duration
        animation.timingFunction = timing
        animation.beginTime = begin
        animation.fillMode = .both
        animation.isRemovedOnCompletion = false
        item.add(Self.frozen(animation), forKey: Self.key + ".blur")
    }

    /// The render server's own Gaussian blur (`CAFilter`, as SwiftUI's `.blur` and the island's
    /// backdrop use): `CIGaussianBlur` on the items cost two to four dropped frames in each open and
    /// close (60 fps recordings, blur against none back to back, Dec 10).
    static func revealFilter() -> NSObject? {
        guard let filterClass = NSClassFromString("CAFilter") as? NSObject.Type,
              let made = filterClass.perform(NSSelectorFromString("filterWithType:"), with: "gaussianBlur")?
                  .takeUnretainedValue() as? NSObject else { return nil }
        made.setValue(blurName, forKey: "name")
        made.setValue(0, forKey: "inputRadius")
        return made
    }

    /// Whether `filters` is exactly the reveal's blur.
    private static func isOurs(_ filters: [Any]?) -> Bool {
        guard let filters, filters.count == 1 else { return false }
        return ((filters[0] as AnyObject).value(forKey: "name") as? String) == blurName
    }

    /// Whether `layer` or one under it draws what is behind the window (glass).
    private static func holdsGlass(_ layer: CALayer, depth: Int = 0) -> Bool {
        if layer.backgroundFilters?.isEmpty == false { return true }
        let kind = String(describing: type(of: layer))
        if kind.contains("Backdrop") || kind.contains("Portal") { return true }
        guard depth < 8 else { return false }
        return layer.sublayers?.contains { holdsGlass($0, depth: depth + 1) } == true
    }

    /// The blurs off at `time`, the move over.
    private func unblur(after time: CFTimeInterval) {
        guard !blurred.isEmpty, LeanSpring.frozenTime == nil else { return }
        unblurring.schedule(after: max(0, time - CACurrentMediaTime()) + 0.05) { [weak self] in
            guard let self else { return }
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            for entry in self.blurred {
                guard let layer = entry.layer else { continue }
                layer.removeAnimation(forKey: Self.key + ".blur")
                if Self.isOurs(layer.filters) { layer.filters = nil }
            }
            CATransaction.commit()
            self.blurred = []
        }
    }

    /// `demo/freeze`: held at that moment, as the island's springs are.
    private static func frozen(_ animation: CAAnimation) -> CAAnimation {
        guard let time = LeanSpring.frozenTime else { return animation }
        animation.speed = 0
        animation.timeOffset = time
        animation.fillMode = .both
        animation.isRemovedOnCompletion = false
        return animation
    }

    /// The island's top centre in `item`'s parent: where the content converges.
    private func anchor(for item: CALayer) -> CGPoint? {
        guard let parent = item.superlayer, let host = hostingLayer,
              let mark = LeafLayers.marks[.contentBegin]?.view?.layer, let markParent = mark.superlayer else { return nil }
        let markY = parent.convert(mark.position, from: markParent).y
        let edges = [parent.convert(CGPoint(x: host.bounds.midX, y: 0), from: host),
                     parent.convert(CGPoint(x: host.bounds.midX, y: host.bounds.height), from: host)]
        // The top edge is the one beside the content's first mark (the content starts under the notch).
        return edges.min { abs($0.y - markY) < abs($1.y - markY) }
    }
}
