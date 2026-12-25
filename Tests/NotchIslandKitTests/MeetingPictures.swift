import AppKit
import SwiftUI
import Testing
@testable import NotchIslandKit

/// The notice, its pill and Up Next with made-up events, long ones among them, to look at: `NI_INSPECT=<folder>
/// Scripts/test.sh --filter MeetingPictures`. Without it, only that they are drawn.
@MainActor struct MeetingPictures {
    private static let locale = Locale(identifier: "en_US")
    private static let now = WidgetSnapshotTests.date

    private static func event(_ title: String, _ minutes: Double, _ lasts: Double = 45, _ service: MeetingService? = nil,
                              _ color: (Double, Double, Double) = (0.35, 0.62, 1), place: String? = nil, allDay: Bool = false) -> CalendarEvent {
        CalendarEvent(id: title, title: title, start: now.addingTimeInterval(minutes * 60), end: now.addingTimeInterval((minutes + lasts) * 60),
                      isAllDay: allDay, calendarID: "", red: color.0, green: color.1, blue: color.2, location: place,
                      call: service.flatMap { MeetingLink(MeetingDemo.links[$0] ?? "") })
    }

    private static let long = "Quarterly planning with the whole product and marketing team, part two"
    static let events = [
        event("Standup", -5, 20, .googleMeet, (0.3, 0.8, 0.45)), event("Design Review", 12, 45, .zoom), event(long, 110, 60, .teams, (0.8, 0.4, 0.95)),
        event("Lunch", 200, 45, nil, (1, 0.55, 0.2), place: "Corner Café"), event("Conference", -581, 1440, nil, (0.05, 0.05, 0.05), allDay: true),
        event("1:1", 1500, 30, .faceTime, (1, 0.3, 0.3)), event("Gym", 1700), event("Dentist", 4400, 30, nil, (1, 0.8, 0)),
        event("Release", 5800, 30, .webex), event("Retro", 7200, 60, .zoom), event("Review", 9000, 60), event("Travel", 9900, 300),
    ]

    private func draw(_ name: String, _ size: CGSize, _ model: AppModel, _ scheme: ColorScheme = .dark, @ViewBuilder _ view: () -> some View) throws {
        let view = view()
            .frame(width: size.width, height: size.height)
            .background(scheme == .dark ? Color.black : Color(white: 0.86))
            .environment(model)
            .environment(\.locale, Self.locale)
            .environment(\.timeZone, TimeZone(identifier: "Europe/Budapest")!)
            .environment(\.colorScheme, scheme)
        // Drawn by AppKit: a title that glides is a layer's.
        let host = NSHostingView(rootView: view)
        host.frame = CGRect(origin: .zero, size: size)
        let window = NSWindow(contentRect: CGRect(origin: CGPoint(x: -6000, y: -6000), size: size), styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: scheme == .dark ? .darkAqua : .aqua)
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        let image = try #require(host.bitmapImageRepForCachingDisplay(in: host.bounds))
        host.cacheDisplay(in: host.bounds, to: image)
        guard let folder = ProcessInfo.processInfo.environment["NI_INSPECT"] else { return }
        try FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
        try image.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: folder).appendingPathComponent(name + ".png"))
    }

    @Test func notices() throws {
        let model = AppModel()
        let made: [(String, CalendarEvent)] = [
            ("call", Self.event("Design Review", 5, 45, .zoom)), ("now", Self.event("Standup", 0, 15, .googleMeet, (0.3, 0.8, 0.45))),
            ("long", Self.event(Self.long, 15, 60, .teams, (0.8, 0.4, 0.95))), ("room", Self.event("Lunch", 5, 45, nil, (0.1, 0, 0.2), place: "Corner Café, Main Street 12, first floor, by the window")),
        ]
        model.meetings.hooks.isFree = { true }
        for (name, event) in made {
            model.meetings.demo([event], lead: 15, now: Self.now)
            #expect(model.meetings.shown?.event == event)
            try draw("notice-" + name, model.layout.size(for: .banner(.meeting)), model) { MeetingBanner() }
            guard event.call != nil else { continue }
            let layout = model.layout, size = layout.size(for: .compact(.meeting))
            let split = NotchSplit(layout: layout, presentation: .compact(.meeting), outerInset: Metrics.Compact.inset, clearance: Metrics.Compact.notchClearance)
            try draw("pill-" + name, size, model) { MeetingCompact(split: split, height: size.height, glyphSide: size.height - 2 * Metrics.Compact.inset) }
        }
    }

    @Test func upNext() throws {
        let model = AppModel()
        for scheme in [ColorScheme.dark, .light] {
            let sizes = [(3, 1), (4, 1), (6, 1), (12, 1), (3, 2), (4, 2), (6, 2), (3, 3), (4, 3), (7, 3)]
            try draw("upnext-\(scheme)", CGSize(width: 700, height: 610), model, scheme) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .top, spacing: 12) { ForEach(0..<3, id: \.self) { widget(sizes[$0], Self.events, scheme) } }
                    widget(sizes[3], Self.events, scheme)
                    HStack(alignment: .top, spacing: 12) { ForEach(4..<7, id: \.self) { widget(sizes[$0], Self.events, scheme) } }
                    HStack(alignment: .top, spacing: 12) { ForEach(7..<10, id: \.self) { widget(sizes[$0], Self.events, scheme) } }
                    // A few of them, a number of rows set, nothing, and not allowed.
                    HStack(alignment: .top, spacing: 12) {
                        widget((4, 2), Array(Self.events.prefix(1)), scheme)
                        widget((4, 3), Self.events, scheme, rows: 5)
                        widget((6, 2), Array(Self.events[1...2]), scheme)
                    }
                    HStack(alignment: .top, spacing: 12) {
                        widget((3, 1), [], scheme)
                        widget((4, 2), [], scheme)
                        widget((3, 1), nil, scheme)
                        widget((4, 2), nil, scheme)
                    }
                }
                .padding(12)
            }
        }
    }

    private func widget(_ cells: (Int, Int), _ events: [CalendarEvent]?, _ scheme: ColorScheme, rows: Int? = nil) -> some View {
        let rect = GridRect(column: 0, row: 0, width: cells.0, height: cells.1), size = WidgetZoom.designSize(span: rect.size)
        var widget = IslandWidget(kind: .upNext, frame: rect, options: IslandWidgetKind.upNext.defaultOptions)
        widget.config.count = rows
        let model = AppModel()
        if let events { model.meetings.demo(events) }
        return IslandWidgetView(widget: widget, size: size)
            .frame(width: size.width, height: size.height)
            .environment(\.widgetDate, Self.now)
            .environment(model)
    }
}
