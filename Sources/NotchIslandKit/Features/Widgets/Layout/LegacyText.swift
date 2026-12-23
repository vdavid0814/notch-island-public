import AppKit

/// The type version 5 set its texts in, measured as it measured it.
nonisolated enum LegacyType {
    /// Lines, by what `Text` takes for one: more than the letters, by their font's own room over and under them.
    static func lineHeight(_ points: CGFloat) -> CGFloat {
        ("Ag" as NSString).size(withAttributes: [.font: NSFont.systemFont(ofSize: points)]).height
    }

    /// From a line's top to its baseline.
    static func baseline(_ points: CGFloat) -> CGFloat { (points * ascent).rounded() }

    /// San Francisco's, at one point of size.
    private static let ascent: CGFloat = 0.967

    /// `text`'s width at `size` — or, as version 5 counted most, at one point of it, measured large: letters
    /// are spaced wider the smaller they are.
    static func width(_ text: String, size: CGFloat? = nil, weight: NSFont.Weight, hasEvenDigits: Bool = false) -> CGFloat {
        let points = size ?? 100
        let font = hasEvenDigits ? NSFont.monospacedDigitSystemFont(ofSize: points, weight: weight) : .systemFont(ofSize: points, weight: weight)
        return (text as NSString).size(withAttributes: [.font: font]).width / (size == nil ? points : 1)
    }
}

/// How an earlier version limited a text's size and its lines (`TextStyle.legacy`): a largest and a smallest
/// size, and a switch for as many lines as its box held. Read from its boards, and written back with them
/// until the text is placed in today's terms (`LegacyBox`, `TextStyle.modernize`).
nonisolated struct LegacySizing: Codable, Hashable, Sendable {
    var linesFillBox: Bool?
    var minimumScale: Double?
    var maximumSize: Double?
    var minimumSize: Double?

    /// What `decoder`'s style has of it; nil where it says nothing: no box, no limits.
    static func read(from decoder: any Decoder, hasBox: Bool) -> LegacySizing? {
        guard var sizing = try? LegacySizing(from: decoder) else { return nil }
        if !hasBox { sizing.linesFillBox = nil }
        return sizing == LegacySizing() ? nil : sizing
    }

    /// Sizes and all, `factor` as large.
    func scaled(_ factor: Double) -> LegacySizing {
        LegacySizing(linesFillBox: linesFillBox, minimumScale: minimumScale, maximumSize: maximumSize.map { $0 * factor }, minimumSize: minimumSize.map { $0 * factor })
    }
}

nonisolated extension TextStyle {
    /// What an earlier version of this same layout stored, said as today: the largest size set is the size.
    mutating func modernize() {
        guard let legacy else { return }
        if overflow != .truncate { size = legacy.maximumSize ?? (box == nil ? size : nil) }
        if box != nil { maxLines = legacy.linesFillBox == false ? maxLines ?? 1 : nil }
        self.legacy = nil
    }
}

