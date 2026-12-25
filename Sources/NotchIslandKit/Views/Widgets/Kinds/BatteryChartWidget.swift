import SwiftUI

/// A chart, the base of every widget that draws a series (Battery Chart first): today's charge in
/// bars an hour wide, as the iPhone draws it — grey on battery, green while charging, red when low,
/// hatched where nothing is known, faintly shaded where the displays were off — with its title, the
/// level and the day over it, or on one row the title and the level beside it (`BatteryChartLayout`).
/// Each is moved in Customize; the texts are styled there.
struct BatteryChartWidget: View {
    let widget: IslandWidget
    let room: WidgetRoom

    @Environment(AppModel.self) private var model
    @Environment(\.isWidgetPreview) private var isPreview
    @Environment(\.widgetDate) private var fixedDate
    @Environment(\.timeZone) private var timeZone

    nonisolated static var title: String { String(localized: "Battery") }
    static var caption: String { String(localized: "Today") }

    var body: some View {
        WidgetCanvas(widget: widget, room: room) { part in
            switch part.id {
            case .value: WidgetText(part: part, text: BatteryWidget.percentText(isPreview ? BatteryWidget.sample : model.power.state))
            case .chartTitle: WidgetText(part: part, text: Self.title)
            case .label: WidgetText(part: part, text: Self.caption)
            default:
                BatteryChartElement(size: part.frame.size, look: widget.chartLook(of: .chart), picture: isPreview, date: fixedDate, timeZone: timeZone)
            }
        }
    }
}

/// The day's charge, as the history has it (the shapes built off the main thread and kept by
/// `BatteryCenter`): redrawn for a new reading and at an hour's end, never between. A picture
/// draws the sample day the demo draws, built here (it reads nothing).
private struct BatteryChartElement: View {
    let size: CGSize
    let look: ChartLook
    let picture: Bool
    let date: Date?
    let timeZone: TimeZone

    @Environment(AppModel.self) private var model

    var body: some View {
        let battery = model.battery
        // The percentages beside it and the hours under it at every size: the plot gives them room.
        // Each hour is centred on its line, 00 and 24 on the plot's ends: half an hour's room beside them.
        // A small one shows the last hours alone, with no letters.
        let hours = BatteryChartLayout.hours(in: size)
        let axis = ChartAxis(size: size, percentages: !look.percentages.isEmpty, names: hours == 24, overhang: BatteryChartPlot.hourShare / 2)
        let cut = BatteryChartCut(corners: look.corners, mediumLevel: Double(ChartLook.mediumLevel),
                                  lines: look.percentages.isEmpty ? [0, 100] : look.percentages)
        Group {
            // The day's shapes, as wide as they are where only `hours` of them are seen.
            let day = CGSize(width: axis.plot.width * 24 / CGFloat(hours), height: axis.plot.height)
            if picture {
                plot(sample(day, cut: cut), axis: axis, day: day.width, now: date ?? Date())
            } else {
                let bucket = BatteryChartRange.today.bucketSeconds
                let start = Date(timeIntervalSinceReferenceDate: (Date().timeIntervalSinceReferenceDate / bucket).rounded(.down) * bucket)
                PanelTimelineView(.periodic(from: start, by: bucket)) { _ in
                    plot(battery.chartGeometry(range: .today, style: .bars, size: day, cut: cut), axis: axis, day: day.width, now: Date())
                }
            }
        }
        .whileShown { if !picture { battery.acquire(.history) } } stop: { if !picture { battery.release(.history) } }
        .accessibilityLabel("Battery chart")
    }

    /// `day`: how wide the whole day is; where that is wider than the plot, the hours up to `now` are seen.
    private func plot(_ geometry: BatteryChartGeometry?, axis: ChartAxis, day: CGFloat, now: Date) -> some View {
        BatteryChartPlot(geometry: geometry, colors: BatteryChartColors(look, model: model), percentages: look.percentages, axis: axis,
                         day: day, start: min(max(day * hourEnd(now) - axis.plot.width, 0), day - axis.plot.width))
    }

    /// Where `now`'s hour ends in its day, 0 to 1.
    private func hourEnd(_ now: Date) -> CGFloat {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        guard let day = calendar.dateInterval(of: .day, for: now), let hour = calendar.dateInterval(of: .hour, for: now) else { return 1 }
        return CGFloat(hour.end.timeIntervalSince(day.start) / day.duration)
    }

    /// The demo's day, up to the picture's moment (in its time zone, so a picture is the same on
    /// every Mac).
    private func sample(_ plot: CGSize, cut: BatteryChartCut) -> BatteryChartGeometry? {
        guard plot.width > 0, plot.height > 0 else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let now = date ?? Date()
        let model = BatteryChartModel(records: BatteryHistory.demoRecords(now: now, calendar: calendar), range: .today, now: now,
                                      calendar: calendar)
        return BatteryChartGeometry(model: model, style: .bars, size: plot, cut: cut)
    }
}

/// A chart's colours: a bar's by how far the battery has run down (the look's, else the iPhone's
/// grey, and red when low), and green while charging.
struct BatteryChartColors {
    var high: AnyShapeStyle
    var medium: AnyShapeStyle
    var low: AnyShapeStyle
    var charging = AnyShapeStyle(Color.green)

    @MainActor init(_ look: ChartLook, model: AppModel) {
        func resolve(_ color: TextStyle.TextColor, _ automatic: Color) -> AnyShapeStyle {
            switch color {
            case .automatic: AnyShapeStyle(automatic)
            case .custom(let rgb): AnyShapeStyle(rgb.color)
            case .artwork: AnyShapeStyle(model.media.artworkColor.map { Color($0) } ?? .islandAccent)
            }
        }
        high = resolve(look.highColor, Color(white: 0.62))
        medium = resolve(look.mediumColor, Color(white: 0.62))
        low = resolve(look.lowColor, .red)
    }
}

