import AppKit
import SwiftUI

/// Usage by App, the iPhone's Battery Usage by App on the island: the apps that used the most
/// battery on the day Daily Usage has picked (today, from midnight, until a day is picked there),
/// each with its icon, its name and the percent of the battery it used — together what Daily Usage
/// says the day used. It reads `AppEnergyRecorder`'s ledger, leased while
/// shown; a picture shows a sample day and reads nothing.
///
/// Its title is a glass button in the widget's corner ("Usage"): a click turns it into "Energy", the
/// energy each app used that day whether the Mac ran on battery or not, in watt-hours, and back
/// (`WidgetConfig.energy`, kept with the widget).
///
/// The list is moved and sized in Customize as a part of its own (its look comes later), the title and
/// the day as texts, the title's glass round its letters or its box. How many apps: as many as there is
/// room for (`AppUsageLayout.columns`), or as set in Customize's Settings (`WidgetConfig.count`).
struct AppUsageWidget: View {
    let widget: IslandWidget
    let room: WidgetRoom

    @Environment(AppModel.self) private var model
    @Environment(\.isWidgetPreview) private var isPreview
    @Environment(\.isElementEditing) private var isEditing
    @Environment(\.widgetRenderMode) private var renderMode
    @Environment(\.widgetDate) private var fixedDate
    @Environment(\.locale) private var locale
    @Environment(\.timeZone) private var timeZone

    /// The title, short: the apps are what the rows show.
    nonisolated static var title: String { String(localized: "Usage") }
    nonisolated static var energyTitle: String { String(localized: "Energy") }

    static func showsEnergy(_ widget: IslandWidget) -> Bool { widget.config.energy == true }

    static func title(_ widget: IslandWidget) -> String { showsEnergy(widget) ? energyTitle : title }

    /// The rows it shows, as many as set or as its size holds (Settings' stepper).
    static func count(_ widget: IslandWidget) -> Int { AppUsageLayout.rows(widget) }

    /// The title's capsule in the widget's inside: round its letters, from the top of a capital to the line they stand on, or
    /// round its box where Customize gave it one.
    static func capsule(_ part: PlacedPart, text: String) -> CGRect {
        var seen = part.frame
        if part.style.box == nil {
            let fitted = WidgetText.fitted(part, text: text), top = (fitted.lines.first?.baseline ?? 0) - LayoutKit.band(fitted.points)
            seen = CGRect(x: seen.minX + fitted.letters.minX, y: seen.minY + top, width: fitted.letters.width,
                          height: (fitted.lines.last?.baseline ?? 0) - top)
        }
        return seen.insetBy(dx: -UsageHeader.capsuleInset, dy: -(UsageHeader.capsuleHeight - LayoutKit.band(part.text?.size ?? 0)) / 2)
    }

