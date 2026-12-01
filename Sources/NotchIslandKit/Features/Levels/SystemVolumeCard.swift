import AppKit
import CoreGraphics

/// macOS's own volume card: the one it shows for a volume change it handles itself (an AirPods stem
/// swipe, which no key tap sees).
///
/// A `MenuBarAgent` window, 368 × 150 pt with its shadow (352 × 148 before Nov 2026), one point
/// below the notch's height (window list, macOS 27, measured). Where depends on the Space: under the notch over a full-screen
/// app, right of the screen's centre on the desktop and beside a tiled window (x 809 of 1280, 104 pt
/// from the right edge). So where it came up last is kept per situation (`SystemVolumeCardMemory`),
/// and each time the window list says where it really is.
nonisolated enum SystemVolumeCard {
    static let windowSize = CGSize(width: 368, height: 150)
    /// Window sizes taken for the card's: both macOS's builds seen so far.
    static let windowWidths: ClosedRange<CGFloat> = 340...380
    static let windowHeights: ClosedRange<CGFloat> = 140...160

    /// Which of macOS's cards: they share the window, not the card in it.
    nonisolated enum Kind: Sendable, Hashable {
        case volume, airPods

        /// The card in its window (the rest is its shadow), measured from the window's image with its
        /// alpha (`screencapture -l`, macOS 27): centred, `top` below the window's top edge.
        var size: CGSize {
            switch self {
            // A capsule since Nov 2026 (293 × 64, radius 23 before).
            case .volume: CGSize(width: 308, height: 66)
            case .airPods: CGSize(width: 236, height: 52)
            }
        }

        var top: CGFloat { 10 }

        /// Continuous corners, fitted to the edge of each card's image (the AirPods card is all but
        /// a capsule).
        var radius: CGFloat {
            switch self {
            case .volume: 33
            case .airPods: 25.5
            }
        }
    }
    /// The desktop's card: its right edge this far from the screen's (x 809 of 1280, 367 wide,
    /// Nov 24 2026; 80 before). Only a first guess: where it really came up is learnt.
    static let desktopRightMargin: CGFloat = 104
    static let owner = "MenuBarAgent"

    /// The card's window on screen now, in global AppKit coordinates; nil when none is up.
    static func find() -> CGRect? {
        let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
            as? [[String: Any]] ?? []
        for window in windows {
            guard window[kCGWindowOwnerName as String] as? String == owner,
                  (window[kCGWindowLayer as String] as? Int ?? 0) > 0,
                  let bounds = (window[kCGWindowBounds as String] as? NSDictionary)
                      .flatMap({ CGRect(dictionaryRepresentation: $0 as CFDictionary) }),
                  windowWidths.contains(bounds.width), windowHeights.contains(bounds.height),
                  bounds.minY < 80 else { continue }
            return appKit(bounds)
        }
        return nil
    }

    @concurrent static func findOffMain() async -> CGRect? { find() }

    /// A window-list rect (top-left origin on the primary display) in AppKit's coordinates.
    static func appKit(_ rect: CGRect) -> CGRect {
        let primary = CGDisplayBounds(CGMainDisplayID()).height
        return CGRect(x: rect.minX, y: primary - rect.maxY, width: rect.width, height: rect.height)
    }

    /// The card itself inside its window.
    static func card(inWindow window: CGRect, kind: Kind = .volume) -> CGRect {
        CGRect(x: window.midX - kind.size.width / 2, y: window.maxY - kind.top - kind.size.height,
               width: kind.size.width, height: kind.size.height)
    }

    /// Where the card's window comes up, never seen yet in this situation: under the notch over a
    /// full-screen app, else at the desktop's place on the right.
    static func guess(fullscreenApps: Int, notch: CGRect, screen: CGRect) -> CGRect {
        let top = screen.maxY - notch.height - 1
        let x = fullscreenApps == 1 ? notch.midX - windowSize.width / 2 : screen.maxX - desktopRightMargin - windowSize.width
        return CGRect(x: x, y: top - windowSize.height, width: windowSize.width, height: windowSize.height)
    }

    /// The card lies under the notch (where the island itself covers it).
    static func isUnderNotch(_ window: CGRect, notch: CGRect) -> Bool {
        abs(window.midX - notch.midX) < 60
    }
}