/// A text styled or placed in version 5, in today's terms.
///
/// Version 5 filled a box with lines: the largest type whose lines fitted it, set from its top — so the
/// letters stood a quarter of their size under the box's top, over room for what hangs under a line that
/// had nothing there. Today a box is filled with letters, from the capitals' top. The same box would so set
/// them larger, and higher; taken over, it is as much lower and tighter as makes them the same.
nonisolated struct LegacyBox: Equatable {
    var style: TextStyle
    var frame: CGRect

    /// `style`'s text, set as `text` says where the style does not, in `room`: its box, or, without one, the
    /// line (or lines) it was laid out as.
    init(_ style: TextStyle, _ text: LegacyText, in room: CGRect) {
        let hasBox = style.box != nil, fills = hasBox && style.overflow != .truncate
        let own = style.size.map { CGFloat($0) } ?? text.size
        let measure = Measure(style, size: own, weight: text.weight)
        let old = style.legacy ?? LegacySizing(), fillsLines = hasBox && old.linesFillBox != false
        let limit = hasBox ? fillsLines ? Self.mostLines : style.maxLines ?? 1 : max(style.maxLines ?? 1, text.lines)
        // How large the letters came out: in a box of their own as large as it held what they read, and at their
        // smallest squeezed into it once more. `points`: the largest they may be.
        var points = own, sizes = [own], least = min(CGFloat(old.minimumSize ?? Double(own * text.least)), own)
        if fills {
            let most = min(CGFloat(old.maximumSize ?? Self.highest), measure.largest(height: room.height)), scale = old.minimumScale ?? 0.5
            least = min(CGFloat(old.minimumSize ?? max(Double(own) * scale, Self.lowest)), most)
            sizes = text.readings.map { measure.largest($0, in: room.size, from: most, to: least, lines: limit) }
            points = text.readings.count > 1 ? most : sizes[0]
        }
        let held = max(hasBox ? min(limit, measure.lines(points, height: room.height)) : limit, 1)
        // The letters alone: a line's less the room its font leaves over the capitals and under the g's.
        let spare = measure.pitch - measure.cap - Self.drop, needed = (measure.cap + Self.drop + CGFloat(held - 1) * measure.pitch) * points
        // From the line's top to the capitals': more the larger they are, so between where the shortest and the
        // longest it read stood.
        func over(_ points: CGFloat) -> CGFloat { LegacyType.baseline(points) - measure.cap * points }
        let lower = (over(sizes.max() ?? points) + over(sizes.min() ?? points)) / 2
        var frame = room
        frame.origin.y += lower
        // Today a figure is as large at every reading, for the widest of them: as large as it was at its usual one.
        if fills, style.background == nil, let widest = text.widest {
            let more = max(measure.width(widest, points) - room.width, 0)
            frame.size.width += more
            switch style.alignment ?? text.alignment {
            case .leading, .justified: break
            case .center: frame.origin.x -= more / 2
            case .trailing: frame.origin.x -= more
            }
        }
        if hasBox {
            // Two lines where two fitted, at the size they fitted at.
            let pair = (room.height + 0.5) / 2 / measure.pitch
            frame.size.height = max(room.height + 0.25 - spare * (limit > 1 && pair < points ? pair : points), needed)
        } else {
            frame.size.height = needed
        }
        var vertical = TextStyle.VerticalAlignment.top
        if style.background != nil {
            // Its background is drawn round the box: that stays, the letters in its middle where they filled it, else
            // each of the two half the way to the other.
            frame = room
            if room.height < (CGFloat(held) + 0.5) * measure.pitch * points {
                vertical = .center
            } else {
                frame.origin.y += lower / 2
                frame.size.height -= lower / 2
            }
        }
        var style = style
        style.box = TextStyle.BoxSize(width: Double(frame.width), height: Double(frame.height))
        style.verticalAlignment = vertical
        style.alignment = style.alignment ?? text.alignment
        style.maxLines = fillsLines ? nil : limit
        style.size = Double(style.overflow != .truncate ? points : own)
        style.legacy = nil
        self.style = style
        self.frame = frame
    }

    /// The largest and the smallest a style offered.
    private static let highest = 48.0, lowest = 8.0
    /// The most lines a box was filled with.
    private static let mostLines = 20
    /// What hangs under a baseline, as a share of the size.
    private static let drop: CGFloat = 0.21

    /// A style's font: shares of its size, and the sizes its lines fitted at.
    private struct Measure {
        private let font: NSFont
        let cap: CGFloat
        let pitch: CGFloat

        init(_ style: TextStyle, size: CGFloat, weight: NSFont.Weight) {
            let base = NSFont.systemFont(ofSize: size, weight: style.isBold ? .bold : weight)
            let design: NSFontDescriptor.SystemDesign = switch style.design {
            case .standard: .default
            case .rounded: .rounded
            case .serif: .serif
            case .monospaced: .monospaced
            }
            font = base.fontDescriptor.withDesign(design).flatMap { NSFont(descriptor: $0, size: size) } ?? base
            cap = font.capHeight / size
            pitch = (font.ascender - font.descender + font.leading) / size
        }

        /// One of its lines, as it was measured: to whole points, at some sizes a point more.
        private func line(_ points: CGFloat) -> CGFloat {
            let font = NSFont(descriptor: font.fontDescriptor, size: points) ?? font
            return ("Ag" as NSString).size(withAttributes: [.font: font]).height
        }

        func width(_ text: String, _ points: CGFloat) -> CGFloat {
            ((text as NSString).size(withAttributes: [.font: NSFont(descriptor: font.fontDescriptor, size: points) ?? font]).width + 1).rounded(.up)
        }

        func lines(_ points: CGFloat, height: CGFloat) -> Int { Int((height + 0.5) / max(line(points), 1)) }

        /// The largest size, in halves, a line of which `height` held.
        func largest(height: CGFloat) -> CGFloat {
            var points = ((height + 1) / pitch * 2).rounded(.up) / 2
            while points > 4, line(points) > height + 0.5 { points -= 0.5 }
            return max(points, 4)
        }

        /// The largest size from `most` down, in halves, at which `text` took no more lines than it might.
        func largest(_ text: String, in size: CGSize, from most: CGFloat, to least: CGFloat, lines limit: Int) -> CGFloat {
            var points = most
            while points > least {
                let font = NSFont(descriptor: font.fontDescriptor, size: points) ?? font
                let height = (text as NSString).boundingRect(with: CGSize(width: size.width, height: .greatestFiniteMagnitude),
                                                             options: .usesLineFragmentOrigin, attributes: [.font: font]).height
                let held = min(limit, lines(points, height: size.height))
                if held >= 1, Int((height / line(points)).rounded()) <= held { break }
                points = max(points - 0.5, least)
            }
            return points
        }
    }
}
