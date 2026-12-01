import AppKit
import SwiftUI

/// Usage by App, the iPhone's Battery Usage by App on the island: the apps that used the most
/// battery on the day Daily Usage has picked (today, from midnight, until a day is picked there),
/// each with its icon, its name and the percent of the battery it used — together what Daily Usage
/// says the day used. It reads `AppEnergyRecorder`'s ledger, leased while
/// shown; a picture shows a sample day and reads nothing.
///
/// Its title is a glass button, as Fan Control's reach is ("Usage"): a click turns it into "Energy", the
/// energy each app used that day whether the Mac ran on battery or not, in watt-hours, and back
/// (`WidgetConfig.energy`, kept with the widget).
///
/// The list is moved and sized in Customize as a part of its own (its look comes later), the title
/// and the day as texts (`WidgetLabel`). How many rows: Customize's Settings (`WidgetConfig.count`).
struct AppUsageWidget: View {
    let widget: IslandWidget
    let size: CGSize

    @Environment(AppModel.self) private var model
    @Environment(\.isWidgetPreview) private var isPreview
    @Environment(\.isElementEditing) private var isEditing
    @Environment(\.widgetDate) private var fixedDate
    @Environment(\.locale) private var locale
    @Environment(\.timeZone) private var timeZone

    /// The title, short: the apps are what the rows show.
    static var title: String { String(localized: "Usage") }
    static var energyTitle: String { String(localized: "Energy") }

    static func showsEnergy(_ widget: IslandWidget) -> Bool { widget.config.energy == true }

    static func title(_ widget: IslandWidget) -> String { showsEnergy(widget) ? energyTitle : title }

    static func titlePoints(inner: CGSize) -> CGFloat { DailyUsageWidget.titlePoints(inner: inner) }

    /// Rows until the user sets how many: three in a widget two cells tall, five in a taller one.
    static func count(_ widget: IslandWidget) -> Int { widget.config.count ?? (widget.frame.height <= 2 ? 3 : 5) }

    /// Where the title is in the widget drawn `size` large (zoomed out as `ZoomedWidgetView` draws
    /// it): the tour rings it on the stage, whose widgets are pictures with no views to find.
    static func titleRect(_ widget: IslandWidget, size: CGSize) -> CGRect {
        let scale = WidgetZoom.scale(span: widget.frame.size, size: size)
        let laid = CGSize(width: size.width / scale, height: size.height / scale)
        let padding = WidgetMetrics.padding(for: widget)
        let inner = CGSize(width: max(0, laid.width - 2 * padding), height: max(0, laid.height - 2 * padding))
        let points = titlePoints(inner: inner)
        let text = (title(widget) as NSString).size(withAttributes: [.font: NSFont.systemFont(ofSize: points, weight: .semibold)])
        // The mini capsule's own padding round the text.
        let rect = CGRect(x: padding, y: padding, width: min(text.width + 16, inner.width), height: headerHeight(widget, inner: inner))
        return CGRect(x: rect.minX * scale, y: rect.minY * scale, width: rect.width * scale, height: rect.height * scale)
    }

    static func headerHeight(_ widget: IslandWidget, inner: CGSize) -> CGFloat {
        guard widget.shows(.label) || widget.shows(.usageDay) else { return 0 }
        return (titlePoints(inner: inner) * 1.4).rounded(.up)
    }

    /// A day as the pictures show it: Daily Usage's sample day (70 %).
    static let samples: [AppUsageRow] = [
        ("com.apple.Safari", "Safari", "/Applications/Safari.app", 0.34),
        ("com.apple.mail", "Mail", "/System/Applications/Mail.app", 0.19),
        ("com.apple.Music", "Music", "/System/Applications/Music.app", 0.14),
        ("com.apple.MobileSMS", "Messages", "/System/Applications/Messages.app", 0.11),
        (AppAttribution.systemKey, "macOS", nil, 0.08),
        ("com.apple.finder", "Finder", "/System/Library/CoreServices/Finder.app", 0.06),
        ("com.apple.Notes", "Notes", "/System/Applications/Notes.app", 0.05),
        ("com.apple.Photos", "Photos", "/System/Applications/Photos.app", 0.03),
    ].map { AppUsageRow(key: $0.0, name: $0.1, path: $0.2, points: $0.3 * 70, share: $0.3) }

