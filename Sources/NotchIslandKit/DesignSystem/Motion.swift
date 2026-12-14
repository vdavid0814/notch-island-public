import QuartzCore
import SwiftUI

/// Every island animation in one place, so open, close and morph read as one
/// physical system and Reduce Motion is honoured by construction rather than
/// per call site (legacy let a third of its animations bypass it).
nonisolated enum Motion {
    /// Length of the open and close animations the user may pick (Settings ▸ General), in seconds.
    static let durationRange: ClosedRange<Double> = 0.2...1.5
    /// The default length: the open spring's own duration.
    static let defaultDuration: Double = 0.4

    /// Opening overshoots slightly (about 2 %), so the panel lands the way the
    /// hardware island does.
    static func openSpring(duration: Double = defaultDuration) -> Spring {
        Spring(duration: duration, bounce: 0.22)
    }

    /// No bounce on exit: a bounce while leaving reads as indecision. Same length as the open, so
    /// closing is the opening played backwards into the notch.
    static func closeSpring(duration: Double = defaultDuration) -> Spring {
        Spring(duration: duration, bounce: 0.0)
    }

    /// Out of the notch, as the iPhone's island opens (measured on a video of Music's, Dec 10): a
    /// livelier spring, about 4 % over, its overshoot drawn (`IslandOutlineMotion`), the widgets
    /// growing with it (`IslandRevealMotion`).
    static func notchOpenSpring(duration: Double = defaultDuration, bounceLevel: Double = openBounceLevel,
                                overshootScale: Double = 1) -> Spring {
        let tried = OpenCurve.current
        return Spring(duration: duration, bounce: tried == .standard
                      ? openBounce(level: bounceLevel, overshootScale: overshootScale) : tried.bounce ?? standardOpenBounce)
    }

    /// The volume and brightness banners' way out (asked for, Dec 14: "szép pattogós", following
    /// Bounce): the open's spring, overshooting `levelOvershootScale` times as far. An overshoot is
    /// a share of the move, and a banner moves about a third as far as the panel: with the panel's
    /// share its bounce was a point or two, not seen. This way it passes its size by about as many
    /// points as the panel does, swings back once, and still none at Bounce 0 %.
    static func levelOpenSpring(duration: Double = defaultDuration, bounceLevel: Double = openBounceLevel) -> Spring {
        notchOpenSpring(duration: duration, bounceLevel: bounceLevel, overshootScale: levelOvershootScale)
    }

    static let levelOvershootScale: Double = 2.5

    /// The open's bounce as chosen (Settings ▸ General ▸ Bounce), 0…1: `defaultBounceLevel` is the
    /// bounce measured on the iPhone's island (0.28, about 4 % over), 0 none at all, 1 an overshoot
    /// a fifth larger than that and no more (asked for, Dec 14: more would spoil the open).
    static let bounceLevelRange: ClosedRange<Double> = 0...1
    static let defaultBounceLevel: Double = 0.8
    static let standardOpenBounce: Double = 0.28
    static let openBounceKey = "ni2.openBounce"

    /// Read where it is used, as `OpenCurve.current` is: the springs are built off the main actor.
    static var openBounceLevel: Double {
        let stored = UserDefaults.standard.object(forKey: openBounceKey) as? Double ?? defaultBounceLevel
        return min(max(stored.isFinite ? stored : defaultBounceLevel, bounceLevelRange.lowerBound), bounceLevelRange.upperBound)
    }

    /// The spring's bounce for a level. The level moves what is seen, the overshoot past the open
    /// size, in a straight line: from none at 0, through the standard one at `defaultBounceLevel`,
    /// to 1.2 times it at 1. (Bounce itself does not: 0.28 → 0.56 overshoots five times as far.)
    static func openBounce(level: Double, overshootScale: Double = 1) -> Double {
        let level = min(max(level, bounceLevelRange.lowerBound), bounceLevelRange.upperBound)
        guard level > 0 else { return 0 }
        let standard = overshoot(bounce: standardOpenBounce)
        let wanted = level <= defaultBounceLevel
            ? standard * level / defaultBounceLevel
            : standard * (1 + 0.2 * (level - defaultBounceLevel) / (1 - defaultBounceLevel))
        let scaled = min(wanted * max(overshootScale, 0), 0.25)
        // A spring of damping ratio ζ (= 1 − bounce) overshoots by exp(−πζ / √(1 − ζ²)).
        let l = -log(scaled) / .pi
        return 1 - l / (1 + l * l).squareRoot()
    }

    /// How far past its target a spring of `bounce` (> 0) goes, as a share of the move.
    static func overshoot(bounce: Double) -> Double {
        guard bounce > 0 else { return 0 }
        let zeta = 1 - bounce
        return exp(-.pi * zeta / (1 - zeta * zeta).squareRoot())
    }

    /// Back into the notch: the iPhone's island dips about 1–2 % under its pill and comes back.
    static func notchCloseSpring(duration: Double = defaultDuration) -> Spring {
        Spring(duration: duration, bounce: OpenCurve.current.closeBounce ?? 0.2)
    }

    /// Compact ↔ banner ↔ idle: small shape changes around the notch, a little quicker than an open.
    static func morphSpring(duration: Double = defaultDuration) -> Spring {
        Spring(duration: duration * 0.38 / defaultDuration, bounce: 0.14)
    }

    /// macOS's volume and AirPods cards' own pace (see `spring(from:to:)`).
    static let systemCardSpring = Spring(duration: 0.35, bounce: 0)

    /// Built when asked for: the open's bounce is a setting.
    static var open: Animation { .lean(notchOpenSpring()) }
    static let close: Animation = .lean(notchCloseSpring())
    static let morph: Animation = .lean(morphSpring())
    /// Content swaps that keep the island's size (switching expanded pages). `.smooth` is a spring
    /// without bounce.
    static let content: Animation = .lean(Spring(duration: 0.24, bounce: 0))
    /// Reduce Motion: a short flat fade replaces every spring.
    static let reduced: Animation = .easeInOut(duration: 0.18)

    /// How long after a transition starts the window may shrink to its resting
    /// frame. A plain delay rather than a transaction-completion callback: a
    /// spring keeps moving after its transaction reports completion, and
    /// shrinking early clips the island mid-settle. At 0.75 s (for the default
    /// length) every spring is within 0.05 % of its target (a fraction of a
    /// point on the widest open), which `IslandLayout.restingMargin` absorbs;
    /// SwiftUI's own `settlingDuration` uses a far stricter threshold and would
    /// keep the large stage over the menu bar noticeably longer. Settling time
    /// scales with the spring's duration; shorter lengths keep the 0.75 s floor.
    static func settleDuration(for duration: Double = defaultDuration) -> TimeInterval {
        max(0.75, 0.75 * duration / defaultDuration)
    }

    static func animation(
        from: IslandPresentation,
        to: IslandPresentation,
        reduceMotion: Bool,
        duration: Double = defaultDuration
    ) -> Animation {
        if reduceMotion { return reduced }
        return spring(from: from, to: to, duration: duration).map { .lean($0) } ?? content
    }

    /// The spring the island's outline follows from one presentation to the other; nil when only
    /// the content changes (switching expanded pages), which the `content` animation swaps.
    static func spring(from: IslandPresentation, to: IslandPresentation, duration: Double = defaultDuration) -> Spring? {
        switch (from.isOpen, to.isOpen) {
        case (false, true): return notchOpenSpring(duration: duration)
        case (true, false): return notchCloseSpring(duration: duration)
        case (true, true):
            // The assistant grows out of the open panel, and shrinks back to it.
            if to.isAssistant, !from.isAssistant { return notchOpenSpring(duration: duration) }
            if from.isAssistant, !to.isAssistant { return notchCloseSpring(duration: duration) }
            // Settings grows out of the open panel too, and shrinks back to it.
            if to.isSettings, !from.isSettings { return notchOpenSpring(duration: duration) }
            if from.isSettings, !to.isSettings { return notchCloseSpring(duration: duration) }
            // The assistant's field growing into its list and back: the open and close springs,
            // shortened like a morph, since only the bottom edge moves.
            if case .assistant(let a) = from, case .assistant(let b) = to, a != b {
                return b > a ? openSpring(duration: duration * 0.7) : closeSpring(duration: duration * 0.7)
            }
            return nil
        case (false, false):
            // Onto macOS's own card and off it: its pace, without a bounce (it grows from ~93 % to
            // its size in ~0.35 s and does not overshoot, measured from its frames, Nov 2026), so
            // the island and the card under it move as one.
            if IslandLayout.liesOnSystemCard(to) || IslandLayout.liesOnSystemCard(from) {
                return systemCardSpring
            }
            // A volume or brightness banner comes in with a livelier bounce (`levelOpenSpring`), out
            // of the notch or out of a pill (Now Playing's, say), and leaves as the panel closes.
            if to.isLevelBanner, !from.isLevelBanner { return levelOpenSpring(duration: duration) }
            if from.isLevelBanner, !to.isLevelBanner { return notchCloseSpring(duration: duration) }
            // Every pill and banner comes out of the notch and goes back into it as the panel does.
            switch IslandPresentation.notchGrowth(from: from, to: to) {
            case true?: return notchOpenSpring(duration: duration)
            case false?: return notchCloseSpring(duration: duration)
            case nil: return morphSpring(duration: duration)
            }
        }
    }

    /// Whether the island's surface follows its outline frame by frame (SwiftUI animates it) instead
    /// of being drawn once under the render server's moving mask (`IslandOutlineMotion`).
    ///
    /// Between two open presentations on glass (Siri's field, list and gallery, the panel and Siri)
    /// both ends show glass below the notch band. Held at the larger outline, the fade's black was
    /// drawn for that outline — the smaller island stayed all black while it moved, and the glass
    /// and its edge light only appeared, at once, when the outline landed. Settings is drawn on
    /// black (`IslandRootView`) and solid black looks the same held, so growing into it keeps the
    /// render server. Out of Settings into a glass island (⌘Space from Settings into Siri) the
    /// destination is glass: held at Settings' outline, it lensed the whole screen under a black
    /// page until the outline landed (seen on video, v0.4.5), so that way it follows the outline too.
    static func surfaceFollowsOutline(from: IslandPresentation, to: IslandPresentation, style: IslandGlassStyle) -> Bool {
        from.isOpen && to.isOpen && !to.isSettings && style.hasGlassSurface
    }

    /// The content's own swap while the render server moves the outline (`IslandOutlineMotion`):
    /// short, so it costs a few frames rather than the whole spring. Nothing is animated when the
    /// island grows out of the notch (the growing outline reveals the content); on the way back
    /// the content leaves in a tenth of a second, as it did while the glass shrank.
    static func contentSwap(from: IslandPresentation, to: IslandPresentation) -> Animation? {
        contentSwapDuration(from: from, to: to).map { .easeOut(duration: $0) }
    }

    /// `contentSwap`'s length (eased out), nil for none: the render server's fades take as long
    /// (`ContentSwapMotion`).
    static func contentSwapDuration(from: IslandPresentation, to: IslandPresentation) -> TimeInterval? {
        if from.isIdle { return nil }
        if to.isIdle { return 0.1 }
        return 0.18
    }
}

