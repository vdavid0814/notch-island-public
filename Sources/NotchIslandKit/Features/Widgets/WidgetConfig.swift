import Foundation

/// What one widget shows, where its kind asks for it (`WidgetKindSpec.settings`): a world clock's
/// city, a list's length. Every field optional (nil: the kind's own), decoded field by field, under
/// the names boards saved them with before, so an old widget's settings come back with it.
nonisolated struct WidgetConfig: Codable, Hashable, Sendable {
    /// An IANA identifier ("Europe/Budapest").
    var timeZone: String?
    /// The user's caption (a world clock's city).
    var label: String?
    /// How many things it lists (clipboard entries).
    var count: Int?
    /// The rows that have a symbol, from 1, in order (clipboard's; nil: all of them).
    var symbolRows: [Int]?
    /// How far back a graph reaches, in seconds (Fan Control's; nil: its longest).
    var seconds: Int?
    /// Usage by App shows the energy each app used, on battery or not (Energy by App); nil: the
    /// battery's percents.
    var energy: Bool?
    /// The camera turns on by itself as the island opens (Camera's); nil: it waits for On.
    var autoStart: Bool?
    /// While parts are placed on it by hand, its loads (System's), its files (the shelf's) and the units of its figures
    /// are drawn as version 5 drew them, which today's layouts do another way (`LegacyPlacement`); nil: as today.
    var drawsAsBefore: Bool?

    /// As many files as the shelf shows at its largest; each kind lists no more than it has room for.
    static let countRange = 1...18
    /// A graph's reach: ten seconds to ten minutes (the history kept, `ThermalMonitor.window`).
    static let secondsRange = 10...600
    static let labelLimit = 40

    init() {}

    private enum CodingKeys: String, CodingKey { case timeZone, label, count, symbolRows, seconds, energy, autoStart, drawsAsBefore }

    init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        timeZone = (try? c.decodeIfPresent(String.self, forKey: .timeZone)).flatMap { $0 }
        label = (try? c.decodeIfPresent(String.self, forKey: .label)).flatMap { $0 }
        count = (try? c.decodeIfPresent(Int.self, forKey: .count)).flatMap { $0 }
        symbolRows = (try? c.decodeIfPresent([Int].self, forKey: .symbolRows)).flatMap { $0 }
        seconds = (try? c.decodeIfPresent(Int.self, forKey: .seconds)).flatMap { $0 }
        energy = (try? c.decodeIfPresent(Bool.self, forKey: .energy)).flatMap { $0 }
        autoStart = (try? c.decodeIfPresent(Bool.self, forKey: .autoStart)).flatMap { $0 }
        drawsAsBefore = (try? c.decodeIfPresent(Bool.self, forKey: .drawsAsBefore)).flatMap { $0 }
    }

    /// An unknown time zone, an empty caption and an out-of-range count are left out.
    mutating func sanitize() {
        if let timeZone, TimeZone(identifier: timeZone) == nil { self.timeZone = nil }
        label = label.map { String($0.trimmingCharacters(in: .whitespacesAndNewlines).prefix(Self.labelLimit)) }
            .flatMap { $0.isEmpty ? nil : $0 }
        count = count.map { min(max($0, Self.countRange.lowerBound), Self.countRange.upperBound) }
        symbolRows = symbolRows.map { Array(Set($0.filter(Self.countRange.contains))).sorted() }.flatMap { $0.isEmpty ? nil : $0 }
        seconds = seconds.map { min(max($0, Self.secondsRange.lowerBound), Self.secondsRange.upperBound) }
    }
}

/// A setting a kind offers in Customize (its panel's Settings), stored in `WidgetConfig`.
nonisolated enum WidgetSetting: Sendable, Hashable {
    /// The city, by its time zone.
    case timeZone
    /// A caption of the user's own, in place of the kind's.
    case label
    /// How many rows it lists.
    case count
    /// Which of its rows have a symbol (how many, from the top, in Customize's Settings).
    case symbols
    /// How many files share the shelf's row (`count`, `ShelfWidget.fileCounts`).
    case files
    /// How far back a graph reaches (`seconds`): Fan Control's, set on its ruler too.
    case history
    /// Whether the camera turns on as the island opens (`autoStart`): Camera's.
    case autoStart
}
