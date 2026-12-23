import SwiftUI

/// The battery's chart under the header Daily Usage has: what it is and the level, the day at the other end. On one row
/// the level comes first, its name over it as a readout has them, and the chart has the rest.
nonisolated enum BatteryChartLayout {
    private enum Arrangement: Int { case row, tall, narrow }

    /// Lower than this, there is no room for a chart under the header.
    static let leastTall: CGFloat = 64
    /// Between the level and the chart beside it.
    private static let gap: CGFloat = 12

    static func layout(_ widget: IslandWidget, _ room: WidgetRoom) -> WidgetLayout {
        guard room.height < leastTall else {
            let header = UsageHeader(title: widget.shows(.chartTitle) ? .init(id: .chartTitle, texts: [BatteryChartWidget.title]) : nil,
                                     value: widget.shows(.value) ? .value : nil, day: widget.shows(.label) ? .label : nil, in: room)
            return WidgetLayout(arrangement: (header.isWithoutDay ? Arrangement.narrow : .tall).rawValue,
                                slots: header.slots + [.drawing(.chart, room.under(header))])
        }
        return WidgetLayout(arrangement: Arrangement.row.rawValue, slots: row(widget, room))
    }

    private static func row(_ widget: IslandWidget, _ room: WidgetRoom) -> [WidgetSlot] {
        let margin = room.textMargin, end = room.width - margin
        // One line over the level: what it is, or, without that, the day.
        let caption = [ElementID.chartTitle, .label].first { widget.shows($0) }
        let captionSize = LayoutKit.points(room.height, 0.38, 10...13), valueSize = LayoutKit.points(room.height, 0.68, 16...26)
        let texts = CGRect(x: margin, y: 0, width: (valueSize * UsageHeader.figureShare).rounded(), height: room.height)
        let (first, second) = LayoutKit.pair(first: captionSize, second: valueSize, in: texts)
        // As tall as the two lines: the first's top is the bars', the last's foot theirs.
        func chart(from x: CGFloat) -> WidgetSlot {
            .drawing(.chart, CGRect(x: x, y: first.minY, width: max(end - x, 1), height: max(second.maxY - first.minY, 1)))
        }
        let figure = TextSlot.value(valueSize, widest: "100%")
        switch (caption, widget.shows(.value)) {
        case (nil, false): return [chart(from: margin)]
        case (nil, true): return [.text(.value, texts, figure), chart(from: texts.maxX + gap)]
        case (let caption?, true): return [.text(caption, first, .caption(captionSize)), .text(.value, second, figure), chart(from: texts.maxX + gap)]
        case (let caption?, false): return [.text(caption, texts, .caption(captionSize + 2)), chart(from: texts.maxX + gap)]
        }
    }

    /// How many hours, up to now, a chart of `size` shows: the whole day with its hours written under it, unless it is so
    /// small that a day's bars would be hairs: then the last ones, each wide enough to read.
    static func hours(in size: CGSize) -> Int {
        guard size.height < ChartAxis.low, size.width < 24 * 5 else { return 24 }
        return min(max(Int(size.width / 9), 8), 24)
    }
}
