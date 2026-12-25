import SwiftUI

// The widgets built on the readout as World Clock is (`ReadingWidget`): the battery's figures — the
// time left, the health, the cycles, the power flowing, the temperature, the charger, the last
// charge — and the Mac's uptime and free disk space. Each reads only while it is shown; a picture
// (the gallery, Customize's editor) shows samples and reads nothing.

/// What a readout shows as a picture draws it: a sample, or the world clock's time `now`; and how readouts write what
/// they read.
enum Readouts {
    /// Where there is nothing to read: a short dash, the long one is a bar across a large widget.
    static let nothing = "–"

    /// `text` with one narrow gap between its last figure and its unit, however the system writes the two ("42W", "46°C", "9 GB"):
    /// as the layout knows it by (`TextSlot.unit`). The degree sign brings some of its gap with it.
    static func spaced(_ text: String) -> String {
        guard let last = text.lastIndex(where: \.isNumber) else { return text }
        let figures = text[...last], unit = text[text.index(after: last)...].trimmingCharacters(in: .whitespaces)
        return unit.contains(where: \.isLetter) ? "\(figures)\(unit.hasPrefix("°") ? "\u{202f}" : "\u{a0}")\(unit)" : text
    }

    /// The decimals `value` is read with, `most` at most: three figures say all of it, two at a glance.
    static func decimals(_ value: Double, isBrief: Bool, most: Int = 1) -> Int {
        let whole = abs(value) >= 99.95 ? 3 : abs(value) >= 9.95 ? 2 : 1
        return min(max((isBrief ? 2 : 3) - whole, 0), most)
    }

    static func picture(_ widget: IslandWidget, now: Date = .now, locale: Locale = .current,
                        timeZone: TimeZone = .current) -> WidgetReading {
        switch widget.kind {
        case .worldClock: WorldClockWidget.reading(widget.config, at: now, locale: locale, home: timeZone)
        case .uptime: SystemReadings.uptime(SystemReadings.sampleUptime, thermal: .nominal, locale: locale)
        case .diskSpace: SystemReadings.disk(SystemReadings.sampleDisk, locale: locale)
        case .memory: SystemReadings.memory(SystemReadings.sampleMemory.used, of: SystemReadings.sampleMemory.total, locale: locale)
        case .chipTemperature: SystemReadings.chip(SystemReadings.sampleChip, name: "Apple M5", locale: locale)
        default:
            BatteryReadings.reading(widget.kind, state: BatteryReadings.sampleState, details: BatteryReadings.sampleDetails,
                                    lastCharge: BatteryReadings.sampleLastCharge(now: now, timeZone: timeZone),
                                    now: now, locale: locale, timeZone: timeZone)
        }
    }
}

// MARK: - Battery

/// What each battery figure says.
enum BatteryReadings {
    /// A battery on its charger, three quarters full, for the pictures.
    static let sampleState = PowerState(hasBattery: true, level: 76, isCharging: true, isPluggedIn: true, isCharged: false,
                                        minutesRemaining: 72, isLowPowerMode: false)

    /// A battery a year and a half old (`BatteryDetails.demo`), charging at 42 W and 31 °C warm.
    static let sampleDetails: BatteryDetails = {
        var details = BatteryDetails.demo(power: sampleState)
        details.chargeWatts = 42.6
        details.systemDrawWatts = 11.4
        details.temperature = 31
        details.minutesToFull = 72
        return details
    }()

    /// Charged to 100 % yesterday at 18:30.
    static func sampleLastCharge(now: Date, timeZone: TimeZone) -> BatteryLastCharge {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return BatteryLastCharge(level: 100, date: calendar.startOfDay(for: now).addingTimeInterval(-5.5 * 3600))
    }

    /// The details each figure reads, as long as it is shown: the Power figure again every five
    /// seconds, the last charge from the history.
    static func lease(_ kind: IslandWidgetKind) -> BatteryCenter.Lease {
        switch kind {
        case .batteryPower: .power
        case .batteryLastCharge: .history
        default: .details
        }
    }