    /// The sample day as Energy by App shows it: 30 Wh in all.
    static var energySamples: [AppUsageRow] {
        samples.map { row in
            var row = row
            row.joules = row.share * 30 * 3600
            return row
        }
    }

    /// What an empty day says: why there is nothing and when there will be.
    static func emptyText(picked: Bool, onBattery: Bool, energy: Bool = false) -> (title: String, detail: String) {
        if energy {
            if picked { return (String(localized: "Nothing counted"), String(localized: "NotchIsland did not count that day.")) }
            return (String(localized: "Counting…"), String(localized: "The apps appear within five minutes."))
        }
        if picked { return (String(localized: "Nothing counted"), String(localized: "The Mac did not run on battery that day.")) }
        if onBattery { return (String(localized: "Counting…"), String(localized: "The apps appear when the battery drops a percent.")) }
        return (String(localized: "Not on battery today"), String(localized: "Apps are counted while the Mac runs on battery."))
    }

    /// The percent of the battery: "<1 %" below half a percent, as the iPhone shows a sliver.
    static func pointsText(_ points: Double) -> String {
        points < 0.5 ? "<" + IslandFormat.percent(0.01) : IslandFormat.percent(points / 100)
    }

    /// The energy in watt-hours: "12 Wh", "1.4 Wh"; below one, in milliwatt-hours ("380 mWh", "<1 mWh").
    static func energyText(_ joules: Double, locale: Locale = .current) -> String {
        let hours = joules / 3600
        guard hours >= 0.9995 else {
            let milli = hours * 1000
            return milli < 0.5 ? "<1 mWh" : milli.formatted(.number.precision(.fractionLength(0)).locale(locale)) + " mWh"
        }
        return hours.formatted(.number.precision(.fractionLength(hours < 10 ? 1 : 0)).locale(locale)) + " Wh"
    }

    /// The row's figure: its percent, or its energy in Energy by App.
    static func valueText(_ row: AppUsageRow) -> String {
        row.joules.map { energyText($0) } ?? pointsText(row.points)
    }

    var body: some View {
        let battery = model.battery
        var calendar = Calendar(identifier: .gregorian)
        let _ = calendar.timeZone = timeZone
        let _ = calendar.locale = locale
        let today = calendar.startOfDay(for: fixedDate ?? .now)
        let picked = isPreview ? nil : battery.pickedDay(calendar: calendar)
        let energy = Self.showsEnergy(widget)
        let rows = switch (isPreview, energy) {
        case (true, false): Self.samples
        case (true, true): Self.energySamples
        case (false, false): battery.appUsage(on: picked, calendar: calendar)
        case (false, true): battery.appEnergyUsage(on: picked, calendar: calendar)
        }
        let header = Self.headerHeight(widget, inner: size)
        VStack(alignment: .leading, spacing: header > 0 ? 4 : 0) {
            if header > 0 {
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    if widget.shows(.label) { title }
                    Spacer(minLength: 4)
                    if widget.shows(.usageDay) { dayLabel(picked ?? today, today: today, calendar: calendar) }
                }
                .frame(height: header)
            }
            AppUsageList(rows: rows, count: Self.count(widget), showsEmpty: !isEditing && (isPreview || battery.appLedger != nil),
                         empty: Self.emptyText(picked: picked != nil, onBattery: model.power.isOnBattery, energy: energy))
                .frame(width: size.width, height: max(size.height - header - (header > 0 ? 4 : 0), 0))
                .movableElement(.appList, of: widget)
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .whileShown {
            guard !isPreview else { return }
            battery.acquire(.apps)
            battery.acquire(.history)
        } stop: {
            guard !isPreview else { return }
            battery.release(.apps)
            battery.release(.history)
        }
    }

