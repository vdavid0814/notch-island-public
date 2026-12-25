import SwiftUI

/// Every kind's layout, by kind: the one place a widget's parts get their slots from (`WidgetLayout`).
nonisolated enum WidgetLayouts {
    static func layout(_ widget: IslandWidget, _ room: WidgetRoom) -> WidgetLayout {
        var layout = letters(widget, room).boxed(in: room)
        guard widget.drawsAsBefore, widget.kind.hadWholeUnits else { return layout }
        layout.slots = layout.slots.map { slot in
            guard var text = slot.text else { return slot }
            (text.unit, text.hasSmallUnits) = (nil, false)
            return .text(slot.id, slot.frame, text)
        }
        return layout
    }

    /// Its texts where their letters stand, those without a box of their kind's own.
    private static func letters(_ widget: IslandWidget, _ room: WidgetRoom) -> WidgetLayout {
        if let control = widget.kind.control { return ControlLayout.layout(control, widget, room) }
        if widget.kind.level != nil { return LevelLayout.layout(widget, room) }
        if widget.kind.isReadout { return ReadingLayout.layout(widget, room) }
        return switch widget.kind {
        case .nowPlaying: NowPlayingLayout.layout(widget, room)
        case .timer: TimerLayout.layout(widget, room)
        case .stopwatch: StopwatchLayout.layout(widget, room)
        case .dateTime: DateTimeLayout.layout(widget, room)
        case .battery: BatteryLayout.layout(widget, room)
        case .analogClock: ClockFaceLayout.layout(widget, room)
        case .monthCalendar: MonthCalendarLayout.layout(widget, room)
        case .batteryChart: BatteryChartLayout.layout(widget, room)
        case .batteryUsage: DailyUsageLayout.layout(widget, room)
        case .appUsage: AppUsageLayout.layout(widget, room)
        case .upNext: UpNextLayout.layout(widget, room)
        case .lyrics: LyricsLayout.layout(widget, room)
        case .shelf: ShelfLayout.layout(widget, room)
        case .clipboard: ClipboardLayout.layout(widget, room)
        case .systemStats: SystemStatsLayout.layout(widget, room)
        case .fanControl: FanControlLayout.layout(widget, room)
        default: WidgetLayout()
        }
    }

    /// Whether `element` has room at this size: one switched on that has none is not drawn (Customize
    /// shows it off then). Some are drawn as something in another part.
    static func hasRoom(for element: ElementID, in widget: IslandWidget, room: WidgetRoom) -> Bool {
        var shown = widget
        shown.options.insert(element)
        let layout = layout(shown, room)
        switch widget.kind {
        case .systemStats:
            let areDials = [.dial, .dialBeside].contains(SystemStatsLayout.style(shown, room))
            if element == .statsDials { return areDials }
            if element == .statsValues {
                // With the graph: some sizes have room for it only with them, some only without.
                shown.options.remove(element)
                return widget.shows(.statsGraph) && !areDials && [layout, self.layout(shown, room)].contains { $0[.statsGraph] != nil }
            }
            // A load is a line in the graph too, and nothing else where that stands alone.
            if SystemStatsLayout.loads.contains(element), layout[.statsGraph] != nil { return true }
        // Cut out of the battery.
        case .battery where element == .percentage && layout[.batteryGlyph] != nil: return true
        default: break
        }
        let parts = widget.kind.spec.parts(of: element)
        return parts.isEmpty || parts.contains { layout[$0] != nil }
    }
}

nonisolated extension IslandWidgetKind {
    /// Version 5 set the units of its figures ("94%", "3h 12m left") as large as those.
    fileprivate var hadWholeUnits: Bool { level != nil || self == .battery || self == .batteryHealth }

    /// What is placed on it by hand in version 5 is drawn as it was there (`WidgetConfig.drawsAsBefore`).
    var isDrawnAnotherWay: Bool { hadWholeUnits || isReadout || self == .systemStats || self == .shelf }
}

nonisolated extension WidgetKindSpec {
    /// The movable parts `element`'s switch shows (previous and next, one switch); none for a switch
    /// that changes something inside a part.
    func parts(of element: ElementID) -> [ElementID] {
        movable.filter { $0 == element || ElementID.pairSwitch(of: $0) == element }
    }
}
