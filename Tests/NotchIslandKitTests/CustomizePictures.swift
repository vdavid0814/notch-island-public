import AppKit
import SwiftUI
import Testing
@testable import NotchIslandKit

/// Customize for tests: the editor, the band under it and the inspector of one widget on the model's board, in a
/// window that is never shown.
@MainActor enum CustomizeHost {
    private struct Page: View {
        let id: WidgetID
        let editing: ElementEditing

        @Environment(AppModel.self) private var model

        var body: some View {
            if let widget = model.editedWidgets.board.widget(id) {
                HStack(alignment: .top, spacing: 10) {
                    VStack(spacing: 10) {
                        GeometryReader { proxy in
                            let natural = model.editedSize(of: widget)
                            let scale = min((proxy.size.width - 80) / natural.width, (proxy.size.height - 80) / natural.height, 4)
                            WidgetElementEditor(widget: widget, natural: natural, scale: scale, isIn: true, editing: editing)
                        }
                        .frame(height: 420)
                        .background(Color.black)
                        CustomizeBand(widget: widget, editing: editing)
                        .frame(height: 240)
                        .background(Color.black)
                        Spacer(minLength: 0)
                    }
                    .frame(width: 560)
                    ElementInspector(widget: widget, editing: editing).frame(width: WidgetCustomizeView.panelWidth).background(Color.black)
                }
                .buttonStyle(.bordered)
                .coordinateSpace(.named(ElementEditing.space))
            }
        }
    }

    /// The widget of `id` on `model`'s board, laid out, what is picked in it in `editing`.
    static func window(_ id: WidgetID, model: AppModel, editing: ElementEditing, height: CGFloat = 1300) -> NSWindow {
        let size = CGSize(width: 880, height: height)
        let host = NSHostingView(rootView: Page(id: id, editing: editing).environment(model)
            .environment(\.locale, Locale(identifier: "en_US@hours=h23")).environment(\.colorScheme, .dark).frame(width: size.width, height: size.height))
        let window = NSWindow(contentRect: CGRect(origin: CGPoint(x: -5000, y: -5000), size: size), styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: .darkAqua)
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        return window
    }
}

/// Pictures of Customize for every sort of part, to look at: `NI_INSPECT=<folder> Scripts/test.sh --filter
/// CustomizePictures` (`NI_CASES`: only these, `NI_HEIGHT`: how tall). Without it, only that showing a part writes
/// nothing.
@MainActor struct CustomizePictures {
    struct Case {
        var name: String
        var kind: IslandWidgetKind
        var size: (Int, Int)
        var part: ElementID?
        var inner: InnerPart?
        var group: Set<ElementID> = []
        var change: (inout IslandWidget) -> Void = { _ in }
    }

