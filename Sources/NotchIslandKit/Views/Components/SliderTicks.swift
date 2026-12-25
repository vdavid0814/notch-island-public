import AppKit
import SwiftUI

/// The trackpad's small click as a slider is dragged: one at each of its own steps (every 10 ms on a
/// delay), or at every percent of its range where it has none (asked for, Dec 14, on every slider).
///
/// A slider moves to the next step only once the pointer is `hysteresis` of a step past the middle
/// between the two (`settled`): a finger creeping along a step's edge jittered over it, and the
/// value and the click flipped back and forth several times for one step the eye saw (asked for,
/// Dec 14: "it vibrates more often than it clicks"). The pulse goes through `Haptics` (the Haptic
/// feedback setting, its limit for slider steps).
@MainActor
enum SliderTicks {
    /// How far past the middle between two steps the pointer has to go, in steps.
    nonisolated static let hysteresis = 0.25

    /// The step the slider being moved is on, and when it last moved: a drag can write again before
    /// the view is drawn again (its getter still reading the value from before).
    private static var last: (lower: Double, upper: Double, step: Double, index: Int, time: TimeInterval)?

    /// The step a value is on: the nearest one, so a value snapped to a step is on it exactly.
    nonisolated static func index(of value: Double, in range: ClosedRange<Double>, step: Double) -> Int {
        guard step > 0, range.upperBound > range.lowerBound else { return 0 }
        let clamped = min(max(value, range.lowerBound), range.upperBound)
        return Int(((clamped - range.lowerBound) / step).rounded())
    }

    /// A slider's own step, the one its value moves by (10 ms on a delay, 1 pt on a size: asked
    /// for, Dec 14), or a hundredth of its range where it has none. Never finer than a thousandth of
    /// the range: no slider is that fine, and the trackpad would only buzz.
    nonisolated static func step(for range: ClosedRange<Double>, own: Double?) -> Double {
        let span = range.upperBound - range.lowerBound
        guard let own, own > 0 else { return span / 100 }
        return max(own, span / 1000)
    }

    /// The step a slider is on with the pointer at `position` (in steps from its start), having been
    /// on `committed`: the nearest step, but a neighbour only once the pointer is `hysteresis` past
    /// the middle between them. A jump further goes straight there.
    nonisolated static func settled(_ position: Double, committed: Int) -> Int {
        let nearest = Int(position.rounded())
        guard nearest != committed, abs(position - Double(committed)) >= 0.5 + hysteresis else { return committed }
        return nearest
    }

    /// A drag of a drawn slider begins (the volume picture, a ring, a dial, a bar): its step is
    /// read from its value, not from the slider dragged before it.
    static func began() {
        last = nil
    }

    /// A drawn slider dragged to `raw` while showing `current`: the value of the step it settles on,
    /// with the trackpad's click, or nil while it stays on its step (`settled`) — set nothing then.
    /// The value moves with the click and only with it, as `StepSlider`'s does — but for the press's own
    /// jump to the pointer (the first after `began`): the trackpad has clicked for that itself.
    static func settle(from current: Double, to raw: Double, in range: ClosedRange<Double>, step ownStep: Double? = nil) -> Double? {
        guard range.upperBound > range.lowerBound else { return nil }
        let steps = SliderSteps(range: range, step: step(for: range, own: ownStep))
        let now = ProcessInfo.processInfo.systemUptime
        let isPress = last == nil
        let committed: Int
        if let last, last.lower == range.lowerBound, last.upper == range.upperBound, last.step == steps.step,
           now - last.time < 0.5 {
            committed = last.index
        } else {
            committed = steps.index(of: current)
        }
        let next = min(max(settled(steps.position(of: raw), committed: committed), 0), steps.count)
        last = (range.lowerBound, range.upperBound, steps.step, next, now)
        guard next != committed else { return nil }
        if !isPress { Haptics.current?.play(.step) }
        return steps.value(next)
    }