    static func reading(_ kind: IslandWidgetKind, state: PowerState, details: BatteryDetails?, lastCharge: BatteryLastCharge?,
                        now: Date, locale: Locale, timeZone: TimeZone) -> WidgetReading {
        func duration(_ minutes: Int) -> String {
            Duration.seconds(minutes * 60).formatted(.units(allowed: [.hours, .minutes], width: .narrow).locale(locale))
        }
        func watts(_ value: Double, decimals: Int) -> String {
            Readouts.spaced(Measurement(value: value, unit: UnitPower.watts)
                .formatted(.measurement(width: .narrow, usage: .asProvided, numberFormatStyle: .number.precision(.fractionLength(decimals)))
                    .locale(locale)))
        }
        /// Watts to a decimal, and in round figures.
        func power(_ value: Double, sign: String, detail: [String]) -> WidgetReading {
            func written(_ isBrief: Bool) -> String { sign + watts(value, decimals: Readouts.decimals(value, isBrief: isBrief)) }
            return WidgetReading(written(false), widest: "+" + watts(88.8, decimals: 1),
                                 brief: WidgetReading.Brief(value: written(true), widest: "+" + watts(8.8, decimals: 1)),
                                 symbol: "bolt.fill", caption: caption, detail: detail)
        }
        let known = ReadingLayout.captions(of: kind), caption = known.isEmpty ? [kind.title] : known
        switch kind {
        case .batteryTime:
            let level = IslandFormat.percent(Double(state.level) / 100)
            func reading(_ minutes: Int?, _ caption: String, symbol: String) -> WidgetReading {
                // Ten hours and more are rare, and a little smaller.
                WidgetReading(minutes.map(duration) ?? Readouts.nothing, widest: duration(((minutes ?? 0) < 600 ? 8 : 23) * 60 + 58), symbol: symbol,
                              caption: [caption], detail: [String(localized: "\(level) Charged"), String(localized: "At \(level)"), level])
            }
            if state.isCharging {
                return reading(details?.minutesToFull ?? state.minutesRemaining, String(localized: "Until Full"), symbol: "bolt.fill")
            }
            if state.isPluggedIn {
                return WidgetReading(state.isCharged ? String(localized: "Charged") : String(localized: "On Hold"), symbol: "powerplug.fill",
                                     caption: [String(localized: "Battery")], detail: [level])
            }
            return reading(state.minutesRemaining ?? details?.minutesToEmpty, String(localized: "Remaining"), symbol: "hourglass")
        case .batteryHealth:
            let isFine = details.map { $0.condition == .normal } ?? true
            let service = [String(localized: "Service Recommended"), String(localized: "Service")]
            return WidgetReading(details?.maximumCapacityPercent.map { IslandFormat.percent(Double($0) / 100) } ?? Readouts.nothing,
                                 symbol: isFine ? "heart.fill" : "exclamationmark.triangle.fill",
                                 caption: caption, fuller: isFine ? nil : service,
                                 detail: details == nil ? [] : isFine ? [String(localized: "Normal")] : service,
                                 share: details?.maximumCapacityPercent.map { Double($0) / 100 })
        case .batteryCycles:
            let count = { (value: Int) in value.formatted(.number.grouping(.never).locale(locale)) }
            let design = details?.designCycleCount.flatMap { $0 > 0 ? $0 : nil }, whole = design.map { String(localized: "of \(count($0))") }
            return WidgetReading(details?.cycleCount.map(count) ?? Readouts.nothing, widest: "888", symbol: "arrow.triangle.2.circlepath",
                                 caption: caption,
                                 detail: design.map { [String(localized: "Rated for \(count($0))")] + [whole].compactMap { $0 } } ?? [],
                                 following: whole.map { [$0] },
                                 share: design.flatMap { design in details?.cycleCount.map { Double($0) / Double(design) } })
        case .batteryPower:
            if let charge = details?.chargeWatts, state.isCharging {
                return power(charge, sign: "+", detail: [String(localized: "Charging")])
            }
            if let draw = details?.systemDrawWatts {
                return state.isPluggedIn
                    ? power(draw, sign: "", detail: [String(localized: "From the Charger"), String(localized: "Charger")])
                    : power(draw, sign: "−", detail: [String(localized: "From the Battery"), String(localized: "Battery")])
            }
            return WidgetReading(Readouts.nothing, symbol: "bolt.fill", caption: caption)
        case .batteryTemperature:
            let celsius = details?.temperature
            // Apple has its Macs used at 10 to 35 °C; a battery that works is some warmer than the room.
            let state = celsius.map { celsius in
                switch celsius {
                case ..<10: String(localized: "Cold")
                case ..<40: String(localized: "Normal")
                case ..<45: String(localized: "Warm")
                default: String(localized: "Hot")
                }
            }
            return WidgetReading(celsius.map { temperature($0, locale: locale) } ?? Readouts.nothing, widest: widestTemperature(locale),
                                 symbol: (celsius ?? 0) >= 40 ? "thermometer.high" : "thermometer.medium", caption: caption,
                                 detail: [state].compactMap { $0 })
        case .charger:
            guard state.isPluggedIn else {
                let isOff = String(localized: "Not Connected")
                return WidgetReading(Readouts.nothing, symbol: "powerplug", caption: caption, fuller: [isOff] + caption, detail: [isOff])
            }
            return WidgetReading(details?.adapterWatts.map { watts(Double($0), decimals: 0) } ?? Readouts.nothing, symbol: "powerplug.fill",
                                 caption: caption, detail: [state.isCharging ? String(localized: "Charging") : String(localized: "Not Charging")])
        case .batteryLastCharge:
            guard let lastCharge else {
                return WidgetReading(Readouts.nothing, symbol: "battery.100percent.bolt", caption: caption,
                                     detail: [String(localized: "None Yet")])
            }
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = timeZone
            func written(_ style: Date.FormatStyle, _ date: Date) -> String {
                var style = style
                style.timeZone = timeZone
                style.locale = locale
                return date.formatted(style)
            }
            let today = calendar.startOfDay(for: now), day = calendar.startOfDay(for: lastCharge.date)
            let days = calendar.dateComponents([.day], from: day, to: today).day ?? 0
            let when = switch days {
            case 0: String(localized: "Today")
            case 1: String(localized: "Yesterday")
            case 2..<7: written(.dateTime.weekday(.wide), lastCharge.date)
            default: written(.dateTime.month(.abbreviated).day(), lastCharge.date)
            }
            let time = Date.FormatStyle.dateTime.hour().minute()
            return WidgetReading(written(time, lastCharge.date), widest: written(time, day.addingTimeInterval(22 * 3600 + 58 * 60)),
                                 symbol: "battery.100percent.bolt", caption: caption,
                                 // A time without its day would be today's.
                                 fuller: [String(localized: "Charged \(when)"), when],
                                 detail: [String(localized: "\(when), to \(IslandFormat.percent(Double(lastCharge.level) / 100))"), when])
        default:
            return WidgetReading(Readouts.nothing, symbol: kind.systemImage, caption: caption)
        }
    }

