import SwiftUI

/// Daily Usage, the base of bars a day: the iPhone's Battery Usage on the island — the last eight
/// days' use as bars, one picked (today until a click picks another; a click on it again goes back
/// to today), with the title, the picked day's percentage and its name over them (`DailyUsageLayout`).
/// Blue, orange where the day used more than usual. It reads the battery's history, leased while shown;
/// a picture shows a sample week and reads nothing.
///
/// The bars are moved and sized in Customize as a part of their own (their look the battery chart's), the
/// title, the percentage and the day as texts.
struct DailyUsageWidget: View {
    let widget: IslandWidget
    let room: WidgetRoom

    @Environment(AppModel.self) private var model
    @Environment(\.isWidgetPreview) private var isPreview
    @Environment(\.widgetRenderMode) private var renderMode
    @Environment(\.widgetDate) private var fixedDate
    @Environment(\.locale) private var locale
    @Environment(\.timeZone) private var timeZone

    nonisolated static var title: String { String(localized: "Daily Usage") }

    /// A week as the pictures show it, ending on `now`'s day: with a light day, some middling and heavy ones, so
    /// each of the chart's three colours is seen in Customize.
    static func sampleDays(now: Date, calendar: Calendar) -> [BatteryUsageDay] {
        let today = calendar.startOfDay(for: now)
        let used: [Double] = [62, 38, 58, 14, 45, 94, 31, 70]
        return used.enumerated().compactMap { index, value in
            calendar.date(byAdding: .day, value: index - (used.count - 1), to: today).map {
                BatteryUsageDay(day: $0, used: value, screenActive: 4 * 3600 + 240, screenIdle: 16 * 3600 + 960, hasData: true)
            }
        }
    }

    /// "Today", or the day's short name and date, and in fewer words where it has less room: "Wed, Sep 23",
    /// "Wed 23", "Wed".
    static func dayTexts(_ day: Date, today: Date, locale: Locale, calendar: Calendar) -> [String] {
        guard day != today else { return [String(localized: "Today")] }
        let style = Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone)
        return [style.weekday(.abbreviated).month().day(), style.weekday(.abbreviated).day(), style.weekday(.abbreviated)].map { day.formatted($0) }
    }

    var body: some View {
        let battery = model.battery
        var calendar = Calendar(identifier: .gregorian)
        let _ = calendar.timeZone = timeZone
        let _ = calendar.locale = locale
        let today = calendar.startOfDay(for: fixedDate ?? .now)
        let days = isPreview ? Self.sampleDays(now: fixedDate ?? .now, calendar: calendar) : battery.usageDays()
        let pickedDay = isPreview ? nil : battery.pickedDay()
        let picked = days.first { $0.day == pickedDay } ?? days.last
        let comparison = picked.flatMap { BatteryUsage.comparison($0, among: days, today: today) }
        let accent = comparison == .more ? Color.orange : Color.blue
        WidgetCanvas(widget: widget, room: room) { part in
            switch part.id {
            case .label: WidgetText(part: part, text: Self.title)
            case .value:
                if let picked { WidgetText(part: part, text: IslandFormat.percent(picked.used / 100), tint: accent) }
            case .usageDay:
                if let picked {
                    let texts = Self.dayTexts(picked.day, today: today, locale: locale, calendar: calendar)
                    WidgetText(part: part, text: texts[0], shorter: Array(texts.dropFirst()))
                }
            default:
                DailyUsageBars(days: days, picked: picked?.day, accent: accent, calendar: calendar, locale: locale, size: part.frame.size,
                               look: widget.chartLook(of: .chart)) { day in
                    // Live only: in a picture nothing is picked.
                    guard !isPreview, renderMode == .live else { return }
                    battery.selectedDay = day == today || day == battery.selectedDay ? nil : day
                }
            }
        }
        .whileShown { if !isPreview { battery.acquire(.history) } } stop: { if !isPreview { battery.release(.history) } }
    }
}

/// One bar a day out of 100 % (a day of more than one charge reaches the top), the picked one in
/// colour, the day's letter under each and the percentages beside; a click on a column picks it.
struct DailyUsageBars: View {
    let days: [BatteryUsageDay]
    let picked: Date?
    let accent: Color
    let calendar: Calendar
    let locale: Locale
    let size: CGSize
    /// As Customize set it (as the battery chart's): the bars' corners, their colours by how much a
    /// day used (`lightUse`, `heavyUse`), and the percentages beside them.
    var look: ChartLook = .plain
    let pick: (Date) -> Void

