import AppKit
import SwiftUI

/// The tour's step on the island itself (`TourFocus.usageEnergy`): Settings closed, the island open
/// on the tour's page and kept open, the rest of the screen blurred and dimmed, the blur easing off
/// from a little outside the island; the island itself blurred less, by its own views (its header
/// and widgets, `islandBlur`), its Usage by App not at all. (The material's mask only mixes it
/// with what is under it: half of it was the screen sharp under a haze, not a lighter blur.) Over the widget's title a
/// ring and a button of the tour's (the panel takes every click): a click switches the widget as
/// its own title does (`AppModel.tourSwitchMeasure`), and after a while to look the tour goes on
/// in Settings.
final class TourIslandPanel: NSPanel {
    private static var current: TourIslandPanel?

    private let model: AppModel
    private let blur = NSVisualEffectView()
    private let host = NSHostingView(rootView: AnyView(EmptyView()))
    /// The island's parts as last drawn round, in the panel's points from its top left.
    private var spots: TourIslandSpots?
    /// Measured once already the same: the island has stopped moving.
    private var measured: TourIslandSpots?
    /// Since when it has looked for the island; and what Usage by App showed as it began.
    private let started = Date()
    private var energyBefore: Bool?

    /// How far in from the island's edge the screen's blur eases off (from just outside it: the
    /// screen round it all blurred); the island's own blur, and how much what is blurred on it fades.
    static let fade: CGFloat = 26
    static let islandBlur: CGFloat = 3
    static let islandFade: Double = 0.55

    static func show(model: AppModel) {
        guard current == nil else { return }
        let panel = TourIslandPanel(model: model)
        current = panel
        panel.follow()
    }

    static func hide() {
        guard let panel = current else { return }
        current = nil
        panel.ignoresMouseEvents = true
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.35
            panel.animator().alphaValue = 0
        } completionHandler: {
            MainActor.assumeIsolated {
                panel.orderOut(nil)
                panel.contentView = nil
            }
        }
    }

    private init(model: AppModel) {
        self.model = model
        super.init(contentRect: NSScreen.main?.frame ?? .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered,
                   defer: false)
        // Over the island. Set after isFloatingPanel, which puts the level back to floating.
        isFloatingPanel = true
        level = NSWindow.Level(rawValue: IslandPanel.coveringLevel.rawValue + 1)
        backgroundColor = .clear
        isOpaque = false
        hasShadow = false
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        // Unseen until the island has opened: no clicks till then.
        ignoresMouseEvents = true
        alphaValue = 0
        blur.blendingMode = .behindWindow
        blur.material = .fullScreenUI
        blur.state = .active
        host.sizingOptions = []
        host.safeAreaRegions = []
        // Beside the blur, not in it: its mask would hide the ring over the island too.
        let content = NSView(frame: CGRect(origin: .zero, size: frame.size))
        for view in [blur, host] as [NSView] {
            view.frame = content.bounds
            view.autoresizingMask = [.width, .height]
            content.addSubview(view)
        }
        contentView = content
    }

    // Clicks only: the keyboard stays where it was.
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    /// The island's parts found and drawn round, again as they change (the title's width as it
    /// switches), till the panel goes; and Usage by App switched on the island itself.
    private func follow() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
            guard let self, Self.current === self else { return }
            self.redraw()
            self.noteSwitch()
            self.passOverIsland()
            self.follow()
        }
    }

    /// Switched by its own title (where the tour's ring is not there to click): the step is done.
    private func noteSwitch() {
        guard let widget = model.tourStore(for: .usageEnergy).board.first(of: .appUsage) else { return }
        let energy = AppUsageWidget.showsEnergy(widget)
        guard let before = energyBefore else { return energyBefore = energy }
        if energy != before { model.tourMeasureSwitched() }
    }

    /// Without the ring, the island takes the clicks (its own title switches it); the rest of the
    /// screen is the panel's.
    private func passOverIsland() {
        guard let spots, spots.title == nil, let screen = screen else {
            if spots != nil, ignoresMouseEvents { ignoresMouseEvents = false }
            return
        }
        let mouse = NSEvent.mouseLocation
        let point = CGPoint(x: mouse.x - screen.frame.minX, y: screen.frame.maxY - mouse.y)
        let over = spots.island.contains(point)
        if ignoresMouseEvents != over { ignoresMouseEvents = over }
    }

    private func redraw() {
        // The island's page, and on it the widget and its title where its board has drawn them
        // (a board not drawn again yet for the step has not: the panel shows without the ring then).
        guard let (board, window) = TourAnchorView.onIsland(.board),
              let screen = window.screen ?? NSScreen.screens.first(where: { $0.frame.intersects(board) }) else { return }
        let widget = TourAnchorView.onIsland(.onBoard(.appUsage), in: window)?.rect
        let title = TourAnchorView.onIsland(.part(.usageEnergy), in: window)?.rect
        let frame = screen.frame
        let local = { (rect: CGRect) in
            CGRect(x: rect.minX - frame.minX, y: frame.maxY - rect.maxY, width: rect.width, height: rect.height)
        }
        // The island, up to the screen's top.
        let room = local(board)
        let island = CGRect(x: room.minX, y: 0, width: room.width, height: room.maxY)
        let next = TourIslandSpots(size: frame.size, island: island, widget: widget.map(local), title: title.map(local))
        // Opening: drawn once it holds still (or after a while, whatever it does).
        defer { measured = next }
        guard next != spots, next == measured || (spots == nil && Date().timeIntervalSince(started) > 1.2) else { return }
        let first = spots == nil
        spots = next
        if self.frame != frame { setFrame(frame, display: false) }
        let mask = Self.mask(next)
        blur.maskImage = mask
        host.rootView = AnyView(TourIslandView(spots: next, mask: mask).environment(model))
        guard first else { return }
        orderFrontRegardless()
        ignoresMouseEvents = false
        passOverIsland()
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.5
            context.timingFunction = CAMediaTimingFunction(controlPoints: 0.22, 0.61, 0.36, 1)
            animator().alphaValue = 1
        }
    }

    /// Where the screen's blur is (opaque): all of it, easing off from just outside the island to
    /// none a little inside its edge.
    static func mask(_ spots: TourIslandSpots) -> NSImage {
        NSImage(size: spots.size, flipped: true) { _ in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            context.setBlendMode(.copy)
            context.setFillColor(gray: 0, alpha: 1)
            context.fill(CGRect(origin: .zero, size: spots.size))
            // Each ring nearer the island a little clearer than the one round it.
            let steps = 20
            for step in 0...steps {
                let t = CGFloat(step) / CGFloat(steps)
                let out = 4 - (fade + 4) * t
                let rect = spots.island.insetBy(dx: -out, dy: -out)
                context.setFillColor(gray: 0, alpha: 1 - t * t * (3 - 2 * t))
                let corner = max(4, 26 + out)
                context.addPath(CGPath(roundedRect: rect, cornerWidth: corner, cornerHeight: corner, transform: nil))
                context.fillPath()
            }
            return true
        }
    }
}

