import SwiftUI

/// The clock face: the dial as large as the widget holds it, and where that leaves room beside it, the time in figures
/// over its caption — one over the other in a narrow room —, both in the middle of what the dial leaves. Taller than wide,
/// they are under the dial, the three one group; the caption also where the dial has to make room for it. One cell is the
/// dial itself.
nonisolated enum ClockFaceLayout {
    enum Arrangement: Int { case alone, under, beside, ends }

    /// Between the dial and what is beside it, on one row and taller.
    private static let rowGap: CGFloat = 5
    private static let tallGap: CGFloat = 10
    /// The least room a caption reads well in: on one row, and beside a taller dial, larger.
    private static let leastInRow: CGFloat = 34
    private static let leastBeside: CGFloat = 60
    /// The most letters of the user's own name that are read under the time in a short row.
    private static let longestInRow = 8
    /// The least the letters of a caption are: a longer one is divided, or fades out.
    static let leastCaption: CGFloat = 8.5
    /// The least that hours over minutes do.
    private static let leastStacked: CGFloat = 26
    /// On a row with this much beside the dial, the caption stands by it and the time at the other end.
    private static let leastForEnds: CGFloat = 120

    private static func isRow(_ room: WidgetRoom) -> Bool { room.height < 56 }

    /// How much further out than the inside the dial is in the round end of a widget one cell wide: nearly as far as the one
    /// that is its widget.
    private static func reach(_ room: WidgetRoom) -> CGFloat { room.width < 56 ? max(room.padding - WidgetPlacement.edgeInset, 0) : 0 }

    /// How wide the room beside the dial is.
    private static func beside(_ room: WidgetRoom) -> CGFloat {
        isRow(room) ? room.width - room.rowButton().maxX - rowGap - 1 : room.width - room.height - tallGap - room.textMargin
    }

    static func arrangement(_ widget: IslandWidget, _ room: WidgetRoom) -> Arrangement {
        let showsTime = widget.shows(.readout), showsCaption = widget.shows(.label), beside = beside(room)
        guard showsTime || showsCaption, !WidgetMetrics.isRound(widget) else { return .alone }
        if isRow(room) {
            guard beside >= leastInRow else { return .alone }
            return showsTime && showsCaption && beside >= leastForEnds ? .ends : .beside
        }
        if beside >= leastBeside || showsTime && beside >= leastStacked { return .beside }
        // The dial says the time: smaller for a caption that was asked for, never for its own figures.
        return showsCaption || room.height - room.width >= LayoutKit.gap + LayoutKit.band(16) ? .under : .alone
    }

    static func layout(_ widget: IslandWidget, _ room: WidgetRoom) -> WidgetLayout {
        let arrangement = arrangement(widget, room)
        let slots: [WidgetSlot] = switch arrangement {
        case .alone: [WidgetMetrics.isRound(widget) ? whole(widget, room) : dial(room.ring().insetBy(dx: -reach(room), dy: -reach(room)))]
        case .under: under(widget, room)
        case .beside where isRow(room): besideInRow(widget, room)
        case .beside: beside(widget, room)
        case .ends: ends(widget, room)
        }
        return WidgetLayout(arrangement: arrangement.rawValue, slots: slots)
    }

    // MARK: On one row

    /// The largest a time is there: as Date & Time has it, or — alone in a long row — a little larger.
    private static func rowTime(_ room: WidgetRoom, in width: CGFloat, share: CGFloat = 0.86) -> CGFloat {
        min(LayoutKit.points(room.height, share, 13...34), (width / DateTimeLayout.timeWidth * 2).rounded(.down) / 2)
    }

    private static func besideInRow(_ widget: IslandWidget, _ room: WidgetRoom) -> [WidgetSlot] {
        let button = room.rowButton(), x = button.maxX + rowGap, isWide = beside(room) >= leastBeside
        let rect = CGRect(x: x, y: 0, width: beside(room) - (isWide && widget.shows(.readout) ? room.textMargin - 1 : 0), height: room.height)
        // (In a short row the time gives way to a longer name of the user's own: the dial says it.)
        let hasRoom = isWide || !widget.shows(.label) || (widget.config.label?.count ?? 0) <= longestInRow
        switch (widget.shows(.readout) && hasRoom, widget.shows(.label)) {
        case (true, true):
            let size = rowTime(room, in: rect.width, share: 0.65), caption = LayoutKit.points(room.height, isWide ? 0.38 : 0.33, 9...13)
            let (time, name) = LayoutKit.pair(first: size, second: caption, in: rect, gap: 5)
            return [dial(button), .text(.readout, time, .value(size, alignment: .center, widest: "00:00")),
                    .text(.label, name, Self.caption(caption, for: widget, in: name.width, most: 1))]
        case (true, false):
            // In the middle of what the dial leaves of the widget.
            let size = rowTime(room, in: rect.width, share: beside(room) >= leastForEnds ? 0.95 : 0.86)
            return [dial(button), .text(.readout, rect, .value(size, alignment: .center, widest: "00:00"))]
        default:
            let name = TextSlot.name(LayoutKit.points(room.height, isWide ? 0.52 : 0.45, 11...18), alignment: .center, lines: 2)
            return [dial(button), .text(.label, rect, divided(name, for: widget, in: rect.width))]
        }
    }

    /// The dial and its caption at one end, the time at the other.
    private static func ends(_ widget: IslandWidget, _ room: WidgetRoom) -> [WidgetSlot] {
        let button = room.rowButton(), x = button.maxX + rowGap + 2, end = room.width - room.textMargin
        let size = rowTime(room, in: (end - x) * 0.6, share: 0.76), split = end - (size * DateTimeLayout.timeWidth).rounded(.up)
        let time = CGRect(x: split, y: 0, width: end - split, height: room.height), left = max(split - LayoutKit.gap - x, 1)
        return [dial(button),
                .text(.label, CGRect(x: x, y: 0, width: left, height: room.height),
                      divided(.caption(LayoutKit.points(room.height, 0.43, 11...15), lines: 2), for: widget, in: left)),
                .text(.readout, time, .value(size, alignment: .trailing, widest: "00:00"))]
    }

    // MARK: Taller

    private static func beside(_ widget: IslandWidget, _ room: WidgetRoom) -> [WidgetSlot] {
        let side = room.height, x = side + tallGap, width = beside(room), showsCaption = widget.shows(.label)
        let rect = CGRect(x: x, y: room.textMargin, width: width, height: room.height - 2 * room.textMargin)
        let face = dial(CGRect(x: 0, y: 0, width: side, height: side))
        guard widget.shows(.readout) else {
            return [face, .text(.label, rect, divided(.name(LayoutKit.points(room.height, 0.22, 15...22), alignment: .center, lines: 3), for: widget, in: width))]
        }
        let isStacked = width < leastBeside, caption = min(LayoutKit.points(room.height, 0.165, 10...14), isStacked ? width * 0.36 : .infinity)
        // (Beside a dial, which is round, small letters in the corner reach a little further out than the time.)
        let further: CGFloat = isStacked ? 3 : 0, name = showsCaption ? Self.caption(caption, for: widget, in: width + 2 * further) : nil
        let left = rect.height - (name.map { LayoutKit.band($0.size, lines: $0.lines) + LayoutKit.gap } ?? 0)
        let across = width / (isStacked ? DateTimeLayout.hourWidth : DateTimeLayout.timeWidth)
        let most = isStacked ? left / DateTimeLayout.twoLines : LayoutKit.points(room.height, 0.42, 20...56)
        var time = TextSlot.value((min(across, most) * 2).rounded(.down) / 2, alignment: .center, widest: "00:00")
        if isStacked { time.lines = 2 }
        return [face] + group(time, caption: name, in: rect, gap: LayoutKit.gap).map { slot in
            guard slot.id == .label else { return slot }
            var slot = slot
            slot.frame = slot.frame.insetBy(dx: -further, dy: 0)
            return slot
        }
    }

    /// The dial over what goes with it: together in the middle of the height; in one cell in its round end, what goes with
    /// it in the middle of what is left; or — a dial made smaller for its caption — at the top, the caption in the middle
    /// of what is left.
    private static func under(_ widget: IslandWidget, _ room: WidgetRoom) -> [WidgetSlot] {
        let isCell = room.width < 56, showsCaption = widget.shows(.label), reach = reach(room), width = room.width + 2 * reach
        let isAlone = !widget.shows(.readout) || room.height < 100
        let widest = showsCaption && room.height < 100 || room.width >= 100 ? room.height : room.width
        let size = isCell ? isAlone ? 12 : 10 : LayoutKit.captionSize(widest), gap = LayoutKit.gap
        // (What is empty at a cell's figures' sides may reach past the inside.)
        let margin = isCell ? -min(room.padding, 1.5) : room.textMargin, across = room.width - 2 * margin
        let caption = showsCaption ? Self.caption(size, for: widget, in: across, most: isCell ? 3 : 2) : nil
        // (Its last line a letter's margin from the end, whose corners are half circles.)
        let last = isCell ? room.textMargin + 1 : 0, name = caption.map { LayoutKit.band($0.size, lines: $0.lines) + gap } ?? 0
        let left = room.height + reach - last - width - gap - name
        // The time on one line, or in one cell on two; with no room for it, the caption alone.
        let lines = isCell ? 2 : 1, tallest = isCell ? DateTimeLayout.twoLines : LayoutKit.capHeight
        let points = min(left / tallest, across / (isCell ? DateTimeLayout.hourWidth : DateTimeLayout.timeWidth), 40)
        var time: TextSlot?
        if widget.shows(.readout), points >= 14 {
            time = .value((points * 2).rounded(.down) / 2, alignment: .center, widest: "00:00")
            time?.lines = lines
        }
        let texts = [time, caption].compactMap { $0 }.reduce(0) { $0 + gap + LayoutKit.band($1.size, lines: $1.lines) }
        let side = min(width, room.height + 2 * reach - texts - 1), isMade = side < width && !isCell
        let top = isCell ? -reach : isMade ? 0 : (room.height - side - texts) / 2
        let rect = CGRect(x: margin, y: top + side + (isMade || isCell ? 0 : gap), width: across,
                          height: isCell ? room.height + reach - top - side : isMade ? room.height - side + 1 : texts - gap)
        return [dial(CGRect(x: (room.width - side) / 2, y: top, width: side, height: side))]
            + (time.map { group($0, caption: caption, in: rect, gap: gap) } ?? caption.map { [.text(.label, rect, $0)] } ?? [])
    }

    /// The caption, in the middle: a city's name on one line, which has a shorter wording. The user's own has none.
    private static func caption(_ size: CGFloat, for widget: IslandWidget, in width: CGFloat, most: Int = 2) -> TextSlot {
        divided(.caption(size, alignment: .center, lines: most), for: widget, in: width, own: 1)
    }

    /// `slot` for the user's own name: whole in `width` on as few lines as hold it in letters that go with the others, a word
    /// too long for one divided; one longer still on one line, on which it fades out. A city's name has `own` lines.
    private static func divided(_ slot: TextSlot, for widget: IslandWidget, in width: CGFloat, own: Int? = nil) -> TextSlot {
        var slot = slot
        slot.least = min(leastCaption, slot.size)
        guard let name = widget.config.label else {
            slot.lines = own ?? slot.lines
            return slot
        }
        // (Rather on one line a little smaller than on two.)
        for (lines, least) in [(1, max(min(slot.size * 0.75, 12), slot.least))] + (1...slot.lines).dropFirst().map({ ($0, slot.least) }) + [(1, slot.least)] {
            for size in stride(from: slot.size, through: least, by: -0.5) {
                guard let set = Self.lines(of: name, size: size, weight: slot.weight, width: width, most: lines) else { continue }
                (slot.size, slot.lines) = (size, set.count)
                return slot
            }
        }
        (slot.size, slot.lines, slot.overflow) = (max(slot.size - 2, slot.least), 1, .truncate)
        return slot
    }

    /// `name` on as few lines as hold it in `width`, `most` of them: its words, and where one is too long for a line, that in two
    /// parts as even as they can be, a hyphen after the first. nil: there is no such way.
    static func lines(of name: String, size: CGFloat, weight: NSFont.Weight, width: CGFloat, most: Int) -> [String]? {
        func wide(_ line: String) -> CGFloat { TextMeasure.width(line, size: size, weight: weight) }
        func fits(_ line: String) -> Bool { wide(line) <= width - 0.5 }
        var lines: [String] = []
        for word in words(of: name) {
            let joined = lines.last.map { $0 + ($0.hasSuffix("-") ? "" : " ") + word }
            if let joined, fits(joined) {
                lines[lines.count - 1] = joined
            } else if fits(word) {
                lines.append(word)
            } else {
                let ways = most > 1 ? places(in: word).map { [word.prefix($0) + "-", String(word.dropFirst($0))] } : []
                func widest(_ parts: [String]) -> CGFloat { parts.map(wide).max() ?? 0 }
                guard let parts = ways.min(by: { widest($0) < widest($1) }), parts.allSatisfy(fits) else { return nil }
                lines += parts
            }
        }
        return lines.isEmpty || lines.count > most ? nil : lines
    }

    /// Its words, one with a hyphen in it ("Anne-Marie") in the parts that makes.
    private static func words(of name: String) -> [String] {
        name.split(whereSeparator: \.isWhitespace).flatMap { word in
            let parts = word.split(separator: "-", omittingEmptySubsequences: false)
            return parts.contains(where: \.isEmpty) ? [String(word)] : parts.dropLast().map { $0 + "-" } + [String(parts[parts.count - 1])]
        }
    }

    /// After how many of its letters `word` is divided in writing: in the user's language, else in English.
    private static func places(in word: String) -> [Int] {
        let text = word as NSString, whole = CFRange(location: 0, length: text.length)
        for locale in [Locale.current, Locale(identifier: "en_US")] as [Locale] where CFStringIsHyphenationAvailableForLocale(locale as CFLocale) {
            var places: [Int] = [], end = text.length
            while end > 0 {
                end = CFStringGetHyphenationLocationBeforeIndex(text, end, whole, 0, locale as CFLocale, nil)
                guard end > 1 else { break }
                if end < text.length - 1 { places.append(text.substring(to: end).count) }
            }
            if !places.isEmpty { return places }
        }
        return []
    }

    /// The time over the caption, the two in the middle of `rect`.
    private static func group(_ time: TextSlot, caption: TextSlot?, in rect: CGRect, gap: CGFloat) -> [WidgetSlot] {
        let first = LayoutKit.band(time.size, lines: time.lines), second = caption.map { LayoutKit.band($0.size, lines: $0.lines) + gap } ?? 0
        let top = rect.midY - (first + second) / 2
        return [.text(.readout, CGRect(x: rect.minX, y: top, width: rect.width, height: first), time)]
            + (caption.map { [.text(.label, CGRect(x: rect.minX, y: top + first + gap, width: rect.width, height: second - gap), $0)] } ?? [])
    }

    // MARK: The dial

    private static func dial(_ frame: CGRect) -> WidgetSlot { .button(.face, frame, ButtonSlot(symbolShare: 1, shapedShare: 1, keepsFrame: true)) }

    /// One cell: the widget is the dial, its background the face — a rim kept round the ticks. On a shape of
    /// its own from Customize, that shape over all of it.
    private static func whole(_ widget: IslandWidget, _ room: WidgetRoom) -> WidgetSlot {
        let isShaped = widget.buttonLook(of: .face).material.hasShape
        let reach = room.padding - (isShaped ? 0 : 2)
        let frame = room.ring().insetBy(dx: -reach, dy: -reach)
        return .button(.face, frame, ButtonSlot(symbolShare: 1, shapedShare: 1, isWidget: !isShaped && widget.background != .none, keepsFrame: true))
    }
}
