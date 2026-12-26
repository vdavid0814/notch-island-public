import AppKit
import QuartzCore

/// The live row's pulsing dot, drawn in a small window of its own right above the island's while the panel stands still.
///
/// Whatever changes in the island's window has the window server render the panel's glass again, all of it: six points fading
/// in and out cost ~650 mW for as long as an agent worked and the panel was open (measured, Dec 26). In a window above it
/// the same dot, at the same pace, leaves the glass alone.
///
/// Both dots run the same animation from the same moment, and they change places in one Core Animation transaction, so
/// nothing is seen of it. Before anything moves the island (`IslandWindowController.willTransition`), and whenever the row is
/// found somewhere else, the dot is the island's own again (`land`).
@MainActor final class FloatingDot {
    static let shared = FloatingDot()

    /// How long the row has to have stood still: past the longest opening.
    static let restBefore: TimeInterval = 1.2
    /// Room round the dot for its halo.
    static let margin: CGFloat = 4

    private weak var host: PulsingDotView?
    private var window: NSPanel?
    private let floating = CALayer()
    private let resting = DelayedAction()
    private(set) var isFloating = false
    /// The dot's animation, off the island's own layer while the other one is seen: hidden, a layer still animating has the
    /// glass rendered all the same (measured). With its beginning in it, so put back it goes on where the other one is.
    private var pulse: CAAnimation?
    private var observers: [any NSObjectProtocol] = []

    /// `view`'s dot is the one in the window now.
    func isAway(_ view: PulsingDotView) -> Bool { isFloating && host === view }

    /// The row's dot is on screen, or has been laid out again.
    func look(at view: PulsingDotView) {
        if host !== view {
            land()
            host = view
        }
        guard isFloating else { return rest() }
        if window?.frame != Self.frame(of: view) { land(); rest() } else { draw(view) }
    }

    /// After each of the island's layout passes.
    func follow() {
        guard let host else { return }
        if isFloating { look(at: host) }
    }

    func leave(_ view: PulsingDotView) {
        guard host === view else { return }
        land()
        resting.cancel()
        host = nil
    }

    /// The island's own dot again, at once.
    func land() {
        guard isFloating else { return }
        isFloating = false
        observers.forEach(NotificationCenter.default.removeObserver)
        observers = []
        swap(floats: false)
        // Empty now; away once the island's own dot is on screen. (No flush here: this may be in the middle of SwiftUI's update.)
        DispatchQueue.main.async { [weak self] in
            guard let self, !self.isFloating, let window = self.window else { return }
            window.parent?.removeChildWindow(window)
            window.orderOut(nil)
        }
    }

    /// Something is about to move the island: back, and up again once it has stood still.
    func islandMoves() {
        land()
        if host != nil { rest() }
    }

    private func rest() {
        resting.schedule(after: Self.restBefore) { [weak self] in self?.lift() }
    }

