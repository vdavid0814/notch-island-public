import CoreGraphics
import Foundation

/// How a text part of a widget (Now Playing's title, its artist) is set, from Customize's
/// inspector. Every field left at its default is the part as the widget sets it on its own
/// (`TextSlot`): at the widget's size, or, in a box of its own, as large as fills the box (`TextFit`).
///
/// One size, one number of lines, and what gives where a text is too long for them: how small letters
/// may get, and how large they grow in a box, is never set — it follows from the size (`TextSlot`).
nonisolated struct TextStyle: Sendable, Codable, Hashable {
    /// In points; nil: automatic, the widget's own size or as large as fills the text's box.
    var size: Double?
    var isBold = false
    var isItalic = false
    var isUnderlined = false
    var isStruckThrough = false
    var design: Design = .standard
    /// At most this many lines; nil: automatic, the widget's own number or as many as its box holds.
    var maxLines: Int?
    /// Across its room or box; nil: the widget's own (a time at a row's end to the right).
    var alignment: Alignment?
    /// Up and down in its room or box; nil: the widget's own.
    var verticalAlignment: VerticalAlignment?
    /// What gives where a text is too long for its room; nil: the widget's own (a title smaller, a list's lines cut).
    var overflow: Overflow?
    var color: TextColor = .automatic
    /// A background of its own behind the text; nil: none.
    var background: ElementBackground?
    /// The box the text is set in, when sized in the editor; nil: the room the widget gives it.
    var box: BoxSize?
    /// How an earlier version limited its size and its lines, until it is said in today's terms.
    var legacy: LegacySizing?

    static let plain = TextStyle()

    init() {}

    init(isBold: Bool = false, color: TextColor = .automatic) { (self.isBold, self.color) = (isBold, color) }

    /// Its typeface and how that is set, at no size, place or colour of its own: for what goes with a text
    /// (a dial's word) in its type.
    var typeOnly: TextStyle {
        var type = TextStyle()
        type.isBold = isBold
        type.isItalic = isItalic
        type.isUnderlined = isUnderlined
        type.isStruckThrough = isStruckThrough
        type.design = design
        return type
    }

    private enum CodingKeys: String, CodingKey {
        case size, isBold, isItalic, isUnderlined, isStruckThrough, design, maxLines, alignment, verticalAlignment, overflow, color, background, box
    }

    // Every field may be missing (a style stored before it existed): its default.
    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        size = try container.decodeIfPresent(Double.self, forKey: .size)
        isBold = try container.decodeIfPresent(Bool.self, forKey: .isBold) ?? false
        isItalic = try container.decodeIfPresent(Bool.self, forKey: .isItalic) ?? false
        isUnderlined = try container.decodeIfPresent(Bool.self, forKey: .isUnderlined) ?? false
        isStruckThrough = try container.decodeIfPresent(Bool.self, forKey: .isStruckThrough) ?? false
        design = (try? container.decodeIfPresent(Design.self, forKey: .design)) ?? .standard
        maxLines = try container.decodeIfPresent(Int.self, forKey: .maxLines)
        alignment = (try? container.decodeIfPresent(Alignment.self, forKey: .alignment)).flatMap { $0 }
        verticalAlignment = (try? container.decodeIfPresent(VerticalAlignment.self, forKey: .verticalAlignment)).flatMap { $0 }
        overflow = (try? container.decodeIfPresent(Overflow.self, forKey: .overflow)).flatMap { $0 }
        color = (try? container.decodeIfPresent(TextColor.self, forKey: .color)) ?? .automatic
        background = try? container.decodeIfPresent(ElementBackground.self, forKey: .background)
        box = try? container.decodeIfPresent(BoxSize.self, forKey: .box)
        legacy = LegacySizing.read(from: decoder, hasBox: box != nil)
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encodeIfPresent(size, forKey: .size)
        try container.encode(isBold, forKey: .isBold)
        try container.encode(isItalic, forKey: .isItalic)
        try container.encode(isUnderlined, forKey: .isUnderlined)
        try container.encode(isStruckThrough, forKey: .isStruckThrough)
        try container.encode(design, forKey: .design)
        try container.encodeIfPresent(maxLines, forKey: .maxLines)
        try container.encodeIfPresent(alignment, forKey: .alignment)
        try container.encodeIfPresent(verticalAlignment, forKey: .verticalAlignment)
        try container.encodeIfPresent(overflow, forKey: .overflow)
        try container.encode(color, forKey: .color)
        try container.encodeIfPresent(background, forKey: .background)
        try container.encodeIfPresent(box, forKey: .box)
        try legacy?.encode(to: encoder)
    }

    /// The sizes offered, in points.
    static let sizes = 4.0...200.0
    static let lines = 1...6

    nonisolated enum Design: String, Sendable, Codable, CaseIterable, Identifiable {
        case standard, rounded, serif, monospaced

        var id: String { rawValue }

        var title: String {
            switch self {
            case .standard: "Default"
            case .rounded: "Rounded"
            case .serif: "Serif"
            case .monospaced: "Mono"
            }
        }
    }

    nonisolated enum Alignment: String, Sendable, Codable, CaseIterable, Identifiable {
        case leading, center, trailing, justified

        var id: String { rawValue }

        var title: String {
            switch self {
            case .leading: "Left"
            case .center: "Centre"
            case .trailing: "Right"
            case .justified: "Justified"
            }
        }

        var symbol: String {
            switch self {
            case .leading: "text.alignleft"
            case .center: "text.aligncenter"
            case .trailing: "text.alignright"
            case .justified: "text.justify"
            }
        }
    }

    /// Where the text stands in its room, up and down.
    nonisolated enum VerticalAlignment: String, Sendable, Codable, CaseIterable, Identifiable {
        case top, center, bottom

        var id: String { rawValue }

        var title: String {
            switch self {
            case .top: "Top"
            case .center: "Middle"
            case .bottom: "Bottom"
            }
        }

        var symbol: String {
            switch self {
            // The letters in their box, not the box in the widget (`AlignBar`).
            case .top: "arrow.up.to.line"
            case .center: "arrow.down.and.line.horizontal.and.arrow.up"
            case .bottom: "arrow.down.to.line"
            }
        }
    }

    nonisolated enum Overflow: String, Sendable, Codable, CaseIterable, Identifiable {
        /// Its letters get as much smaller as it takes to show it whole; cut only where it could not be read any more.
        case shrink
        /// Every text at the one size: a longer one ends in "…".
        case truncate

        var id: String { rawValue }

        var title: String {
            switch self {
            case .shrink: "Shrink"
            case .truncate: "Cut"
            }
        }
    }

    nonisolated enum TextColor: Sendable, Codable, Hashable {
        /// The widget's own (the title bright, the artist dimmer).
        case automatic
        case custom(IslandTheme.RGB)
        /// The cover's colour while something plays.
        case artwork
    }

    nonisolated struct BoxSize: Sendable, Codable, Hashable {
        var width: Double
        var height: Double
        /// How tall its text's own room was: the letters are as much larger than the widget's own as the box is taller than that.
        /// nil: they go by the room there is now (`TextSlot.most`).
        var room: Double?
        /// How large a song's letters were in it as it was made: it is no larger for another song than until that one's are
        /// as large (`SongTexts`). nil: not made by hand at this size.
        var letters: Double?
        /// Which wording of that song was in it, told by a sum of its letters: that song has the same one again.
        var words: Int?

        /// It another size, the letters in it as much larger than the widget's own.
        func sized(_ size: CGSize, letters: Double? = nil, words: Int? = nil) -> BoxSize {
            BoxSize(width: Double(size.width), height: Double(size.height), room: room.map { $0 * Double(size.height) / height }, letters: letters, words: words)
        }
    }

    /// Kept within what the inspector offers.
    mutating func sanitize() {
        size = size.map { min(max($0, Self.sizes.lowerBound), Self.sizes.upperBound) }
        maxLines = maxLines.map { min(max($0, Self.lines.lowerBound), Self.lines.upperBound) }
        if let box, !(box.width.isFinite && box.height.isFinite && box.width > 0 && box.height > 0) { self.box = nil }
        // (No widget is as large; a damaged board's number was more lines than can be counted.)
        box = box.map { BoxSize(width: min($0.width, 4000), height: min($0.height, 4000), room: $0.room.flatMap { $0 > 0 ? $0 : nil }, letters: $0.letters, words: $0.words) }
        background?.sanitize()
    }
}

