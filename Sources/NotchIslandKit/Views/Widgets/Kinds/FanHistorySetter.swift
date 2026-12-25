import SwiftUI

/// A graph of the last minutes (Fan Control's, System's), as far back as its widget is set to — or,
/// unfolded by a click on its time, the timer's ruler setting that (`FanHistorySetter`).
struct HistoryGraph<Graph: View>: View {
    let widget: IslandWidget
    let picture: Bool
    let size: CGSize
    /// The graph, and what a click on its time does (nil: a picture).
    @ViewBuilder let graph: ((() -> Void)?) -> Graph

    @Environment(AppModel.self) private var model

    @State private var isSetting = false
    @State private var draft = WidgetConfig.secondsRange.upperBound

    var body: some View {
        ZStack(alignment: .top) {
            if isSetting {
                FanHistorySetter(seconds: $draft, size: size, done: fold)
                    .transition(.move(edge: .top).combined(with: .opacity))
            } else {
                graph(picture ? nil : { unfold() })
                    .transition(.opacity)
            }
        }
        .frame(width: size.width, height: size.height, alignment: .top)
        // A hair wider than its frame: the capitals' and figures' rounds reach past it.
        .clipShape(Rectangle().inset(by: -2))
        // Away before Done (the island closed, another page): what was set stays, the graph is back.
        .whileShown {} stop: {
            guard isSetting else { return }
            commit()
            withoutAnimation { isSetting = false }
        }
    }

    private func unfold() {
        draft = FanControlWidget.seconds(widget)
        withAnimation(Motion.content) { isSetting = true }
    }

    private func fold() {
        commit()
        withAnimation(Motion.content) { isSetting = false }
    }

    private func commit() {
        let seconds = FanControlWidget.stored(draft)
        guard widget.config.seconds != seconds else { return }
        model.boards.store(containing: widget.id)?.update(widget.id) { $0.config.seconds = seconds }
    }
}

/// How far back the graph reaches, set as the timer is: its ruler over a row of Done (at the left)
/// and the time (at the right), in the timer's orange. The ruler sets the minutes or the seconds —
/// a click on either in the time, or on the unit's name beside the marker, picks which — and each
/// step of it is felt.
struct FanHistorySetter: View {
    @Binding var seconds: Int
    let size: CGSize
    let done: () -> Void

    @Environment(AppModel.self) private var model
    @State private var unit = TimerUnit.minutes

    /// Laid out as a timer of its size: a ruler, its main button and the time.
    private static let timer = IslandWidget(kind: .timer, frame: GridRect(column: 0, row: 0, width: 5, height: 2), options: [.ruler, .readout])

    var body: some View {
        WidgetCanvas(widget: Self.timer, room: WidgetRoom(size: size)) { part in
            switch part.id {
            case .ruler:
                TimerRuler(minutes: Binding(get: { unit == .minutes ? seconds / 60 : seconds % 60 }, set: set),
                           range: Self.range(of: unit, at: seconds), minimum: 0, unit: unit, nextUnit: nextUnit, unitName: RulerUnitName(),
                           showsLabels: part.frame.height >= 44, tint: TimerWidget.tint,
                           onInteraction: { model.island.isInteracting = $0 }, markerSize: part.frame.height < 44 ? 6 : 9, isAwake: true)
            case .timerActions:
                WidgetButton(part: part, symbol: "checkmark", title: String(localized: "Done"), role: .main, tint: TimerWidget.tint, action: done)
            case .readout:
                // "2:30", as the timer writes it: the part the ruler sets bright, a click on the other picks it.
                let segments = [LabelSegment(text: "\(seconds / 60)", isFaded: unit != .minutes), LabelSegment(text: ":", isFaded: true),
                                LabelSegment(text: String(format: "%02d", seconds % 60), isFaded: unit != .seconds)]
                WidgetText(part: part, text: segments.map(\.text).joined(), segments: segments, tint: TimerWidget.tint) { index in
                    if index != 1 { unit = index == 0 ? .minutes : .seconds }
                }
                .transaction { $0.animation = nil }
            default: EmptyView()
            }
        }
    }

    /// What the ruler offers in `unit` at a reach of `seconds`: minutes 0 to 10; seconds from 10
    /// while the minutes are 0 (nothing it cannot be set to), from 0 once a minute is set.
    static func range(of unit: TimerUnit, at seconds: Int) -> ClosedRange<Int> {
        if unit == .minutes { return 0...(WidgetConfig.secondsRange.upperBound / 60) }
        return (seconds < 60 ? WidgetConfig.secondsRange.lowerBound : 0)...59
    }

    private func nextUnit() {
        unit = unit == .minutes ? .seconds : .minutes
    }

    /// The ruler moved: the unit it sets to `value`, the other kept, held between ten seconds and
    /// ten minutes; a tick felt for each change.
    private func set(_ value: Int) {
        let total = unit == .minutes ? value * 60 + seconds % 60 : seconds / 60 * 60 + value
        let held = FanControlWidget.clamped(total)
        guard held != seconds else { return }
        seconds = held
        model.haptics.play(.tick)
    }
}
