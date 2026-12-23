import SwiftUI

// Countdown and stopwatch readouts. A running readout is a `TickingClock`; a paused one is plain
// text — nothing changes, so nothing needs to tick.

/// A running clock as plain text, redrawn once a second (a `TimelineView` aligned to the anchor,
/// so the digits turn on the second, and only while it is on screen).
///
/// Not SwiftUI's timer text (`Text(_:style: .timer)`, `Text(timerInterval:)`): that is formatted
/// again — a sentence tokenizer and all — on every frame of any animation on screen. Measured: most
/// of the main-thread time of opening and closing the panel while music played.
struct TickingClock: View {
    /// Counting up: the moment the clock read 0. Counting down: the moment it reaches 0.
    let anchor: Date
    let countsDown: Bool
    /// Minutes and seconds however long ("120:16", `IslandFormat.minutesClock`), never hours.
    var minutesOnly = false

    /// Previews (Settings' widget gallery) show the time without ticking.
    @Environment(\.isWidgetPreview) private var isPreview

    var body: some View {
        if isPreview {
            Text(format(Self.value(at: .now, anchor: anchor, countsDown: countsDown)))
        } else {
            PanelTimelineView(.periodic(from: phase, by: 1)) { context in
                Text(format(Self.value(at: context.date, anchor: anchor, countsDown: countsDown)))
            }
        }
    }

    private func format(_ seconds: TimeInterval) -> String {
        minutesOnly ? IslandFormat.minutesClock(seconds) : IslandFormat.clock(seconds)
    }

    /// A tick boundary in the past: the shown second changes exactly a whole number of seconds
    /// from the anchor.
    ///
    /// Whole days before the anchor rather than just before now: a phase derived from the current
    /// time differed on every render, and a new phase is a new schedule, which the timeline starts
    /// over (and the island redraws) each time its parent re-renders.
    private var phase: Date {
        anchor.addingTimeInterval(-Self.phaseLead)
    }

    /// Far enough back that the phase lies in the past for any clock the island shows.
    static let phaseLead: TimeInterval = 7 * 86_400

    /// Whole seconds shown at `date`: elapsed rounded down, remaining rounded up (0:01 until it
    /// actually reaches zero), as the system's timer text shows them. The nudge absorbs a tick
    /// that lands a hair before its boundary.
    nonisolated static func value(at date: Date, anchor: Date, countsDown: Bool) -> TimeInterval {
        if countsDown {
            return max(0, (anchor.timeIntervalSince(date) - 0.01).rounded(.up))
        }
        return max(0, (date.timeIntervalSince(anchor) + 0.01).rounded(.down))
    }
}

/// A running time given to `content` in whole seconds, once a second while it is on screen
/// (`TickingClock`'s own clock); one that stands still once.
struct TickingValue<Content: View>: View {
    /// Counting up: the moment it read 0. Counting down: the moment it reaches 0. nil: `still`.
    private let anchor: Date?
    private let countsDown: Bool
    private let still: TimeInterval
    private let content: (TimeInterval) -> Content

    @Environment(\.isWidgetPreview) private var isPreview

    /// What is left, rounded up: 0:01 until it actually reaches zero.
    init(countdown: CountdownState, @ViewBuilder content: @escaping (TimeInterval) -> Content) {
        countsDown = true
        self.content = content
        switch countdown {
        case .running(let endDate, _): (anchor, still) = (endDate, 0)
        case .paused(let remaining, _): (anchor, still) = (nil, remaining.rounded(.up))
        case .idle, .finished: (anchor, still) = (nil, 0)
        }
    }

    /// From `anchor`, up or down; without one, `still`.
    init(anchor: Date?, countsDown: Bool, still: TimeInterval, @ViewBuilder content: @escaping (TimeInterval) -> Content) {
        self.anchor = anchor
        self.countsDown = countsDown
        self.still = still
        self.content = content
    }

    init(stopwatch: StopwatchState, @ViewBuilder content: @escaping (TimeInterval) -> Content) {
        countsDown = false
        self.content = content
        switch stopwatch {
        case .running(let startDate, let accumulated): (anchor, still) = (startDate.addingTimeInterval(-accumulated), 0)
        case .paused(let accumulated): (anchor, still) = (nil, accumulated)
        case .idle: (anchor, still) = (nil, 0)
        }
    }

    var body: some View {
        if let anchor {
            if isPreview {
                content(TickingClock.value(at: .now, anchor: anchor, countsDown: countsDown))
            } else {
                PanelTimelineView(.periodic(from: anchor.addingTimeInterval(-TickingClock.phaseLead), by: 1)) { context in
                    content(TickingClock.value(at: context.date, anchor: anchor, countsDown: countsDown))
                }
            }
        } else {
            content(still)
        }
    }
}

struct CountdownReadout: View {
    let state: CountdownState
    /// Minutes and seconds however long ("120:16"), never hours (the timer widget without them).
    var minutesOnly = false

    var body: some View {
        switch state {
        case .running(let endDate, _):
            TickingClock(anchor: endDate, countsDown: true, minutesOnly: minutesOnly)
        case .paused(let remaining, _):
            // Rounded up, as a running countdown shows it: 0:01 until it actually reaches zero.
            Text(minutesOnly ? IslandFormat.minutesClock(remaining.rounded(.up)) : IslandFormat.clock(remaining.rounded(.up)))
        case .idle, .finished:
            Text(minutesOnly ? IslandFormat.minutesClock(0) : IslandFormat.clock(0))
        }
    }
}

struct StopwatchReadout: View {
    let state: StopwatchState

    var body: some View {
        switch state {
        case .running(let startDate, let accumulated):
            TickingClock(anchor: startDate.addingTimeInterval(-accumulated), countsDown: false)
        case .paused(let accumulated):
            Text(IslandFormat.clock(accumulated))
        case .idle:
            Text(IslandFormat.clock(0))
        }
    }
}

extension CountdownState {
    var isRunning: Bool { if case .running = self { true } else { false } }
    var isPaused: Bool { if case .paused = self { true } else { false } }
    var isFinished: Bool { if case .finished = self { true } else { false } }
}

extension StopwatchState {
    var isRunning: Bool { if case .running = self { true } else { false } }
}

extension StatusTint {
    /// The colour that means something; nil: none does.
    var color: Color? {
        switch self {
        case .none: nil
        case .charging: .green
        case .low: .red
        case .lowPower: .yellow
        }
    }

    /// The foreground for a status symbol. `.primary` unless the colour means something.
    var style: AnyShapeStyle { color.map { AnyShapeStyle($0) } ?? AnyShapeStyle(.primary) }
}

extension PowerState {
    /// Header / widget battery tint, as the user asked for it: green while charging, red below 20 %,
    /// yellow in Low Power Mode, otherwise white (primary).
    var tint: StatusTint {
        if isCharging { return .charging }
        if level < Self.lowLevel { return .low }
        if isLowPowerMode { return .lowPower }
        return .none
    }
}
