import SwiftUI

/// Fan Control: a dial of the fans' speed, a dial of the chip's temperature, and one graph
/// of both — the heat as a line, the fans under it as a row of strokes, far apart while they turn
/// slowly, packed together while they turn fast. The fan is the answer to the heat: the line
/// climbs, the strokes tighten a moment later. Everything is coloured by its reading, green where
/// it is low, yellow halfway, red at the top (`FanTint`).
///
/// Where they are is `FanControlLayout`'s: on one row, and over a wide graph, each dial is small, its
/// name over its reading beside it.
///
/// The dials are plain arcs open at the bottom, filled as far as the fans turn between standing
/// still and their fastest (the chip between 25 and 100 °C), a bead at the fill's end; over the value
/// a word — the fans' (Auto, Manual, Resting, At max, Off), the chip's (Cool, Warm, Hot) — and under
/// it the dial's name. Turning the fan's dial — dragging anywhere on it — holds the fans at that speed,
/// down to none (a dot where they are held), and they stay there; its word, Manual, is a button that
/// gives them back to macOS.
///
/// The graph reaches back ten seconds to ten minutes: a click on its time under it unfolds the timer's
/// ruler in its place to set that (Done at its left), as Customize's Settings does. Every part is
/// moved and resized in Customize; a graph keeps its lines thin when made lower.
///
/// Read every second while shown (`FanCenter`, `ThermalMonitor`); a picture (the gallery,
/// Customize) shows samples. Offered only on a Mac with a fan (MacBook Pro).
///
/// Each part reads what it shows by itself (`FanDialPart`, `ChipDialPart`, `FanGraphPart`): a turn
/// of the dial redraws the dial alone, a reading the parts that show it.
struct FanControlWidget: View {
    let widget: IslandWidget
    let room: WidgetRoom

    @Environment(AppModel.self) private var model
    @Environment(\.isWidgetPreview) private var isPreview
    @Environment(\.widgetRenderMode) private var renderMode

    /// A MacBook Pro's fan turning at a little over half of what it can, left to macOS.
    static let sample = [FanReading(index: 0, rpm: 3400, minimum: 1200, maximum: 5800, target: 0, isManual: false)]
    /// The chip warm after a load, for the pictures.
    static let sampleChip = ChipReading(average: 71, hottest: 78)

    /// Ten minutes of a chip given a load and the fans answering it, for the pictures: a reading
    /// every five seconds up to `now`, ending at `sample` and `sampleChip`.
    static func sampleHistory(now: Date) -> (temperatures: [SensorSample], speeds: [SensorSample]) {
        func ease(_ a: Double, _ b: Double, _ t: Double) -> Double {
            let x = min(max((t - a) / (b - a), 0), 1)
            return x * x * (3 - 2 * x)
        }
        let window = ThermalMonitor.window
        var temperatures: [SensorSample] = [], speeds: [SensorSample] = []
        for step in 0...120 {
            let t = Double(step) / 120
            let date = now.addingTimeInterval(-window * (1 - t))
            let celsius = 52 + 24 * ease(0.42, 0.55, t) - 5 * ease(0.7, 1, t) + 0.8 * sin(t * 40)
            let rpm = 2300 + 2200 * ease(0.48, 0.6, t) - 1100 * ease(0.72, 0.98, t)
            let phase = speeds.last.map { $0.phase + FanRhythm.advance(rpm: $0.value, maximum: 5800, seconds: date.timeIntervalSince($0.date)) } ?? 0
            temperatures.append(SensorSample(date: date, value: celsius))
            speeds.append(SensorSample(date: date, value: rpm, phase: phase))
        }
        return (temperatures, speeds)
    }

    /// How far back the graph reaches, in seconds: as set, or its longest.
    static func seconds(_ widget: IslandWidget) -> Int {
        clamped(widget.config.seconds ?? WidgetConfig.secondsRange.upperBound)
    }

    static func clamped(_ seconds: Int) -> Int {
        min(max(seconds, WidgetConfig.secondsRange.lowerBound), WidgetConfig.secondsRange.upperBound)
    }

