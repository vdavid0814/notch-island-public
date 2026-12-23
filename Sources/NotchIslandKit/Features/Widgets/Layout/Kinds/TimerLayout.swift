import SwiftUI

/// The timer: its ruler over a row in the widget's bottom corners — the buttons down to the leading one, the time down
/// to the trailing one, each as far from the side as from the bottom, whatever its width. On one row, that row alone; a long
/// one, the ruler between the two, all on one middle; narrow and tall, the time large under the ruler, over the buttons.
/// Without the ruler it is laid out as the stopwatch is.
nonisolated enum TimerLayout {
    enum Arrangement: Int { case row, ruled, over, inLine, stacked, between }

    /// The buttons and the time need this much under a ruler.
    private static let leastRow: CGFloat = 22
    /// Below this the ruler's ticks would be too short to read or grab.
    private static let leastRuler: CGFloat = 18
    /// Beside the buttons on one row, some seven minutes of it: shorter, it says nothing.
    private static let leastInRow: CGFloat = 54
    /// Shorter than this it is no shorter for being in the middle.
    private static let leastMiddle: CGFloat = 80
    /// Between the ruler and what is beside it (it fades out towards both): less where it is short.
    private static func lineGap(_ free: CGFloat) -> CGFloat { free < 100 ? 6 : 12 }
    /// Narrower than this three buttons leave the time no room: +1 and Cancel take turns in one place.
    private static let leastForAll: CGFloat = 210
    /// From this width on the ruler goes on, faint, before its 0: in a narrower one what is empty there is short.
    private static let leastEndless: CGFloat = 260

    /// The ruler's room over the row (its ticks and the marker under them); 0 where it has none.
    static func rulerHeight(_ room: WidgetRoom) -> CGFloat {
        let ruler: CGFloat = room.height >= 100 ? min(room.height * 0.52, 88) : 36
        let space = min(ruler, room.height - leastRow - 4)
        return space >= leastRuler ? space.rounded(.down) : 0
    }

    /// The ruler goes on before its first value and past its last: beside the buttons, and where it would leave a hole
    /// over them.
    static func isEndless(_ widget: IslandWidget, _ room: WidgetRoom) -> Bool { arrangement(widget, room) == .inLine || room.width >= leastEndless }

    /// What the timer has no use for as it is now: Cancel while it waits; where they take turns, +1 while it counts.
    /// `isEditing`: Customize shows all that has a place of its own.
    static func hidden(_ widget: IslandWidget, _ room: WidgetRoom, isCounting: Bool, isEditing: Bool) -> Set<ElementID> {
        if takesTurns(widget, room) { return isCounting && !isEditing ? [.addMinute] : [.timerCancel] }
        // The time stands in the middle of two buttons, or over the two: it is there with both of them seen.
        return isCounting || isEditing || [.between, .over, .stacked].contains(arrangement(widget, room)) ? [] : [.timerCancel]
    }

    private static func takesTurns(_ widget: IslandWidget, _ room: WidgetRoom) -> Bool {
        widget.shows(.addMinute) && room.width < leastForAll && ![.stacked, .over].contains(arrangement(widget, room))
    }

    private static func parts(_ widget: IslandWidget, _ room: WidgetRoom) -> TimeAndButtons {
        TimeAndButtons(widget: widget, room: room, time: widget.shows(.readout) ? .readout : nil, widest: widget.shows(.timerHours) ? "0:00:00" : "00:00")
    }

    /// Its buttons but the main one. (Cancel's place is kept while no timer runs — the time keeps its size as one starts —
    /// and never given up: a timer that counts can always be stopped.)
    private static func others(_ widget: IslandWidget, takeTurns: Bool) -> [TimeAndButtons.Place] {
        guard widget.shows(.addMinute) else { return [[.timerCancel]] }
        return takeTurns ? [[.addMinute, .timerCancel]] : [[.addMinute], [.timerCancel]]
    }

    static func arrangement(_ widget: IslandWidget, _ room: WidgetRoom) -> Arrangement {
        let parts = parts(widget, room).plain, all = [[.timerActions]] + others(widget, takeTurns: room.width < leastForAll)
        guard widget.shows(.ruler) else {
            if parts.isMiddle(.timerActions, others(widget, takeTurns: false)) { return .between }
            return room.height < 56 ? .row : .over
        }
        if room.isRow {
            let free = parts.onMiddle(all).free
            let length = free.upperBound - free.lowerBound
            return length - 2 * lineGap(length) >= leastInRow ? .inLine : .row
        }
        let height = rulerHeight(room)
        guard height > 0 else { return .row }
        // On three rows the time has a line of its own where it would be clearly smaller beside the buttons.
        return room.height >= 100 && widget.shows(.readout) && parts.endSize(all, under: height + 4) < stackedSize(room) * 0.9 ? .stacked : .ruled
    }

    /// How large the time is on a line of its own.
    private static func stackedSize(_ room: WidgetRoom) -> CGFloat { LayoutKit.points(room.height, 0.3, 28...40) }

    static func layout(_ widget: IslandWidget, _ room: WidgetRoom) -> WidgetLayout {
        let arrangement = arrangement(widget, room), parts = parts(widget, room)
        let others = others(widget, takeTurns: takesTurns(widget, room)), all = [[.timerActions]] + others
        func ruler(_ rect: CGRect) -> WidgetSlot { .drawing(.ruler, rect) }
        let slots: [WidgetSlot]
        switch arrangement {
        case .row: slots = parts.row(all)
        case .ruled:
            let height = rulerHeight(room)
            slots = [ruler(CGRect(x: 0, y: 0, width: room.width, height: height))] + parts.atEnds(all, under: height + 4)
        case .over: slots = parts.over(all)
        case .inLine:
            let line = parts.onMiddle(all, isFilled: true), gap = lineGap(line.free.upperBound - line.free.lowerBound)
            let from = line.free.lowerBound + gap, to = line.free.upperBound - gap
            // In the widget's own middle, where that makes it little shorter and it is long enough.
            let middle = room.width / 2, half = min(middle - from, to - middle), isMiddle = 2 * half >= max((to - from) * 0.85, leastMiddle)
            slots = [ruler(CGRect(x: isMiddle ? middle - half : from, y: 0, width: isMiddle ? 2 * half : to - from, height: room.height))] + line.slots
        case .stacked:
            let low = parts.low(all, size: stackedSize(room), side: LayoutKit.points(room.height, 0.26, 28...40).rounded())
            let height = (low.map(\.frame.minY).min() ?? room.height) - LayoutKit.sectionGap
            slots = [ruler(CGRect(x: 0, y: 0, width: room.width, height: max(height, 1)))] + low
        case .between: slots = parts.between(.timerActions, others)
        }
        return WidgetLayout(arrangement: arrangement.rawValue, slots: slots)
    }
}
