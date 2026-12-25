import SwiftUI

/// Up Next: its title over the coming events, as many as the room holds, in columns side by side where it is wide; on one row
/// of the board the events alone.
nonisolated enum UpNextLayout {
    /// The most events it lists.
    static let most = 12
    /// Between two rows, at the least.
    static let rowGap: CGFloat = 6
    /// From one event to the next where no number is set, closer in a low list, and the least it comes to.
    private static let pitch: CGFloat = 28, lowPitch: CGFloat = 24, leastPitch: CGFloat = 17
    /// A column holds a title, a time and Join from this width on.
    private static let leastColumn: CGFloat = 150, columnGap: CGFloat = 16

    static func layout(_ widget: IslandWidget, _ room: WidgetRoom) -> WidgetLayout {
        let title = UsageHeader.Title(id: .label, texts: [UpNextWidget.title])
        let header = UsageHeader(title: widget.shows(.label) && !room.isRow ? title : nil, in: room)
        var list = room.under(header)
        if room.isRow { list = CGRect(x: room.textMargin, y: 0, width: list.width, height: max(room.height, 1)) }
        return WidgetLayout(slots: header.slots + [.drawing(.eventList, list)])
    }

    /// How a list of `size` shows `events` of them: as many as set, where they fit, else as many as read well.
    static func columns(_ widget: IslandWidget, size: CGSize, events: Int = most) -> ListColumns {
        func held(_ pitch: CGFloat) -> Int { max(Int((size.height + rowGap) / pitch), 1) }
        let lines = held(size.height < 64 ? lowPitch : pitch)
        let fitting = ListColumns.fitting(size.width, least: leastColumn, gap: columnGap, most: 3)
        let wanted = min(widget.config.count ?? lines * fitting, events, most)
        guard wanted > lines * fitting || wanted == min(lines * fitting, most) else {
            return ListColumns(all: wanted, fitting: fitting, lines: lines, gap: columnGap)
        }
        return ListColumns(wanted, fitting: fitting, lines: lines, most: held(leastPitch), gap: columnGap)
    }

    /// The rows it shows at its size on a page's own cells, its list as Customize sized it (Settings' stepper).
    static func rows(_ widget: IslandWidget) -> Int {
        let room = WidgetRoom(outer: WidgetZoom.designSize(span: widget.frame.size), padding: WidgetMetrics.padding(for: widget))
        return columns(widget, size: WidgetPlacement.parts(of: widget, in: room).first { $0.id == .eventList }?.frame.size ?? .zero).count
    }
}
