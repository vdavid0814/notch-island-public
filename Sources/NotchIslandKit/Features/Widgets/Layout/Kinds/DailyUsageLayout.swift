import SwiftUI

/// Daily Usage: the title and the picked day's percentage, the day at the other end, over the bars. In a narrow widget
/// the percentage stands at the other end, the day is the coloured bar's.
nonisolated enum DailyUsageLayout {
    private enum Arrangement: Int { case wide, narrow }

    static func layout(_ widget: IslandWidget, _ room: WidgetRoom) -> WidgetLayout {
        let header = UsageHeader(title: widget.shows(.label) ? .init(id: .label, texts: [DailyUsageWidget.title]) : nil,
                                 value: widget.shows(.value) ? .value : nil, day: widget.shows(.usageDay) ? .usageDay : nil, in: room)
        let arrangement = header.isWithoutDay ? Arrangement.narrow : .wide
        return WidgetLayout(arrangement: arrangement.rawValue, slots: header.slots + [.drawing(.chart, room.under(header))])
    }
}
