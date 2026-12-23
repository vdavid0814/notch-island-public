import SwiftUI

/// The timer, the base of a ruler: a scale scrolled (or dragged) to the length, like the iPhone's
/// Dynamic Island timer, over a row of its buttons and the time in large orange digits
/// (`TimerLayout`). While it counts, the ruler shows the minutes left and cannot be moved.
///
/// With Set hours or Set seconds on, the time reads in those units too: a click on a part of it
/// (or on the unit's name beside the ruler's marker) and the ruler sets that unit.
///
/// Its action (Start, Pause or Resume, Done) is always there; Cancel while it counts; +1 where
/// switched on — and in Customize's editor all of them, to be styled, but two that take turns in one
/// place (`TimerLayout.hidden`).
struct TimerWidget: View {
    let widget: IslandWidget
    let room: WidgetRoom

    @Environment(AppModel.self) private var model
    @Environment(\.isElementEditing) private var isEditing
    @Environment(\.isWidgetPreview) private var isPreview
    /// The pointer is over the widget: the ruler's scroll view is made ready (`TimerRuler.isAwake`).
    @State private var isPointerOver = false

    /// Orange, like the iPhone's timer.
    static let tint = Color.orange

    /// The units the time is set in: minutes, and hours and seconds where switched on.
    static func units(_ widget: IslandWidget) -> TimerDraftUnits {
        TimerDraftUnits(hours: widget.shows(.timerHours), seconds: widget.shows(.timerSeconds))
    }

    /// The unit the ruler sets: the one picked, where the widget has it.
    static func unit(_ timers: TimerStore, units: TimerDraftUnits) -> TimerUnit {
        units.units.contains(timers.draftUnit) ? timers.draftUnit : .minutes
    }

    /// The length set, as the time shows it: "5:00", or in its units ("1:05", "0:05:30").
    static func draftText(_ duration: TimeInterval, units: TimerDraftUnits) -> String {
        if units.isMinutesOnly { return IslandFormat.minutesClock(duration) }
        return draftSegments(duration, units: units, current: nil).map(\.text).joined()
    }

    /// The length set in its units, the parts but `current` (and the colons) faded; `current` nil,
    /// none faded.
    static func draftSegments(_ duration: TimeInterval, units: TimerDraftUnits, current: TimerUnit?) -> [LabelSegment] {
        units.units.enumerated().flatMap { index, unit in
            let value = units.value(of: unit, in: duration)
            let part = LabelSegment(text: index == 0 ? "\(value)" : String(format: "%02d", value),
                                    isFaded: current.map { $0 != unit } ?? false)
            return index == 0 ? [part] : [LabelSegment(text: ":", isFaded: current != nil), part]
        }
    }

    /// A restyled time's parts: while the length is set in more units than minutes, the ones not
    /// being set faded, as the widget draws them; nil otherwise (one text).
    static func timeSegments(_ timers: TimerStore, units: TimerDraftUnits, picture: Bool) -> [LabelSegment]? {
        guard timers.countdown == .idle, !units.isMinutesOnly else { return nil }
        let unit = unit(timers, units: units)
        return draftSegments(timers.draftDuration, units: units, current: unit)
    }

    /// The time as it reads at `date`: the length being set, or what is left (in a picture too:
    /// Customize's editor shows the timer as it is).
    static func timeText(_ timers: TimerStore, units: TimerDraftUnits, picture: Bool, at date: Date) -> String {
        switch timers.countdown {
        case .idle:
            draftText(timers.draftDuration, units: units)
        default:
            countdownText((timers.countdown.remaining(at: date) ?? 0).rounded(.up), units: units)
        }
    }

    /// What is left, in the units the timer is set in: hours where it has them, minutes however
    /// many otherwise ("119:59").
    static func countdownText(_ seconds: TimeInterval, units: TimerDraftUnits) -> String {
        units.hours ? IslandFormat.clock(seconds) : IslandFormat.minutesClock(seconds)
    }

    /// Its action's name and symbol as it stands.
    static func action(_ countdown: CountdownState) -> (title: String, symbol: String) {
        switch countdown {
        case .idle: (String(localized: "Start"), "play.fill")
        case .running: (String(localized: "Pause"), "pause.fill")
        case .paused: (String(localized: "Resume"), "play.fill")
        case .finished: (String(localized: "Done"), "checkmark")
        }
    }

    /// The minutes left, rounded up (the ruler while it counts).
    static func minutesLeft(_ state: CountdownState, at date: Date) -> Int {
        Int(((state.remaining(at: date) ?? 0) / 60).rounded(.up))
    }

    private var isPicture: Bool { isPreview || isEditing }

    /// The unit's name beside the ruler's marker, as Customize set it; nil where it is switched off.
    static func unitName(_ widget: IslandWidget, _ ruler: PlacedPart) -> RulerUnitName? {
        guard widget.shows(.rulerUnit) else { return nil }
        return RulerUnitName(style: ruler.texts[.rulerUnit] ?? .plain, offset: ruler.ruler.unitOffset)
    }