    /// The seconds as stored: the longest is the graph's own (nil).
    static func stored(_ seconds: Int) -> Int? {
        let clamped = clamped(seconds)
        return clamped == WidgetConfig.secondsRange.upperBound ? nil : clamped
    }

    /// A reach in words: "10 min", "45 s", "2 min 30 s".
    static func span(_ seconds: Int) -> String {
        let minutes = seconds / 60, rest = seconds % 60
        if minutes == 0 { return String(localized: "\(rest) s") }
        return rest == 0 ? String(localized: "\(minutes) min") : String(localized: "\(minutes) min \(rest) s")
    }

    // MARK: Texts

    /// "2,450": the fans' average, to ten rpm.
    static func rpmText(_ fans: [FanReading], locale: Locale = .current) -> String {
        guard !fans.isEmpty else { return "—" }
        return rpm(averageRPM(fans), locale: locale)
    }

    static func averageRPM(_ fans: [FanReading]) -> Double {
        fans.isEmpty ? 0 : fans.map(\.rpm).reduce(0, +) / Double(fans.count)
    }

    static func rpm(_ value: Double, locale: Locale) -> String {
        Int((value / 10).rounded() * 10).formatted(.number.locale(locale))
    }

    /// What the two dials are called.
    nonisolated static var fan: String { String(localized: "Fan") }
    nonisolated static var chip: String { String(localized: "Chip") }

    /// The fans' words with nothing missing, and the chip's: a layout makes room for the widest (`FanControlLayout`).
    nonisolated static var modes: [String] {
        [String(localized: "Auto"), String(localized: "Manual"), String(localized: "Off"), String(localized: "Too hot"), String(localized: "Resting"),
         String(localized: "At max")]
    }
    nonisolated static var warmths: [String] { [String(localized: "Cool"), String(localized: "Warm"), String(localized: "Hot")] }

    /// The fans' word while macOS asks to allow the helper, while it asks for the password to install it, and where
    /// that failed; each said in one short word where there is little room: it has to be read.
    static var approval: String { String(localized: "Allow in Login Items") }
    private static var installing: String { String(localized: "Password…") }
    private static var failed: String { String(localized: "Unavailable") }

    static func shorterMode(_ mode: String) -> [String] {
        switch mode {
        case approval: [String(localized: "Allow")]
        case installing: [String(localized: "Wait…")]
        case failed: [String(localized: "Error")]
        default: []
        }
    }

    /// The fans' word over their speed: Auto — Resting while they stand still, At max at their
    /// fastest — or Manual (Off where held at none); what is missing when the fans cannot be set;
    /// for a few seconds, that the chip was too hot to keep them held.
    static func modeText(manual: Bool, access: FanCenter.Access, tooHot: Bool = false, rpm: Double? = nil,
                         maximum: Double? = nil) -> String {
        switch access {
        case .needsApproval: return approval
        case .installing: return installing
        case .failed: return failed
        default: break
        }
        let stopped = rpm.map { $0 < 1 } ?? false
        if manual { return stopped ? String(localized: "Off") : String(localized: "Manual") }
        if tooHot { return String(localized: "Too hot") }
        if stopped { return String(localized: "Resting") }
        if let rpm, let maximum, maximum > 0, rpm >= maximum * 0.98 { return String(localized: "At max") }
        return String(localized: "Auto")
    }

    /// Something is missing to set the fans, or the chip was too hot to hold them: the word in
    /// orange. Held by hand is no warning: the graph shows what that does.
    static func isAlert(manual: Bool, access: FanCenter.Access, tooHot: Bool = false) -> Bool {
        switch access {
        case .needsApproval, .installing, .failed: true
        default: tooHot && !manual
        }
    }

    /// The chip's word over its degrees: cool under 55 °C, hot from 90 °C.
    static func warmth(_ celsius: Double) -> String {
        celsius < 55 ? String(localized: "Cool") : celsius < 90 ? String(localized: "Warm") : String(localized: "Hot")
    }