/// The shapes, the percentages beside them and the hours under them, where `axis` puts them.
struct BatteryChartPlot: View {
    @Environment(\.outlinesIslandText) private var edgesGrays
    let geometry: BatteryChartGeometry?
    let colors: BatteryChartColors
    /// Written beside the plot, low to high.
    let percentages: [Int]
    let axis: ChartAxis
    /// How wide the shapes' whole day is, and where in it the plot starts: a narrow plot shows a part of it.
    let day: CGFloat
    let start: CGFloat

    /// Two digits' width at one point of size.
    static let hourShare: CGFloat = 1.34

    var body: some View {
        ZStack(alignment: .topLeading) {
            if let geometry {
                let isWhole = day <= axis.plot.width
                ZStack(alignment: .topLeading) { shapes(geometry) }
                    .frame(width: day, height: axis.plot.height, alignment: .topLeading)
                    .offset(x: -start)
                    .frame(width: axis.plot.width, height: axis.plot.height, alignment: .topLeading)
                    // (The whole day's lines stand half outside the plot.)
                    .clipShape(.rect(cornerRadius: 0).inset(by: isWhole ? -2 : 0))
                    .offset(x: axis.plot.minX, y: axis.plot.minY)
            }
            ChartPercentages(axis: axis, percentages: percentages)
            if axis.showsNames {
                // Every six hours, 00 to 24, each centred on its line (the hour its bar starts);
                // every other one, or the ends alone, where they would run into each other.
                ForEach(Self.labelled(geometry?.ticks ?? [], width: axis.plot.width, digits: axis.points * Self.hourShare), id: \.x) { tick in
                    Text(tick.x >= axis.plot.width - 0.5 ? "24" : Self.hour(tick.date))
                        .fixedSize()
                        .position(x: axis.plot.minX + tick.x, y: axis.nameY)
                }
            }
        }
        .frame(width: axis.size.width, height: axis.size.height, alignment: .topLeading)
        .chartAxisFont(axis)
    }

    /// Of the day's 24, whichever clock the Mac is set to: without AM and PM a twelve-hour one read 12, 06, 12, 06, 24.
    static func hour(_ date: Date, calendar: Calendar = .current) -> String { String(format: "%02d", calendar.component(.hour, from: date)) }

    /// The ticks written: all of them, every other one, or the first and the last, the most that
    /// stay `digits` and a gap apart.
    static func labelled(_ ticks: [BatteryChartGeometry.Tick], width: CGFloat, digits: CGFloat) -> [BatteryChartGeometry.Tick] {
        guard ticks.count > 2 else { return ticks }
        let spacing = width / CGFloat(ticks.count - 1)
        let stride = [1, 2, 4].first { spacing * CGFloat($0) >= digits + 4 } ?? ticks.count - 1
        return ticks.enumerated().filter { $0.offset % stride == 0 || $0.offset == ticks.count - 1 }.map(\.element)
    }

    /// The percentages that fit, each a line's height clear of the last one written: 0 and 100 % always,
    /// those between where there is room (every 10 % on a low chart writes every other one, or fewer).
    static func written(_ percentages: [Int], height: CGFloat, line: CGFloat = 12) -> [Int] {
        guard let first = percentages.first, let last = percentages.last else { return [] }
        func isClear(_ value: Int, of other: Int) -> Bool { height * CGFloat(abs(value - other)) / 100 >= line }
        var kept: [Int] = [first]
        for value in percentages.dropFirst() where value != last && isClear(value, of: kept.last!) && isClear(value, of: last) {
            kept.append(value)
        }
        if last != first { kept.append(last) }
        return kept
    }

    /// The cap over a charging run, as thin over a tall chart as over a low one: a line, not another bar.
    private func thin(_ cap: Path) -> Path {
        let height = cap.boundingRect.height, most: CGFloat = 1.5
        return height > most ? cap.applying(CGAffineTransform(scaleX: 1, y: most / height)) : cap
    }

    @ViewBuilder private func shapes(_ geometry: BatteryChartGeometry) -> some View {
        ChartShape(path: geometry.displayOff).fill(.white.opacity(0.06))
        ChartShape(path: geometry.axis).stroke(.white.opacity(0.16), style: StrokeStyle(lineWidth: 0.5, dash: [1.5, 2.5]))
        ChartShape(path: geometry.gaps).stroke(.white.opacity(0.2), lineWidth: 1)
        // Charging: a faint column up to full behind the bar, a cap along the top of the run.
        ChartShape(path: geometry.chargingBand).fill(colors.charging).opacity(0.18)
        ChartShape(path: thin(geometry.chargingCap)).fill(colors.charging)
        ChartShape(path: geometry.level).fill(colors.high)
        ChartShape(path: geometry.medium).fill(colors.medium)
        ChartShape(path: geometry.charging).fill(colors.charging)
        ChartShape(path: geometry.low).fill(colors.low)
        // Light Mode on Liquid Glass: a faint edge round the grey bars (`IslandGlassStyle.grayEdge`).
        ChartShape(path: geometry.level).stroke(IslandGlassStyle.grayEdge(edgesGrays), lineWidth: IslandGlassStyle.grayEdgeWidth)
        ChartShape(path: geometry.medium).stroke(IslandGlassStyle.grayEdge(edgesGrays), lineWidth: IslandGlassStyle.grayEdgeWidth)
    }
}

/// A prebuilt path as a shape: equal paths are not drawn again.
nonisolated private struct ChartShape: Shape, Equatable {
    let path: Path

    func path(in rect: CGRect) -> Path { path }
}