/// The island's parts the step works with, in the panel's points from its top left.
struct TourIslandSpots: Equatable {
    let size: CGSize
    let island: CGRect
    /// Usage by App and its title; nil where its board has not drawn them.
    let widget: CGRect?
    let title: CGRect?
}

/// Over the blurred screen: the dim (as much as the blur, by the same mask), a ring and the tour's
/// button over the widget's title, in the screen's middle what the widget shows and the pill once
/// it is switched, and End Tour.
private struct TourIslandView: View {
    let spots: TourIslandSpots
    let mask: NSImage

    @Environment(AppModel.self) private var model
    @State private var lifted = false
    @State private var beat = false
    @State private var nudges = 0

    var body: some View {
        ZStack(alignment: .topLeading) {
            Color.black.opacity(lifted ? 0.4 : 0)
                .mask { Image(nsImage: mask).resizable() }
                .contentShape(.rect)
                .onTapGesture { nudges += 1 }
            if let title = spots.title?.insetBy(dx: -6, dy: -4) { ring(title) }
            // In the screen's middle.
            words
                .frame(width: spots.size.width, height: spots.size.height)
                .opacity(lifted ? 1 : 0)
                .offset(y: lifted ? 0 : 12)
            TourEndButton { model.showTour(nil) }
                .offset(x: 24, y: spots.size.height - 64)
                .opacity(lifted ? 1 : 0)
        }
        .frame(width: spots.size.width, height: spots.size.height, alignment: .topLeading)
        .animation(.spring(duration: 0.45, bounce: 0.3), value: model.tour.choice)
        .environment(\.colorScheme, .dark)
        .onAppear {
            withAnimation(.spring(duration: 0.6, bounce: 0.18).delay(0.15)) { lifted = true }
            withAnimation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true).delay(0.6)) { beat = true }
        }
    }

    /// The title's switch, ringed: the click is the tour's, the widget under it switches.
    private func ring(_ title: CGRect) -> some View {
        Button { model.tourSwitchMeasure() } label: {
            Capsule()
                .fill(Color.white.opacity(0.001))
                .frame(width: title.width, height: title.height)
        }
        .buttonStyle(.plain)
        .overlay {
            Capsule()
                .strokeBorder(TourHeadline.gradient, lineWidth: 2.5)
                .shadow(color: .purple.opacity(beat ? 0.9 : 0.5), radius: beat ? 14 : 8)
                .padding(-4)
                .allowsHitTesting(false)
        }
        .tourIslandNudge(nudges)
        .offset(x: title.minX, y: title.minY)
        .opacity(lifted ? 1 : 0)
    }

    /// What the widget shows, what the button does; then the pill.
    private var words: some View {
        let headline = TourFocus.usageEnergy.headline
        return VStack(spacing: 14) {
            Text("\(headline.lead) \(Text(headline.highlight).foregroundStyle(TourHeadline.gradient))")
                .font(.system(size: 52, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
            if let line = headline.line {
                Text(line)
                    .font(.system(size: 19, weight: .medium))
                    .foregroundStyle(.white.opacity(0.8))
                    .frame(maxWidth: 560)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let choice = model.tour.choice {
                TourChoicePill(choice: choice, next: TourFocus.usageEnergy.next)
                    .transition(.scale(scale: 0.85).combined(with: .opacity))
            }
        }
        .multilineTextAlignment(.center)
        .shadow(color: .black.opacity(0.6), radius: 14)
        .background {
            RoundedRectangle(cornerRadius: 40, style: .continuous)
                .fill(.black.opacity(0.45))
                .padding(-18)
                .blur(radius: 22)
        }
        .allowsHitTesting(false)
    }
}

private extension View {
    /// A click beside the title: the ring swells a little and settles.
    func tourIslandNudge(_ nudges: Int) -> some View {
        keyframeAnimator(initialValue: CGFloat(1), trigger: nudges) { content, value in
            content.scaleEffect(value)
        } keyframes: { _ in
            KeyframeTrack {
                SpringKeyframe(1.12, duration: 0.14, spring: .snappy)
                SpringKeyframe(1, duration: 0.45, spring: .bouncy)
            }
        }
    }
}