    private func lift() {
        guard !isFloating, let host, let parent = host.window as? IslandPanel, parent.isVisible, parent.isOnActiveSpace,
              let pulse = host.dot.animation(forKey: PulsingDot.key), pulse.beginTime > 0,
              Self.isPlain(host), let frame = Self.frame(of: host) else { return }
        let window = window ?? Self.makeWindow()
        self.window = window
        self.pulse = pulse
        if floating.superlayer == nil { window.contentView?.layer?.addSublayer(floating) }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        floating.isHidden = true
        floating.contentsScale = parent.backingScaleFactor
        window.contentView?.layer?.contentsScale = parent.backingScaleFactor
        floating.removeAnimation(forKey: PulsingDot.key)
        floating.add(pulse, forKey: PulsingDot.key)
        CATransaction.commit()
        draw(host)
        window.setFrame(frame, display: false)
        window.level = parent.level
        parent.addChildWindow(window, ordered: .above)
        guard window.isOnActiveSpace else {
            parent.removeChildWindow(window)
            window.orderOut(nil)
            return
        }
        isFloating = true
        for name in [NSWindow.didMoveNotification, NSWindow.didResizeNotification, NSWindow.didChangeOcclusionStateNotification,
                     NSWindow.didChangeBackingPropertiesNotification] {
            observers.append(NotificationCenter.default.addObserver(forName: name, object: parent, queue: nil) { _ in
                MainActor.assumeIsolated { FloatingDot.shared.islandMoves() }
            })
        }
        // The window is on screen, empty, before the dot changes over.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in
            MainActor.assumeIsolated {
                guard let self, self.isFloating else { return }
                self.swap(floats: true)
            }
        }
    }

    /// One of the two is seen, changed in one transaction.
    private func swap(floats: Bool) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        floating.isHidden = !floats
        if let dot = host?.dot {
            dot.isHidden = floats
            if floats { dot.removeAnimation(forKey: PulsingDot.key) } else if let pulse, dot.animation(forKey: PulsingDot.key) == nil {
                dot.add(pulse, forKey: PulsingDot.key)
            }
        }
        if !floats { floating.removeAnimation(forKey: PulsingDot.key) }
        CATransaction.commit()
    }

    private func draw(_ view: PulsingDotView) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        let side = view.dot.bounds.width
        floating.frame = CGRect(x: Self.margin, y: Self.margin, width: side, height: side)
        floating.cornerRadius = view.dot.cornerRadius
        floating.backgroundColor = view.dot.backgroundColor
        // What `GlassLegibility` puts under the island's content.
        floating.shadowColor = .black
        floating.shadowOffset = .zero
        floating.shadowRadius = GlassLegibility.radius
        floating.shadowOpacity = Float(view.halo)
        floating.shadowPath = CGPath(ellipseIn: floating.bounds, transform: nil)
        CATransaction.commit()
    }

    private static func frame(of view: PulsingDotView) -> CGRect? {
        guard let window = view.window else { return nil }
        return window.convertToScreen(view.convert(view.bounds, to: nil)).insetBy(dx: -margin, dy: -margin)
    }

    /// Fully shown, where it lies: nothing round it is transparent, moving or being faded.
    private static func isPlain(_ view: PulsingDotView) -> Bool {
        var layer = view.layer
        while let current = layer {
            guard !current.isHidden, current.opacity == 1, current.animationKeys()?.isEmpty != false else { return false }
            layer = current.superlayer
        }
        return true
    }

    private static func makeWindow() -> NSPanel {
        let window = NSPanel(contentRect: CGRect(x: 0, y: 0, width: 14, height: 14), styleMask: [.borderless, .nonactivatingPanel],
                             backing: .buffered, defer: false)
        window.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.hidesOnDeactivate = false
        window.animationBehavior = .none
        window.isReleasedWhenClosed = false
        window.isExcludedFromWindowsMenu = true
        // Clicks and the pointer are the row's under it.
        window.ignoresMouseEvents = true
        window.setAccessibilityElement(false)
        let content = NSView()
        content.wantsLayer = true
        window.contentView = content
        return window
    }
}

/// The view behind `PulsingDot`.
final class PulsingDotView: NSView {
    let dot = CALayer()
    /// It may leave for a window of its own (`FloatingDot`).
    var floats = false
    /// How dark the island's halo round it is (`GlassLegibility`).
    var halo = 0.0
    /// When its fade began: put back, it is where it would have been.
    let began = CACurrentMediaTime()
    /// Its panel is hidden, and has been for longer than it takes to close: the fade is off. Unseen it had the window server
    /// render whatever the island showed instead, all of it (a question's card: 137 mW against 5, measured, Dec 26).
    private(set) var isQuiet = false
    private var isUnseen: Bool?
    private let quieting = DelayedAction()

    /// `changed` once the fade is to go; it is back at once.
    func hide(_ hidden: Bool, changed: @escaping @MainActor () -> Void) {
        guard hidden != isUnseen else { return }
        let isFirst = isUnseen == nil
        isUnseen = hidden
        guard hidden, !isFirst else {
            quieting.cancel()
            isQuiet = hidden
            return
        }
        quieting.schedule(after: FloatingDot.restBefore) { [weak self] in
            self?.isQuiet = true
            changed()
        }
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard floats else { return }
        if window == nil { FloatingDot.shared.leave(self) } else { FloatingDot.shared.look(at: self) }
    }
}
