import AppKit
import CoreText

/// A text set in a room: the size of its letters, its lines and where each stands. What the widget
/// draws, what Customize's editor outlines and what its inspector says are this one answer.
nonisolated struct FittedText: Equatable {
    nonisolated struct Line: Equatable {
        var text: String
        /// From the room's leading edge to the line's.
        var x: CGFloat
        var width: CGFloat
        /// From the room's top to the line's baseline.
        var baseline: CGFloat
        /// Cut: it ends in "…" at the room's edge.
        var isCut = false
        /// Its words are spread to the room's width.
        var isSpread = false
    }

    /// The letters' size, in points.
    var points: CGFloat
    var lines: [Line]
    /// From one baseline to the next.
    var pitch: CGFloat
    /// Where the letters are, in the room: from the first line's capitals to the last baseline (to
    /// what hangs under it in a box of its own), as wide as the widest line.
    var letters: CGRect
    /// How many lines the text may take in this room at this size.
    var capacity: Int

    var isCut: Bool { lines.last?.isCut == true }
}

/// Sets a widget's texts: how large their letters are, on how many lines, and where they are cut.
///
/// **One size.** A text has its widget's size, or the one set in Customize. In a box of its own without a
/// set size it is as large as fills the box, up to what still belongs to its widget (`TextSlot.most(in:)`): two
/// letters in a large box are a large title, not a poster. On a number of lines that was set, its letters are
/// as large as that many lines of them fill the box, whatever it reads.
///
/// **Shrink: a long text is whole.** It goes on as many lines as its room holds (or were set), and its letters
/// get exactly as much smaller as it takes — a hair smaller on one line rather than on two for a letter too
/// many, on another line where that makes it clearly larger. It is cut only where it could not be read any more:
/// under `lowest`, on many lines a little larger (`lowestInLines`). **Cut**: every text at the one size, a longer
/// one ends in "…" (a list's lines, by themselves). No figure is ever cut and no word broken — but in a box of its
/// layout's one too long to be read on a line (a file's name).
///
/// **Its lines are even.** Words are shared out over the lines a text takes; none is left alone on the last.
///
/// The room is filled with letters, not with lines: the first line's capitals touch its top, and there is
/// room under the last for what hangs there — in every text, so a title without a g is no larger than one
/// with. Measured with CoreText in the font it is drawn in, line by line; `WidgetText` draws exactly these
/// lines at these places, so a text is never set one way and drawn another.
@MainActor enum TextFit {
    /// The steps a fitted size moves in, in points.
    static let step: CGFloat = 0.25
    /// Half a pixel past its room is still in it.
    static let slack: CGFloat = 0.25
    /// Another line is worth it where the letters are this much larger on it, in a text sized and broken by itself.
    static let gain: CGFloat = 1.12
    /// No text gets smaller than this by itself, on one line or two.
    static let lowest: CGFloat = 7
    /// Nor on more lines than two: a small paragraph is harder to read than a small line.
    static let lowestInLines: CGFloat = 8.5
    /// A figure does, rather than be cut: that says something else.
    static let lowestFigure: CGFloat = 5
    /// The smallest a size is set to in Customize.
    nonisolated static let leastSet: CGFloat = 6

    private struct Key: Hashable {
        var text: String
        var width: CGFloat
        var height: CGFloat
        var style: TextStyle
        var slot: TextSlot
        var isBox: Bool
    }

    private static var cache: [Key: FittedText] = [:]

    /// `text` in a room of `size`. `isBox`: the room is a box Customize gave it, which the letters fill
    /// and stay whole in; otherwise it is the widget's own (`TextSlot`), measured from the capitals to
    /// the baseline.
    static func fit(_ text: String, in size: CGSize, style: TextStyle, slot: TextSlot, isBox: Bool) -> FittedText {
        // What changes only the drawing changes no size.
        var measured = style
        measured.color = .automatic
        measured.background = nil
        measured.isUnderlined = false
        measured.isStruckThrough = false
        measured.box = nil
        // Figures all as wide take the same room whichever they are: a running clock, a new text every second,
        // is measured once.
        let alike = slot.hasEvenDigits ? String(text.map { $0.isASCII && $0.isNumber ? "0" : $0 }) : text
        var key = Key(text: alike, width: size.width, height: size.height, style: measured, slot: slot, isBox: isBox)
        if var known = cache[key] {
            if known.lines.count == 1 {
                known.lines[0].text = oneLine(text)
                return known
            }
            if alike == text { return known }
        }
        if alike != text {
            // On more lines each has a part of it: kept as itself.
            key.text = text
            if let known = cache[key] { return known }
        }
        let fitted = make(text, in: size, style: measured, slot: slot, isBox: isBox)
        if fitted.lines.count == 1 { key.text = alike }
        // A board's texts and the steps of a drag.
        if cache.count > 400 { cache.removeAll(keepingCapacity: true) }
        cache[key] = fitted
        return fitted
    }

