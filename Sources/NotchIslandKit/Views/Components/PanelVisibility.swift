import SwiftUI

/// The panel is kept alive while the island shows something else (`IslandContentStack.keptPage`),
/// hidden. What its views would keep running on their own — clocks, system monitors — must wait
/// until it is shown again: at rest a hidden clock ticking once a second cost Energy Impact 2–5
/// (measured).
extension View {
    /// `start` when the view appears shown or its hidden panel is shown again; `stop` when it
    /// disappears or its panel is hidden. The panel's replacement for `onAppear`/`onDisappear`.
    func whileShown(_ start: @escaping () -> Void, stop: @escaping () -> Void = {}) -> some View {
        modifier(WhileShown(start: start, stop: stop))
    }
}

/// Whether the panel is hidden while its views are kept (`IslandContentStack.keptPage`). One object
/// for as long as the app runs, set with the presentation (`IslandModel`), and only the leaves that
/// pause read it. As an environment value it went through every view of the panel at each opening
/// and each close (the page picker measured itself again each time), and at every banner over it.
@Observable final class PanelHiding {
    var isHidden: Bool
    init(_ isHidden: Bool) { self.isHidden = isHidden }
}

/// A page of the open panel kept built while another one is shown (`ExpandedView`): whether it is
/// the shown one. An object only the leaves that pause read (`WhileShown`, `PanelTimelineView`, the
/// scrubber's line), so a page switch re-derives only them: an environment value written at each
/// switch goes through every view of both pages (Settings' deck: 60–80 ms a switch, measured).
@Observable final class PanelPageShown {
    var isShown: Bool
    init(_ isShown: Bool) { self.isShown = isShown }
}

extension EnvironmentValues {
    /// The panel this view is on (nil: not on the island's, Settings' previews and pictures).
    @Entry var panelHiding: PanelHiding? = nil
    /// The page this view is on, in the open panel (nil: not on one of its pages).
    @Entry var panelPageShown: PanelPageShown? = nil
}

/// Takes a layer's running animation off once what it is on is hidden, and for longer than a panel takes to close or a page to
/// turn. Unseen, at opacity 0 or hidden outright, it had the window server render all the glass over it at every frame: under a
/// question's card 144 mW against 16, behind another page of the panel ~970 against 17 (measured, Dec 26).
@MainActor final class UnseenRest {
    static let after: TimeInterval = 1.2

    private(set) var isResting = false
    private var isHidden: Bool?
    private let pending = DelayedAction()

    /// `begins` once the animation is to go. Shown again, it is to be back at once.
    func follow(hidden: Bool, begins: @escaping @MainActor () -> Void) {
        guard hidden != isHidden else { return }
        let isFirst = isHidden == nil
        isHidden = hidden
        guard hidden, !isFirst else {
            pending.cancel()
            isResting = hidden
            return
        }
        pending.schedule(after: Self.after) { [weak self] in
            self?.isResting = true
            begins()
        }
    }
}

private struct WhileShown: ViewModifier {
    let start: () -> Void
    let stop: () -> Void
    @Environment(\.panelHiding) private var panelHiding
    @Environment(\.panelPageShown) private var pageShown
    @Environment(\.isWidgetPreview) private var isPreview
    @Environment(\.isHeaderPicture) private var isHeaderPicture
    @State private var isRunning = false

    func body(content: Content) -> some View {
        let isHidden = panelHiding?.isHidden == true || pageShown?.isShown == false
            || ((isPreview || isHeaderPicture) && !SettingsPresence.shared.isShown)
        content
            .onAppear { set(!isHidden) }
            .onDisappear { set(false) }
            .onChange(of: isHidden) { _, hidden in set(!hidden) }
    }

    private func set(_ running: Bool) {
        guard running != isRunning else { return }
        isRunning = running
        running ? start() : stop()
    }
}

/// `content` with a `reading` that stands still while its page is hidden: neither asked for nor
/// observed then. A graph of the last minutes is drawn into a picture, and the monitors go on
/// noting for it at rest: every page kept hidden drew its graph anew each 15 s, unseen.
struct ReadWhileShown<Reading, Content: View>: View {
    let reading: () -> Reading
    @ViewBuilder let content: (Reading) -> Content
    @Environment(\.panelHiding) private var panelHiding
    @Environment(\.panelPageShown) private var pageShown
    @State private var last = Last()

    private final class Last { var reading: Reading? }

    init(_ reading: @escaping () -> Reading, @ViewBuilder content: @escaping (Reading) -> Content) {
        self.reading = reading
        self.content = content
    }

    var body: some View { content(current(isHidden: panelHiding?.isHidden == true || pageShown?.isShown == false)) }

    private func current(isHidden: Bool) -> Reading {
        if isHidden, let kept = last.reading { return kept }
        let reading = reading()
        last.reading = reading
        return reading
    }
}

/// A timeline that stands still while its panel is hidden: one entry, then none until shown again
/// (a new schedule, which the timeline starts over from the present).
struct PanelTimeline<Base: TimelineSchedule>: TimelineSchedule {
    let base: Base
    let isPaused: Bool

    func entries(from startDate: Date, mode: TimelineScheduleMode) -> AnyIterator<Date> {
        if isPaused { return AnyIterator(CollectionOfOne(startDate).makeIterator()) }
        var entries = base.entries(from: startDate, mode: mode).makeIterator()
        return AnyIterator { entries.next() }
    }
}

/// A `TimelineView` that stands still while its panel is hidden (`PanelTimeline`). A view of its
/// own, so only the timeline reads the panel's visibility: read by a whole widget, showing the
/// panel re-derived the widget (the timer's ruler: ~15 ms per open, measured).
struct PanelTimelineView<Schedule: TimelineSchedule, Content: View>: View {
    let schedule: Schedule
    @ViewBuilder let content: (TimelineViewDefaultContext) -> Content
    @Environment(\.panelHiding) private var panelHiding
    @Environment(\.panelPageShown) private var pageShown
    /// The editor's canvas is a picture: one entry, never a tick.
    @Environment(\.widgetRenderMode) private var renderMode
    /// Settings' pictures (the gallery's previews, the stage's header) tick only while Settings
    /// is on screen: it is kept while closed (`SettingsWindow`), and their clocks woke the app
    /// every second for nothing.
    @Environment(\.isWidgetPreview) private var isPreview
    @Environment(\.isHeaderPicture) private var isHeaderPicture

    private var isHidden: Bool {
        panelHiding?.isHidden == true || pageShown?.isShown == false || ((isPreview || isHeaderPicture) && !SettingsPresence.shared.isShown)
    }

    init(_ schedule: Schedule, @ViewBuilder content: @escaping (TimelineViewDefaultContext) -> Content) {
        self.schedule = schedule
        self.content = content
    }

    var body: some View {
        TimelineView(PanelTimeline(base: schedule, isPaused: isHidden || renderMode == .canvas), content: content)
    }
}
