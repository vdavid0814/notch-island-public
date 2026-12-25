import SwiftUI

/// One widget on its background, laid out for exactly `size`. A right-click edits it (Settings ▸
/// Widgets).
struct IslandWidgetView: View {
    let widget: IslandWidget
    let size: CGSize

    @Environment(\.controlSize) private var controlSize
    @Environment(\.isWidgetPreview) private var isPreview
    @Environment(\.widgetBoard) private var board
    @Environment(\.widgetRenderMode) private var renderMode
    @Environment(\.drawsWidgetSurface) private var drawsSurface
    @Environment(\.widgetLayerPass) private var layerPass
    @Environment(\.widgetsOnCenterGlass) private var onCenterGlass
    @Environment(AppModel.self) private var model

    var body: some View {
        let padding = WidgetMetrics.padding(for: widget)
        let inner = CGSize(width: max(0, size.width - 2 * padding), height: max(0, size.height - 2 * padding))
        let accent = accent
        let corners = Self.outerCorners(widget, size: size, board: board)
        content(inner)
            .frame(width: inner.width, height: inner.height)
            .controlSize(inner.height < WidgetMetrics.singleRowHeight ? .small : Metrics.Control.smaller(controlSize))
            .modifier(OptionalTint(color: accent))
            .padding(padding)
            .frame(width: size.width, height: size.height)
            .environment(\.widgetShape, WidgetShape(size: size, corners: corners))
            .coordinateSpace(.named(WidgetShape.space))
            .canvasPicture(renderMode == .canvas)
            .background {
                if drawsSurface, layerPass != .overlay { WidgetSurface(widget: widget, size: size, accent: accent, corners: corners) }
            }
            .islandMenu(isEnabled: !isPreview && renderMode == .live) { [model, widget] in
                IslandMenuItem(String(localized: "Edit \(widget.kind.title)"), systemImage: "slider.horizontal.3") { model.editWidget(widget.id) }
                IslandMenuItem("Duplicate", systemImage: "plus.square.on.square") {
                    if (model.boards.store(containing: widget.id) ?? model.widgets).duplicate(widget.id) == nil { NSSound.beep() }
                }
                IslandMenuItem("Edit Widgets", systemImage: "square.grid.3x2") { model.showCustomize() }
            }
    }

    static let neutralAccent = Color(white: 0.42)

    /// The system's accent; for Now Playing, the colour of the cover on a coloured background, and
    /// on a plate (or none) a grey as neutral as the plate. On Control Center's glass (Clear) the grey
    /// too: the coloured tile is black there, not the cover's colour, and Listen Again came out in the
    /// cover's brown (Dec 2).
    private var accent: Color? {
        guard widget.kind == .nowPlaying else { return nil }
        guard widget.background == .tinted, !onCenterGlass else { return Self.neutralAccent }
        // Nothing playing: Listen Again's song's cover.
        if NowPlayingWidget.listenAgain(model) != nil { return model.media.lastPlayedColor.map { Color($0) } }
        return model.media.artworkColor.map { Color($0) }
    }

    /// On the panel's board, concentric with the panel where the widget sits in its bottom corner;
    /// elsewhere (a picture in Settings) the standard corners.
    static func outerCorners(_ widget: IslandWidget, size: CGSize, board: WidgetBoardShape?) -> RectangleCornerRadii {
        let square = WidgetMetrics.isRound(widget) ? CGSize(width: min(size.width, size.height), height: min(size.width, size.height)) : size
        return ConcentricGeometry.outer(for: widget.frame, grid: board?.grid ?? .standard, size: square,
                                        boardCorner: board?.cornerRadius ?? WidgetMetrics.cornerRadius)
    }

    /// Whether `element` has room in `widget`, drawn `size` large (`WidgetLayouts.hasRoom`).
    static func hasRoom(for element: ElementID, in widget: IslandWidget, size: CGSize) -> Bool {
        WidgetLayouts.hasRoom(for: element, in: widget, room: room(widget, size: size, board: nil))
    }

    /// The inside `widget` lays its parts out in, drawn `size` large on `board`: the one its editor and
    /// inspector place them in too.
    static func room(_ widget: IslandWidget, size: CGSize, board: WidgetBoardShape?) -> WidgetRoom {
        var room = WidgetRoom(outer: size, padding: WidgetMetrics.padding(for: widget), corners: outerCorners(widget, size: size, board: board))
        if let board { room.gap = board.grid.gap }
        return room
    }

    @ViewBuilder private func content(_ inner: CGSize) -> some View {
        let room = Self.room(widget, size: size, board: board), widget = WidgetPlacement.current(widget, in: room)
        switch widget.kind {
        case .dateTime: DateTimeWidget(widget: widget, room: room)
        case .stopwatch: StopwatchWidget(widget: widget, room: room)
        case .nowPlaying:
            NowPlayingWidget(widget: widget, room: room)
        case .systemStats: SystemStatsWidget(widget: widget, room: room)
        case .worldClock: WorldClockWidget(widget: widget, room: room)
        case .clipboard: ClipboardWidget(widget: widget, room: room)
        case .battery: BatteryWidget(widget: widget, room: room)
        case .batteryChart: BatteryChartWidget(widget: widget, room: room)
        case .batteryTime, .batteryHealth, .batteryCycles, .batteryPower, .batteryTemperature, .charger, .batteryLastCharge:
            BatteryFigureWidget(widget: widget, room: room)
        case .uptime: UptimeWidget(widget: widget, room: room)
        case .timer: TimerWidget(widget: widget, room: room)
        case .shelf: ShelfWidget(widget: widget, room: room)
        case .analogClock: ClockFaceWidget(widget: widget, room: room)
        case .monthCalendar: MonthCalendarWidget(widget: widget, room: room)
        case .batteryUsage: DailyUsageWidget(widget: widget, room: room)
        case .diskSpace: DiskSpaceWidget(widget: widget, room: room)
        case .memory: MemoryWidget(widget: widget, room: room)
        case .chipTemperature: ChipTemperatureWidget(widget: widget, room: room)
        case .fanControl: FanControlWidget(widget: widget, room: room)
        case .appUsage: AppUsageWidget(widget: widget, room: room)
        case .upNext: UpNextWidget(widget: widget, room: room)
        case .lyrics: LyricsWidget(widget: widget, room: room)
        case .camera:
            CameraWidget(widget: widget, room: room)
        default:
            if let control = widget.kind.control {
                ControlWidget(control: control, widget: widget, room: room)
            } else if let level = widget.kind.level {
                LevelWidget(level: level, widget: widget, room: room)
            }
        }
    }
}
