import SwiftUI

/// The stopwatch: on one line, Start at its leading end and Reset at its trailing one, the time large between them;
/// narrower, both buttons and then the time; about square, the time large over the two.
nonisolated enum StopwatchLayout {
    enum Arrangement: Int { case row, over, between }

    static func layout(_ widget: IslandWidget, _ room: WidgetRoom) -> WidgetLayout {
        let last: [TimeAndButtons.Place] = widget.shows(.resetButton) ? [[.resetButton]] : [], all = [[ElementID.stopwatchButton]] + last
        let parts = TimeAndButtons(widget: widget, room: room, time: widget.shows(.readout) ? .readout : nil, widest: "00:00")
        let arrangement: Arrangement = parts.plain.isMiddle(.stopwatchButton, last) ? .between : room.height < 56 ? .row : .over
        let slots = switch arrangement {
        case .between: parts.between(.stopwatchButton, last)
        case .row: parts.row(all)
        case .over: parts.over(all)
        }
        return WidgetLayout(arrangement: arrangement.rawValue, slots: slots)
    }
}