    /// A line's letters as they are drawn: no spaces round them, a break in it a space.
    private static func oneLine(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "\n", with: " ")
    }

    /// The type a text is set in at one size: its font, and its unit's where it ends in one (`TextSlot.unit`).
    private struct Face {
        var font: NSFont
        /// Whose units are set in `unitFont`; nil: it has none.
        var slot: TextSlot?
        var unitFont: NSFont?
    }

    private static func face(_ style: TextStyle, slot: TextSlot, points: CGFloat) -> Face {
        let hasUnits = slot.unit != nil || slot.hasSmallUnits
        return Face(font: font(style, slot: slot, points: points), slot: hasUnits ? slot : nil,
                    unitFont: hasUnits ? unitFont(style, slot: slot, points: points) : nil)
    }

    /// The font of a unit after a figure `points` large.
    static func unitFont(_ style: TextStyle, slot: TextSlot, points: CGFloat) -> NSFont {
        var slot = slot
        slot.weight = .medium
        return font(style, slot: slot, points: points * TextSlot.unitShare)
    }

    /// The font a text is set in, at `points`.
    static func font(_ style: TextStyle, slot: TextSlot, points: CGFloat) -> NSFont {
        TextFonts.font(points: points, weight: style.isBold ? .bold : slot.weight, design: style.design == .standard ? slot.design : style.design,
                       isItalic: style.isItalic, hasEvenDigits: slot.hasEvenDigits)
    }

    // MARK: Sizing

    /// A text's room, and how it may be set in it.
    private struct Setting {
        var style: TextStyle
        var slot: TextSlot
        var size: CGSize
        var isBox: Bool
        var extent: Extent
        /// At most this many lines.
        var most: Int

        func face(_ points: CGFloat) -> Face { TextFit.face(style, slot: slot, points: points) }
        /// From one line to the next.
        func pitch(_ points: CGFloat) -> CGFloat { points * LayoutKit.linePitch }
        /// The lines its height holds; 0: not one.
        func capacity(_ points: CGFloat) -> Int {
            let one = (isBox ? extent.height : extent.cap) * points
            guard one <= size.height + slack else { return 0 }
            return Int(((size.height + slack - one) / max(pitch(points), 1)).rounded(.down)) + 1
        }
        /// The size at which so many lines are as tall as the room.
        func tallest(lines: Int = 1) -> CGFloat {
            max((size.height + slack) / max((isBox ? extent.height : extent.cap) + CGFloat(lines - 1) * LayoutKit.linePitch, 0.1), 1)
        }
    }

    private static func make(_ text: String, in size: CGSize, style: TextStyle, slot: TextSlot, isBox: Bool) -> FittedText {
        // With what its widest reading has over and under it: its line stays where it is as the text changes.
        var extent = extent(of: text, style: style, slot: slot, isBox: isBox)
        if isBox, let widest = slot.widest, widest != text { extent.formUnion(Self.extent(of: widest, style: style, slot: slot)) }
        // The lines set, or as many as its box holds; a figure, and a text in its widget's own room, the widget's.
        var setting = Setting(style: style, slot: slot, size: size, isBox: isBox, extent: extent,
                              most: slot.mostLines(style, isBox: isBox, height: size.height))
        // A long title is rather on another line than cut (`TextSlot.box`).
        if slot.box != nil, style.maxLines != nil, slot.overflow(style, isBox: true) == .shrink,
           lineCount(text, ends: ends(in: text, setting), min(lowest, setting.tallest()), setting) == nil {
            setting.style.maxLines = nil
            setting.most = .max
        }
        let own = min(style.size.map { CGFloat($0) } ?? slot.size, setting.tallest())
        // On lines that were set, as large as so many fill the box: a short text is no larger than a long one.
        let most = min(slot.most(in: size.height), max(setting.tallest(lines: slot.hasEvenDigits || slot.box != nil ? 1 : style.maxLines ?? 1), own))
        let top = isBox && style.size == nil ? most : own
        // Every text at the one size, a longer one cut; a figure, which cut says something else, smaller where it would be.
        guard slot.overflow(style, isBox: isBox) == .shrink || slot.hasEvenDigits && width(of: text, setting.face(top)) > size.width + slack else {
            return lines(text, points: top, setting)
        }
        // No larger than its widest reading is set: where it fits at that size, that one look is all.
        let widest = slot.widest.flatMap { $0 == text ? nil : points($0, own: own, to: top, setting) }
        let points = points(text, own: own, to: widest ?? top, setting)
        // Got down to a size a paragraph is not read at, it has no more lines than are.
        if !slot.hasEvenDigits, slot.box == nil, style.maxLines == nil, setting.most > 2, points < min(own, lowestInLines),
           points < leastInLines(text, ends: ends(in: text, setting), setting) - 0.01 { setting.most = 2 }
        return lines(text, points: points, setting)
    }

    /// How large `text` is set, no larger than `top`, where its own size is `own`: as large as it is whole at.
    private static func points(_ text: String, own: CGFloat, to top: CGFloat, _ setting: Setting) -> CGFloat {
        let slot = setting.slot, ends = ends(in: text, setting)
        guard !slot.hasEvenDigits else {
            let floor = min(slot.least, lowestFigure, top)
            return largest(from: floor, to: top) { lineCount(text, ends: ends, $0, setting) != nil } ?? floor
        }
        // On as many lines as there may be; smaller than a paragraph is read at, on two — or on those that were set.
        let lowest = min(lowest, slot.least), isParagraph = setting.most > 2 && setting.style.maxLines == nil
        let least = isParagraph ? leastInLines(text, ends: ends, setting) : lowest
        // (Rather small on several lines than cut, where the layout gave it a box.)
        let small = (slot.box == nil ? 2 : setting.most, lowest)
        for (lines, lowest) in isParagraph ? [(setting.most, least), small] : [(setting.most, lowest)] {
            var setting = setting
            setting.most = lines
            let floor = min(lowest, top)
            guard let points = largest(from: floor, to: top, where: { lineCount(text, ends: ends, $0, setting) != nil }) else { continue }
            // On fewer lines, where that is nearly as large; at the size or on lines that were set, as large as it gets.
            guard setting.style.size == nil || points < own, setting.style.maxLines == nil, !slot.isExact || setting.isBox && (slot.box == nil || setting.most > slot.lines),
                  let count = lineCount(text, ends: ends, points, setting), count > 1 else { return points }
            let calm = max((points / gain / step).rounded(.up) * step, floor)
            guard let fewer = lineCount(text, ends: ends, calm, setting), fewer < count else { return points }
            return largest(from: calm, to: points) { lineCount(text, ends: ends, $0, setting).map { $0 <= fewer } == true } ?? points
        }
        // Not to be read whole, it is cut: in the widget's own room at a size that reads well (`TextSlot.least`), in a
        // box at the one it got down to — narrowed further, its letters do not leap up again.
        let floor = min(isParagraph && setting.capacity(least) > 2 ? least : lowest, top)
        let cut = setting.isBox ? floor : max(min(slot.least(at: own), top), floor)
        guard setting.most > 1 else { return cut }
        // Not at its first word too wide for a line, where that fits a little smaller.
        let word = widestWord(in: text, ends: ends, setting.face(cut))
        return largest(from: floor, to: cut) { width(of: word, setting.face($0)) <= setting.size.width + slack } ?? cut
    }

    /// The least size `text` is set at by itself on three lines or more: smaller only for a word that does not fit a line there.
    private static func leastInLines(_ text: String, ends: Set<Int>, _ setting: Setting) -> CGFloat {
        let word = widestWord(in: text, ends: ends, setting.face(lowestInLines)), lowest = min(lowest, setting.slot.least)
        return largest(from: lowest, to: max(lowestInLines, lowest)) { width(of: word, setting.face($0)) <= setting.size.width + slack } ?? lowest
    }

    /// The largest size from `floor` to `top`, in `step`s, that `fits`; nil where none does.
    private static func largest(from floor: CGFloat, to top: CGFloat, where fits: (CGFloat) -> Bool) -> CGFloat? {
        if fits(top) { return top }
        guard top > floor, fits(floor) else { return nil }
        var low = 0, high = Int(((top - floor) / step).rounded(.up))
        while high - low > 1 {
            let middle = (low + high) / 2
            if fits(floor + CGFloat(middle) * step) { low = middle } else { high = middle }
        }
        return floor + CGFloat(low) * step
    }

    /// On how many lines `text` fits its room at `points`, whole and its words unbroken; nil where it does not.
    private static func lineCount(_ text: String, ends: Set<Int>, _ points: CGFloat, _ setting: Setting) -> Int? {
        let face = setting.face(points), held = setting.capacity(points), room = setting.size.width
        guard held >= 1 else { return nil }
        // On one line first: most texts are.
        if width(of: text, face) <= room + slack { return 1 }
        let allowed = min(setting.most, held)
        guard allowed > 1 else { return nil }
        let ranges = breaks(text, ends: ends, face, width: room, limit: allowed + 1)
        // (A line of one letter can be too wide still.)
        return isWhole(ranges, of: text, ends: ends, within: allowed) && ranges.allSatisfy { width(of: trimmed(text, $0), face) <= room + slack } ? ranges.count : nil
    }

    private static func isWhole(_ lines: [NSRange], of text: String, ends: Set<Int>, within allowed: Int) -> Bool {
        lines.count <= allowed && lines.allSatisfy { ends.contains(NSMaxRange($0)) }
    }

    /// The longest of the words `text` breaks between, as wide as each is at `face`.
    private static func widestWord(in text: String, ends: Set<Int>, _ face: Face) -> String {
        var start = 0, words: [String] = []
        for end in ends.sorted() {
            words.append(trimmed(text, NSRange(location: start, length: end - start)))
            start = end
        }
        return words.max { width(of: $0, face) < width(of: $1, face) } ?? text
    }

    /// The text broken into its lines at `points`, each at its place in the room.
    private static func lines(_ text: String, points: CGFloat, _ setting: Setting) -> FittedText {
        let (style, slot, size, isBox, extent) = (setting.style, setting.slot, setting.size, setting.isBox, setting.extent)
        let face = setting.face(points), pitch = setting.pitch(points)
        let held = max(setting.capacity(points), 1)
        var allowed = min(max(setting.most, 1), held)
        // On one line where it fits there, as most texts do; else broken into its lines.
        let isOne = !text.contains(where: \.isNewline) && width(of: text, face) <= size.width + slack
        let ends = isOne ? [] : ends(in: text, setting)
        var ranges = isOne ? [NSRange(location: 0, length: (text as NSString).length)] : breaks(text, ends: ends, face, width: size.width, limit: allowed + 1)
        if !isOne, allowed > 1 {
            // A word wider than its room: cut there, never broken.
            if let broken = ranges.firstIndex(where: { !ends.contains(NSMaxRange($0)) }) { allowed = min(allowed, broken + 1) }
            ranges = evened(ranges, of: text, ends: ends, face, allowed: allowed, setting)
        }
        var pieces: [FittedText.Line] = []
        for (index, range) in ranges.prefix(allowed).enumerated() {
            // The last line it may take has all that is left: `Text` cuts it with "…" where that is too much.
            let hasRest = index == allowed - 1 && ranges.count > allowed
            let piece = trimmed(text, hasRest ? NSRange(location: range.location, length: (text as NSString).length - range.location) : range)
            let own = width(of: piece, face)
            let isCut = own > size.width + slack && (hasRest || piece.count == 1)
            pieces.append(FittedText.Line(text: piece.replacingOccurrences(of: "\n", with: " "), x: 0, width: isCut ? size.width : min(own, size.width),
                                          baseline: 0, isCut: isCut))
        }
        if pieces.isEmpty { pieces = [FittedText.Line(text: "", x: 0, width: 0, baseline: 0)] }
        let alignment = style.alignment ?? slot.alignment
        for index in pieces.indices {
            let spare = max(size.width - pieces[index].width, 0)
            switch alignment {
            case .leading: break
            case .center: pieces[index].x = min(spare / 2 + lean(of: pieces[index].text, face), spare)
            case .trailing: pieces[index].x = spare
            case .justified:
                pieces[index].isSpread = index < pieces.count - 1 && pieces[index].text.contains(" ")
                if pieces[index].isSpread { pieces[index].width = size.width }
            }
        }
        // Up and down: by its capitals and its baseline, what is seen as its middle; in a box, with room for what
        // hangs under the last line, whether this text has it or not: another one is on the same line.
        let rise = extent.top * points, ink = extent.bottom * points, drop = isBox ? max(extent.hangs, extent.bottom) * points : 0
        let span = CGFloat(pieces.count - 1) * pitch
        let cap = face.font.capHeight
        var first: CGFloat
        switch style.verticalAlignment ?? slot.vertical {
        case .top: first = isBox ? rise : cap
        case .center: first = (size.height - span - cap) / 2 + cap
        case .bottom: first = size.height - span - drop
        }
        if isBox {
            // Whole in its box where it fits it.
            let low = rise, high = size.height - span - drop, last = size.height - span - ink
            first = low <= high ? min(max(first, low), high) : low <= last ? low : (low + last) / 2
        }
        for index in pieces.indices { pieces[index].baseline = first + CGFloat(index) * pitch }
        let left = pieces.map(\.x).min() ?? 0
        let right = pieces.map { $0.x + $0.width }.max() ?? 0
        let top = first - (isBox ? rise : cap)
        let bottom = first + span + (isBox ? ink : 0)
        return FittedText(points: points, lines: pieces, pitch: pitch,
                          letters: CGRect(x: left, y: top, width: max(right - left, 1), height: max(bottom - top, 1)), capacity: held)
    }

    /// The same number of lines, as even as they get: broken at the least width that takes no more. (Not where words
    /// are spread to the edge, a text is cut, or its lines are written.)
    private static func evened(_ ranges: [NSRange], of text: String, ends: Set<Int>, _ face: Face, allowed: Int, _ setting: Setting) -> [NSRange] {
        guard ranges.count > 1, (setting.style.alignment ?? setting.slot.alignment) != .justified, !text.contains(where: \.isNewline),
              isWhole(ranges, of: text, ends: ends, within: allowed) else { return ranges }
        // Words written without spaces (Japanese) are not taken apart for it, where they were whole.
        func apart(_ lines: [NSRange]) -> Int {
            lines.dropLast().count { (text as NSString).substring(with: $0).last?.isLetter == true }
        }
        if ranges.count == 2, setting.slot.sharesRoom, let parted = parted(text, ends: ends, face, width: setting.size.width) { return parted }
        var best = ranges, low = setting.size.width / CGFloat(ranges.count) / 2, high = setting.size.width
        let most = apart(ranges)
        while high - low > max(high * 0.02, 0.5) {
            let middle = (low + high) / 2
            let tried = breaks(text, ends: ends, face, width: middle, limit: ranges.count + 1)
            if isWhole(tried, of: text, ends: ends, within: ranges.count), apart(tried) <= most { (best, high) = (tried, middle) } else { low = middle }
        }
        return best
    }

    /// Two lines of a text that is of two parts itself ("… ABC VI | PÉLDATÁR Podcast"), one on each: as long as neither is
    /// less than half the other.
    private static func parted(_ text: String, ends: Set<Int>, _ face: Face, width: CGFloat) -> [NSRange]? {
        let source = text as NSString, signs = CharacterSet(charactersIn: "|–—-:/")
        func isSign(_ at: Int) -> Bool { at >= 0 && UnicodeScalar(source.character(at: at)).map(signs.contains) == true }
        // (A line's end is after its space; a hyphen inside a word is no such sign.)
        let ways = ends.filter { $0 > 1 && $0 < source.length && source.character(at: $0 - 1) == 32 && isSign($0 - 2) }.compactMap { end -> (longer: CGFloat, lines: [NSRange])? in
            let lines = [NSRange(location: 0, length: end), NSRange(location: end, length: source.length - end)]
            let long = lines.map { self.width(of: trimmed(text, $0), face) }, longer = max(long[0], long[1])
            return longer <= width + slack && min(long[0], long[1]) >= longer / 2 ? (longer, lines) : nil
        }
        return ways.min { $0.longer < $1.longer }?.lines
    }

    // MARK: Measuring

    /// How far a text's letters reach from its baseline, as shares of its size.
    private struct Extent {
        /// A capital's height.
        var cap: CGFloat
        /// Up: a capital's height, or more where one has an accent.
        var top: CGFloat
        /// Down: what hangs under the baseline (g, p, a comma); 0 for figures and capitals.
        var bottom: CGFloat
        /// What may hang there, in another text: 0 for figures, which never do.
        var hangs: CGFloat
        /// What a line takes of a box's height: its own letters, or a capital and what may hang under it.
        var height: CGFloat { max(top + bottom, cap + hangs) }

        mutating func formUnion(_ other: Extent) {
            (top, bottom) = (max(top, other.top), max(bottom, other.bottom))
        }
    }

    /// How far a g hangs under its line, as a share of the size (SF: a fifth).
    static let hang: CGFloat = 0.21

    /// Outside a box a text is measured from its capitals to its baseline, whatever it reads: its letters are
    /// not looked at.
    private static func extent(of text: String, style: TextStyle, slot: TextSlot, isBox: Bool = true) -> Extent {
        let reference: CGFloat = 100
        let face = face(style, slot: slot, points: reference)
        let cap = face.font.capHeight / reference
        guard isBox else { return Extent(cap: cap, top: cap, bottom: 0, hangs: 0) }
        let hangs = !slot.hasEvenDigits ? hang : slot.box == nil ? 0 : TextSlot.figureHang
        let ink = CTLineGetBoundsWithOptions(line(text, face), .useGlyphPathBounds)
        guard !ink.isNull, ink.height > 0 else { return Extent(cap: cap, top: cap, bottom: 0, hangs: hangs) }
        // The rounds of an O or a 0 reach a hair past the capitals and the baseline: not counted.
        let top = ink.maxY / reference, bottom = -ink.minY / reference, hair: CGFloat = 0.02
        return Extent(cap: cap, top: top > cap + hair ? top : cap, bottom: bottom > hair ? bottom : 0, hangs: hangs)
    }

    /// How far its letters reach over the capitals, and what is kept free under the baseline, at `points`.
    static func reach(of text: String, style: TextStyle, slot: TextSlot, points: CGFloat) -> (up: CGFloat, down: CGFloat) {
        let extent = extent(of: text, style: style, slot: slot)
        return ((extent.top - extent.cap) * points, max(extent.bottom, extent.hangs) * points)
    }

    /// The largest size at which `text` is whole in a room of `size`, on the lines it may take.
    static func most(_ text: String, in size: CGSize, style: TextStyle, slot: TextSlot, isBox: Bool) -> CGFloat {
        let setting = Setting(style: style, slot: slot, size: size, isBox: isBox, extent: extent(of: text, style: style, slot: slot, isBox: isBox),
                              most: slot.mostLines(style, isBox: isBox, height: size.height))
        let ends = ends(in: text, setting)
        return largest(from: 1, to: setting.tallest()) { lineCount(text, ends: ends, $0, setting) != nil } ?? 1
    }

    private struct Wide: Hashable {
        var text: String
        var width: CGFloat
        var lines: Int
        var style: TextStyle
        var slot: TextSlot
    }

    private static var wholes: [Wide: [CGFloat]] = [:]

    /// How large `text` is whole on one line `width` wide, on two … on `lines` of them, or as many as it has words, no
    /// larger than its `slot` has it; 0 where it could not be read so (`WidgetRoom.whole`).
    static func whole(_ text: String, width: CGFloat, lines: Int, style: TextStyle, slot: TextSlot) -> [CGFloat] {
        let key = Wide(text: text, width: width, lines: lines, style: style, slot: slot)
        if let known = wholes[key] { return known }
        let size = CGSize(width: width, height: 100_000), extent = extent(of: text, style: style, slot: slot, isBox: false)
        let ends = ends(in: text, Setting(style: style, slot: slot, size: size, isBox: false, extent: extent, most: .max))
        let sizes = (1...max(min(lines, ends.count), 1)).map { count in
            let setting = Setting(style: style, slot: slot, size: size, isBox: false, extent: extent, most: count)
            let least = slot.box != nil ? slot.least : count > 2 ? leastInLines(text, ends: ends, setting) : lowest
            return largest(from: least, to: slot.size) { lineCount(text, ends: ends, $0, setting) != nil } ?? 0
        }
        if wholes.count > 60 { wholes.removeAll(keepingCapacity: true) }
        wholes[key] = sizes
        return sizes
    }

    /// A box for `text` at `points`: `box`, or as much more as it takes to hold it whole, no larger
    /// than `most`. As wide as it was where the text goes on more lines by itself and is on several already.
    static func box(for text: String, at points: CGFloat, style: TextStyle, slot: TextSlot, from box: CGSize, most: CGSize) -> CGSize {
        let ends = wordEnds(in: text), endless: CGFloat = 100_000
        let extent = extent(of: text, style: style, slot: slot)
        func setting(_ size: CGSize) -> Setting { Setting(style: style, slot: slot, size: size, isBox: true, extent: extent, most: .max) }
        func lines(_ width: CGFloat) -> Int? { lineCount(text, ends: ends, points, setting(CGSize(width: width, height: endless))) }
        // The lines set, or as many as there was room for; no more than are as tall as the widget at that size.
        let own = max(setting(box).capacity(points), 1), limit = min(style.maxLines ?? own, max(setting(most).capacity(points), 1))
        var width = box.width
        if lines(width).map({ $0 <= limit }) != true, most.width > width {
            var low = width, high = most.width
            while high - low > 0.5, lines(most.width).map({ $0 <= limit }) == true {
                let middle = (low + high) / 2
                if lines(middle).map({ $0 <= limit }) == true { high = middle } else { low = middle }
            }
            width = min(high.rounded(.up), most.width)
        }
        // Lines set have their room though this text takes fewer.
        let taken = style.maxLines ?? lines(width) ?? own
        let height = extent.height * points + CGFloat(max(taken, 1) - 1) * points * LayoutKit.linePitch
        return CGSize(width: max(box.width, width), height: max(box.height, min(height.rounded(.up), most.height)))
    }

    /// The size at which so many lines of its letters are `height` tall: as large as they come to be there.
    static func tallest(_ text: String, lines: Int = 1, style: TextStyle, slot: TextSlot, height: CGFloat, isBox: Bool) -> CGFloat {
        let extent = extent(of: text, style: style, slot: slot)
        return (height + slack) / max((isBox ? extent.height : extent.cap) + CGFloat(lines - 1) * LayoutKit.linePitch, 0.1)
    }

    /// How tall a box is for so many lines of its letters at `points`, to the whole point.
    static func height(of text: String, lines: Int, at points: CGFloat, style: TextStyle, slot: TextSlot) -> CGFloat {
        ((extent(of: text, style: style, slot: slot).height + CGFloat(lines - 1) * LayoutKit.linePitch) * points - slack).rounded(.up)
    }

    /// How tall so many lines of its letters are in a box, as a share of their size.
    static func share(of text: String, lines: Int, style: TextStyle, slot: TextSlot) -> CGFloat {
        extent(of: text, style: style, slot: slot).height + CGFloat(lines - 1) * LayoutKit.linePitch
    }

    private static func attributed(_ text: String, _ face: Face) -> NSAttributedString {
        let string = NSMutableAttributedString(string: text, attributes: [.font: face.font])
        if let slot = face.slot, let font = face.unitFont {
            for unit in slot.units(in: text) { string.addAttribute(.font, value: font, range: NSRange(unit, in: text)) }
        }
        return string
    }

    private static func line(_ text: String, _ face: Face) -> CTLine {
        CTLineCreateWithAttributedString(attributed(text.replacingOccurrences(of: "\n", with: " "), face))
    }

    private struct Measured: Hashable {
        var text: String
        var font: NSFont
        var unit: String?
        var hasSmallUnits: Bool
        var unitFont: NSFont?
    }

    /// The lines measured: the names beside a widget's lines and under its graphs are asked for at every
    /// reading, a fitted line again as it is set.
    private static var widths: [Measured: CGFloat] = [:]

    private static func width(of text: String, _ face: Face) -> CGFloat {
        let key = Measured(text: text, font: face.font, unit: face.slot?.unit, hasSmallUnits: face.slot?.hasSmallUnits == true, unitFont: face.unitFont)
        if let width = widths[key] { return width }
        let width = CGFloat(CTLineGetTypographicBounds(line(text, face), nil, nil, nil))
        if widths.count > 500 { widths.removeAll(keepingCapacity: true) }
        widths[key] = width
        return width
    }

    static func width(of text: String, font: NSFont) -> CGFloat { width(of: text, Face(font: font)) }

    /// How far after its room's middle a text in the middle stands: its figures are what is seen in it, and the small
    /// unit after them weighs half — by a hair and no more: beside a large figure so much is seen as off the middle.
    private static func lean(of text: String, _ face: Face) -> CGFloat {
        guard let font = face.unitFont, let unit = face.slot?.units(in: text).last, unit.upperBound == text.endIndex else { return 0 }
        return min(width(of: String(text[unit]), font: font) / 4, 1.5)
    }

    static func lean(of text: String, style: TextStyle, slot: TextSlot, points: CGFloat) -> CGFloat {
        (style.alignment ?? slot.alignment) == .center ? lean(of: text, face(style, slot: slot, points: points)) : 0
    }

    /// Where a line of `text` may end: after its words, and between the signs of a text written without
    /// spaces (Japanese, Thai) or a word's hyphens.
    private static func wordEnds(in text: String) -> Set<Int> {
        let whole = CFRange(location: 0, length: (text as NSString).length)
        var ends: Set<Int> = [whole.length]
        guard let words = CFStringTokenizerCreate(nil, text as CFString, whole, kCFStringTokenizerUnitLineBreak, nil) else { return ends }
        while !CFStringTokenizerAdvanceToNextToken(words).isEmpty {
            let word = CFStringTokenizerGetCurrentTokenRange(words)
            ends.insert(word.location + word.length)
        }
        return ends
    }

    /// Where a line may end in `setting`: after its words, and in a box of its layout's inside one that could not be read on
    /// one line there — after its signs ("my_long_file_name.mp3"), or anywhere in a part still too long.
    private static func ends(in text: String, _ setting: Setting) -> Set<Int> {
        let words = wordEnds(in: text)
        guard setting.slot.sharesRoom, setting.slot.overflow(setting.style, isBox: true) == .shrink else { return words }
        let size = setting.slot.size, face = setting.face(min(lowestInLines, size)), source = text as NSString, signs = CharacterSet(charactersIn: "_.-/+&,")
        // (After a sign sooner than inside a word: where one line of it would be much smaller than the letters are.)
        let large = setting.face(max(min(lowestInLines, size), size * 0.6))
        func isTooLong(_ word: NSRange, _ face: Face) -> Bool { word.length > 1 && width(of: trimmed(text, word), face) > setting.size.width + slack }
        /// The parts of `word` between `ends` in it.
        func parts(_ word: NSRange, _ ends: [Int]) -> [NSRange] {
            let all = [word.location] + ends.filter { $0 > word.location && $0 < NSMaxRange(word) } + [NSMaxRange(word)]
            return zip(all, all.dropFirst()).map { NSRange(location: $0, length: $1 - $0) }
        }
        var result = words
        for word in parts(NSRange(location: 0, length: source.length), words.sorted()) where isTooLong(word, large) {
            let signed = parts(word, (word.location..<NSMaxRange(word)).filter { UnicodeScalar(source.character(at: $0)).map(signs.contains) == true }.map { $0 + 1 })
            for part in signed {
                result.insert(NSMaxRange(part))
                guard isTooLong(part, face) else { continue }
                var at = part.location
                while at < NSMaxRange(part) {
                    at = NSMaxRange(source.rangeOfComposedCharacterSequence(at: at))
                    result.insert(at)
                }
            }
        }
        return result
    }

    /// A line of `text`, without the spaces round it.
    private static func trimmed(_ text: String, _ line: NSRange) -> String {
        (text as NSString).substring(with: line).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Where `text` breaks into lines no wider than `width`, at most `limit` of them; between words (`ends`), or
    /// inside one only where it is wider than a line.
    private static func breaks(_ text: String, ends: Set<Int>, _ face: Face, width: CGFloat, limit: Int) -> [NSRange] {
        let source = attributed(text, face)
        let setter = CTTypesetterCreateWithAttributedString(source)
        var ranges: [NSRange] = [], start = 0
        while start < source.length, ranges.count < limit {
            let room = max(width + slack, 1)
            var range = NSRange(location: start, length: 0), least = room
            // By itself a line can be wider than in the text (a full stop at its end, there drawn closer to the
            // space after it): it ends earlier then.
            for _ in 0..<4 {
                range.length = min(max(CTTypesetterSuggestLineBreak(setter, start, Double(least)), 1), source.length - start)
                let over = self.width(of: trimmed(text, range), face) - room
                guard over > 0, range.length > 1 else { break }
                least = max(least - max(over, 0.1), 1)
            }
            // (CoreText breaks before the sign in "maintenant ?" and "Live / Acoustic", where no word ends: a word earlier.)
            var end = NSMaxRange(range)
            while end > start, !ends.contains(end) { end -= 1 }
            if end > start { range.length = end - start }
            ranges.append(range)
            start += range.length
        }
        return ranges
    }

    /// Where the letters from `range` of `text` (one line) start and end.
    static func span(of range: NSRange, in text: String, font: NSFont) -> ClosedRange<CGFloat> {
        let line = line(text, Face(font: font))
        let start = CTLineGetOffsetForStringIndex(line, range.location, nil)
        let end = CTLineGetOffsetForStringIndex(line, range.location + range.length, nil)
        return min(start, end)...max(start, end)
    }
}