/// Runs `body` in a transaction that animates nothing. For state set as a view appears inside the
/// island's open: set in the open's transaction, it rode the open's spring (a system widget's bars
/// grew from zero with it), and every frame re-laid the content out (measured).
@MainActor func withoutAnimation(_ body: () -> Void) {
    var transaction = Transaction(animation: nil)
    transaction.disablesAnimations = true
    withTransaction(transaction, body)
}

nonisolated extension Animation {
    /// A spring that costs only the frames it is seen in (`LeanSpring`).
    static func lean(_ spring: Spring) -> Animation {
        Animation(LeanSpring(spring: spring))
    }
}

/// A spring animation that stops once it is visually settled.
///
/// SwiftUI's own spring keeps animating until it is within a tiny fraction of a point of its target:
/// a 0.3 s close ran for 1.4 s (measured, 120 Hz: ~170 frames of SwiftUI layout and display-list
/// work, most of the island's CPU per open and close). This one ends when it is within
/// `settledFraction` of the distance it travels. (Holding the value between 60 Hz steps was tried:
/// SwiftUI still runs its update on every display frame, so it saved nothing.)
nonisolated struct LeanSpring: CustomAnimation {
    let spring: Spring
    /// Remaining distance, as a share of the whole move, at which the spring counts as settled.
    static let settledFraction = 0.003

    /// `demo/freeze`: holds every island spring at this time after its start, for comparing single
    /// frames of a transition. nil (always, outside that) runs them normally.
    nonisolated(unsafe) static var frozenTime: TimeInterval?

    func animate<V: VectorArithmetic>(value: V, time: TimeInterval, context: inout AnimationContext<V>) -> V? {
        let end: TimeInterval
        if let cached = context.state[EndTime.self] {
            end = cached
        } else {
            end = endTime(for: value)
            context.state[EndTime.self] = end
        }
        if let frozen = Self.frozenTime { return spring.value(target: value, time: min(time, frozen)) }
        if time >= end { return nil }
        return spring.value(target: value, time: time)
    }

    func velocity<V: VectorArithmetic>(value: V, time: TimeInterval, context: AnimationContext<V>) -> V? {
        spring.velocity(target: value, time: time)
    }

    /// Settling depends only on the spring and on the move's size, so it is worked out once per
    /// animation (kept in the context's state).
    private struct EndTime: AnimationStateKey {
        static var defaultValue: TimeInterval? { nil }
    }

    private func endTime<V: VectorArithmetic>(for value: V) -> TimeInterval {
        let distance = value.magnitudeSquared.squareRoot()
        guard distance > 0 else { return 0 }
        return min(spring.settlingDuration(target: value, epsilon: distance * Self.settledFraction),
                   spring.duration * 4)
    }
}