    var body: some View {
        let timers = model.timers
        let units = Self.units(widget)
        let hidden = TimerLayout.hidden(widget, room, isCounting: timers.countdown.isRunning || timers.countdown.isPaused, isEditing: isEditing)
        WidgetCanvas(widget: widget, room: room.hiding(hidden)) { part in
            switch part.id {
            case .ruler:
                TimerRulerPart(look: widget.rulerLook(of: .ruler), units: units, compact: part.frame.height < 40,
                               showsLabels: min(part.slot.frame.height, part.frame.height) >= 44, isEndless: TimerLayout.isEndless(widget, room),
                               isPicture: isPicture, unitName: Self.unitName(widget, part), isAwake: isPointerOver)
            case .readout: TimerReadout(part: part, units: units, isPicture: isPicture)
            default: button(part, timers, units: units)
            }
        }
        .onHover { over in if !isPicture, over != isPointerOver { isPointerOver = over } }
        // Another unit picked: at once (the time's parts faded late, out of step with the ruler).
        .animation(Motion.content, value: timers.countdown)
        // Hours or Seconds switched off: what they can no longer show goes (live only: a picture
        // changes nothing).
        .onChange(of: units, initial: true) { _, units in
            if !isPicture { units.normalize(timers) }
        }
    }

    @ViewBuilder private func button(_ part: PlacedPart, _ timers: TimerStore, units: TimerDraftUnits) -> some View {
        let countdown = timers.countdown
        switch part.id {
        case .timerActions:
            let action = Self.action(countdown)
            WidgetButton(part: part, symbol: action.symbol, title: action.title, role: .main, tint: Self.tint) {
                switch countdown {
                case .idle: timers.start(duration: units.normalized(timers.draftDuration))
                case .running: timers.pause()
                case .paused: timers.resume()
                case .finished:
                    timers.acknowledge()
                    model.banners.dismiss(.timerFinished)
                }
            }
            .modifier(DisabledAtZero(units: units))
        case .addMinute:
            WidgetButton(part: part, symbol: "plus", title: String(localized: "+1 Minute")) {
                switch countdown {
                case .idle:
                    // A minute more on the length set: the ruler moves with it.
                    timers.draftDuration = units.normalized(timers.draftDuration + 60)
                    model.haptics.play(.tick)
                case .finished:
                    timers.add(seconds: 60)
                    model.banners.dismiss(.timerFinished)
                default:
                    timers.add(seconds: 60)
                }
            }
        default:
            // (Dim where it is shown with nothing to cancel: `TimerLayout.hidden`.)
            WidgetButton(part: part, symbol: "xmark", title: String(localized: "Cancel")) { timers.cancel() }
                .disabled(!countdown.isRunning && !countdown.isPaused && !isEditing)
                .transition(.opacity)
        }
    }
}

/// The Start button off at 0:00 (on the way to another time: nothing to count down). Read here and
/// not in the widget's body: the length changes at every tick of a swipe along the ruler, and the
/// body then built the whole widget again each time.
private struct DisabledAtZero: ViewModifier {
    let units: TimerDraftUnits

    @Environment(AppModel.self) private var model

    func body(content: Content) -> some View {
        let timers = model.timers
        content.disabled(timers.countdown == .idle && !units.canStart(timers.draftDuration))
    }
}

/// The time: the length being set (following the ruler exactly, unanimated: a cross-fade per tick
/// smeared the digits), each of its units a click away from the ruler setting it, the one it sets
/// bright — or what is left, dimmed while paused. A view of its own: it alone follows the length
/// being set (the widget's body does not read it).
private struct TimerReadout: View {
    let part: PlacedPart
    let units: TimerDraftUnits
    let isPicture: Bool

    @Environment(AppModel.self) private var model

    var body: some View {
        let timers = model.timers
        let countdown = timers.countdown
        let tint = TimerWidget.tint.opacity(countdown.isPaused ? 0.55 : 1)
        if countdown == .idle {
            let text = WidgetText(part: part, text: TimerWidget.draftText(timers.draftDuration, units: units),
                                  segments: TimerWidget.timeSegments(timers, units: units, picture: isPicture), tint: tint,
                                  // A part of the time clicked (its units and the colons between them, in turn).
                                  onPick: isPicture || units.isMinutesOnly ? nil : { timers.draftUnit = units.units[$0 / 2] })
                .transaction { $0.animation = nil }
            if units.isMinutesOnly {
                text
            } else {
                // To VoiceOver each unit is a button too.
                text.accessibilityRepresentation {
                    ForEach(units.units, id: \.self) { unit in
                        Button("\(units.value(of: unit, in: timers.draftDuration)) \(unit.accessibilityTitle)") { timers.draftUnit = unit }
                    }
                }
            }
        } else {
            TickingValue(countdown: countdown) { seconds in
                WidgetText(part: part, text: TimerWidget.countdownText(seconds, units: units), tint: tint)
            }
        }
    }
}