    /// The dial's tooltip: how to set the fans, or why they cannot be.
    static func accessHelp(_ access: FanCenter.Access) -> String {
        switch access {
        case .needsApproval: String(localized: "Switch NotchIsland on in System Settings ▸ General ▸ Login Items, then turn the dial again.")
        case .installing: String(localized: "macOS is asking for an administrator's password, once, to install the helper that sets the fans.")
        case .failed(let reason): String(localized: "The fans cannot be set: \(reason) Turn the dial to try again.")
        default: String(localized: "Turn the dial to set the fans' speed, down to none; it stays until you click Manual for automatic.")
        }
    }

    /// "52°", in the locale's unit.
    static func degrees(_ celsius: Double, locale: Locale) -> String {
        "\(degreeNumber(celsius, locale: locale))°"
    }

    /// "52": the degrees alone, in the locale's unit.
    static func degreeNumber(_ celsius: Double, locale: Locale) -> String {
        let value = locale.measurementSystem == .us ? celsius * 9 / 5 + 32 : celsius
        return "\(Int(value.rounded()))"
    }

    /// "°C", or "°F" in the US.
    static func degreeUnit(locale: Locale) -> String { locale.measurementSystem == .us ? "°F" : "°C" }

    /// How large the readings of dials side by side are set, `diameter` wide: both as large as the longer fits.
    static func valueSize(diameter: CGFloat, locale: Locale) -> CGFloat {
        [DialReading(number: rpm(8880, locale: locale)), DialReading.degrees("100", locale: locale)]
            .map { $0.points(inDial: diameter) }.min() ?? DialTexts(diameter: diameter).valueSize
    }

    // MARK: Body

    var body: some View {
        let picture = isPreview || renderMode == .canvas
        let center = model.fans
        let thermals = model.thermals
        WidgetCanvas(widget: widget, room: room) { part in
            let beside = FanControlLayout.beside(widget, room, scale: min(part.scale.x, part.scale.y))
            switch part.id {
            case .fanDial: FanDialPart(widget: widget, part: part, beside: beside, picture: picture)
            case .tempDial: ChipDialPart(part: part, beside: beside, picture: picture)
            default: FanGraphPart(widget: widget, part: part, picture: picture)
            }
        }
        .whileShown {
            guard !picture else { return }
            withoutAnimation {
                center.startObserving()
                thermals.startObserving()
                thermals.keepHistory()
            }
        } stop: {
            guard !picture else { return }
            center.stopObserving()
            thermals.stopObserving()
        }
    }
}

/// The fan's dial with the fans as they are: their speed, whether they are held and at what, and
/// what is missing to set them.
private struct FanDialPart: View {
    let widget: IslandWidget
    let part: PlacedPart
    /// Its texts, where they are beside it.
    let beside: DialBesideTexts?
    let picture: Bool

    @Environment(AppModel.self) private var model
    @Environment(\.locale) private var locale

    var body: some View {
        let center = model.fans
        let fans = picture || center.fans.isEmpty ? FanControlWidget.sample : center.fans
        let manual = !picture && center.isManual
        let access = picture ? FanCenter.Access.unknown : center.access
        let tooHot = !picture && center.isTooHot
        let rpm = FanControlWidget.averageRPM(fans)
        let number = widget.shows(.value) ? FanControlWidget.rpmText(fans, locale: locale) : nil
        let mode = widget.shows(.label) ? FanControlWidget.modeText(manual: manual, access: access, tooHot: tooHot, rpm: rpm,
                                                                    maximum: fans.map(\.maximum).max()) : nil
        let isAlert = FanControlWidget.isAlert(manual: manual, access: access, tooHot: tooHot)
        let dial = { (diameter: CGFloat) in
            FanDial(fans: fans, held: picture ? nil : center.heldFraction, isManual: manual, diameter: diameter, showsTexts: beside == nil, number: number,
                    mode: mode, modeIsAlert: isAlert, valueSize: FanControlWidget.valueSize(diameter: diameter, locale: locale), look: part.line,
                    styles: part.texts, isLive: !picture,
                    set: { center.setSpeed($0) }, automatic: { center.setAutomatic() }, onInteraction: { model.island.isInteracting = $0 })
        }
        Group {
            if let beside {
                // The word stands for the speed where that is switched off or the fans stand still.
                let speed = rpm < 1 && mode != nil ? nil : number
                let highest = FanControlWidget.rpm(fans.map(\.maximum).max() ?? 0, locale: locale)
                DialBeside(size: part.frame.size, texts: beside, nameID: .fanName, valueID: .value, name: FanControlWidget.fan,
                           word: .fans(mode, isAlert: isAlert, isManual: manual) { center.setAutomatic() },
                           reading: speed.map { DialReading(number: $0, unit: beside.showsUnits ? "rpm" : "", widest: highest) },
                           look: part.line, styles: part.texts, dial: dial)
            } else {
                dial(DialRow.diameter(in: part.frame.size))
                    .frame(width: part.frame.width, height: part.frame.height, alignment: .top)
            }
        }
        .help(FanControlWidget.accessHelp(access))
    }
}

