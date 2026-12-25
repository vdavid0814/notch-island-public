import AppKit
import SwiftUI

// The island's own context menu (asked for, Dec 2: "rebuild the menu from scratch").
//
// The system's menu (`.contextMenu`) did not follow the pointer: with NotchIsland in the background
// — as it always is — its highlight stayed on the row the pointer had left for a second and more.
// The system menu waits for mouse-moved events, and those reached the background app late. This
// one does not wait for them: while it is open, every frame of the display reads where the pointer
// is (`NSEvent.mouseLocation`, the window server's own position) and lights the row under it.
// Clicks still come as events, and nothing runs while no menu is open.

/// One row of an island menu: an action, or a divider between groups.
struct IslandMenuItem {
    enum Kind {
        case action(title: String, isEnabled: Bool, perform: @MainActor () -> Void)
        case divider
    }

    let kind: Kind

    init(_ title: String, systemImage: String? = nil, role: ButtonRole? = nil, isEnabled: Bool = true,
         perform: @escaping @MainActor () -> Void) {
        // The system's menus show these rows without symbols or a red title (macOS 27): neither here.
        kind = .action(title: title, isEnabled: isEnabled, perform: perform)
    }

    private init(kind: Kind) { self.kind = kind }

    static let divider = IslandMenuItem(kind: .divider)

    var isAction: Bool {
        if case .action(_, let isEnabled, _) = kind { return isEnabled }
        return false
    }
}

@resultBuilder
enum IslandMenuBuilder {
    static func buildExpression(_ item: IslandMenuItem) -> [IslandMenuItem] { [item] }
    static func buildExpression(_ items: [IslandMenuItem]) -> [IslandMenuItem] { items }
    static func buildBlock(_ parts: [IslandMenuItem]...) -> [IslandMenuItem] { parts.flatMap { $0 } }
    static func buildOptional(_ part: [IslandMenuItem]?) -> [IslandMenuItem] { part ?? [] }
    static func buildEither(first part: [IslandMenuItem]) -> [IslandMenuItem] { part }
    static func buildEither(second part: [IslandMenuItem]) -> [IslandMenuItem] { part }
    static func buildArray(_ parts: [[IslandMenuItem]]) -> [IslandMenuItem] { parts.flatMap { $0 } }
}

extension View {
    /// The island's context menu on this view: opened by a right-click or a ⌃-click on it. The
    /// smallest view under the click with a menu wins, as with nested `.contextMenu`s. The rows are
    /// built when the menu opens.
    /// `isEnabled: false` (a picture of the view, a preview): no menu, and nothing added — a picture
    /// rendered off screen cannot draw the anchor's AppKit view.
    func islandMenu(isEnabled: Bool = true, @IslandMenuBuilder _ items: @escaping @MainActor () -> [IslandMenuItem]) -> some View {
        background {
            if isEnabled { IslandMenuAnchor(items: items).allowsHitTesting(false) }
        }
    }
}

/// Marks where a view with a menu lies in its window (`IslandMenus` hit-tests these).
private struct IslandMenuAnchor: NSViewRepresentable {
    let items: @MainActor () -> [IslandMenuItem]

    func makeNSView(context: Context) -> IslandMenuAnchorView {
        let view = IslandMenuAnchorView()
        IslandMenus.shared.register(view)
        return view
    }

    func updateNSView(_ view: IslandMenuAnchorView, context: Context) {
        view.items = items
    }

    static func dismantleNSView(_ view: IslandMenuAnchorView, coordinator: ()) {
        IslandMenus.shared.unregister(view)
    }
}

final class IslandMenuAnchorView: NSView {
    var items: (@MainActor () -> [IslandMenuItem])?
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

// MARK: - Opening, following, closing

@MainActor final class IslandMenus {
    static let shared = IslandMenus()

    /// Told when a menu opens and closes: the island stays open meanwhile (`IslandController`).
    var onOpenChange: ((Bool) -> Void)?

    private let anchors = NSHashTable<IslandMenuAnchorView>.weakObjects()
    /// The right-click and ⌃-click watch, for as long as the app runs (local: no wake-ups of its own).
    private var triggerMonitor: Any?
    /// While a menu is open: its releases, keys, and clicks anywhere else.
    private var openMonitors: [Any] = []
    private var current: OpenMenu?

    private struct OpenMenu {
        let panel: IslandMenuPanel
        let openedAt: TimeInterval
        let openedAtPoint: CGPoint
        /// The button whose release may pick a row (drag-and-release, as the system's menus).
        let releaseType: NSEvent.EventType
    }

