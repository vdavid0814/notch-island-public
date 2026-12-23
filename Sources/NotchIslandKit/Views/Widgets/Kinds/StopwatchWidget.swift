import SwiftUI

/// The stopwatch: its buttons — Start or Pause, and Reset, dim until it has counted — and its time
/// (`StopwatchLayout`).
struct StopwatchWidget: View {
    let widget: IslandWidget
    let room: WidgetRoom

    @Environment(AppModel.self) private var model
    @Environment(\.isElementEditing) private var isEditing

    var body: some View {
        let timers = model.timers
        let state = timers.stopwatch
        WidgetCanvas(widget: widget, room: room) { part in
            switch part.id {
            case .stopwatchButton:
                WidgetButton(part: part, symbol: state.isRunning ? "pause.fill" : "play.fill",
                             title: state.isRunning ? String(localized: "Pause") : String(localized: "Start"), role: .main, tint: TimerWidget.tint) {
                    state.isRunning ? timers.pauseStopwatch() : timers.startStopwatch()
                }
            case .resetButton:
                WidgetButton(part: part, symbol: "arrow.counterclockwise", title: String(localized: "Reset")) { timers.resetStopwatch() }
                    .disabled(!timers.isStopwatchActive && !isEditing)
            default:
                TickingValue(stopwatch: state) { seconds in
                    WidgetText(part: part, text: IslandFormat.clock(seconds), tint: TimerWidget.tint.opacity(state.isRunning || !timers.isStopwatchActive ? 1 : 0.55))
                }
            }
        }
        .animation(Motion.content, value: state)
    }
}
