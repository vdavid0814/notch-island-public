import AppKit

/// Whether the pointer only lies where a banner has come up, untouched: whoever has gone, or types, is not on the banner.
///
/// Without this a question or an event came up under a pointer left there, was held by it for as long as nobody came, and
/// kept all after it away (an event about to start, seen Dec 24). The pointer counts from its first real move on.
final class PointerRest {
    /// Points the hand on the desk moves it by without its being meant.
    nonisolated static let slack: CGFloat = 3
    /// Seconds without a move after which it lies still.
    nonisolated static let still: TimeInterval = 1.5

    /// Its first move since.
    var moved: () -> Void = {}
    var location: () -> CGPoint = { NSEvent.mouseLocation }
    var sinceMove: () -> TimeInterval = { CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: .mouseMoved) }

    private(set) var isResting = false
    private var banner: BannerKind?
    private var origin = CGPoint.zero
    private var monitors: [Any] = []

    /// The banner shown now; nil: none. One replaced by its like goes on.
    func shows(_ kind: BannerKind?) {
        guard kind != banner else { return }
        banner = kind
        isResting = kind != nil && sinceMove() > Self.still
        origin = location()
    }

    /// Looks for the move only while it matters: with the pointer on the banner.
    func watch(_ isNeeded: Bool) {
        let isNeeded = isNeeded && isResting
        guard isNeeded != !monitors.isEmpty else { return }
        monitors.forEach(NSEvent.removeMonitor)
        monitors = []
        guard isNeeded else { return }
        let events: NSEvent.EventTypeMask = [.mouseMoved, .leftMouseDragged]
        monitors = [NSEvent.addGlobalMonitorForEvents(matching: events) { [weak self] _ in MainActor.assumeIsolated { self?.look() } },
                    NSEvent.addLocalMonitorForEvents(matching: events) { [weak self] event in
                        MainActor.assumeIsolated { self?.look() }
                        return event
                    }].compactMap { $0 }
    }

    func look() {
        let now = location()
        guard isResting, hypot(now.x - origin.x, now.y - origin.y) > Self.slack else { return }
        isResting = false
        watch(false)
        moved()
    }
}