    /// Two figures, as Celsius is nearly always; three in Fahrenheit, which a chip passes a hundred of all the time.
    static func widestTemperature(_ locale: Locale) -> String { temperature(88, locale: locale) }

    /// In the unit the locale measures in (Fahrenheit in the US).
    static func temperature(_ celsius: Double, locale: Locale) -> String {
        let unit: UnitTemperature = locale.measurementSystem == .us ? .fahrenheit : .celsius
        return Readouts.spaced(Measurement(value: celsius, unit: UnitTemperature.celsius).converted(to: unit)
            .formatted(.measurement(width: .narrow, usage: .asProvided, numberFormatStyle: .number.precision(.fractionLength(0)))
                .locale(locale)))
    }
}

/// One of the battery's figures: the live state and the details, leased only while shown
/// (`BatteryCenter`); a sample in a picture.
struct BatteryFigureWidget: View {
    let widget: IslandWidget
    let room: WidgetRoom

    @Environment(AppModel.self) private var model
    @Environment(\.isWidgetPreview) private var isPreview
    @Environment(\.widgetDate) private var fixedDate
    @Environment(\.locale) private var locale
    @Environment(\.timeZone) private var timeZone

    var body: some View {
        let battery = model.battery
        let lease = BatteryReadings.lease(widget.kind)
        let reading = isPreview
            ? Readouts.picture(widget, now: fixedDate ?? .now, locale: locale, timeZone: timeZone)
            : BatteryReadings.reading(widget.kind, state: model.power.state, details: battery.details, lastCharge: battery.lastCharge,
                                      now: .now, locale: locale, timeZone: timeZone)
        ReadingWidget(widget: widget, room: room, reading: reading)
            .whileShown { if !isPreview { battery.acquire(lease) } } stop: { if !isPreview { battery.release(lease) } }
    }
}

// MARK: - The Mac

/// What the Mac's figures say: its uptime with how warm it runs, and the startup disk's free space.
enum SystemReadings {
    /// Three days and four hours, for the pictures.
    static let sampleUptime: TimeInterval = 3 * 86400 + 4 * 3600
    static let sampleDisk: (free: Int64, total: Int64) = (212_000_000_000, 494_000_000_000)
    /// 9.6 GB of 16 GB in use.
    static let sampleMemory: (used: UInt64, total: UInt64) = (10_307_921_510, 17_179_869_184)

    /// 46 °C on average, the hottest core 51 °C.
    static let sampleChip = ChipReading(average: 46, hottest: 51)