/// Where macOS's volume card came up last, per situation (how many full-screen apps share the
/// Space, and the screen's size), relative to the screen.
@MainActor final class SystemVolumeCardMemory {
    static let key = "ni2.levels.volumeCard"
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    static func situation(fullscreenApps: Int, screen: CGRect) -> String {
        "\(min(fullscreenApps, 2))@\(Int(screen.width))x\(Int(screen.height))"
    }

    func expected(fullscreenApps: Int, notch: CGRect, screen: CGRect) -> CGRect {
        let saved = defaults.dictionary(forKey: Self.key)?[Self.situation(fullscreenApps: fullscreenApps, screen: screen)] as? [Double]
        // One seen before macOS's card changed size (352 × 148 until Nov 2026) is stale: the liquid
        // ran out to the old place and back the first time.
        guard let saved, saved.count == 4, abs(saved[2] - SystemVolumeCard.windowSize.width) < 12 else {
            return SystemVolumeCard.guess(fullscreenApps: fullscreenApps, notch: notch, screen: screen)
        }
        return CGRect(x: screen.minX + saved[0], y: screen.minY + saved[1], width: saved[2], height: saved[3])
    }

    func learn(_ window: CGRect, fullscreenApps: Int, screen: CGRect) {
        var all = defaults.dictionary(forKey: Self.key) ?? [:]
        all[Self.situation(fullscreenApps: fullscreenApps, screen: screen)] =
            [window.minX - screen.minX, window.minY - screen.minY, window.width, window.height].map(Double.init)
        defaults.set(all, forKey: Self.key)
    }
}

/// How long macOS's cards stay after the last change, by kind (`LiquidCardKind.lifetimeKey`), learnt
/// from each card seen and kept across launches.
///
/// The card's own time is steady (window list, Nov 24 2026, 21 cards): the volume card 1.53–1.61 s,
/// the connection card 4.46–4.51 s, the noise-control card 4.51–4.57 s. Some run longer — a stem
/// swipe at the top or bottom of the range moves no volume, so no change is seen, yet macOS keeps
/// its card up for it (2.66–2.92 s seen) — and averaged in, those made the cover stay too long on
/// the next card. So the estimate is the median of the last few, which such a one does not move.
nonisolated struct SystemCardLifetimes: Sendable {
    static let key = "ni2.levels.cardLifetimes"
    /// Measured Nov 24 2026 (macOS 27); before, 1.72, 3.0 and 4.5 were assumed, and the connection
    /// card's 3.0 took the cover away 1.5 s before macOS's card, which then showed behind it.
    static let defaults: [String: TimeInterval] = ["volume": 1.56, "airPods": 4.48, "airPodsMode": 4.55]
    static let kept = 7
    static let plausible: ClosedRange<TimeInterval> = 0.8...6

    private(set) var samples: [String: [TimeInterval]]

    init(samples: [String: [TimeInterval]] = [:]) {
        self.samples = samples
    }

    /// The estimate for `kind`: the median of what was seen, or the measured default until a card
    /// of that kind has been seen.
    func lifetime(_ kind: String) -> TimeInterval {
        guard let seen = samples[kind], !seen.isEmpty else { return Self.defaults[kind] ?? Self.defaults["volume"]! }
        let sorted = seen.sorted()
        let middle = sorted.count / 2
        return sorted.count.isMultiple(of: 2) ? (sorted[middle - 1] + sorted[middle]) / 2 : sorted[middle]
    }

    /// One card of `kind` went `stayed` s after the last change. False when it is not a plausible
    /// lifetime (a change of another kind in between).
    @discardableResult mutating func learn(_ kind: String, stayed: TimeInterval) -> Bool {
        guard Self.plausible.contains(stayed) else { return false }
        samples[kind, default: []].append(stayed)
        if samples[kind]!.count > Self.kept { samples[kind]!.removeFirst(samples[kind]!.count - Self.kept) }
        return true
    }

    static func load(from defaults: UserDefaults = .standard) -> SystemCardLifetimes {
        SystemCardLifetimes(samples: (defaults.dictionary(forKey: key) as? [String: [Double]]) ?? [:])
    }

    func save(to defaults: UserDefaults = .standard) {
        defaults.set(samples, forKey: Self.key)
    }
}