    /// Where the title is in the widget drawn `size` large (zoomed out as `ZoomedWidgetView` draws
    /// it): the tour rings it on the stage, whose widgets are pictures with no views to find.
    static func titleRect(_ widget: IslandWidget, size: CGSize) -> CGRect {
        let scale = WidgetZoom.scale(span: widget.frame.size, size: size)
        let room = IslandWidgetView.room(widget, size: CGSize(width: size.width / scale, height: size.height / scale), board: nil)
        guard let part = WidgetPlacement.parts(of: widget, in: room).first(where: { $0.id == .label }) else { return .zero }
        return capsule(part, text: title(widget)).offsetBy(dx: room.padding, dy: room.padding)
            .applying(CGAffineTransform(scaleX: scale, y: scale))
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
            return (String(localized: "Counting"), String(localized: "The apps appear within five minutes."))
        }
        if picked { return (String(localized: "Nothing counted"), String(localized: "The Mac did not run on battery that day.")) }
        if onBattery { return (String(localized: "Counting"), String(localized: "The apps appear when the battery drops a percent.")) }
        return (String(localized: "Not on battery today"), String(localized: "Apps are counted while the Mac runs on battery."))
    }

    /// The percent of the battery: "<1 %" below half a percent, as the iPhone shows a sliver.
    static func pointsText(_ points: Double) -> String {
        points < 0.5 ? "<" + IslandFormat.percent(0.01) : IslandFormat.percent(points / 100)
    }

    /// The energy in watt-hours: "12 Wh", "1.4 Wh"; in a list whose most is below one, in milliwatt-hours ("380 mWh", "<1 mWh").
    /// One unit in a list: "0.4 Wh" under "6.1 Wh" is seen to be less, where "355 mWh" looks like more, and took its app's name
    /// the room.
    static func energyText(_ joules: Double, most: Double? = nil, locale: Locale = .current) -> String {
        func text(_ value: Double, _ digits: Int) -> String { value.formatted(.number.precision(.fractionLength(digits)).locale(locale)) }
        let hours = joules / 3600
        guard max(joules, most ?? 0) / 3600 >= 0.9995 else { return hours * 1000 < 0.5 ? "<1 mWh" : text(hours * 1000, 0) + " mWh" }
        return hours < 0.05 ? "<" + text(0.1, 1) + " Wh" : text(hours, hours < 9.95 ? 1 : 0) + " Wh"
    }

    /// The row's figure, as it reads in the list of `rows`: its percent, or its energy in Energy by App.
    static func valueText(_ row: AppUsageRow, in rows: [AppUsageRow]) -> String {
        row.joules.map { energyText($0, most: rows.compactMap(\.joules).max()) } ?? pointsText(row.points)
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
        WidgetCanvas(widget: widget, room: room) { part in
            switch part.id {
            case .label: titleButton(part)
            case .usageDay:
                let texts = DailyUsageWidget.dayTexts(picked ?? today, today: today, locale: locale, calendar: calendar)
                WidgetText(part: part, text: texts[0], shorter: Array(texts.dropFirst()))
            default:
                AppUsageList(rows: rows, columns: AppUsageLayout.columns(widget, size: part.frame.size, apps: rows.count), size: part.frame.size,
                             showsEmpty: !isEditing && (isPreview || battery.appLedger != nil),
                             empty: Self.emptyText(picked: picked != nil, onBattery: model.power.isOnBattery, energy: energy))
            }
        }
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

    /// The title, on Liquid Glass so it reads as the button it is; on a background of its own from
    /// Customize, on that. Settings' stage and editor show a drawing of the glass: they draw the
    /// widget's texts as one picture, in which glass draws nothing.
    private func titleButton(_ part: PlacedPart) -> some View {
        let text = Self.title(widget)
        let capsule = Self.capsule(part, text: text).offsetBy(dx: -part.frame.minX, dy: -part.frame.minY)
        return Button(action: switchMeasure) {
            WidgetText(part: part, text: text)
                .offset(x: -capsule.minX, y: -capsule.minY)
                .frame(width: capsule.width, height: capsule.height, alignment: .topLeading)
                .background {
                    if part.style.background == nil {
                        LookSurface(material: .glass, fill: .automatic, fillColor: nil,
                                    shape: RoundedRectangle(cornerRadius: min(capsule.height, capsule.width) / 2, style: .continuous))
                            .transformEnvironment(\.drawsWidgetSurface) { if renderMode == .canvas { $0 = false } }
                    }
                }
                .contentShape(.capsule)
        }
        .buttonStyle(WidgetButtonPress())
        .help(Self.showsEnergy(widget) ? String(localized: "Click for the battery each app used")
                                       : String(localized: "Click for the energy each app used, on battery or not"))
        .offset(x: capsule.minX, y: capsule.minY)
        .frame(width: part.frame.width, height: part.frame.height, alignment: .topLeading)
    }

    /// Usage by App ⇄ Energy by App, kept with the widget.
    private func switchMeasure() {
        guard !isPreview else { return }
        let energy = !Self.showsEnergy(widget)
        model.boards.store(containing: widget.id)?.update(widget.id) { $0.config.energy = energy ? true : nil }
    }
}