/// The ruler, as its look sets it (`RulerLook`): set the length while idle (in the unit picked:
/// minutes 1 to 120, or hours, or seconds), the minutes left while it counts; the unit's name beside
/// its marker. A picture (the gallery, Customize's editor and its panel) draws it at rest, on the
/// length set, and takes no pointer; its part is its whole box whatever it reads.
struct TimerRulerPart: View {
    let look: RulerLook
    let units: TimerDraftUnits
    let compact: Bool
    let showsLabels: Bool
    /// The scale goes on, faint, past its first and last values.
    var isEndless = false
    let isPicture: Bool
    let unitName: RulerUnitName?
    var isAwake = false

    @Environment(AppModel.self) private var model
    @Environment(\.widgetLayerPass) private var layerPass

    var body: some View {
        GeometryReader { proxy in
            let shape = RoundedRectangle(cornerRadius: look.corners.radius(height: proxy.size.height), style: .continuous)
            let isGlass = RulerLook.isGlass(look)
            // On a background, kept off its edges (round ends: as far in as they are round).
            let inset: CGFloat = look.material.hasShape ? (look.corners == .round ? proxy.size.height * 0.35 : 5) : 0
            ruler
                .padding(.horizontal, inset)
                .padding(.vertical, look.material.hasShape ? 3 : 0)
                .opacity(layerPass == .underlay ? 0 : 1)
                .frame(width: proxy.size.width, height: proxy.size.height)
                .background {
                    // Zoomed in Customize: the glass under the picture, the ticks in it (`SharpZoom`).
                    if look.material.hasShape, layerPass == .all || (layerPass == .underlay) == isGlass {
                        LookSurface(material: look.material, fill: look.fill, fillColor: look.fillColor, shape: shape)
                    }
                }
        }
    }

    private var tint: Color {
        switch look.color {
        case .automatic: TimerWidget.tint
        case .custom(let rgb): rgb.color
        case .artwork: model.media.artworkColor.map { Color($0) } ?? .islandAccent
        }
    }

    @ViewBuilder private var ruler: some View {
        let timers = model.timers
        let marker: CGFloat = compact ? 6 : 9
        let unit = TimerWidget.unit(timers, units: units)
        let range = units.range(of: unit)
        // Minutes only: 0 stays on the ruler as a landmark, it settles on 1.
        let shown = units.isMinutesOnly ? 0...range.upperBound : range
        // A click on the marker or the unit's name moves on to the next unit (and on a part of the time).
        let nextUnit: (() -> Void)? = units.isMinutesOnly ? nil : { timers.draftUnit = units.next(after: unit) }
        switch timers.countdown {
        case .idle where isPicture:
            TimerRuler(minutes: .constant(units.value(of: unit, in: timers.draftDuration)), range: shown,
                       minimum: range.lowerBound, unit: unit, nextUnit: nextUnit, unitName: unitName, showsLabels: showsLabels,
                       isEndless: isEndless, tint: tint, ends: look.ends, markerSize: marker)
                .allowsHitTesting(false)
        case .idle:
            TimerRuler(
                // A tick felt for every change made here (not read by this body: the length changes
                // at every tick of a swipe, and the body then built the ruler again each time).
                minutes: Binding(get: { units.value(of: unit, in: timers.draftDuration) },
                                 set: {
                                     let old = timers.draftDuration
                                     timers.draftDuration = units.duration(setting: unit, to: $0, in: old)
                                     if timers.draftDuration != old { model.haptics.play(.tick) }
                                 }),
                range: shown,
                minimum: range.lowerBound,
                unit: unit,
                nextUnit: nextUnit,
                unitName: unitName,
                showsLabels: showsLabels,
                isEndless: isEndless,
                tint: tint,
                ends: look.ends,
                onInteraction: { model.island.isInteracting = $0 },
                markerSize: marker,
                isAwake: isAwake
            )
        case .running(let endDate, _) where !isPicture:
            // Read again once a minute, on the countdown's own minute boundaries.
            let remaining = max(0, endDate.timeIntervalSinceNow)
            let boundary = endDate.addingTimeInterval(-60 * (remaining / 60).rounded(.up))
            PanelTimelineView(.periodic(from: boundary, by: 60)) { context in
                TimerRuler(minutes: .constant(TimerWidget.minutesLeft(timers.countdown, at: context.date)), unitName: unitName,
                           isEditable: false, showsLabels: showsLabels, isEndless: isEndless, tint: tint, ends: look.ends, markerSize: marker)
            }
        default:
            TimerRuler(minutes: .constant(TimerWidget.minutesLeft(timers.countdown, at: .now)), unitName: unitName,
                       isEditable: false, showsLabels: showsLabels, isEndless: isEndless, tint: tint, ends: look.ends, markerSize: marker)
                .allowsHitTesting(!isPicture)
        }
    }
}

extension TimerDraftUnits {
    /// Switching Hours or Seconds off drops what they can no longer show.
    @MainActor func normalize(_ timers: TimerStore) {
        let normalized = draft(timers.draftDuration)
        if normalized != timers.draftDuration { timers.draftDuration = normalized }
        if !units.contains(timers.draftUnit) { timers.draftUnit = .minutes }
    }
}
