import AppKit
import QuartzCore
import SwiftUI

/// Where the pointer is over this view, read from the window server (`NSEvent.mouseLocation`) every
/// frame while it is over it — as the island's own menus follow it (`IslandMenu`), because SwiftUI's
/// hover trails the real pointer while the app is inactive. Mouse-move monitors and a tracking area
/// notice the pointer arriving; the display link runs only while it is over the view, so a pointer
/// elsewhere costs nothing. Clicks, drags and scrolls pass through to the views underneath.
struct PointerFollower: NSViewRepresentable {
    /// Slack around the view that still counts as over it.
    var margin: CGFloat = 0
    /// The pointer in the view's own coordinates (top-left origin), nil when it is away. Called on
    /// changes only.
    let onChange: (CGPoint?) -> Void

    func makeNSView(context: Context) -> PointerFollowerView {
        let view = PointerFollowerView()
        view.margin = margin
        view.onChange = onChange
        return view
    }

    func updateNSView(_ view: PointerFollowerView, context: Context) {
        view.margin = margin
        view.onChange = onChange
    }

    static func dismantleNSView(_ view: PointerFollowerView, coordinator: ()) {
        view.stop()
    }
}

final class PointerFollowerView: NSView {
    var margin: CGFloat = 0
    var onChange: ((CGPoint?) -> Void)?

    private var monitors: [Any] = []
    private var link: CADisplayLink?
    private var last: CGPoint?

    override var isFlipped: Bool { true }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window == nil {
            stop()
        } else {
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
        for monitor in monitors { NSEvent.removeMonitor(monitor) }
        monitors.removeAll()
        link?.invalidate()
        link = nil
        report(nil)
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