    /// The title, on Liquid Glass so it reads as the button it is (in the editor, the text alone).
    @ViewBuilder private var title: some View {
        let points = Self.titlePoints(inner: size)
        let text = Self.title(widget)
        let label = WidgetLabel(id: .label, text: text, widget: widget, size: points, weight: .semibold, isSecondary: true) {
            Text(text)
                .font(.system(size: points, weight: .semibold))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        if isEditing {
            label.movableElement(.label, of: widget)
        } else {
            Button(action: switchMeasure) { label }
                .islandButton(.capsule)
                .controlSize(.mini)
                .help(Self.showsEnergy(widget) ? String(localized: "Click for the battery each app used")
                                               : String(localized: "Click for the energy each app used, on battery or not"))
                .movableElement(.label, of: widget)
        }
    }

    /// Usage by App ⇄ Energy by App, kept with the widget.
    private func switchMeasure() {
        guard !isPreview else { return }
        let energy = !Self.showsEnergy(widget)
        model.boards.store(containing: widget.id)?.update(widget.id) { $0.config.energy = energy ? true : nil }
    }

    private func dayLabel(_ day: Date, today: Date, calendar: Calendar) -> some View {
        let points = DailyUsageWidget.dayPoints(inner: size)
        let text = DailyUsageWidget.dayText(day, today: today, locale: locale, calendar: calendar)
        return WidgetLabel(id: .usageDay, text: text, widget: widget, size: points, weight: .medium, isSecondary: true) {
            Text(text)
                .font(.system(size: points, weight: .medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .fixedSize()
        .movableElement(.usageDay, of: widget)
    }
}

/// The rows: an app's icon, its name and the percent of the battery it used, that also as a thin bar
/// under the name (the largest app's the longest); `count` rows share the height, at most 24 points each.
struct AppUsageList: View {
    let rows: [AppUsageRow]
    let count: Int
    /// The empty day's text; false in the editor, where the rows' room is what is being set.
    var showsEmpty = true
    var empty: (title: String, detail: String)

    var body: some View {
        GeometryReader { proxy in
            let rowHeight = min(proxy.size.height / CGFloat(max(count, 1)), 24)
            let iconSize = (rowHeight * 0.78).rounded()
            let points = max(min(rowHeight * 0.48, 12), 8)
            let largest = rows.first?.share ?? 1
            if rows.isEmpty {
                if showsEmpty {
                    // Two lines, centred: what it is, then when the apps come (wrapped, never cut).
                    VStack(spacing: 3) {
                        Text(empty.title)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.secondary)
                        Text(empty.detail)
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(.tertiary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                    .padding(.horizontal, 6)
                    .frame(width: proxy.size.width, height: proxy.size.height)
                }
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(rows.prefix(count)) { row in
                        HStack(spacing: 6) {
                            AppUsageIcon(row: row, size: iconSize)
                            // The name and the percent on a line, the bar under both: the name has
                            // all the room the percent leaves.
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 4) {
                                    Text(row.name)
                                        .font(.system(size: points, weight: .medium))
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.85)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                    Text(AppUsageWidget.valueText(row))
                                        .font(.system(size: points, weight: .semibold, design: .rounded).monospacedDigit())
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                        .fixedSize()
                                }
                                GeometryReader { bar in
                                    Capsule()
                                        .fill(.secondary.opacity(0.35))
                                        .frame(width: max(bar.size.width * row.share / max(largest, 0.01), 2), height: 2)
                                }
                                .frame(height: 2)
                            }
                        }
                        .frame(height: rowHeight)
                        .accessibilityElement(children: .combine)
                    }
                }
                .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
            }
        }
    }
}

/// An app's own icon; macOS's processes together as a gear, what was not measured as a question mark.
struct AppUsageIcon: View {
    let row: AppUsageRow
    let size: CGFloat

    /// Icons by bundle path: Finder's look-up is a few milliseconds, the rows ask at every redraw.
    @MainActor private static var icons: [String: NSImage] = [:]

    static func icon(_ path: String) -> NSImage {
        if let icon = icons[path] { return icon }
        let icon = NSWorkspace.shared.icon(forFile: path)
        icons[path] = icon
        return icon
    }

    /// The system's icon style changed (`SystemAppearance.iconLook`): drawn again from the system.
    static func forgetIcons() { icons = [:] }

    var body: some View {
        // Read so a change of the system's icon style draws the icon again.
        let _ = SystemAppearance.shared.iconLook
        if let path = row.path, !row.isSystem, !row.isUnmeasured {
            Image(nsImage: Self.icon(path))
                .resizable()
                .interpolation(.high)
                .frame(width: size, height: size)
        } else {
            Image(systemName: row.isUnmeasured ? "questionmark" : "gearshape.2.fill")
                .font(.system(size: size * 0.52, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: size * 0.82, height: size * 0.82)
                .background(RoundedRectangle(cornerRadius: size * 0.2, style: .continuous).fill(Color(white: 0.42)))
                .frame(width: size, height: size)
        }
    }
}