    var isOpen: Bool { current != nil }

    func register(_ view: IslandMenuAnchorView) {
        anchors.add(view)
        guard triggerMonitor == nil else { return }
        triggerMonitor = NSEvent.addLocalMonitorForEvents(matching: [.rightMouseDown, .leftMouseDown, .otherMouseDown]) { [weak self] event in
            self?.mouseDown(event) ?? event
        }
    }

    func unregister(_ view: IslandMenuAnchorView) {
        anchors.remove(view)
    }

    private func mouseDown(_ event: NSEvent) -> NSEvent? {
        if let current {
            if event.window === current.panel { return event }
            close()
            // A click elsewhere in the app closes the menu and does nothing else, as the system's
            // menus; a right-click opens the menu of what it is on.
            guard Self.opensMenu(event) else { return nil }
        }
        guard Self.opensMenu(event), let window = event.window,
              let items = items(at: event.locationInWindow, in: window) else { return event }
        open(items, at: NSEvent.mouseLocation, on: window.screen ?? NSScreen.main,
             releaseType: event.type == .rightMouseDown ? .rightMouseUp : .leftMouseUp)
        return nil
    }

    private static func opensMenu(_ event: NSEvent) -> Bool {
        event.type == .rightMouseDown
            || (event.type == .leftMouseDown && event.modifierFlags.intersection(.deviceIndependentFlagsMask).contains(.control))
    }

    /// The rows of the smallest shown view with a menu under `point` (window coordinates).
    private func items(at point: CGPoint, in window: NSWindow) -> [IslandMenuItem]? {
        let hits = anchors.allObjects.compactMap { anchor -> (CGFloat, IslandMenuAnchorView)? in
            guard anchor.window === window, Self.isShown(anchor) else { return nil }
            let rect = anchor.convert(anchor.bounds, to: nil)
            return rect.contains(point) ? (rect.width * rect.height, anchor) : nil
        }
        for (_, anchor) in hits.sorted(by: { $0.0 < $1.0 }) {
            if let items = anchor.items?(), items.contains(where: \.isAction) { return items }
        }
        return nil
    }

    /// Not hidden, and not faded out by an ancestor (a kept page of the island lies hidden in place).
    private static func isShown(_ view: NSView) -> Bool {
        guard !view.isHiddenOrHasHiddenAncestor else { return false }
        var next: NSView? = view
        while let candidate = next {
            if candidate.alphaValue < 0.01 || (candidate.layer?.opacity ?? 1) < 0.01 { return false }
            next = candidate.superview
        }
        return true
    }

    private func open(_ items: [IslandMenuItem], at point: CGPoint, on screen: NSScreen?, releaseType: NSEvent.EventType) {
        let panel = IslandMenuPanel(items: items) { [weak self] index in self?.choose(index) }
        panel.place(at: point, on: screen)
        current = OpenMenu(panel: panel, openedAt: ProcessInfo.processInfo.systemUptime, openedAtPoint: point,
                           releaseType: releaseType)
        panel.orderFrontRegardless()
        panel.startFollowingPointer()
        installOpenMonitors()
        onOpenChange?(true)
    }

    private func installOpenMonitors() {
        let releases: NSEvent.EventTypeMask = [.rightMouseUp, .leftMouseUp, .keyDown]
        if let local = NSEvent.addLocalMonitorForEvents(matching: releases, handler: { [weak self] event in
            self?.openEvent(event) ?? event
        }) {
            openMonitors.append(local)
        }
        // Clicks in other apps close it; so does Esc while another app has the keyboard (seen only
        // with the Accessibility permission; the island's own keys come through the local monitor).
        if let global = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown, .keyDown],
                                                          handler: { [weak self] event in
            if event.type != .keyDown || event.keyCode == 53 { self?.close() }
        }) {
            openMonitors.append(global)
        }
    }

    private func openEvent(_ event: NSEvent) -> NSEvent? {
        guard let current else { return event }
        if event.type == .keyDown {
            switch event.keyCode {
            case 53: close()
            case 125: current.panel.moveHighlight(by: 1)
            case 126: current.panel.moveHighlight(by: -1)
            case 36, 76, 49: if let index = current.panel.highlighted { choose(index) }
            default: return event
            }
            return nil
        }
        guard event.type == current.releaseType else { return event }
        // Released at once where it was pressed: the menu stays open for a click. Dragged and
        // released: on a row, that row; anywhere else, the menu closes (as the system's menus).
        let now = NSEvent.mouseLocation
        let moved = hypot(now.x - current.openedAtPoint.x, now.y - current.openedAtPoint.y)
        let held = ProcessInfo.processInfo.systemUptime - current.openedAt
        guard event.window !== current.panel, moved > 4 || held > 0.35 else { return event.window === current.panel ? event : nil }
        if let index = current.panel.row(atScreenPoint: now) {
            choose(index)
        } else if !current.panel.frame.contains(now) {
            close()
        }
        return nil
    }

    private func choose(_ index: Int) {
        guard let current, case .action(_, true, let perform) = current.panel.items[index].kind else { return }
        close()
        // After the menu is gone, as the system's menus send their actions.
        DispatchQueue.main.async { MainActor.assumeIsolated { perform() } }
    }

    /// Closes the open menu, if any.
    func close() {
        guard let current else { return }
        self.current = nil
        for monitor in openMonitors { NSEvent.removeMonitor(monitor) }
        openMonitors.removeAll()
        current.panel.stopFollowingPointer()
        current.panel.orderOut(nil)
        onOpenChange?(false)
    }
}

