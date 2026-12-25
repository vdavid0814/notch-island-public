import AppKit
import QuartzCore
import SwiftUI

/// Where the pointer is over this view, read from the window server (`NSEvent.mouseLocation`) every
/// frame while it is over it — as the island's own menus follow it (`IslandMenu`), because SwiftUI's
/// hover trails the real pointer while the app is inactive. Mouse-move monitors and a tracking area
/// notice the pointer arriving; the display link runs only while it is over the view, so a pointer
/// elsewhere costs nothing. Clicks, drags and scrolls pass through to the views underneath.
///
/// Only while its page is shown: the panel is kept after it has closed (`IslandContentStack.keptPage`)
/// and its other pages lie built under the shown one, all of them only transparent. A pointer resting
/// where the shelf's files would be was read at every frame of the display there, and every move of it
/// anywhere on the Mac woke the app twice.
struct PointerFollower: View {
    /// Slack around the view that still counts as over it.
    var margin: CGFloat = 0
    /// The pointer in the view's own coordinates (top-left origin), nil when it is away. Called on
    /// changes only.
    let onChange: (CGPoint?) -> Void

    @Environment(\.panelHiding) private var panelHiding
    @Environment(\.panelPageShown) private var pageShown

    var body: some View {
        PointerFollowerHost(margin: margin, isShown: panelHiding?.isHidden != true && pageShown?.isShown != false, onChange: onChange)
    }
}

private struct PointerFollowerHost: NSViewRepresentable {
    let margin: CGFloat
    let isShown: Bool
    let onChange: (CGPoint?) -> Void

    func makeNSView(context: Context) -> PointerFollowerView {
        let view = PointerFollowerView()
        updateNSView(view, context: context)
        return view
    }

    func updateNSView(_ view: PointerFollowerView, context: Context) {
        view.margin = margin
        view.onChange = onChange
        view.isShown = isShown
    }

    static func dismantleNSView(_ view: PointerFollowerView, coordinator: ()) {
        view.stop()
    }
}

final class PointerFollowerView: NSView {
    var margin: CGFloat = 0
    var onChange: ((CGPoint?) -> Void)?
    /// Its page is on screen (not kept, transparent): only then is the pointer watched.
    var isShown = false {
        didSet {
            guard isShown != oldValue else { return }
            if isShown {
                guard window != nil else { return }
                install()
                // A pointer already there is told without having to move: a turn later, not in the
                // middle of the update that shows the page (`report` changes the page's state).
                DispatchQueue.main.async { [weak self] in self?.follow() }
            } else {
                unwatch()
                // What lies under the pointer stays lit while the page fades out, and is not still lit
                // when it is next shown.
                guard last != nil else { return }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
                    guard let self, !self.isShown else { return }
                    self.report(nil)
                }
            }
        }
    }

    private(set) var monitors: [Any] = []
    private var link: CADisplayLink?
    private var last: CGPoint?

    override var isFlipped: Bool { true }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window == nil {
            stop()
        } else if isShown {
            install()
            follow()
        }
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        for area in trackingAreas { removeTrackingArea(area) }
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
                                       owner: self))
    }

    override func mouseEntered(with event: NSEvent) { follow() }
    override func mouseExited(with event: NSEvent) { follow() }

    func stop() {
        unwatch()
        report(nil)
    }

    private func unwatch() {
        for monitor in monitors { NSEvent.removeMonitor(monitor) }
        monitors.removeAll()
        link?.invalidate()
        link = nil
    }

    private func install() {
        guard monitors.isEmpty else { return }
        let events: NSEvent.EventTypeMask = [.mouseMoved, .leftMouseDragged]
        // Global: moves the window server hands to other apps while this one is inactive.
        if let global = NSEvent.addGlobalMonitorForEvents(matching: events, handler: { [weak self] _ in
            self?.follow()
        }) {
            monitors.append(global)
        }
        if let local = NSEvent.addLocalMonitorForEvents(matching: events, handler: { [weak self] event in
            self?.follow()
            return event
        }) {
            monitors.append(local)
        }
    }

    /// Reads the pointer; over the view, keeps reading it every frame until it leaves.
    @objc private func follow() {
        guard isShown else { return }
        let point = pointer()
        report(point)
        if point == nil {
            link?.invalidate()
            link = nil
        } else if link == nil {
            let link = displayLink(target: self, selector: #selector(follow))
            link.add(to: .main, forMode: .common)
            self.link = link
        }
    }

    private func pointer() -> CGPoint? {
        guard let window, !isHiddenOrHasHiddenAncestor else { return nil }
        let point = convert(window.convertPoint(fromScreen: NSEvent.mouseLocation), from: nil)
        return bounds.insetBy(dx: -margin, dy: -margin).contains(point) ? point : nil
    }

    private func report(_ point: CGPoint?) {
        guard point != last else { return }
        last = point
        onChange?(point)
    }

    /// A monitor left installed would keep delivering events for the rest of the process.
    isolated deinit {
        for monitor in monitors { NSEvent.removeMonitor(monitor) }
        link?.invalidate()
    }
}
