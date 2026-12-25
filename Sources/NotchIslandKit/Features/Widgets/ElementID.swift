import Foundation

/// One element of a widget (its title, a button, a slider…), by name. The names are the ones boards
/// have been saved with since version 1, so an old board decodes one to one.
nonisolated struct ElementID: RawRepresentable, Hashable, Codable, Sendable, Identifiable {
    let rawValue: String

    init(rawValue: String) { self.rawValue = rawValue }

    var id: String { rawValue }

    // As its name alone, the way boards have stored elements since version 1.
    init(from decoder: any Decoder) throws {
        rawValue = try decoder.singleValueContainer().decode(String.self)
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }

    // Wi-Fi.
    static let controlButton = ElementID(rawValue: "controlButton")
    static let controlName = ElementID(rawValue: "controlName")
    static let controlStatus = ElementID(rawValue: "controlStatus")
    // Volume.
    static let levelIcon = ElementID(rawValue: "levelIcon")
    static let levelName = ElementID(rawValue: "levelName")
    static let levelValue = ElementID(rawValue: "levelValue")
    /// (A readout's bar too, a share of a whole: a level's line, only read.)
    static let levelSlider = ElementID(rawValue: "levelSlider")
    // Date & Time and the stopwatch.
    static let readout = ElementID(rawValue: "readout")
    static let dateLine = ElementID(rawValue: "dateLine")
    static let resetButton = ElementID(rawValue: "resetButton")
    static let stopwatchButton = ElementID(rawValue: "stopwatchButton")
    // Now Playing.
    static let artwork = ElementID(rawValue: "artwork")
    static let trackInfo = ElementID(rawValue: "trackInfo")
    static let artist = ElementID(rawValue: "artist")
    static let progress = ElementID(rawValue: "progress")
    /// The times under the progress line, each styled on its own (`ProgressLook`).
    static let elapsedTime = ElementID(rawValue: "elapsedTime")
    static let remainingTime = ElementID(rawValue: "remainingTime")
    static let playbackButtons = ElementID(rawValue: "playbackButtons")
    static let skipButtons = ElementID(rawValue: "skipButtons")
    /// Previous and next, each moved on its own (`skipButtons` switches both).
    static let previousButton = ElementID(rawValue: "previousButton")
    static let nextButton = ElementID(rawValue: "nextButton")
    /// Back and forward by some seconds (`IslandWidget.seekSeconds`): the switch, and its two buttons.
    static let seekButtons = ElementID(rawValue: "seekButtons")
    static let seekBackButton = ElementID(rawValue: "seekBackButton")
    static let seekForwardButton = ElementID(rawValue: "seekForwardButton")
    // System.
    static let cpuLoad = ElementID(rawValue: "cpuLoad")
    static let memoryLoad = ElementID(rawValue: "memoryLoad")
    /// The texts of the system's lines: each one's name and value (`ProgressLook.Part`).
    static let cpuTitle = ElementID(rawValue: "cpuTitle")
    static let cpuValue = ElementID(rawValue: "cpuValue")
    static let memoryTitle = ElementID(rawValue: "memoryTitle")
    static let memoryValue = ElementID(rawValue: "memoryValue")
    /// The graphics processor's load, and its line's texts (switched on by hand).
    static let gpuLoad = ElementID(rawValue: "gpuLoad")
    static let gpuTitle = ElementID(rawValue: "gpuTitle")
    static let gpuValue = ElementID(rawValue: "gpuValue")
    /// From two rows tall and wide enough: the loads' graph (as Fan Control's) and the switch that
    /// draws the loads as dials (as Fan Control's) beside it.
    static let statsGraph = ElementID(rawValue: "statsGraph")
    static let statsValues = ElementID(rawValue: "statsValues")
    static let statsDials = ElementID(rawValue: "statsDials")
    /// The graph's texts (its percentages, the time and the key under it): one style for them all.
    static let statsGraphText = ElementID(rawValue: "statsGraph.text")
    // A readout (World Clock and its kin): the value, its caption, its symbol, and a second fact where there is room.
    static let value = ElementID(rawValue: "value")
    static let label = ElementID(rawValue: "label")
    static let detail = ElementID(rawValue: "detail")
    static let symbol = ElementID(rawValue: "symbol")
    // Battery: the battery (or its ring), the percentage and the time left.
    static let batteryGlyph = ElementID(rawValue: "batteryGlyph")
    /// The battery as a ring (about square): a button in Customize, its charge round its edge.
    static let batteryRing = ElementID(rawValue: "batteryRing")
    static let percentage = ElementID(rawValue: "percentage")
    static let timeRemaining = ElementID(rawValue: "timeRemaining")
    /// A chart (Battery Chart), and its title (the level is `value`, the day `label`).
    static let chart = ElementID(rawValue: "chart")
    static let chartTitle = ElementID(rawValue: "chartTitle")
    // Clipboard: each copy's text and its symbol, a part of its own; the symbols' switch.
    static let clipSymbols = ElementID(rawValue: "clipSymbols")
    // Timer: the ruler (a scale to set by scrolling), the time (`readout`), its action (Start,
    // Pause, Resume, Done), Cancel while it counts, and +1.
    static let ruler = ElementID(rawValue: "ruler")
    static let timerActions = ElementID(rawValue: "timerActions")
    static let timerCancel = ElementID(rawValue: "timerActions.cancel")
    static let addMinute = ElementID(rawValue: "addMinute")
    /// The unit's name beside the ruler's marker ("min", "sec", "hr"): its switch, and its text
    /// (styled from the panel under Customize's editor, never moved in the editor itself).
    static let rulerUnit = ElementID(rawValue: "ruler.unit")
    /// The switches that let the time be set in hours, and in seconds (a part of the time picked,
    /// the ruler sets it).
    static let timerHours = ElementID(rawValue: "timerHours")
    static let timerSeconds = ElementID(rawValue: "timerSeconds")
    // Shelf: the files to drag out; the tray and the count (one switch); AirDrop and Clear (one switch).
    static let previews = ElementID(rawValue: "previews")
    static let shelfTray = ElementID(rawValue: "shelfCount.tray")
    static let shelfCount = ElementID(rawValue: "shelfCount")
    static let shelfActions = ElementID(rawValue: "shelfActions")
    static let shelfAirDrop = ElementID(rawValue: "shelfActions.airDrop")
    static let shelfClear = ElementID(rawValue: "shelfActions.clear")
    // Clock Face: the dial, its seconds hand's switch; the caption is `label`, the time in figures `readout`.
    static let face = ElementID(rawValue: "face")
    static let secondsHand = ElementID(rawValue: "secondsHand")
    // Calendar: the month's days (its name is `label`).
    static let monthGrid = ElementID(rawValue: "monthGrid")
    /// The days' numbers in it: a text of the grid's own (its type, size and colour).
    static let monthDays = ElementID(rawValue: "monthGrid.days")
    /// The weekdays' letters over the days: a switch of the grid's.
    static let monthWeekdays = ElementID(rawValue: "monthGrid.weekdays")
    /// Beside them in a wide calendar: today's weekday and its number, large.
    static let todayWeekday = ElementID(rawValue: "monthToday.weekday")
    static let todayNumber = ElementID(rawValue: "monthToday.day")
    // Daily Usage: the day picked under the percentage (the title is `label`, the bars `chart`).
    static let usageDay = ElementID(rawValue: "usageDay")
    /// Usage by App's rows.
    static let appList = ElementID(rawValue: "appList")
    /// Up Next's rows.
    static let eventList = ElementID(rawValue: "eventList")
    /// Lyrics' words.
    static let lyrics = ElementID(rawValue: "lyrics")
    // Fan Control: the fans' dial (its speed is `value`, its word `label`), the chip's temperature
    // as a dial of its own, and the graph of both (the speed's graph of before, "rpmGraph", is in it
    // now: a saved widget's is left out).
    static let fanDial = ElementID(rawValue: "fanDial")
    static let tempDial = ElementID(rawValue: "tempDial")
    static let tempGraph = ElementID(rawValue: "tempGraph")
    /// The texts in the dials, each set from its dial's panel (`ProgressLook.Part`): the fan's name
    /// (or its mode) and its speed (`value`), the chip's name and its degrees.
    static let fanName = ElementID(rawValue: "fanDial.name")
    static let tempName = ElementID(rawValue: "tempDial.name")
    static let tempValue = ElementID(rawValue: "tempDial.value")
    /// The graph's texts (its limit, the time and the key under it): one style for them all.
    static let tempGraphText = ElementID(rawValue: "tempGraph.text")

    /// The `row`th copy's text (from 1).
    static func clipText(_ row: Int) -> ElementID { ElementID(rawValue: "clipText\(row)") }

    /// The `row`th copy's symbol, a button (from 1).
    static func clipSymbol(_ row: Int) -> ElementID { ElementID(rawValue: "clipSymbol\(row)") }

    /// The copy a Clipboard part is of (from 1); nil for any other part.
    var clipRow: Int? {
        for prefix in ["clipText", "clipSymbol"] where rawValue.hasPrefix(prefix) {
            return Int(rawValue.dropFirst(prefix.count))
        }
        return nil
    }
}

nonisolated extension ElementID {
    /// The one switch of a pair of parts (previous and next), or of a part under another's name; nil
    /// where `part` has a switch of its own, or none.
    static func pairSwitch(of part: ElementID) -> ElementID? {
        switch part {
        case .previousButton, .nextButton: .skipButtons
        case .seekBackButton, .seekForwardButton: .seekButtons
        case .shelfTray: .shelfCount
        case .shelfAirDrop, .shelfClear: .shelfActions
        case .batteryRing: .batteryGlyph
        default: part.rawValue.hasPrefix("clipSymbol") && part.clipRow != nil ? .clipSymbols : nil
        }
    }
}