    static let figure = WidgetFigure(id: ElementID(rawValue: "figure.test"), kind: .square)
    static let cases: [Case] = [
        Case(name: "text", kind: .nowPlaying, size: (7, 3), part: .trackInfo),
        Case(name: "textbox", kind: .nowPlaying, size: (7, 3), part: .trackInfo) {
            var style = TextStyle(); style.box = .init(width: 120, height: 40); style.maxLines = 2; style.color = .custom(.rgb(1, 0.4, 0.2))
            style.background = ElementBackground(kind: .colour); $0.textStyles[.trackInfo] = style
        },
        Case(name: "textfixed", kind: .nowPlaying, size: (7, 3), part: .trackInfo) {
            var style = TextStyle(); style.box = .init(width: 120, height: 40); style.overflow = .truncate; style.size = 14; $0.textStyles[.trackInfo] = style
        },
        Case(name: "button", kind: .nowPlaying, size: (7, 3), part: .playbackButtons),
        Case(name: "seek", kind: .nowPlaying, size: (7, 3), part: .seekBackButton) { $0.options.insert(.seekButtons) },
        Case(name: "symbol", kind: .worldClock, size: (4, 2), part: .symbol),
        Case(name: "colourbutton", kind: .nowPlaying, size: (7, 3), part: .playbackButtons) {
            var look = ButtonLook.glass; look.fill = .colour; look.fillColor = .rgb(0.2, 0.5, 1); look.iconFill = .colour; look.iconColor = .rgb(1, 1, 0)
            $0.buttonLooks[.playbackButtons] = look
        },
        Case(name: "ringbutton", kind: .battery, size: (2, 2), part: .batteryRing),
        Case(name: "ringbutton1", kind: .battery, size: (1, 1), part: .batteryRing) { $0.buttonLooks[.batteryRing] = .glass },
        Case(name: "face", kind: .analogClock, size: (3, 3), part: .face) { $0.buttonLooks[.face] = .glass },
        Case(name: "control1", kind: .wifi, size: (1, 1), part: .controlButton),
        Case(name: "control1cap", kind: .wifi, size: (1, 1), part: .controlButton) { $0.buttonLooks[.controlButton] = .wideGlass },
        Case(name: "line", kind: .nowPlaying, size: (7, 3), part: .progress),
        Case(name: "linetext", kind: .nowPlaying, size: (7, 3), part: .progress, inner: .text(.elapsedTime)),
        Case(name: "levelline", kind: .volume, size: (6, 2), part: .levelSlider),
        Case(name: "levelring", kind: .volume, size: (2, 2), part: .levelSlider, inner: .line),
        Case(name: "dial", kind: .fanControl, size: (6, 3), part: .fanDial, inner: .text(.value)),
        Case(name: "dialbig", kind: .fanControl, size: (6, 3), part: .fanDial, inner: .text(.value)) {
            var style = TextStyle(); style.size = 60; $0.textStyles[.value] = style
        },
        Case(name: "load", kind: .systemStats, size: (6, 3), part: .cpuLoad, inner: .text(.cpuValue)),
        Case(name: "ruler", kind: .timer, size: (5, 3), part: .ruler) {
            var look = RulerLook(); look.material = .glass; look.fill = .colour; look.fillColor = .rgb(0.2, 0.5, 1); $0.rulerLooks[.ruler] = look
        },
        Case(name: "rulerunit", kind: .timer, size: (5, 3), part: .ruler, inner: .text(.rulerUnit)) { $0.options.insert(.rulerUnit) },
        Case(name: "graph", kind: .fanControl, size: (6, 3), part: .tempGraph) { $0.options.insert(.tempGraph) },
        Case(name: "statsgraph", kind: .systemStats, size: (6, 3), part: .statsGraph) { $0.options.formUnion([.gpuLoad, .statsGraph]) },
        Case(name: "statsgraphset", kind: .systemStats, size: (6, 3), part: .statsGraph) {
            var look = ChartLook(); look.lowColor = .custom(.rgb(0.2, 0.9, 0.6)); look.time = .plain; look.keyPlace = .above; look.corners = .square
            $0.chartLooks[.statsGraph] = look
        },
        Case(name: "statsgraphlow", kind: .systemStats, size: (5, 3), part: .statsGraph) { $0.options.formUnion([.gpuLoad, .statsDials]) },
        Case(name: "chart", kind: .batteryChart, size: (6, 3), part: .chart),
        Case(name: "days", kind: .monthCalendar, size: (4, 3), part: .monthGrid),
        Case(name: "daysset", kind: .monthCalendar, size: (4, 3), part: .monthGrid) {
            var look = DayGridLook(); look.day.material = .solid; look.grid.material = .glass; $0.dayGridLooks[.monthGrid] = look
            var style = TextStyle(); style.size = 40; $0.textStyles[.monthDays] = style
        },
        Case(name: "picture", kind: .nowPlaying, size: (7, 3), part: .artwork),
        Case(name: "figure", kind: .nowPlaying, size: (7, 3), part: figure.id) { $0.figures = [figure] },
        Case(name: "figure1", kind: .wifi, size: (1, 1), part: figure.id) {
            $0.figures = [figure]; $0.scales[figure.id] = ElementScale(x: 0.4, y: 0.4); $0.offsets[figure.id] = ElementOffset(x: 10, y: -10)
        },
        Case(name: "list", kind: .appUsage, size: (4, 3), part: .appList),
        Case(name: "events", kind: .upNext, size: (4, 3), part: .eventList),
        Case(name: "lyrics", kind: .lyrics, size: (5, 3), part: .lyrics),
        Case(name: "group", kind: .nowPlaying, size: (7, 3), part: .trackInfo, group: [.trackInfo, .artist, .playbackButtons]),
        Case(name: "nothing", kind: .nowPlaying, size: (7, 3)),
    ]

    @Test func showingWritesNothing() async throws {
        let env = ProcessInfo.processInfo.environment
        let folder = env["NI_INSPECT"], only = env["NI_CASES"]?.split(separator: ",").map(String.init)
        let height = env["NI_HEIGHT"].flatMap(Double.init) ?? 1500
        let model = AppModel()
        // To look at, all of them; else one of every sort of inspector.
        let some = ["textbox", "button", "symbol", "ringbutton", "linetext", "ruler", "days", "figure"]
        for entry in Self.cases where only?.contains(entry.name) ?? (folder != nil || some.contains(entry.name)) {
            var widget = IslandWidget(kind: entry.kind, frame: GridRect(column: 0, row: 0, width: entry.size.0, height: entry.size.1),
                                      options: entry.kind.defaultOptions)
            entry.change(&widget)
            widget.sanitize()
            model.editedWidgets.replace(with: WidgetBoard(widgets: [widget]))
            let stored = model.editedWidgets.board.widget(widget.id), editing = ElementEditing()
            let window = CustomizeHost.window(widget.id, model: model, editing: editing, height: height)
            let host = try #require(window.contentView)
            // Picked as a click does it, with a moment for what follows it.
            try await Task.sleep(for: .milliseconds(folder == nil ? 30 : 200))
            editing.selected = entry.part
            editing.group = entry.group
            try await Task.sleep(for: .milliseconds(folder == nil ? 50 : 300))
            editing.innerPart = entry.inner
            try await Task.sleep(for: .milliseconds(folder == nil ? 80 : 500))
            host.layoutSubtreeIfNeeded()
            #expect(model.editedWidgets.board.widget(widget.id) == stored, "\(entry.name): written by being shown")
            #expect(editing.selected == entry.part, "\(entry.name): not picked any more")
            guard let folder else { continue }
            let rep = try #require(host.bitmapImageRepForCachingDisplay(in: host.bounds))
            host.cacheDisplay(in: host.bounds, to: rep)
            try #require(rep.representation(using: .png, properties: [:])).write(to: URL(fileURLWithPath: folder + "/\(entry.name).png"))
        }
    }
}