/// A background behind one part of a widget.
nonisolated struct ElementBackground: Sendable, Codable, Hashable {
    var kind: Kind = .plate
    /// The Colour background's colour; nil: the theme's.
    var color: IslandTheme.RGB?
    /// 0…1; nil: the kind's own (`WidgetBackground.defaultOpacity`).
    var opacity: Double?
    var corners: Corners = .rounded

    nonisolated enum Kind: String, Sendable, Codable, CaseIterable, Identifiable {
        case plate, colour, artwork

        var id: String { rawValue }

        var title: String {
            switch self {
            case .plate: "Plate"
            case .colour: "Colour"
            case .artwork: "Artwork"
            }
        }

        var defaultOpacity: Double { self == .plate ? 0.4 : 0.5 }
    }

    nonisolated enum Corners: String, Sendable, Codable, CaseIterable, Identifiable {
        case rounded, capsule, square

        var id: String { rawValue }

        var title: String {
            switch self {
            case .rounded: "Rounded"
            case .capsule: "Capsule"
            case .square: "Square"
            }
        }
    }

    var effectiveOpacity: Double { opacity ?? kind.defaultOpacity }

    /// The room around the text inside the background, on each side.
    var insets: CGSize { CGSize(width: corners == .capsule ? 8 : 5, height: 3) }

    /// The corner radius it has of its own, at `height`.
    func radius(height: CGFloat) -> CGFloat {
        switch corners {
        case .rounded: min(6, height / 2)
        case .capsule: height / 2
        case .square: 0
        }
    }

    mutating func sanitize() {
        opacity = opacity.map { min(max($0, 0), 1) }
    }
}