    /// The cores' average, and the hottest of them; the thermometer fuller as it warms.
    static func chip(_ reading: ChipReading?, name: String, locale: Locale) -> WidgetReading {
        let short = ChipSensors.shortName(name), caption = [String(localized: "\(short) Chip"), short]
        guard let reading else { return WidgetReading(Readouts.nothing, symbol: "thermometer.medium", caption: caption) }
        let symbol = reading.average < 45 ? "thermometer.low" : reading.average < 75 ? "thermometer.medium" : "thermometer.high"
        return WidgetReading(BatteryReadings.temperature(reading.average, locale: locale), widest: BatteryReadings.widestTemperature(locale),
                             symbol: symbol, caption: caption,
                             detail: [String(localized: "Hottest \(BatteryReadings.temperature(reading.hottest, locale: locale))")])
    }

    /// `value` bytes in the unit it is read in, as `Readouts.decimals` has them.
    private static func bytes(_ value: Double, style: ByteCountFormatStyle.Style, isBrief: Bool, most: Int = 1, locale: Locale) -> String {
        let step: Double = style == .memory ? 1024 : 1000
        var unit = 1.0
        while value / unit >= step { unit *= step }
        let scale = pow(10, Double(Readouts.decimals(value / unit, isBrief: isBrief, most: most)))
        return Readouts.spaced(Int64((value / unit * scale).rounded() / scale * unit).formatted(.byteCount(style: style).locale(locale)))
    }

    /// `part` of `whole` bytes: the value, how much there is in all and the share. Sized for `widest`, and `brief` at a glance.
    private static func share(_ part: Double, of whole: Double, style: ByteCountFormatStyle.Style, most: Int, widest: Double, brief: Double,
                              symbol: String, caption: [String], locale: Locale) -> WidgetReading {
        func written(_ value: Double, isBrief: Bool) -> String { bytes(value, style: style, isBrief: isBrief, most: most, locale: locale) }
        let all = inAll(whole, style: style, locale: locale)
        return WidgetReading(written(part, isBrief: false), widest: written(widest, isBrief: false),
                             brief: WidgetReading.Brief(value: written(part, isBrief: true), widest: written(brief, isBrief: true)),
                             symbol: symbol, caption: caption, detail: all, following: Array(all.suffix(1)),
                             share: whole > 0 ? part / whole : nil)
    }

    /// How much `whole` bytes are, read on their own and after a part of them.
    private static func inAll(_ whole: Double, style: ByteCountFormatStyle.Style, locale: Locale) -> [String] {
        let all = bytes(whole, style: style, isBrief: true, locale: locale)
        return [String(localized: "\(all) Total"), String(localized: "of \(all)")]
    }

    private static let gigabyte = Double(1 << 30)

    /// The memory in use (as Activity Monitor counts it), of the Mac's whole.
    static func memory(_ used: UInt64?, of total: UInt64, locale: Locale) -> WidgetReading {
        let caption = ReadingLayout.captions(of: .memory)
        guard let used else {
            return WidgetReading(Readouts.nothing, symbol: "memorychip", caption: caption, detail: inAll(Double(total), style: .memory, locale: locale))
        }
        // It changes all the time: sized for as much as the Mac has.
        return share(Double(used), of: Double(total), style: .memory, most: 1, widest: total >= 10 << 30 ? 88.8 * gigabyte : 8.8 * gigabyte,
                     brief: 8.8 * gigabyte, symbol: "memorychip", caption: caption, locale: locale)
    }