/// The rows: an app's icon, its name and the percent of the battery it used, that also as a thin bar (the
/// largest app's the longest): under the name, or, where the rows are too close for that, between the name and the
/// percent in a wide column. The rows of a column share the height, the first at its top and the last at its
/// bottom; no further apart than they read well.
struct AppUsageList: View {
    let rows: [AppUsageRow]
    let columns: ListColumns
    let size: CGSize
    /// The empty day's text; false in the editor, where the rows' room is what is being set.
    var showsEmpty = true
    var empty: (title: String, detail: String)

    /// The tallest a row is — less in a narrow list, whose names need the room of so large an icon — and the furthest apart
    /// two are.
    private static let tallest: CGFloat = 22, tallestNarrow: CGFloat = 18, widestGap: CGFloat = 12

    var body: some View {
        if rows.isEmpty {
            if showsEmpty { emptyDay }
        } else {
            let lines = CGFloat(columns.lines), pitch = (size.height + AppUsageLayout.rowGap) / lines
            let width = columns.width(in: size.width)
            let height = min(pitch - AppUsageLayout.rowGap, AppUsageRowView.Setting.isNarrow(width) ? Self.tallestNarrow : Self.tallest)
            let gap = lines > 1 ? min((size.height - height * lines) / (lines - 1), Self.widestGap) : 0
            let shown = Array(rows.prefix(columns.count)), largest = max(rows.first?.share ?? 1, 0.01)
            let setting = AppUsageRowView.Setting(shown, size: CGSize(width: width, height: height), hasBarUnder: pitch >= AppUsageLayout.barPitch)
            HStack(alignment: .top, spacing: columns.gap) {
                ForEach(0..<columns.columns, id: \.self) { column in
                    VStack(alignment: .leading, spacing: gap) {
                        ForEach(shown.dropFirst(column * columns.lines).prefix(columns.lines)) { row in
                            AppUsageRowView(row: row, part: row.share / largest, setting: setting)
                        }
                    }
                    .frame(width: setting.size.width, alignment: .leading)
                }
            }
            .frame(width: size.width, height: size.height, alignment: .topLeading)
        }
    }

    /// What it is, then when the apps come, centred: wrapped, and where the two are not whole, what it is alone.
    private var emptyDay: some View {
        let isLow = size.height < 60 || size.width < 130, isLarge = !isLow && size.width >= 240
        let points: (title: CGFloat, detail: CGFloat) = isLow ? (11, 9.5) : isLarge ? (14, 11.5) : (12, 10.5)
        return ViewThatFits(in: .vertical) {
            emptyText(points, spacing: isLow ? 1.5 : 3)
            emptyText((points.title * 0.93, points.detail * 0.93), spacing: 1)
            emptyText((points.title, nil), spacing: 0)
        }
        .multilineTextAlignment(.center)
        .frame(width: size.width, height: size.height)
    }