    @Environment(\.outlinesIslandText) private var edgesGrays
    @Environment(AppModel.self) private var model

    /// A day that used less than this is light, from `heavyUse` on heavy (percent of the battery).
    static let lightUse = Double(PowerState.lowLevel)
    static let heavyUse = Double(ChartLook.mediumLevel)
    /// A bar's width to its day's: about two thirds, as Screen Time has it; and the widest it is, to the bars' height: a wide
    /// low chart keeps bars, not slabs.
    private static let barShare: CGFloat = 0.66, widestShare: CGFloat = 0.46

    /// A day's bar: the look's colour for how much it used, else grey; the picked day in its accent
    /// where the look leaves its colour automatic, at full strength where it sets one (the others
    /// a little fainter).
    private func fill(_ day: BatteryUsageDay, picked: Bool) -> AnyShapeStyle {
        let set: TextStyle.TextColor = day.used < Self.lightUse ? look.lowColor : day.used < Self.heavyUse ? look.mediumColor : look.highColor
        switch set {
        case .automatic: return picked ? AnyShapeStyle(accent) : AnyShapeStyle(Color(white: 0.62))
        case .custom(let rgb): return AnyShapeStyle(rgb.color.opacity(picked ? 1 : 0.6))
        case .artwork: return AnyShapeStyle((model.media.artworkColor.map { Color($0) } ?? .islandAccent).opacity(picked ? 1 : 0.6))
        }
    }

    var body: some View {
        let axis = ChartAxis(size: size, percentages: !look.percentages.isEmpty)
        let plot = axis.plot
        // From the plot's one end to its other: the first bar stands under the title's first letter.
        let count = CGFloat(max(days.count, 1))
        let bar = min(max(plot.width / count * Self.barShare, 2), min(max(plot.height * Self.widestShare, 18), 26))
        let pitch = count > 1 ? (plot.width - bar) / (count - 1) : 0
        let radius = look.corners.radius(width: bar)
        let shape = UnevenRoundedRectangle(topLeadingRadius: radius, topTrailingRadius: radius, style: .continuous)
        let letter = Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone).weekday(.narrow)
        // All as large, smaller where one is two letters ("Cs", "Sz") and wider than its day.
        let widest = days.map { TextMeasure.width($0.day.formatted(letter), size: axis.points, weight: .bold) }.max() ?? 0
        let letters = pitch > 0 && widest > pitch - 2 ? axis.points * (pitch - 2) / widest : axis.points
        ZStack(alignment: .topLeading) {
            Path { path in
                for percent in look.percentages {
                    path.move(to: CGPoint(x: 0, y: axis.y(Double(percent))))
                    path.addLine(to: CGPoint(x: plot.width, y: axis.y(Double(percent))))
                }
            }
            .stroke(.white.opacity(0.16), style: StrokeStyle(lineWidth: 0.5, dash: [1.5, 2.5]))
            ChartPercentages(axis: axis, percentages: look.percentages)
            ForEach(Array(days.enumerated()), id: \.element.day) { index, day in
                let isPicked = day.day == picked
                let x = pitch * CGFloat(index)
                let height = max(plot.maxY - axis.y(day.used), day.hasData ? 2 : 0)
                shape.fill(fill(day, picked: isPicked))
                    // Light Mode on Liquid Glass: a faint edge round the bar (`IslandGlassStyle.grayEdge`).
                    .overlay(shape.strokeBorder(IslandGlassStyle.grayEdge(edgesGrays), lineWidth: IslandGlassStyle.grayEdgeWidth))
                    .frame(width: bar, height: height)
                    .offset(x: x, y: plot.maxY - height)
                if axis.showsNames {
                    Text(day.day.formatted(letter))
                        .font(.system(size: letters, weight: isPicked ? .bold : .medium))
                        .foregroundStyle(isPicked ? AnyShapeStyle(accent) : AnyShapeStyle(.tertiary))
                        .fixedSize()
                        .position(x: x + bar / 2, y: axis.nameY)
                }
                // The whole column picks the day.
                Color.clear
                    .contentShape(.rect)
                    .frame(width: max(pitch, bar), height: size.height)
                    .offset(x: x + (bar - max(pitch, bar)) / 2)
                    .onTapGesture { pick(day.day) }
                    .accessibilityElement()
                    .accessibilityLabel(Text("\(day.day.formatted(.dateTime.weekday(.wide))): \(IslandFormat.percent(day.used / 100))"))
                    .accessibilityAddTraits(.isButton)
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .chartAxisFont(axis)
    }
}