    /// The startup disk's free space (what Finder calls available) and its size. Touches the disk:
    /// never on the main thread.
    nonisolated static func disk() -> (free: Int64, total: Int64)? {
        let values = try? URL(fileURLWithPath: "/").resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey,
                                                                             .volumeTotalCapacityKey])
        guard let free = values?.volumeAvailableCapacityForImportantUsage, let total = values?.volumeTotalCapacity else { return nil }
        return (free, Int64(total))
    }

    static func disk(_ space: (free: Int64, total: Int64)?, locale: Locale) -> WidgetReading {
        let caption = ReadingLayout.captions(of: .diskSpace)
        guard let space else { return WidgetReading(Readouts.nothing, symbol: "internaldrive.fill", caption: caption) }
        // It changes slowly: sized for as many figures as it has.
        let hasHundreds = (100e9..<1000e9).contains(Double(space.free))
        return share(Double(space.free), of: Double(space.total), style: .file, most: 2, widest: hasHundreds ? 888e9 : 88.8e9,
                     brief: hasHundreds ? 888e9 : 8.8e9, symbol: "internaldrive.fill", caption: caption, locale: locale)
    }

    /// Seconds since the Mac started, asleep or awake. (`systemUptime` stands still while it sleeps: started a week ago, a
    /// Mac read as up for a day or two.)
    static var sinceStart: TimeInterval { TimeInterval(clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW)) / 1e9 }

    static func uptime(_ seconds: TimeInterval, thermal: ProcessInfo.ThermalState, locale: Locale) -> WidgetReading {
        let minutes = Int(seconds / 60)
        let allowed: Set<Duration.UnitsFormatStyle.Unit> = minutes >= 24 * 60 ? [.days, .hours] : [.hours, .minutes]
        func written(_ minutes: Int) -> String {
            Duration.seconds(minutes * 60).formatted(.units(allowed: allowed, width: .narrow).locale(locale))
        }
        // As wide all of the first day, and of the first ten: it is not set smaller every day at ten.
        let days = minutes / (24 * 60), widest = days == 0 ? 23 * 60 + 58 : ((days < 10 ? 8 : 88) * 24 + 23) * 60
        let heat = switch thermal {
        case .fair: [String(localized: "Running Warm"), String(localized: "Warm")]
        case .serious: [String(localized: "Running Hot"), String(localized: "Hot")]
        case .critical: [String(localized: "Too Hot")]
        default: [String(localized: "Running Cool"), String(localized: "Cool")]
        }
        let isHot = thermal == .serious || thermal == .critical
        // Hot, it is said at every size.
        return WidgetReading(written(minutes), widest: written(widest), symbol: isHot ? "thermometer.high" : "clock.arrow.circlepath",
                             caption: [String(localized: "Uptime")], fuller: isHot ? heat : nil, detail: heat)
    }
}

/// How long the Mac has been up, redrawn on the minute while shown; a sample in a picture.
struct UptimeWidget: View {
    let widget: IslandWidget
    let room: WidgetRoom

    @Environment(\.isWidgetPreview) private var isPreview
    @Environment(\.locale) private var locale

    var body: some View {
        if isPreview {
            ReadingWidget(widget: widget, room: room, reading: Readouts.picture(widget, locale: locale))
        } else {
            PanelTimelineView(.everyMinute) { _ in
                ReadingWidget(widget: widget, room: room,
                              reading: SystemReadings.uptime(SystemReadings.sinceStart,
                                                             thermal: ProcessInfo.processInfo.thermalState, locale: locale))
            }
        }
    }
}

/// The memory in use, read every two seconds while shown (`SystemStatsMonitor`, shared with the
/// System widget); a sample in a picture.
struct MemoryWidget: View {
    let widget: IslandWidget
    let room: WidgetRoom

    @Environment(AppModel.self) private var model
    @Environment(\.isWidgetPreview) private var isPreview
    @Environment(\.locale) private var locale

    var body: some View {
        let stats = model.stats
        ReadingWidget(widget: widget, room: room,
                      reading: isPreview ? Readouts.picture(widget, locale: locale)
                          : SystemReadings.memory(stats.memoryBytes, of: stats.physicalMemory, locale: locale))
            .whileShown { if !isPreview { withoutAnimation { stats.startObserving() } } } stop: { if !isPreview { stats.stopObserving() } }
    }
}

/// The startup disk's free space, read as the widget comes on screen (the space changes slowly,
/// and nothing watches it); a sample in a picture.
struct DiskSpaceWidget: View {
    let widget: IslandWidget
    let room: WidgetRoom

    @Environment(\.isWidgetPreview) private var isPreview
    @Environment(\.locale) private var locale
    @State private var space: (free: Int64, total: Int64)?

    var body: some View {
        ReadingWidget(widget: widget, room: room,
                      reading: isPreview ? Readouts.picture(widget, locale: locale) : SystemReadings.disk(space, locale: locale))
            .whileShown {
                guard !isPreview else { return }
                Task {
                    let read = await Task.detached(priority: .utility) { SystemReadings.disk() }.value
                    space = read
                }
            }
    }
}

/// The chip's temperature, read every two seconds while shown (`ThermalMonitor`, shared with Fan
/// Control); a sample in a picture.
struct ChipTemperatureWidget: View {
    let widget: IslandWidget
    let room: WidgetRoom

    @Environment(AppModel.self) private var model
    @Environment(\.isWidgetPreview) private var isPreview
    @Environment(\.locale) private var locale

    var body: some View {
        let thermals = model.thermals
        ReadingWidget(widget: widget, room: room,
                      reading: isPreview ? Readouts.picture(widget, locale: locale)
                          : SystemReadings.chip(thermals.chip, name: ChipSensors.name, locale: locale))
            .whileShown { if !isPreview { withoutAnimation { thermals.startObserving() } } } stop: { if !isPreview { thermals.stopObserving() } }
    }
}
