import AppKit

/// Force Touch trackpad feedback, named by what happened rather than by pattern.
///
/// `NSHapticFeedbackManager.defaultPerformer` already honours the input device, the accessibility
/// settings and the user's system preferences, and does nothing on hardware without a Force Touch
/// trackpad, so none of that is checked here. Each pulse is a real actuation with a small energy
/// cost, and pulses closer than ~80 ms are felt as one, hence the rate limit.
final class Haptics {
    nonisolated enum Event: Sendable {
        case open, close, tick, step, snap, drop, alert
        /// Two fingers turned the panel's page.
        case pageTurn
    }

    private let preferences: Preferences
    private var throttle = HapticThrottle()

    /// The app's, for controls that have no model at hand (`SliderTicks`): the last one made.
    private(set) static weak var current: Haptics?

    init(preferences: Preferences) {
        self.preferences = preferences
        Self.current = self
    }

    func play(_ event: Event) {
        guard preferences.hapticsEnabled, !Self.isFelt(event, sinceUp: Self.seconds(since: .leftMouseUp), sinceDown: Self.seconds(since: .leftMouseDown)) else { return }
        guard throttle.admit(event, at: ProcessInfo.processInfo.systemUptime) else { return }
        // Mid-swipe the system's performer gave nothing (Dec 14, felt): the trackpad's own actuator
        // clicks then, as it does under a force click.
        if event == .pageTurn, TrackpadActuator.click() { return }
        NSHapticFeedbackManager.defaultPerformer.perform(Self.pattern(for: event), performanceTime: .now)
    }

    private static func seconds(since type: CGEventType) -> TimeInterval {
        CGEventSource.secondsSinceLastEventType(.hidSystemState, eventType: type)
    }

    /// A press on a button is felt already: the trackpad clicks by itself, and a pulse for what the press did (a button's,
    /// the island opening or closing by it) was felt as a second one (Dec 24 2026, the user). So was a slider's step as it
    /// was clicked (Now Playing's line: the press, then the jump to it; Dec 25, the user). A drag's own pulses stay: they
    /// come with the button still down, past the press, or tell where something landed.
    nonisolated static func isFelt(_ event: Event, sinceUp: TimeInterval, sinceDown: TimeInterval) -> Bool {
        switch event {
        case .drop, .pageTurn: false
        // By a button (the arrows that move a page): the button is up again then, in a drag it is down.
        case .snap: sinceUp < click && sinceUp < sinceDown
        case .step: min(sinceUp, sinceDown) < press
        case .tick: sinceUp < click
        case .open, .close, .alert: min(sinceUp, sinceDown) < click
        }
    }

    /// Seconds after a click that count as its.
    nonisolated static let click: TimeInterval = 0.4
    /// Seconds after the button went down (or came up) that are the press itself, not a drag yet.
    nonisolated static let press: TimeInterval = 0.2

    nonisolated static func pattern(for event: Event) -> NSHapticFeedbackManager.FeedbackPattern {
        switch event {
        // Geometry landing somewhere: the island opening/closing or a tile snapping into place.
        case .open, .close, .snap, .pageTurn: .alignment
        // Discrete value steps (a volume key, a slider's step) and an accepted drop read as "one
        // notch further".
        case .tick, .step, .drop: .levelChange
        // Something that wants attention (timer done, charger, low battery).
        case .alert: .generic
        }
    }
}

/// Per-event rate limit.
///
/// Limiting per event rather than globally matters: a stream of volume ticks must never swallow the
/// open/close pulse that happens to land within the same 80 ms (a legacy bug). Ticks allow 40 ms
/// because a held key repeats at ~30 ms and every second step should still be felt; everything else
/// allows one pulse per 120 ms.
///
/// One moment is one pulse, though: a notice that opens the island is its alert and its opening at once, felt as two.
nonisolated struct HapticThrottle: Sendable {
    private var lastFired: [Haptics.Event: TimeInterval] = [:]
    private var lastMoment: TimeInterval?

    /// The island's own moments: of two this close, only the first is felt.
    private static let moments: Set<Haptics.Event> = [.open, .close, .alert, .drop]
    static let momentInterval: TimeInterval = 0.25

    static func minimumInterval(for event: Haptics.Event) -> TimeInterval {
        switch event {
        // A slider's steps: one a frame at most, so a click falls on every step a steady drag
        // crosses (40 ms swallowed most of them on a 10 ms delay slider, Dec 14).
        case .step: 0.016
        case .tick: 0.040
        default: 0.120
        }
    }

    /// Returns true (and records the time) if `event` may fire at monotonic time `now`.
    mutating func admit(_ event: Haptics.Event, at now: TimeInterval) -> Bool {
        if let last = lastFired[event], now - last < Self.minimumInterval(for: event) {
            return false
        }
        if Self.moments.contains(event) {
            if let lastMoment, now - lastMoment < Self.momentInterval { return false }
            lastMoment = now
        }
        lastFired[event] = now
        return true
    }
}

/// The built-in trackpad's actuator, through MultitouchSupport (private, loaded at run time): the
/// one way to click the trackpad while two fingers are in a scroll, where
/// `NSHapticFeedbackManager` gives nothing. Opened once, on first use; false where there is no
/// trackpad that actuates (an external mouse, a Mac without Force Touch) or the calls are missing.
@MainActor enum TrackpadActuator {
    private typealias Create = @convention(c) (UInt64) -> Unmanaged<CFTypeRef>?
    private typealias Open = @convention(c) (CFTypeRef) -> Int32
    private typealias Actuate = @convention(c) (CFTypeRef, Int32, UInt32, Float, Float) -> Int32

    private static var actuator: CFTypeRef?
    private static var actuate: Actuate?
    private static var isTried = false
    /// A firm click, as a force click's second step (1–6, 6 the strongest).
    static let clickID: Int32 = 6

    static func click() -> Bool {
        if !isTried {
            isTried = true
            open()
            Log.system.notice("trackpad actuator: \(actuator == nil ? "none" : "open", privacy: .public)")
        }
        guard let actuator, let actuate else { return false }
        return actuate(actuator, clickID, 0, 0, 0) == 0
    }

    private static func open() {
        guard let library = dlopen("/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport", RTLD_LAZY),
              let createSymbol = dlsym(library, "MTActuatorCreateFromDeviceID"),
              let openSymbol = dlsym(library, "MTActuatorOpen"),
              let actuateSymbol = dlsym(library, "MTActuatorActuate"),
              let deviceID = deviceID() else { return }
        let create = unsafeBitCast(createSymbol, to: Create.self)
        guard let made = create(deviceID)?.takeRetainedValue(),
              unsafeBitCast(openSymbol, to: Open.self)(made) == 0 else { return }
        actuator = made
        actuate = unsafeBitCast(actuateSymbol, to: Actuate.self)
    }

    /// The first multitouch device that says it actuates.
    private static func deviceID() -> UInt64? {
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("AppleMultitouchDevice"), &iterator) == KERN_SUCCESS else {
            return nil
        }
        defer { IOObjectRelease(iterator) }
        while case let service = IOIteratorNext(iterator), service != 0 {
            defer { IOObjectRelease(service) }
            let actuates = IORegistryEntryCreateCFProperty(service, "ActuationSupported" as CFString, kCFAllocatorDefault, 0)?
                .takeRetainedValue() as? Bool ?? false
            if actuates, let id = IORegistryEntryCreateCFProperty(service, "Multitouch ID" as CFString, kCFAllocatorDefault, 0)?
                .takeRetainedValue() as? NSNumber {
                return id.uint64Value
            }
        }
        return nil
    }
}