/// Try-out of the opening's curve (`demo/opencurve?name=…`, kept in `ni2.debug.openCurve`): the
/// shipped spring, flatter and bouncier springs, timed curves, and `drip`, where the island first
/// runs out along the menu bar and then drops down like a drop of liquid. The open (the island out of
/// the notch) and the close (back into it) follow it.
nonisolated enum OpenCurve: String, CaseIterable, Sendable {
    /// The iPhone's: bounce 0.28 out (about 4 % over), 0.2 back in.
    case standard
    /// Even pace from start to end.
    case linear
    /// Slow start, fast end: it speeds up and stops at full speed.
    case easeIn
    /// Fast start, slow end: it leaps out and glides in.
    case easeOut
    /// Slow at both ends.
    case easeInOut
    /// More bounce (0.42): overshoots and swings back once more.
    case springier
    /// Less bounce (0.08): hardly over, lands soft.
    case softer
    /// New: the width runs out along the menu bar first, then the height drops with a wobble.
    case drip

    static let key = "ni2.debug.openCurve"
    static var current: OpenCurve {
        UserDefaults.standard.string(forKey: key).flatMap(OpenCurve.init(rawValue:)) ?? .standard
    }

    /// The spring's bounce for the spring kinds; nil for the curves worked out here.
    var bounce: Double? {
        switch self {
        case .standard: 0.28
        case .springier: 0.42
        case .softer: 0.08
        default: nil
        }
    }

    /// The closing spring's bounce for the spring kinds; nil for the curves worked out here.
    var closeBounce: Double? {
        switch self {
        case .standard: 0.2
        case .springier: 0.25
        case .softer: -0.2
        default: nil
        }
    }

    /// The bezier's control points of a timed curve (CSS's cubic ones).
    var controlPoints: (Double, Double, Double, Double)? {
        switch self {
        case .linear: (0, 0, 1, 1)
        case .easeIn: (0.32, 0, 0.67, 0)
        case .easeOut: (0.33, 1, 0.68, 1)
        case .easeInOut: (0.65, 0, 0.35, 1)
        default: nil
        }
    }

    var timingFunction: CAMediaTimingFunction? {
        controlPoints.map { CAMediaTimingFunction(controlPoints: Float($0.0), Float($0.1), Float($0.2), Float($0.3)) }
    }

    /// `drip`: how long the height waits for the width.
    static let dripDelayShare = 0.42
    private static func dripWidth(_ duration: Double) -> Spring { Spring(duration: duration * 0.6, bounce: 0.1) }
    private static func dripHeight(_ duration: Double) -> Spring { Spring(duration: duration * 1.15, bounce: 0.36) }

    /// `drip` closing: the height draws up first, then the width pulls in.
    static let dripCloseDelayShare = 0.3
    private static func dripCloseHeight(_ duration: Double) -> Spring { Spring(duration: duration * 0.7, bounce: 0) }
    private static func dripCloseWidth(_ duration: Double) -> Spring { Spring(duration: duration * 0.8, bounce: 0.05) }

    /// The whole move's length for an open (or `closing`) of `duration` (the user's open length).
    func length(for duration: Double, closing: Bool = false) -> Double {
        switch self {
        case .drip where closing:
            let width = Self.dripCloseWidth(duration)
            return duration * Self.dripCloseDelayShare + min(width.settlingDuration(target: 1.0, epsilon: 0.002), duration * 3)
        case .drip:
            let height = Self.dripHeight(duration)
            return duration * Self.dripDelayShare + min(height.settlingDuration(target: 1.0, epsilon: 0.002), duration * 3)
        default: return duration
        }
    }

    /// Share of the way (0 → 1; a spring may run past 1) the width and the height (with the radii)
    /// have gone `time` seconds in.
    func progress(at time: Double, duration: Double, closing: Bool = false) -> (width: Double, height: Double) {
        if let points = controlPoints {
            let curve = UnitCurve.bezier(startControlPoint: UnitPoint(x: points.0, y: points.1),
                                         endControlPoint: UnitPoint(x: points.2, y: points.3))
            let p = curve.value(at: min(max(time / duration, 0), 1))
            return (p, p)
        }
        switch self {
        case .drip where closing:
            let height = Self.dripCloseHeight(duration).value(target: 1.0, time: max(time, 0))
            let late = time - duration * Self.dripCloseDelayShare
            let width = late <= 0 ? 0 : Self.dripCloseWidth(duration).value(target: 1.0, time: late)
            return (width, height)
        case .drip:
            let width = Self.dripWidth(duration).value(target: 1.0, time: max(time, 0))
            let late = time - duration * Self.dripDelayShare
            let height = late <= 0 ? 0 : Self.dripHeight(duration).value(target: 1.0, time: late)
            return (width, height)
        default:
            let spring = Spring(duration: duration, bounce: bounce ?? 0.22)
            let p = spring.value(target: 1.0, time: max(time, 0))
            return (p, p)
        }
    }
}
