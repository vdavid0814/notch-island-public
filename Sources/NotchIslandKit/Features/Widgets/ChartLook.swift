import Foundation

/// A graph of readings (Fan Control's temperature and speed, System's loads) is set by the same look: its
/// corners are its lines' joins and the marks at the newest readings, its three colours the low, middle and
/// high readings' or its lines', with a range and a step of its own (`rangeMinimum`, `rangeMaximum`,
/// `valueStep`: a value written every so many degrees or rpm, in place of the chart's percentages), and what
/// its key says and where (`showsNames`, `time`, `keyPlace`: `GraphKey`).
///
/// How a chart is drawn (`WidgetKindSpec.charts`), from Customize's inspector: its bars' corners,
/// the colour of a bar by how far the battery has run down, and how often a percentage is written
/// beside it (its dashed lines with them). Every field at its default is the chart as the widget
/// draws it on its own.
nonisolated struct ChartLook: Sendable, Codable, Hashable {
    var corners: Corners = .rounded
    /// Run down a lot: below `PowerState.lowLevel` (automatic: red).
    var lowColor: TextStyle.TextColor = .automatic
    /// Run down some: from there to `mediumLevel` (automatic: the bars' grey).
    var mediumColor: TextStyle.TextColor = .automatic
    /// Run down little: from `mediumLevel` up (automatic: the bars' grey).
    var highColor: TextStyle.TextColor = .automatic
    /// A percentage (and its dashed line) every this many percent; 0: none beside the chart.
    var percentStep = 50
    /// A graph's lowest and highest value drawn (degrees Celsius, rpm); nil: the graph's own.
    var rangeMinimum: Double?
    var rangeMaximum: Double?
    /// A graph's values written every this much (degrees Celsius, rpm), from its lowest up; 0:
    /// none; nil: the graph's own (the temperature's every 25 °C, the speed's at its middle).
    var valueStep: Double?
    /// A graph's key names its lines (Fan Control's: slow to fast).
    var showsNames = true
    var time: Time = .glass
    var keyPlace: KeyPlace = .below

    static let plain = ChartLook()

    /// Where "run down some" ends and "run down little" begins.
    static let mediumLevel = 50
    /// The steps offered: none, 0 and 100 only, then every half, quarter, fifth and tenth.
    static let percentSteps = [0, 100, 50, 25, 20, 10]

    nonisolated enum Corners: String, Sendable, Codable, CaseIterable, Identifiable {
        case slight, rounded, square

        var id: String { rawValue }

        var title: String {
            switch self {
            case .slight: "Slight"
            case .rounded: "Rounded"
            case .square: "Square"
            }
        }

        /// A bar's top corners' radius, for a bar `width` wide.
        func radius(width: CGFloat) -> CGFloat {
            switch self {
            case .slight: min(width * 0.12, 1.25)
            case .rounded: min(width * 0.3, 3)
            case .square: 0
            }
        }
    }

    /// How far back a graph reaches, in its key: a button to set that, on Liquid Glass or its letters alone.
    nonisolated enum Time: String, Sendable, Codable, CaseIterable, Identifiable {
        case glass, plain, none

        var id: String { rawValue }

        var title: String {
            switch self {
            case .glass: "Glass"
            case .plain: "Text"
            case .none: "Off"
            }
        }
    }

    /// Where a graph's key is.
    nonisolated enum KeyPlace: String, Sendable, Codable, CaseIterable, Identifiable {
        case below, above

        var id: String { rawValue }

        var title: String {
            switch self {
            case .below: "Below"
            case .above: "Above"
            }
        }
    }

    init() {}

    private enum CodingKeys: String, CodingKey {
        case corners, lowColor, mediumColor, highColor, percentStep, rangeMinimum, rangeMaximum, valueStep, showsNames, time, keyPlace
    }

    // Field by field: one this build cannot read keeps its default.
    init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        corners = (try? c.decodeIfPresent(Corners.self, forKey: .corners)).flatMap { $0 } ?? .rounded
        lowColor = (try? c.decodeIfPresent(TextStyle.TextColor.self, forKey: .lowColor)).flatMap { $0 } ?? .automatic
        mediumColor = (try? c.decodeIfPresent(TextStyle.TextColor.self, forKey: .mediumColor)).flatMap { $0 } ?? .automatic
        highColor = (try? c.decodeIfPresent(TextStyle.TextColor.self, forKey: .highColor)).flatMap { $0 } ?? .automatic
        percentStep = (try? c.decodeIfPresent(Int.self, forKey: .percentStep)).flatMap { $0 } ?? 50
        rangeMinimum = (try? c.decodeIfPresent(Double.self, forKey: .rangeMinimum)).flatMap { $0 }
        rangeMaximum = (try? c.decodeIfPresent(Double.self, forKey: .rangeMaximum)).flatMap { $0 }
        valueStep = (try? c.decodeIfPresent(Double.self, forKey: .valueStep)).flatMap { $0 }
        showsNames = (try? c.decodeIfPresent(Bool.self, forKey: .showsNames)).flatMap { $0 } ?? true
        time = (try? c.decodeIfPresent(Time.self, forKey: .time)).flatMap { $0 } ?? .glass
        keyPlace = (try? c.decodeIfPresent(KeyPlace.self, forKey: .keyPlace)).flatMap { $0 } ?? .below
    }

    /// Its key says something; without one the plot has its room.
    var hasKey: Bool { showsNames || time != .none }

    /// A step not offered is the chart's own.
    mutating func sanitize() {
        if !Self.percentSteps.contains(percentStep) { percentStep = 50 }
        if let rangeMinimum, !rangeMinimum.isFinite { self.rangeMinimum = nil }
        if let rangeMaximum, !rangeMaximum.isFinite { self.rangeMaximum = nil }
        if let valueStep, !(valueStep.isFinite && valueStep >= 0) { self.valueStep = nil }
    }

    /// The range a graph draws: `own`, with the ends the look sets — the highest kept above the
    /// lowest by `gap` at least.
    func range(own: ClosedRange<Double>, gap: Double) -> ClosedRange<Double> {
        let low = rangeMinimum ?? own.lowerBound
        var high = rangeMaximum ?? own.upperBound
        if high < low + gap { high = low + gap }
        return low...high
    }

    /// What a step is called in Customize.
    static func title(ofStep step: Int) -> String {
        switch step {
        case 0: String(localized: "None")
        case 100: String(localized: "0 and 100 %")
        default: String(localized: "Every \(step) %")
        }
    }

    /// The levels written beside the chart, low to high.
    var percentages: [Int] {
        percentStep > 0 ? Array(stride(from: 0, through: 100, by: percentStep)) : []
    }
}