    /// A smooth slider (volume, brightness, a fan): ticks when it settles on another step with `new`.
    static func moved(from old: Double, to new: Double, in range: ClosedRange<Double>, step ownStep: Double?) {
        let step = step(for: range, own: ownStep)
        guard range.upperBound > range.lowerBound else { return }
        let now = ProcessInfo.processInfo.systemUptime
        let committed: Int
        if let last, last.lower == range.lowerBound, last.upper == range.upperBound, last.step == step,
           now - last.time < 0.5 {
            committed = last.index
        } else {
            committed = index(of: old, in: range, step: step)
        }
        let clamped = min(max(new, range.lowerBound), range.upperBound)
        let to = settled((clamped - range.lowerBound) / step, committed: committed)
        // Kept current through the whole drag, also while it stays on one step.
        last = (range.lowerBound, range.upperBound, step, to, now)
        guard to != committed else { return }
        Haptics.current?.play(.step)
    }
}

extension Binding where Value == Double {
    /// A smooth slider's binding, ticking the trackpad as it is dragged across its steps (`SliderTicks`).
    /// `step`: nil ticks at every percent.
    func sliderTicks(in range: ClosedRange<Double>, step: Double? = nil) -> Binding<Double> {
        Binding(get: { wrappedValue }, set: { new in
            let old = wrappedValue
            wrappedValue = new
            SliderTicks.moved(from: old, to: new, in: range, step: step)
        })
    }
}

// MARK: - Stepped slider

/// Every slider of Settings that moves in steps: the system's own slider (AppKit's, as SwiftUI's
/// `Slider` is on the Mac), its knob going from step to step with the value, and the trackpad's
/// click at each step — the three from one decision (`SliderTicks.settled`), so they never part.
///
/// Not SwiftUI's stepped `Slider`: it drew a comb of tick marks under the track (130 for Animation
/// length, whatever its `tick:` said), and AppKit clicks the trackpad at each tick mark of its own,
/// on top of ours. Not SwiftUI's smooth `Slider` rounded behind the scenes either: its knob glided
/// under the pointer while the value jumped, so "10 ms" was not always 10 ms (asked for, Dec 14).
/// A range whose end is off the step's grid (a text's largest size, its box's: 31.6 pt) ends on
/// that end.
struct StepSlider: View {
    let value: Binding<Double>
    let range: ClosedRange<Double>
    let step: Double?
    let label: Text?
    let onEditingChanged: (Bool) -> Void

    init(_ value: Binding<Double>, in range: ClosedRange<Double>, step: Double?,
         onEditingChanged: @escaping (Bool) -> Void = { _ in }) {
        self.value = value
        self.range = range
        self.step = step
        self.label = nil
        self.onEditingChanged = onEditingChanged
    }

    init(_ value: Binding<Double>, in range: ClosedRange<Double>, step: Double?, label: () -> Text) {
        self.value = value
        self.range = range
        self.step = step
        self.label = label()
        self.onEditingChanged = { _ in }
    }

    init(_ value: Binding<Double>, in range: ClosedRange<Double>, step: Double?,
         onEditingChanged: @escaping (Bool) -> Void, label: () -> Text) {
        self.value = value
        self.range = range
        self.step = step
        self.label = label()
        self.onEditingChanged = onEditingChanged
    }

    var body: some View {
        let slider = StepSliderControl(value: value, range: range,
                                       step: SliderTicks.step(for: range, own: step),
                                       onEditingChanged: onEditingChanged)
        if let label {
            slider.accessibilityLabel(label)
        } else {
            slider
        }
    }
}