/// The chip's dial at the chip's temperature now.
private struct ChipDialPart: View {
    let part: PlacedPart
    /// Its texts, where they are beside it.
    let beside: DialBesideTexts?
    let picture: Bool

    @Environment(AppModel.self) private var model
    @Environment(\.locale) private var locale

    var body: some View {
        let chip = picture ? FanControlWidget.sampleChip : model.thermals.chip
        let reading = chip.map { DialReading.degrees(FanControlWidget.degreeNumber($0.average, locale: locale), locale: locale) }
        let dial = { (diameter: CGFloat) in
            TemperatureDial(celsius: chip?.average, diameter: diameter, reading: reading, showsTexts: beside == nil,
                            valueSize: FanControlWidget.valueSize(diameter: diameter, locale: locale), look: part.line, styles: part.texts,
                            isLive: !picture)
        }
        if let beside {
            DialBeside(size: part.frame.size, texts: beside, nameID: .tempName, valueID: .tempValue, name: FanControlWidget.chip,
                       word: beside.showsWords ? DialWord(chip.map { FanControlWidget.warmth($0.average) }) : nil,
                       reading: reading.map { beside.showsUnits || $0.unit.isEmpty ? $0 : $0.bare } ?? DialReading(number: "—"),
                       look: part.line, styles: part.texts, dial: dial)
        } else {
            dial(DialRow.diameter(in: part.frame.size))
                .frame(width: part.frame.width, height: part.frame.height, alignment: .top)
        }
    }
}

/// The graph of the heat and the fans, as far back as the widget is set to (`HistoryGraph`).
private struct FanGraphPart: View {
    let widget: IslandWidget
    let part: PlacedPart
    let picture: Bool

    @Environment(AppModel.self) private var model
    @Environment(\.widgetDate) private var fixedDate
    @Environment(\.locale) private var locale

    var body: some View {
        HistoryGraph(widget: widget, picture: picture, size: part.frame.size) { setHistory in
            let look = widget.chartLook(of: .tempGraph)
            let colors = FanHeatGraph.colors(look, model: model)
            let stopped = !picture && model.fans.isManual ? String(localized: "Fan off") : String(localized: "Fan resting")
            let window = TimeInterval(FanControlWidget.seconds(widget))
            let range = look.range(own: FanHeatGraph.temperatureRange, gap: 5)
            let fans = picture || model.fans.fans.isEmpty ? FanControlWidget.sample : model.fans.fans
            ReadWhileShown {
                let now = fixedDate ?? .now
                let history: (temperatures: [SensorSample], speeds: [SensorSample]) =
                    picture ? FanControlWidget.sampleHistory(now: now) : (model.thermals.temperatures, model.thermals.speeds)
                return (now: now, history: history)
            } content: { read in
                FanHeatGraph(temperatures: read.history.temperatures, speeds: read.history.speeds, now: read.now,
                             window: window, range: range, heat: colors.heat, fan: colors.fan,
                             fanMaximum: fans.map(\.maximum).max() ?? 5800, look: look, stopped: stopped, locale: locale,
                             size: part.frame.size, textStyle: part.texts[.tempGraphText], setHistory: setHistory)
            }
        }
    }
}