    private func emptyText(_ points: (title: CGFloat, detail: CGFloat?), spacing: CGFloat) -> some View {
        VStack(spacing: spacing) {
            Text(empty.title)
                .font(.system(size: points.title, weight: .semibold))
                .foregroundStyle(.secondary)
            if let detail = points.detail {
                Text(empty.detail)
                    .font(.system(size: detail, weight: .medium))
                    .foregroundStyle(.tertiary)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(width: size.width)
    }
}

/// An app's name as a row has room for it: whole, or without what comes after it, or before it ("Microsoft"), a word at a
/// time; one too long even so with its last letters fading out, never with dots.
nonisolated struct AppUsageName: Equatable {
    var text: String
    /// Its end fades.
    var isCut = false

    /// Makers whose name stands before their apps'.
    private static let makers: Set<String> = ["Adobe", "Google", "Microsoft"]
    /// How far its end fades.
    static let fade: CGFloat = 9

    init(text: String) { self.text = text }

    /// `width`: how wide a wording is.
    init(_ name: String, in room: CGFloat, width: (String) -> CGFloat) {
        let wordings = Self.wordings(name)
        let whole = wordings.first { width($0) <= room }
        text = whole ?? wordings.last ?? name
        isCut = whole == nil
    }

    /// The name without its maker's, and without what stands in brackets after it: "Teams (work or school)".
    static func short(_ name: String) -> String {
        var words = name.split(separator: " ")
        if let bracket = words.firstIndex(where: { $0.hasPrefix("(") }), bracket > 0 { words = Array(words[..<bracket]) }
        if words.count > 1, makers.contains(String(words[0])) { words.removeFirst() }
        return words.joined(separator: " ")
    }

    /// The name, then in fewer words each time, no sign left at the end ("Bang &").
    static func wordings(_ name: String) -> [String] {
        let words = short(name).split(separator: " ")
        let fewer = stride(from: words.count, to: 0, by: -1).filter { words[$0 - 1].contains { $0.isLetter || $0.isNumber } }
        return [name] + fewer.map { words[..<$0].joined(separator: " ") }.filter { $0 != name }
    }
}

/// One app: its icon, its name and figure on a line, and the bar — the name has all the room the others leave.
private struct AppUsageRowView: View {
    let row: AppUsageRow
    /// Of the largest app's use.
    let part: Double
    let setting: Setting

    /// How all the rows of a list are set.
    struct Setting {
        let size: CGSize
        /// The letters' size: a little smaller where that shows a name whole that would be cut.
        private(set) var points: CGFloat
        /// Its bar is under the name.
        let hasBarUnder: Bool
        /// How wide the names are where the bars, all from one line, stand beside them, and how long the longest is; nil:
        /// the column is too narrow, or a long name needs that room.
        private(set) var beside: (name: CGFloat, bar: CGFloat)?
        /// The rows' names as they read here, by the app.
        private(set) var names: [String: AppUsageName] = [:]
        /// And their figures.
        private(set) var values: [String: String] = [:]

        /// A list a little smaller all through, for its names to stay whole.
        static func isNarrow(_ width: CGFloat) -> Bool { width < 130 }
        var isNarrow: Bool { Self.isNarrow(size.width) }
        var iconSize: CGFloat { size.height + (hasBarUnder ? 2 : 3) }
        /// Between the icon and the name, and the least between that and the figure.
        var iconGap: CGFloat { isNarrow ? 5 : 6 }
        var valueGap: CGFloat { isNarrow ? 4 : 5 }

        /// The smallest a name is set to be whole.
        private static let least: CGFloat = 9

        init(_ rows: [AppUsageRow], size: CGSize, hasBarUnder: Bool) {
            self.size = size
            self.hasBarUnder = hasBarUnder
            // As large as the row holds: its letters, or, over the bar, those and what hangs under them.
            let tall = hasBarUnder ? (size.height - AppUsageRowView.bar - 1) / 0.92 : size.height * 1.1
            let most: CGFloat = Self.isNarrow(size.width) ? 10.5 : size.height < 20 ? 12 : 13, large = min(max(tall, Self.least), most)
            points = large
            let room = size.width - iconSize - iconGap
            let texts = Dictionary(rows.map { ($0.id, AppUsageWidget.valueText($0, in: rows)) }) { first, _ in first }
            values = texts
            func value(_ row: AppUsageRow, _ points: CGFloat) -> CGFloat {
                TextMeasure.width(texts[row.id] ?? "", size: points, weight: .semibold, isFigure: true).rounded(.up) + 1
            }
            func name(_ name: String, _ points: CGFloat) -> CGFloat { TextMeasure.width(name, size: points, weight: .medium).rounded(.up) + 1 }
            let all = rows.map { (name: name($0.name, large), value: value($0, large)) }
            // For their names without what only a wide row has room for.
            let whole = rows.map { row in
                stride(from: large, through: Self.least, by: -0.5).first { name(AppUsageName.short(row.name), $0) + valueGap + value(row, $0) <= room } ?? 0
            }
            points = ListColumns.size(large, least: Self.least, whole: whole)
            let points = points
            for row in rows {
                names[row.id] = AppUsageName(row.name, in: room - valueGap - value(row, points)) { name($0, points) }
            }
            guard !hasBarUnder, size.width >= AppUsageLayout.leastBarred else { return }
            let widest = all.map(\.name).max() ?? 0, bar = room - widest - (all.map(\.value).max() ?? 0) - 2 * AppUsageRowView.besideGap
            if bar >= AppUsageRowView.leastBar { beside = (widest, bar) }
        }
    }

    /// The bar's height under the name, and beside it.
    private static let bar: CGFloat = 2, besideBar: CGFloat = 4
    /// Round a bar beside the name, and the least the longest is there.
    private static let besideGap: CGFloat = 8, leastBar: CGFloat = 36

    private var value: String { setting.values[row.id] ?? "" }

    var body: some View {
        let points = setting.points
        HStack(spacing: setting.iconGap) {
            // A little into the gaps between the rows: an icon reads larger than a line of type.
            AppUsageIcon(row: row, size: setting.iconSize)
            VStack(alignment: .leading, spacing: points * 0.215 + 1) {
                HStack(alignment: .firstTextBaseline, spacing: setting.valueGap) {
                    nameText(setting.names[row.id] ?? AppUsageName(text: row.name), points)
                    Text(value)
                        .font(.system(size: points, weight: .semibold, design: .rounded).monospacedDigit())
                        .foregroundStyle(.secondary)
                        .fixedSize()
                }
                .lineLimit(1)
                // The letters' own height: a line of type is taller than the row leaves it.
                .frame(height: LayoutKit.band(points))
                .overlay(alignment: .leading) {
                    if let beside = setting.beside {
                        bar(beside.bar, height: Self.besideBar).offset(x: beside.name + Self.besideGap)
                    }
                }
                if setting.hasBarUnder {
                    GeometryReader { room in bar(room.size.width, height: Self.bar) }
                        .frame(height: Self.bar)
                }
            }
        }
        .frame(width: setting.size.width, height: setting.size.height)
        .help(row.name)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(row.name), \(value)"))
    }

    @ViewBuilder private func nameText(_ name: AppUsageName, _ points: CGFloat) -> some View {
        let text = Text(name.text)
            .font(.system(size: points, weight: .medium))
            .fixedSize()
            .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
        if name.isCut {
            text.mask {
                HStack(spacing: 0) {
                    Color.black
                    LinearGradient(colors: [.black, .clear], startPoint: .leading, endPoint: .trailing).frame(width: AppUsageName.fade)
                }
            }
        } else {
            text
        }
    }

    private func bar(_ longest: CGFloat, height: CGFloat) -> some View {
        Capsule()
            .fill(.secondary.opacity(0.35))
            .frame(width: max(longest * part, height), height: height)
    }
}

/// An app's own icon; macOS's processes together as a gear, what was not measured as a question mark.
struct AppUsageIcon: View {
    let row: AppUsageRow
    /// How large the icon is seen: the picture of one has empty edges round it.
    let size: CGFloat

    /// An icon's shape, as a share of its picture.
    private static let shapeShare: CGFloat = 0.82

    /// Icons by bundle path: Finder's look-up is a few milliseconds, the rows ask at every redraw.
    @MainActor private static var icons: [String: NSImage] = [:]

    static func icon(_ path: String) -> NSImage {
        if let icon = icons[path] { return icon }
        // Past an alias (Safari's, in Applications): the icon of one has an arrow on it.
        let icon = NSWorkspace.shared.icon(forFile: (path as NSString).resolvingSymlinksInPath)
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
                .frame(width: size / Self.shapeShare, height: size / Self.shapeShare)
                .frame(width: size, height: size)
        } else {
            Image(systemName: row.isUnmeasured ? "questionmark" : "gearshape.2.fill")
                .font(.system(size: size * 0.6, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: size, height: size)
                .background(RoundedRectangle(cornerRadius: size * 0.24, style: .continuous).fill(Color(white: 0.42)))
        }
    }
}