/// The steps of a range: `count` of them past its start, the last one its end (on the grid or not).
nonisolated struct SliderSteps: Equatable {
    let range: ClosedRange<Double>
    let step: Double

    var count: Int {
        guard step > 0, range.upperBound > range.lowerBound else { return 0 }
        let steps = (range.upperBound - range.lowerBound) / step
        // On the grid within rounding: that many; off it, one more, which is the end itself.
        return abs(steps - steps.rounded()) < 1e-6 ? Int(steps.rounded()) : Int(steps.rounded(.up))
    }

    func value(_ index: Int) -> Double {
        min(range.lowerBound + Double(min(max(index, 0), count)) * step, range.upperBound)
    }

    func index(of value: Double) -> Int {
        min(SliderTicks.index(of: value, in: range, step: step), count)
    }

    /// Where `value` lies, in steps from the start.
    func position(of value: Double) -> Double {
        guard step > 0 else { return 0 }
        return (min(max(value, range.lowerBound), range.upperBound) - range.lowerBound) / step
    }
}

private struct StepSliderControl: NSViewRepresentable {
    let value: Binding<Double>
    let range: ClosedRange<Double>
    let step: Double
    let onEditingChanged: (Bool) -> Void

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> TrackingSlider {
        let slider = TrackingSlider(value: 0, minValue: 0, maxValue: 1, target: context.coordinator,
                                    action: #selector(Coordinator.changed(_:)))
        slider.isContinuous = true
        slider.numberOfTickMarks = 0
        slider.setContentHuggingPriority(.defaultLow, for: .horizontal)
        slider.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        let coordinator = context.coordinator
        slider.onTracking = { [weak coordinator] tracking in coordinator?.tracking(tracking) }
        return slider
    }

    func updateNSView(_ slider: TrackingSlider, context: Context) {
        let coordinator = context.coordinator
        coordinator.parent = self
        let steps = SliderSteps(range: range, step: step)
        if slider.minValue != range.lowerBound { slider.minValue = range.lowerBound }
        if slider.maxValue != range.upperBound { slider.maxValue = range.upperBound }
        let size = GlassButtonPicture.appKitSize(context.environment.controlSize)
        if slider.controlSize != size { slider.controlSize = size }
        slider.isEnabled = context.environment.isEnabled
        // A widget's line colour or the island's light-theme black (`sliderFill`), else the theme's.
        let fill = NSColor(context.environment.sliderFill ?? Color.islandAccent)
        if slider.trackFillColor != fill { slider.trackFillColor = fill }
        // While it is dragged the slider is the truth: the value the view holds may lag a step.
        guard !coordinator.isTracking else { return }
        let index = steps.index(of: value.wrappedValue)
        coordinator.committed = index
        let shown = steps.value(index)
        if slider.doubleValue != shown { slider.doubleValue = shown }
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: TrackingSlider, context: Context) -> CGSize? {
        CGSize(width: proposal.width ?? 160, height: nsView.intrinsicContentSize.height)
    }

    @MainActor final class Coordinator: NSObject {
        var parent: StepSliderControl?
        var committed = 0
        private(set) var isTracking = false
        /// The button just went down: the slider's jump to it is the press's own (`SliderTicks.settle`).
        private var isPress = false

        func tracking(_ tracking: Bool) {
            guard tracking != isTracking else { return }
            isTracking = tracking
            isPress = tracking
            parent?.onEditingChanged(tracking)
        }

        @objc func changed(_ sender: NSSlider) {
            guard let parent else { return }
            let steps = SliderSteps(range: parent.range, step: parent.step)
            // The trackpad's pressure events come with a drag too, and once the pointer is outside the
            // window theirs is a wrong place (measured: −47 in the window for a pointer at 392):
            // AppKit's slider moved there, and past a level card's edge the value flipped 0 ↔ 100 %
            // with every one (asked for, Dec 14). The drag's own events say where the pointer is.
            if isTracking, NSApp.currentEvent?.type == .pressure {
                let shown = steps.value(committed)
                if sender.doubleValue != shown { sender.doubleValue = shown }
                return
            }
            let raw = sender.doubleValue
            let isPress = isPress
            self.isPress = false
            let next: Int
            if isTracking {
                // Under the pointer: the step it settles on (`SliderTicks.settled`).
                next = min(max(SliderTicks.settled(steps.position(of: raw), committed: committed), 0), steps.count)
            } else {
                // A key, VoiceOver, a click without a drag: one step that way at least.
                let nearest = steps.index(of: raw)
                let current = steps.value(committed)
                next = nearest != committed ? nearest
                    : raw > current ? min(committed + 1, steps.count)
                    : raw < current ? max(committed - 1, 0) : committed
            }
            // The knob sits on the step, not under the pointer.
            let shown = steps.value(next)
            if sender.doubleValue != shown { sender.doubleValue = shown }
            guard next != committed else { return }
            committed = next
            parent.value.wrappedValue = shown
            if !isPress { Haptics.current?.play(.step) }
        }
    }
}

/// AppKit's slider, saying when a drag starts and when it ends — its mouse-down runs the drag (or,
/// should it not, the button's coming up ends it).
private final class TrackingSlider: NSSlider {
    var onTracking: ((Bool) -> Void)?
    private var upMonitor: Any?