// MARK: - The menu's window

/// What the menu looks like and where its rows are, in one place: the view draws by these numbers
/// and the pointer is matched against them. Measured on macOS 27's own menu over the shelf.
private enum IslandMenuMetrics {
    static let padding: CGFloat = 5
    static let rowHeight: CGFloat = 24
    static let dividerHeight: CGFloat = 11
    static let highlightInset: CGFloat = 5
    static let textInset: CGFloat = 15
    static let cornerRadius: CGFloat = 12
    static let highlightRadius: CGFloat = 6
    static let minimumWidth: CGFloat = 160
    static var font: NSFont { .menuFont(ofSize: 0) }

    static func height(of item: IslandMenuItem) -> CGFloat {
        if case .divider = item.kind { return dividerHeight }
        return rowHeight
    }
}

@Observable @MainActor private final class IslandMenuState {
    var highlighted: Int?
}

final class IslandMenuPanel: NSPanel {
    let items: [IslandMenuItem]
    private let state = IslandMenuState()
    private let choose: (Int) -> Void
    /// Each row's top, from the menu's top.
    private let tops: [CGFloat]
    private var link: CADisplayLink?
    private var lastPlace: CGPoint?

    var highlighted: Int? { state.highlighted }

    init(items: [IslandMenuItem], choose: @escaping (Int) -> Void) {
        self.items = items
        self.choose = choose
        var y = IslandMenuMetrics.padding
        tops = items.map { item in
            defer { y += IslandMenuMetrics.height(of: item) }
            return y
        }
        let height = y + IslandMenuMetrics.padding
        let font = IslandMenuMetrics.font
        let widest = items.compactMap { item -> CGFloat? in
            guard case .action(let title, _, _) = item.kind else { return nil }
            return (title as NSString).size(withAttributes: [.font: font]).width
        }.max() ?? 0
        let width = max(IslandMenuMetrics.minimumWidth, ceil(widest) + 2 * IslandMenuMetrics.textInset + 24)
        super.init(contentRect: NSRect(x: 0, y: 0, width: width, height: height),
                   styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        level = .popUpMenu
        isOpaque = false
        backgroundColor = .clear
        // Liquid Glass draws its own shadow (as the island's panel).
        hasShadow = false
        appearance = NSAppearance(named: .darkAqua)
        animationBehavior = .none
        isReleasedWhenClosed = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle, .transient]

        let host = IslandMenuHost(rootView: IslandMenuView(items: items, tops: tops, state: state, width: width, height: height))
        host.frame = NSRect(x: 0, y: 0, width: width, height: height)
        host.onRelease = { [weak self] point in
            guard let self, let index = self.row(at: point) else { return }
            self.choose(index)
        }
        contentView = host
    }

    /// Liquid Glass is live only in a window with the active appearance; the app is in the
    /// background, so the menu answers AppKit's own query as the island's panel does
    /// (`IslandPanel`, AppKit SPI): without it the glass fell back to a flat fill.
    @objc(_hasActiveAppearanceIgnoringKeyFocus) private func menuHasActiveAppearanceIgnoringKeyFocus() -> Bool { true }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    /// Top-left corner at `point` (screen), as the system's menus; above it or to its left where the
    /// screen ends.
    func place(at point: CGPoint, on screen: NSScreen?) {
        let size = frame.size
        var origin = CGPoint(x: point.x + 1, y: point.y - size.height - 1)
        if let bounds = screen?.frame {
            if origin.y < bounds.minY + 4 { origin.y = min(point.y + 1, bounds.maxY - size.height) }
            if origin.x + size.width > bounds.maxX - 4 { origin.x = point.x - size.width - 1 }
            origin.x = max(origin.x, bounds.minX + 4)
        }
        setFrameOrigin(origin)
    }