/// The system's fonts as text styles ask for them, each made once: a label asks at every change of its
/// text, and a font from a descriptor is a fifth of a millisecond.
@MainActor enum TextFonts {
    private struct Key: Hashable {
        let points: CGFloat
        let weight: NSFont.Weight
        let design: TextStyle.Design
        let isItalic: Bool
        let hasEvenDigits: Bool
    }

    private static var known: [Key: NSFont] = [:]

    /// How far a face without an italic of its own is slanted for one (about the system's 12°).
    static let slant: CGFloat = 0.21

    static func font(points: CGFloat, weight: NSFont.Weight, design: TextStyle.Design = .standard, isItalic: Bool = false,
                     hasEvenDigits: Bool = false) -> NSFont {
        let key = Key(points: points, weight: weight, design: design, isItalic: isItalic, hasEvenDigits: hasEvenDigits)
        if let font = known[key] { return font }
        let font = make(key)
        // The sizes a fitted text tries on its way are many.
        if known.count > 600 { known.removeAll(keepingCapacity: true) }
        known[key] = font
        return font
    }

    private static func make(_ key: Key) -> NSFont {
        let points = key.points
        let base = key.hasEvenDigits ? NSFont.monospacedDigitSystemFont(ofSize: points, weight: key.weight) : NSFont.systemFont(ofSize: points, weight: key.weight)
        var descriptor = base.fontDescriptor
        let design: NSFontDescriptor.SystemDesign? = switch key.design {
        case .standard: nil
        case .rounded: .rounded
        case .serif: .serif
        case .monospaced: .monospaced
        }
        if let design, let designed = descriptor.withDesign(design) { descriptor = designed }
        guard key.isItalic else { return NSFont(descriptor: descriptor, size: points) ?? base }
        let italic = NSFont(descriptor: descriptor.withSymbolicTraits(descriptor.symbolicTraits.union(.italic)), size: points)
        if let italic, italic.fontDescriptor.symbolicTraits.contains(.italic) { return italic }
        // A face with no italic of its own (SF Rounded): slanted, as the system slants one. The matrix has
        // the size in it too — but not where the figures are even: there the size multiplies it.
        func slanted(_ size: CGFloat) -> NSFont? {
            NSFont(descriptor: descriptor.addingAttributes([.matrix: AffineTransform(m11: size, m12: 0, m21: size * slant, m22: size, tX: 0, tY: 0)]), size: points)
        }
        let font = slanted(points)
        return (font.map { abs($0.pointSize - points) < 0.01 } == true ? font : slanted(1)) ?? base
    }
}