    override class var cellClass: AnyClass? {
        get { FilledBarCell.self }
        set {}
    }

    /// The island's panel and Settings never become key: the first click drags already.
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    /// Drawn whole, in view or not. AppKit draws only the part of a view it thinks can be seen, and
    /// Settings scrolls its pages by moving their layer until the scroll ends (`ScrollCoalescer`):
    /// every slider that came up during a scroll was an empty row until a moment after it stopped
    /// (asked for, Dec 14).
    override var visibleRect: NSRect { bounds }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        needsDisplay = true
    }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        needsDisplay = true
    }

    override func mouseDown(with event: NSEvent) {
        onTracking?(true)
        super.mouseDown(with: event)
        if NSEvent.pressedMouseButtons & 1 == 0 {
            onTracking?(false)
        } else if upMonitor == nil {
            upMonitor = NSEvent.addLocalMonitorForEvents(matching: .leftMouseUp) { [weak self] event in
                self?.endTracking()
                return event
            }
        }
    }

    private func endTracking() {
        if let upMonitor { NSEvent.removeMonitor(upMonitor) }
        upMonitor = nil
        onTracking?(false)
    }

    override func viewWillMove(toWindow newWindow: NSWindow?) {
        super.viewWillMove(toWindow: newWindow)
        if newWindow == nil, upMonitor != nil { endTracking() }
    }
}

/// AppKit's slider cell, its bar drawn here: AppKit greys the filled part in a window that is not
/// the key one, whatever `trackFillColor` says, and Settings' window and the island's panel never
/// are (measured: the theme's grey 167 drawn 103, a red one grey). Drawn as AppKit draws it in a
/// key window, measured side by side: a capsule 6 pt thick (4 pt at small and mini) across the
/// whole width, the empty part `quaternaryLabelColor` in Light and Dark, the filled part the colour
/// as it is up to the knob's centre. The knob stays AppKit's (Liquid Glass); a disabled slider
/// is AppKit's own grey.
private final class FilledBarCell: NSSliderCell {
    override func drawBar(inside rect: NSRect, flipped: Bool) {
        guard isEnabled, !isVertical, let slider = controlView as? NSSlider else {
            super.drawBar(inside: rect, flipped: flipped)
            return
        }
        let thickness: CGFloat = controlSize == .small || controlSize == .mini ? 4 : 6
        let bar = NSRect(x: rect.minX, y: rect.midY - thickness / 2, width: rect.width, height: thickness)
        let radius = thickness / 2
        NSColor.quaternaryLabelColor.setFill()
        NSBezierPath(roundedRect: bar, xRadius: radius, yRadius: radius).fill()
        let end = min(max(knobRect(flipped: flipped).midX, bar.minX + thickness), bar.maxX)
        var filled = bar
        filled.size.width = end - bar.minX
        (slider.trackFillColor ?? .controlAccentColor).setFill()
        NSBezierPath(roundedRect: filled, xRadius: radius, yRadius: radius).fill()
    }
}
