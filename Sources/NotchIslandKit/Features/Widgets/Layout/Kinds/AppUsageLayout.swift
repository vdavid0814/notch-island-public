import SwiftUI

/// Usage by App: the title, a small glass capsule in the widget's corner, and the day at the other end,
/// over as many of the apps as the room holds — in two columns where it is wide.
nonisolated enum AppUsageLayout {
    /// The most apps it lists.
    static let most = 8
    /// Between two rows.
    static let rowGap: CGFloat = 5
    /// From one app to the next, the least; closer than `barPitch` the rows have no bars under their names.
    static let leastPitch: CGFloat = 12, barPitch: CGFloat = 16.8
    /// The same where no number of rows is set: closer in a low list, which so holds three rather than two.
    private static let pitch: CGFloat = 17, lowPitch: CGFloat = 14
    /// A column holds an icon, a name and a percent from this width on.
    private static let leastColumn: CGFloat = 114
    private static let columnGap: CGFloat = 18
    /// From this width on a column whose rows are too close for bars under their names has them beside those.
    static let leastBarred: CGFloat = 150

    static func layout(_ widget: IslandWidget, _ room: WidgetRoom) -> WidgetLayout {
        let title = UsageHeader.Title(id: .label, texts: [AppUsageWidget.title, AppUsageWidget.energyTitle], isButton: true)
        let header = UsageHeader(title: widget.shows(.label) ? title : nil, day: widget.shows(.usageDay) ? .usageDay : nil, in: room)
        return WidgetLayout(slots: header.slots + [.drawing(.appList, room.under(header))])
    }

    /// How a list of `size` shows `apps` of them: as many as set, where they fit, else as many as read well.
    static func columns(_ widget: IslandWidget, size: CGSize, apps: Int = most) -> ListColumns {
        func held(_ pitch: CGFloat) -> Int { max(Int((size.height + rowGap) / pitch), 1) }
        let lines = held(size.height < 64 ? lowPitch : pitch)
        let fitting = ListColumns.fitting(size.width, least: leastColumn, gap: columnGap, most: 2)
        return ListColumns(min(widget.config.count ?? lines * fitting, apps, most), fitting: fitting, lines: lines, most: held(leastPitch), gap: columnGap)
    }

    /// The rows it shows at its size on a page's own cells, its list as Customize sized it.
    static func rows(_ widget: IslandWidget) -> Int {
        let room = WidgetRoom(outer: WidgetZoom.designSize(span: widget.frame.size), padding: WidgetMetrics.padding(for: widget))
        return columns(widget, size: WidgetPlacement.parts(of: widget, in: room).first { $0.id == .appList }?.frame.size ?? .zero).count
    }
}