    // MARK: Following the pointer

    /// Every frame while it is open: the row under the pointer, read from the window server.
    func startFollowingPointer() {
        guard link == nil, let view = contentView else { return }
        let link = view.displayLink(target: self, selector: #selector(followPointer))
        link.add(to: .main, forMode: .common)
        self.link = link
        followPointer()
    }

    func stopFollowingPointer() {
        link?.invalidate()
        link = nil
    }

    /// Only as it moves: a row the keys chose stays under a pointer at rest.
    @objc private func followPointer() {
        let place = NSEvent.mouseLocation
        guard place != lastPlace else { return }
        lastPlace = place
        let row = row(atScreenPoint: place)
        if row != state.highlighted { state.highlighted = row }
    }

    /// The enabled row under a point on the screen.
    func row(atScreenPoint point: CGPoint) -> Int? {
        guard frame.contains(point) else { return nil }
        return row(at: CGPoint(x: point.x - frame.minX, y: frame.maxY - point.y))
    }

    /// The enabled row at a point measured from the menu's top-left corner.
    private func row(at point: CGPoint) -> Int? {
        guard point.x >= 0, point.x <= frame.width else { return nil }
        for (index, top) in tops.enumerated() where point.y >= top && point.y < top + IslandMenuMetrics.height(of: items[index]) {
            return items[index].isAction ? index : nil
        }
        return nil
    }

    /// The keyboard's ↑ and ↓: the next enabled row.
    func moveHighlight(by step: Int) {
        let enabled = items.indices.filter { items[$0].isAction }
        guard !enabled.isEmpty else { return }
        guard let now = state.highlighted, let at = enabled.firstIndex(of: now) else {
            state.highlighted = step > 0 ? enabled.first : enabled.last
            return
        }
        state.highlighted = enabled[(at + step + enabled.count) % enabled.count]
    }
}

/// The menu's content: clicks are read here (the app is in the background: the first click counts).
private final class IslandMenuHost: NSHostingView<IslandMenuView> {
    /// A release in the menu, measured from its top-left corner.
    var onRelease: ((CGPoint) -> Void)?

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseDown(with event: NSEvent) {}
    override func rightMouseDown(with event: NSEvent) {}

    override func mouseUp(with event: NSEvent) { release(event) }
    override func rightMouseUp(with event: NSEvent) { release(event) }

    private func release(_ event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        onRelease?(CGPoint(x: point.x, y: isFlipped ? point.y : bounds.height - point.y))
    }
}

private struct IslandMenuView: View {
    let items: [IslandMenuItem]
    let tops: [CGFloat]
    let state: IslandMenuState
    let width: CGFloat
    let height: CGFloat

    var body: some View {
        ZStack(alignment: .topLeading) {
            if let index = state.highlighted {
                RoundedRectangle(cornerRadius: IslandMenuMetrics.highlightRadius, style: .continuous)
                    .fill(Color(nsColor: .controlAccentColor))
                    .frame(width: width - 2 * IslandMenuMetrics.highlightInset, height: IslandMenuMetrics.rowHeight)
                    .offset(x: IslandMenuMetrics.highlightInset, y: tops[index])
            }
            ForEach(items.indices, id: \.self) { index in
                row(index)
                    .frame(width: width, height: IslandMenuMetrics.height(of: items[index]), alignment: .leading)
                    .offset(y: tops[index])
            }
        }
        .frame(width: width, height: height, alignment: .topLeading)
        // The system's menu glass: Liquid Glass, as the island's own (macOS 27's menus are glass).
        .glassEffect(.regular, in: .rect(cornerRadius: IslandMenuMetrics.cornerRadius, style: .continuous))
        // No animation: the highlight is where the pointer is, at once.
        .transaction { $0.animation = nil }
    }

    @ViewBuilder private func row(_ index: Int) -> some View {
        switch items[index].kind {
        case .divider:
            Rectangle()
                .fill(Color.white.opacity(0.14))
                .frame(height: 1)
                .padding(.horizontal, IslandMenuMetrics.textInset)
        case .action(let title, let isEnabled, _):
            Text(title)
                .font(Font(IslandMenuMetrics.font))
                .foregroundStyle(isEnabled ? Color.white : Color.white.opacity(0.3))
                .lineLimit(1)
                .padding(.horizontal, IslandMenuMetrics.textInset)
        }
    }
}
