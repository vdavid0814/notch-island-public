import SwiftUI

/// Now Playing, at every size by the same few rules:
///
/// - **Five points between any two parts**, and from a part to the widget's edge (further only where its corner is rounder).
/// - **The cover is as large as the widget lets it be**: flush with the leading edge, the widget's whole height. Only a widget
///   about square has it in its corner instead, with the rest beside and under it.
/// - **One column beside it**: the title, the artist, the playback line and the buttons all start and end on the same two
///   lines. Where the column is wider than the buttons can fill, all of it is about one middle.
/// - **A text's box is all the room there is for it**, the same whatever plays; only a song that could not be read in the two
///   has them shared out otherwise (`SongTexts`). The title's letters are a hair larger than the artist's, however short it is.
/// - **The buttons beside Play are capsules**, no more than half again as wide as tall, all of them about one middle.
/// - **The title comes first.** Where there is no room for everything, the parts give way in this order: back and forward, the
///   line, previous and next, the cover. The title and Play stay, and so does what was placed by hand at this size.
nonisolated struct NowPlayingLayout {
    /// Between two parts.
    static let gap: CGFloat = 5
    /// The playback line with its times under it (`ScrubberPlaces`).
    static let line: CGFloat = 18

    /// Which way it is laid out; what Customize placed is taken along between two sizes laid out the same way.
    private enum Arrangement: Int { case row, column, card, corner, bar, stack }

    static func layout(_ widget: IslandWidget, _ room: WidgetRoom) -> WidgetLayout {
        // (The song's words stand beside all of this, `NowPlayingWordsLayout.swift`: nothing here knows of them.)
        widget.hasSongWords ? withSongWords(widget, room) : player(widget, room)
    }

    /// Everything but the words.
    static func player(_ widget: IslandWidget, _ room: WidgetRoom) -> WidgetLayout { NowPlayingLayout(widget, room).layout }

    private let widget: IslandWidget
    private let room: WidgetRoom
    /// The widget with its padding: everything here is measured from its top-leading corner.
    private let size: CGSize
    /// From a part to the widget's edge; nothing to keep off without a background.
    private let edge: CGFloat
    /// What there is to show.
    private let hasCover: Bool, hasTexts: Bool, hasLine: Bool
    private let buttons: [ElementID]
    /// Listen Again, by how wide its words are; arranged by hand, it is where the buttons are while something plays.
    private let words: CGFloat?, wordsInRow: CGFloat?
    /// Nothing plays and there is nothing to hear again: the widget's own few words, on a line each, and the button that opens Music.
    private let isResting: Bool

    private init(_ widget: IslandWidget, _ room: WidgetRoom) {
        self.widget = widget
        self.room = room
        size = room.outer
        edge = room.padding <= 2 ? 0 : Self.gap
        // Arranged by hand, everything keeps its place while nothing plays.
        let isPlaced = widget.hasPlacedParts, hidden = isPlaced ? [] : room.hidden, again = widget.shows(.playbackButtons) ? room.words[.playbackButtons] : nil
        hasCover = widget.shows(.artwork)
        hasTexts = widget.shows(.trackInfo) || room.shows(.artist, of: widget)
        hasLine = widget.shows(.progress) && !hidden.contains(.progress)
        (words, wordsInRow) = isPlaced ? (nil, again) : (again, nil)
        isResting = again == nil && hidden.isSuperset(of: [.progress, .previousButton, .nextButton])
        let all: [(ElementID, by: ElementID)] = [(.seekBackButton, .seekButtons), (.previousButton, .skipButtons), (.playbackButtons, .playbackButtons),
                                                 (.nextButton, .skipButtons), (.seekForwardButton, .seekButtons)]
        buttons = words != nil ? [] : all.filter { widget.shows($0.by) && !hidden.contains($0.0) }.map(\.0)
    }

    /// The title or the artist has a place of its own: both start from the same places with every song then.
    private var isSetApart: Bool { widget.sharingTexts.contains(where: widget.isSetApart) }

    /// Placed by hand at this size: it is there though it would have given way.
    private func keeps(_ part: ElementID) -> Bool {
        widget.effectiveDesignSize == widget.frame.size && (widget.offsets[part] != nil || widget.scales[part] != nil)
    }

    private var width: CGFloat { size.width }
    private var height: CGFloat { size.height }

    private var layout: WidgetLayout {
        var (arrangement, slots) = arranged
        if let wordsInRow {
            let row = slots.filter { $0.button != nil }.map(\.frame)
            slots.removeAll { $0.button != nil }
            if let first = row.first { slots.append(again(wordsInRow, in: row.dropFirst().reduce(first) { $0.union($1) }, isCentred: true)) }
        }
        return WidgetLayout(arrangement: arrangement.rawValue, slots: slots.compactMap { slot in
            guard !room.hidden.contains(slot.id) else { return nil }
            var slot = slot
            slot.frame = slot.frame.offsetBy(dx: -room.padding, dy: -room.padding)
            slot.edges = slot.edges?.offsetBy(dx: -room.padding, dy: -room.padding)
            return slot
        })
    }

    private var arranged: (Arrangement, [WidgetSlot]) {
        if room.isRow || height < 56 { return (.row, row()) }
        if isResting, hasTexts { return resting }
        let beside = width - (hasCover ? height + Self.gap : lettersEdge) - edge
        // (Without the line under them the buttons go under the texts, until there is room for both side by side.)
        // (Listen Again is under the song it plays, however wide the widget is.)
        if words == nil, !isResting, widget.frame.height <= 2, beside >= height * (hasLine || !hasTexts ? 2.3 : 3.6) { return (.bar, bar()) }
        guard hasCover else { return (.column, column(cover: 0)) }
        // Cut at its sides by up to a quarter where the column would be too narrow.
        let least = max(height * 0.9, leastButtons + 1, 98), cover = min(height, width - Self.gap - edge - least).rounded(.down)
        if cover >= height * 0.72 { return (.column, column(cover: cover)) }
        // Nothing but the texts beside it: they do with less, and nothing is left empty under either. (On a low one the line gave way.)
        let narrow = (width - Self.gap - edge - (height < 104 ? 62 : 80)).rounded(.down)
        if hasTexts, !hasLine || height < 104 && !keeps(.progress), buttons.isEmpty, words == nil, narrow >= height * 0.7 { return (.column, column(cover: min(narrow, height))) }
        if !hasTexts, height >= 116, hasLine || !buttons.isEmpty || words != nil, width < height * 1.2 { return (.stack, stack()) }
        return width >= height * 1.2 && height >= 104 && hasTexts ? (.card, card()) : (.corner, corner())
    }

    // MARK: The cover

    /// Flush with the widget's leading edge, `wide` wide.
    private func flush(_ wide: CGFloat) -> WidgetSlot {
        var slot = WidgetSlot.drawing(.artwork, CGRect(x: edge, y: edge, width: max(wide - 2 * edge, 1), height: height - 2 * edge))
        slot.edges = CGRect(x: 0, y: 0, width: wide, height: height)
        return slot
    }

    /// In the widget's top corner, as far from its side as from its top: as large however it is set to reach the edges.
    private func inCorner(_ side: CGFloat, at inset: CGFloat, top: CGFloat? = nil, tall: CGFloat? = nil) -> WidgetSlot {
        var slot = WidgetSlot.drawing(.artwork, CGRect(x: inset, y: top ?? inset, width: side, height: tall ?? side))
        slot.edges = slot.frame
        return slot
    }

    // MARK: The widget's edges

    /// From the widget's side to letters without the cover beside them.
    private var lettersEdge: CGFloat { edge == 0 ? 0 : 10 }
    /// To a button: none is nearer, without a background either (`WidgetPlacement.inside`).
    private var rim: CGFloat { max(edge, WidgetPlacement.edgeInset) }

    /// From the widget's side to what ends in one of its bottom corners: a round end of `radius`, its middle `up` from the
    /// bottom. Nearer than `off` its curve, the corner would cut it.
    private func side(_ corner: WidgetRoom.Corner, radius: CGFloat, up: CGFloat, off: CGFloat = gap - 1) -> CGFloat {
        let curve = min(room.radius(corner), min(width, height) / 2), down = curve - up, reach = curve - off - radius
        guard edge > 0, down > 0 else { return edge }
        return max(curve - radius - max(reach * reach - down * down, 0).squareRoot(), edge).rounded()
    }

    // MARK: The buttons

    /// How tall the buttons beside Play are, as a share of it (`ButtonLook.sideGlass`).
    private static let lower = ButtonLook.sideGlass.size
    /// The smallest Play is, to be pressed.
    private static let leastPlay: CGFloat = 24

    /// Buttons on one line, each in the shape and as large as its look has it: Play round, those beside it lower and wider, on
    /// its middle.
    private struct Buttons {
        nonisolated struct One {
            var id: ElementID
            /// Its height to Play's own.
            var share: CGFloat
            /// Its width to its height; nil: as wide as there is room for.
            var ratio: CGFloat?
        }

        var all: [One] = []
        /// How large Play is of its own.
        var side: CGFloat = 0
        /// How wide each is that has the room there is.
        var wide: CGFloat = 0

        var ids: [ElementID] { all.map(\.id) }
        /// Those as wide as there is room for.
        var free: CGFloat { CGFloat(all.count { $0.ratio == nil }) }
        var height: CGFloat { all.map(height).max() ?? 0 }
        var width: CGFloat { all.reduce(CGFloat(max(all.count - 1, 0)) * NowPlayingLayout.gap) { $0 + width($1) } }

        func height(_ one: One) -> CGFloat { (side * one.share).rounded() }
        func width(_ one: One) -> CGFloat { one.ratio.map { (side * one.share * $0).rounded() } ?? wide }
        /// The least one of those is wide: as wide as tall.
        var least: CGFloat { all.filter { $0.ratio == nil }.map { (side * $0.share).rounded(.down) }.max() ?? 0 }

        /// From `x` on, about `middle`, each just as large as it is drawn.
        func slots(from x: CGFloat, middle: CGFloat) -> [WidgetSlot] {
            var at = x
            return all.map { one in
                let size = CGSize(width: width(one), height: height(one)), capsule = size.width / max(side * one.share, 1)
                defer { at += size.width + NowPlayingLayout.gap }
                let slot = one.id == .playbackButtons ? ButtonSlot(shapedShare: 0.42, capsule: capsule, shapeSide: side)
                    : ButtonSlot(symbolShare: 0.62 / NowPlayingLayout.lower, capsule: capsule, shapeSide: side)
                return .button(one.id, CGRect(x: at, y: middle - size.height / 2, width: size.width, height: size.height), slot)
            }
        }

        func slots(about center: CGFloat, middle: CGFloat) -> [WidgetSlot] { slots(from: center - width / 2, middle: middle) }
    }

    /// `id` as its look has it: a capsule beside Play as wide as there is room for, any other shape as wide as it is.
    private func one(_ id: ElementID) -> Buttons.One {
        let look = widget.buttonLook(of: id), isPlay = id == .playbackButtons, own = isPlay ? 1 : Self.lower
        // (A symbol alone has a round room as large as Play's.)
        guard look.material.hasShape else { return Buttons.One(id: id, share: own, ratio: 1 / own) }
        return Buttons.One(id: id, share: look.size, ratio: look.shape == .circle ? 1 : isPlay ? WidgetPlacement.capsuleRatio : nil)
    }

    /// `ids` in a row `tall`: Play of its own size as large as leaves the largest of them that.
    private func row(_ ids: [ElementID], tall: CGFloat) -> Buttons {
        let all = ids.map(one), largest = max(all.map(\.share).max() ?? 1, 1)
        return Buttons(all: all, side: largest > 1 ? (tall / largest).rounded(.down) : tall)
    }

    /// How much taller a row is for a button made larger in Customize.
    private var enlarged: CGFloat { min(max(buttons.map { one($0).share }.max() ?? 1, 1), 1.5) }

    /// Fewer and fewer of them: back and forward give way first, then previous and next.
    private var choices: [[ElementID]] {
        let without: [Set<ElementID>] = [[], [.seekBackButton, .seekForwardButton], [.seekBackButton, .seekForwardButton, .previousButton, .nextButton]]
        return without.map { less in buttons.filter { !less.contains($0) || keeps($0) } }.filter { !$0.isEmpty }
    }

    /// The least room most of them take on one line: Play alone is larger.
    private var leastButtons: CGFloat {
        let ids = choices.first { $0.count <= 3 } ?? []
        var least = row(ids, tall: ids.count == 1 ? 32 : Self.leastPlay)
        least.wide = (Self.leastPlay * Self.lower).rounded(.up)
        return least.width
    }

    /// As many as go into `room`, the row `side` tall or a little lower: those beside Play as wide as there is room for, up to a
    /// capsule's width.
    private func buttons(across room: CGFloat, side: CGFloat) -> Buttons {
        for ids in choices {
            var row = row(ids, tall: side)
            func fits() -> Bool {
                row.wide = 0
                if row.free > 0 { row.wide = ((room - row.width) / row.free).rounded(.down) }
                return row.free > 0 ? row.wide >= row.least : row.width <= room
            }
            while !fits(), row.side > Self.leastPlay { row.side -= 1 }
            guard fits() else { continue }
            row.wide = min(row.wide, max((row.side * Self.lower * WidgetPlacement.capsuleRatio).rounded(), row.least))
            return row
        }
        return Buttons()
    }

    /// As many as leave a text beside them `least` of `room`: Play at least.
    private func buttons(beside least: CGFloat, in room: CGFloat, side: CGFloat, ratio: CGFloat) -> Buttons {
        let all = choices.map { ids in
            var row = row(ids, tall: side)
            row.wide = max((row.side * Self.lower * ratio).rounded(), row.least)
            return row
        }
        return all.first { room - $0.width - Self.gap >= least } ?? all.last ?? Buttons()
    }

    /// Listen Again in `area`: at its end, or in its middle.
    private func again(_ words: CGFloat, in area: CGRect, isCentred: Bool = false) -> WidgetSlot {
        .button(.playbackButtons, CGRect(x: isCentred ? area.midX - words / 2 : area.maxX - words, y: area.minY, width: words, height: area.height),
                ButtonSlot(keepsFrame: true))
    }

    // MARK: The title and the artist

    /// The artist's letters to the title's: nearly as large, whatever plays.
    private static let artistShare: CGFloat = 0.9

    /// The two over each other in `area`, each as wide as that, no room left over. `size`: the largest the title's letters are.
    /// `isLow`: they stand on what is under them; else about the middle.
    private func texts(in area: CGRect, size title: CGFloat, share: CGFloat = artistShare, isLow: Bool = false,
                       alignment: TextStyle.Alignment = .leading) -> [WidgetSlot] {
        let artist = (title * share * 2).rounded() / 2
        // (On whole points, as a box made in Customize is.)
        let left = area.minX.rounded(.up), top = area.minY.rounded(.up)
        let area = CGRect(x: left, y: top, width: max(area.maxX.rounded(.down) - left, 1), height: max(area.maxY.rounded(.down) - top, 1))
        // (The widget's own words are chosen to go into their boxes.)
        let song = isResting ? nil : room.song
        var name = TextSlot.name(title, alignment: alignment), by = TextSlot.caption(artist, alignment: alignment)
        (name.sharesRoom, by.sharesRoom) = (true, true)
        (name.least, by.least, by.limit) = (Self.leastLetters, Self.leastLetters, song?.artistLimit)
        let hasTitle = widget.shows(.trackInfo), hasArtist = room.shows(.artist, of: widget)
        /// Inside its background, which has the room then. (One in a box of its own has that round it.)
        func inside(_ id: ElementID, _ frame: CGRect) -> CGRect {
            guard !isSetApart, let insets = widget.textStyle(of: id).background?.insets, frame.width > 4 * insets.width, frame.height > 3 * insets.height else { return frame }
            return frame.insetBy(dx: insets.width, dy: insets.height)
        }
        guard hasTitle && hasArtist else {
            guard hasTitle || hasArtist else { return [] }
            let area = inside(hasTitle ? .trackInfo : .artist, area)
            (name.box, by.box) = (area.height, area.height)
            return [hasTitle ? .text(.trackInfo, area, name) : .text(.artist, area, by)]
        }
        /// The room shared out for boxes of these heights at least.
        func shared(_ upper: CGFloat, _ lower: CGFloat) -> (CGRect, CGRect) {
            let gap = Self.textGap(in: room), lower = min(lower, Self.mostOfArtist(area))
            // (A little more of it over the title: its second line goes there. The widget's own words have none.)
            let left = max(area.height - gap - lower - upper, 0), foot = isLow ? 0 : ((left - (isResting ? 0 : min(left / 3, title))) / 2).rounded(.down)
            let second = CGRect(x: area.minX, y: area.maxY - lower - foot, width: area.width, height: lower + foot)
            return (CGRect(x: area.minX, y: area.minY, width: area.width, height: max(second.minY - gap - area.minY, 1)), second)
        }
        func round(_ id: ElementID) -> CGFloat { isSetApart ? 0 : 2 * (widget.textStyle(of: id).background?.insets.height ?? 0) }
        // The same with every song, unless it could not be read so; where one has a box of its own, always.
        let one = (Self.box(title), Self.box(artist))
        let now = shared((song?.titleBox ?? one.0) + round(.trackInfo), (song?.artistBox ?? one.1) + round(.artist))
        var (first, second) = isSetApart ? shared(one.0, one.1) : (inside(.trackInfo, now.0), inside(.artist, now.1))
        (name.vertical, by.vertical, name.box, by.box) = (.bottom, .top, isSetApart ? now.0.height : first.height, isSetApart ? now.1.height : second.height)
        // One put back while the other keeps a box of its own has what that leaves it.
        if isSetApart {
            if !widget.isSetApart(.artist) { second = beside(placed(.trackInfo, first, name), second, in: area) }
            if !widget.isSetApart(.trackInfo) { first = beside(placed(.artist, second, by), first, in: area) }
        }
        return [.text(.trackInfo, first, name), .text(.artist, second, by)]
    }

    /// Where Customize put the text `id`, whose slot is `frame`.
    private func placed(_ id: ElementID, _ frame: CGRect, _ slot: TextSlot) -> CGRect {
        let size = widget.textStyle(of: id).box.map { CGSize(width: $0.width, height: $0.height) } ?? frame.size, offset = widget.offset(of: id)
        return WidgetPlacement.boxFrame(size, slot: frame, text: slot).offsetBy(dx: offset.x, dy: offset.y)
    }

    /// `frame` as far as `other` leaves it room in `area`: over it or under it, whichever is more; as it is where it is off it,
    /// or where there is none.
    private func beside(_ other: CGRect, _ frame: CGRect, in area: CGRect) -> CGRect {
        let gap = Self.textGap(in: room)
        guard frame.minX < other.maxX, frame.maxX > other.minX, frame.minY < other.maxY + gap, frame.maxY > other.minY - gap else { return frame }
        let over = other.minY - gap - area.minY, under = area.maxY - other.maxY - gap
        guard max(over, under) >= 7 else { return frame }
        let height = min(max(over, under), frame.height)
        return CGRect(x: frame.minX, y: over >= under ? other.minY - gap - height : other.maxY + gap, width: frame.width, height: height)
    }

    /// Between the title's box and the artist's: on one row there is no room to spare.
    static func textGap(in room: WidgetRoom) -> CGFloat { room.isRow ? 2 : gap }

    /// The artist has half of their room at most.
    static func mostOfArtist(_ area: CGRect) -> CGFloat { (area.height / 2).rounded(.down) }

    /// The smallest letters get, rather than lose a word.
    private static let leastLetters: CGFloat = 4

    /// How tall a box is for one line of letters, with room for what hangs under it.
    private static func box(_ points: CGFloat) -> CGFloat { (points * 0.92).rounded(.up) }

    /// Letters as large as a share of the height, in half points.
    private func letters(_ share: CGFloat, _ range: ClosedRange<CGFloat>) -> CGFloat { LayoutKit.points(height, share, range) }

    // MARK: On one row

    /// The cover, the texts, in a long one the line, the buttons.
    private func row() -> [WidgetSlot] {
        let side = (height - 2 * rim).rounded(.down), middle = height / 2, end = width - rim
        // The least a title is given beside the cover, and before there are more buttons than Play.
        let least = height * 2, wide = height * 3.8
        let size = letters(0.36, 11.5...18)
        /// What is left for the texts from `x` on.
        func free(from x: CGFloat, _ taken: CGFloat) -> CGFloat { end - x - (taken > 0 ? taken + Self.gap : 0) }

        guard hasTexts else {
            // Nothing to read: the line has the texts' room.
            let start = hasCover ? height + Self.gap : rim
            let row = hasLine ? buttons(beside: height * 1.5, in: end - start, side: side, ratio: 1.25) : buttons(across: end - start, side: side)
            var slots = hasCover ? [flush(height)] : []
            if let words { return slots + [again(words, in: CGRect(x: start, y: middle - side / 2, width: end - start, height: side), isCentred: true)] }
            let left = free(from: start, row.width)
            guard hasLine, left >= height else { return slots + row.slots(about: (start + end) / 2, middle: middle) }
            slots.append(.drawing(.progress, CGRect(x: start, y: middle - Self.line / 2, width: left, height: Self.line)))
            return slots + row.slots(from: end - row.width, middle: middle)
        }

        let play = words ?? buttons(beside: .infinity, in: 0, side: side, ratio: 1.25).width
        // (Beside the words of Listen Again, no title could be read in less.)
        if let words, free(from: lettersEdge, words) < 40 {
            return [again(words, in: CGRect(x: 0, y: middle - side / 2, width: width, height: side), isCentred: true)]
        }
        let showsCover = hasCover && (free(from: height + Self.gap, play) >= least || keeps(.artwork)), start = showsCover ? height + Self.gap : lettersEdge
        var slots = showsCover ? [flush(height)] : [], x = end
        if let words {
            slots.append(again(words, in: CGRect(x: start, y: middle - side / 2, width: end - start, height: side)))
            x = end - words - Self.gap
        } else if !buttons.isEmpty {
            let row = buttons(beside: wide, in: end - start, side: side, ratio: free(from: start, side) >= height * 7.5 ? WidgetPlacement.capsuleRatio : 1.25)
            slots += row.slots(from: end - row.width, middle: middle)
            x = end - row.width - Self.gap
        } else {
            x = width - lettersEdge
        }
        // (Two lines of the largest letters there are on one row need no more than four times its height.)
        if hasLine, x - start >= height * 5.6 || keeps(.progress) {
            let length = max((x - start) * 0.4, x - start - Self.gap - height * 4.2).rounded()
            slots.append(.drawing(.progress, CGRect(x: x - length, y: middle - Self.line / 2, width: length, height: Self.line)))
            x -= length + Self.gap
        }
        // (The widget's own words are in the middle by their letters, without what hangs under them.)
        let area = CGRect(x: start, y: isResting ? rim + 1 : rim, width: max(x - start, 1), height: height - 2 * rim)
        return slots + texts(in: area, size: size)
    }

    // MARK: Beside the cover

    /// From the top: the title, the artist, the line, the buttons.
    private func column(cover: CGFloat) -> [WidgetSlot] {
        let isLow = height < 104, showsLine = hasLine && (!isLow || !hasTexts || buttons.isEmpty || keeps(.progress))
        let hasButtons = !buttons.isEmpty || words != nil
        // Without the line everything else is a little larger.
        var play = min(letters(isLow ? 0.32 : showsLine ? 0.24 : 0.28, 27...46).rounded() * enlarged, height * 0.45).rounded()
        let foot = hasButtons ? rim : max(edge, 8)
        // All of it ends where the last button does in the widget's corner.
        let end = hasButtons ? max(side(.bottomTrailing, radius: play * Self.lower / 2, up: foot + play / 2), rim) : side(.bottomTrailing, radius: 0, up: foot)
        let start = cover > 0 ? cover + Self.gap : max(side(.bottomLeading, radius: play * Self.lower / 2, up: foot + play / 2), lettersEdge, hasButtons ? rim : 0)
        var area = CGRect(x: start, y: isLow ? edge : max(edge, 7), width: max(width - end - start, 1), height: 0)
        area.size.height = height - foot - area.minY
        let row = buttons(across: area.width, side: play)
        if words == nil, !row.all.isEmpty { play = row.height }
        // The buttons stand in the middle; over a wide column, or Play alone, the texts do too.
        let isCentred = area.width >= max(height * 1.5, hasButtons ? play * 6 : 0) || hasButtons && row.all.count <= 1
        var slots = cover > 0 ? [flush(cover)] : []
        if !hasTexts {
            // The line and the buttons alone: in the middle.
            let tall = (showsLine ? Self.line : 0) + (hasButtons ? play : 0) + (showsLine && hasButtons ? 2 * Self.gap : 0), top = (height - tall) / 2
            if showsLine { slots.append(.drawing(.progress, CGRect(x: area.minX, y: top, width: area.width, height: Self.line))) }
            area = CGRect(x: area.minX, y: top + tall - play, width: area.width, height: play)
            if let words { return slots + [again(words, in: area, isCentred: true)] }
            return slots + row.slots(about: area.midX, middle: area.midY)
        }
        // From the bottom up.
        var bottom = height - foot
        if hasButtons {
            let place = CGRect(x: area.minX, y: bottom - play, width: area.width, height: play)
            if let words { slots.append(again(words, in: place, isCentred: true)) } else { slots += row.slots(about: place.midX, middle: place.midY) }
            bottom = place.minY - Self.gap
        }
        if showsLine {
            slots.append(.drawing(.progress, CGRect(x: area.minX, y: bottom - Self.line, width: area.width, height: Self.line)))
            bottom -= Self.line + Self.gap
        }
        // (A wide one's letters are larger, and those over Listen Again: there is nothing else to see.)
        let grown = min(max(area.width / (height * 1.6), 1), 1.3), size = letters((isLow ? 0.17 : words == nil ? 0.115 : 0.13) * grown, 12...28)
        let isAlone = !showsLine && !hasButtons
        return slots + texts(in: CGRect(x: area.minX, y: area.minY, width: area.width, height: bottom - area.minY), size: isAlone ? size * 1.1 : size, isLow: showsLine && !isAlone, alignment: isCentred ? .center : .leading)
    }

    // MARK: Low and wide

    /// The texts and the buttons on one line, the playback line under both.
    private func bar() -> [WidgetSlot] {
        let start = hasCover ? height + Self.gap : max(side(.bottomLeading, radius: 0, up: 8), lettersEdge), end = width - max(side(.bottomTrailing, radius: 0, up: 8), rim)
        var area = CGRect(x: start, y: edge, width: max(end - start, 1), height: height - 2 * edge)
        var slots = hasCover ? [flush(height)] : []
        if hasLine {
            let top = height - max(edge, 8) - Self.line
            slots.append(.drawing(.progress, CGRect(x: area.minX, y: top, width: area.width, height: Self.line)))
            area.size.height = top - Self.gap - area.minY
        }
        let play = min(min(area.height * 0.68, area.width * 0.155, 48).rounded() * enlarged, area.height).rounded()
        guard hasTexts else { return slots + buttons(across: area.width, side: play).slots(about: area.midX, middle: area.midY) }
        var taken: CGFloat = 0
        if !buttons.isEmpty {
            let row = buttons(beside: height * 1.2, in: area.width, side: play, ratio: area.width >= height * 3 ? WidgetPlacement.capsuleRatio : 1.2)
            slots += row.slots(from: area.maxX - row.width, middle: area.midY)
            taken = row.width + Self.gap
        }
        area.size.width -= taken
        return slots + texts(in: area, size: letters(0.18, 12...22))
    }

    // MARK: Nothing plays

    /// The second line's letters to the first's: it only says what to do.
    private static let hintShare: CGFloat = 0.77
    /// The least the words are given beside the cover.
    private static let leastWords: CGFloat = 98
    /// From the ends of the words to the cover's edge and the widget's, over the gap.
    private static let sideOfWords: CGFloat = 6

    /// Beside the cover, or in its corner over the words where they would have no room there. Its note may be on a narrower
    /// ground than a song's cover.
    private var resting: (Arrangement, [WidgetSlot]) {
        guard hasCover else { return (.column, words(beside: 0)) }
        let free = width - Self.gap - edge, cover = min(height, free - max(height * 0.9, Self.leastWords)).rounded(.down)
        if cover >= height * 0.72 { return (.column, words(beside: cover)) }
        let narrow = (free - Self.leastWords).rounded(.down)
        return narrow >= height * 0.5 ? (.column, words(beside: narrow)) : (.corner, words(underCoverOf: height < 104 ? 0.43 : 0.56))
    }

    /// The words and the button one under the other, in the middle of the room beside the cover.
    private func words(beside cover: CGFloat) -> [WidgetSlot] {
        let isLow = height < 104, start = cover > 0 ? cover + Self.gap : lettersEdge, across = width - start - (cover > 0 ? edge : lettersEdge)
        // (In a wide one they are a little larger, as a song's are.)
        let grown = isLow ? 1 : min(max(across / (height * 1.7), 1), 1.12)
        let title = min(letters((isLow ? 0.22 : 0.147) * grown, 13...30), max((across * 0.16 * 2).rounded() / 2, 12))
        let row = buttons(across: across, side: letters(isLow ? 0.32 : 0.28, 26...46).rounded()), tall = heightOfWords(title)
        let free = height - tall - row.height, gap = row.all.isEmpty ? 0 : min(max((free / 3).rounded(), Self.gap), 12), top = ((free - gap) / 2).rounded()
        return (cover > 0 ? [flush(cover)] : []) + row.slots(about: start + across / 2, middle: height - top - row.height / 2)
            + texts(in: CGRect(x: start + Self.sideOfWords, y: top, width: across - 2 * Self.sideOfWords, height: tall), size: title, share: Self.hintShare, alignment: .center)
    }

    /// The cover in the top corner, the button in the other, the words under both. `share`: the cover's side to the height, at most.
    private func words(underCoverOf share: CGFloat) -> [WidgetSlot] {
        let foot = max(edge, 8), start = inset(.bottomLeading, foot: foot), end = inset(.bottomTrailing, foot: foot)
        let title = letters(height < 104 ? 0.17 : 0.125, 12...26), tall = heightOfWords(title)
        let row = buttons(across: width / 2, side: letters(height < 104 ? 0.36 : 0.28, 26...46).rounded())
        let side = min(height * share, height - foot - tall - Self.gap - rim, width - 2 * rim - Self.gap - row.width).rounded(.down)
        let words = CGRect(x: start, y: height - foot - tall, width: width - start - end, height: tall)
        return [inCorner(max(side, 1), at: rim)] + row.slots(from: width - rim - row.width, middle: rim + row.height / 2)
            + texts(in: words, size: title, share: Self.hintShare, isLow: true)
    }

    /// How tall the two lines are, or the one of them that is shown.
    private func heightOfWords(_ title: CGFloat) -> CGFloat {
        func line(_ id: ElementID, _ points: CGFloat) -> CGFloat { Self.box(points) + 2 * (widget.textStyle(of: id).background?.insets.height ?? 0) }
        let lines = [widget.shows(.trackInfo) ? line(.trackInfo, title) : 0, widget.shows(.artist) ? line(.artist, title * Self.hintShare) : 0].filter { $0 > 0 }
        return lines.reduce(CGFloat(max(lines.count - 1, 0)) * Self.gap, +).rounded(.up)
    }

    // MARK: About square

    /// The cover in the corner, the texts beside it, the line and the buttons under both.
    private func card() -> [WidgetSlot] {
        let hasButtons = !buttons.isEmpty || words != nil, foot = hasButtons ? rim : max(edge, 8)
        var play = min(letters(0.24, 27...46).rounded() * enlarged, height * 0.37).rounded()
        let end = hasButtons ? max(side(.bottomTrailing, radius: play * Self.lower / 2, up: foot + play / 2), rim) : side(.bottomTrailing, radius: 0, up: foot)
        let start = hasButtons ? max(side(.bottomLeading, radius: play * Self.lower / 2, up: foot + play / 2), rim) : side(.bottomLeading, radius: 0, up: foot)
        let row = buttons(across: width - start - end, side: play)
        if words == nil, !row.all.isEmpty { play = row.height }
        let across = CGRect(x: start, y: 0, width: width - start - end, height: play)
        var slots: [WidgetSlot] = [], bottom = height - foot
        if hasButtons {
            let place = across.offsetBy(dx: 0, dy: bottom - play)
            slots += words.map { [again($0, in: place, isCentred: true)] } ?? row.slots(about: place.midX, middle: place.midY)
            bottom = place.minY - Self.gap
        }
        if hasLine {
            slots.append(.drawing(.progress, CGRect(x: across.minX, y: bottom - Self.line, width: across.width, height: Self.line)))
            bottom -= Self.line + Self.gap
        }
        // As tall as what is left, and no wider than leaves the texts beside it theirs.
        let side = min(bottom - edge, width - edge - Self.gap - end - height * 0.68).rounded(.down)
        // (With room under it, cut at its sides by up to a quarter, as in the column.)
        let x = edge + side + Self.gap, tall = min(bottom - edge, side * 4 / 3).rounded(.down)
        return [inCorner(side, at: edge, tall: tall)] + slots + texts(in: CGRect(x: x, y: edge, width: width - max(end, lettersEdge - 2) - x, height: tall), size: letters(0.12, 12.5...24))
    }

    /// From the widget's side to everything on a narrow one, all on the same two lines: the least that keeps small letters off
    /// the curve of the corner under them.
    private func inset(_ corner: WidgetRoom.Corner, foot: CGFloat) -> CGFloat { edge == 0 ? 0 : max(side(corner, radius: 0, up: foot, off: 2), 7) }

    /// Narrow: the cover in the corner with the buttons beside it, the texts and the line under both.
    private func corner() -> [WidgetSlot] {
        let foot = max(edge, 8), start = inset(.bottomLeading, foot: foot), hasButtons = !buttons.isEmpty || words != nil
        let end = max(inset(.bottomTrailing, foot: foot), hasButtons ? rim : 0)
        let isLow = height < 116, title = letters(isLow ? 0.14 : 0.11, 11.5...26), artist = letters(isLow ? 0.115 : 0.09, 10...20)
        var bottom = height - foot, slots: [WidgetSlot] = []
        if hasLine, !isLow || !hasTexts || keeps(.progress) {
            slots.append(.drawing(.progress, CGRect(x: start, y: bottom - Self.line, width: width - start - end, height: Self.line)))
            bottom -= Self.line + Self.gap
        } else if !hasTexts {
            bottom = height - start
        }
        // The title has two lines. (A song without an artist moves nothing.)
        let hasTitle = widget.shows(.trackInfo), hasArtist = widget.shows(.artist)
        let lines = (hasTitle ? (title * 2.04).rounded(.up) : 0) + (hasArtist ? Self.box(artist) : 0) + (hasTitle && hasArtist ? Self.gap : 0)
        let most = width - start - end - (hasButtons ? Self.gap + max(leastButtons, words ?? 0) : 0)
        let side = min(bottom - start - (hasTexts ? lines + Self.gap : 0), most).rounded(.down)
        // (Alone with the buttons, both stand in the middle.)
        let high = hasTexts || slots.contains { $0.id == .progress } ? start : max(((height - side) / 2).rounded(), start)
        slots.append(inCorner(max(side, 1), at: start, top: high))
        if hasButtons {
            let place = CGRect(x: start + side + Self.gap, y: high, width: width - end - start - side - Self.gap, height: side)
            slots += words.map { [again($0, in: place, isCentred: true)] }
                ?? buttons(across: place.width, side: min(side, letters(0.26, 26...46).rounded() * enlarged).rounded()).slots(about: place.midX, middle: place.midY)
        }
        guard hasTexts else { return slots }
        // (Without the line they have its room too.)
        let top = start + side + Self.gap, larger: CGFloat = isLow || hasLine ? 1 : 1.25
        return slots + texts(in: CGRect(x: start, y: top, width: width - start - end, height: bottom - top), size: letters(isLow ? 0.15 : 0.12, 12...24) * larger, isLow: true)
    }

    /// Narrow with nothing to read: the cover, the line and the buttons one under the other.
    private func stack() -> [WidgetSlot] {
        let hasButtons = !buttons.isEmpty || words != nil, start = hasButtons ? max(edge, rim) : inset(.bottomLeading, foot: 8)
        var slots: [WidgetSlot] = [], bottom = height - (hasButtons ? rim : max(edge, 8))
        if hasButtons {
            let row = buttons(across: width - 2 * start, side: min(letters(0.26, 27...46).rounded() * enlarged, height * 0.36).rounded()), play = words == nil ? row.height : letters(0.24, 27...46).rounded()
            let place = CGRect(x: start, y: bottom - play, width: width - 2 * start, height: play)
            slots += words.map { [again($0, in: place, isCentred: true)] } ?? row.slots(about: place.midX, middle: place.midY)
            bottom = place.minY - Self.gap
        }
        if hasLine {
            slots.append(.drawing(.progress, CGRect(x: start, y: bottom - Self.line, width: width - 2 * start, height: Self.line)))
            bottom -= Self.line + Self.gap
        }
        let side = max(min(bottom - edge, width - 2 * edge), 1).rounded(.down)
        var cover = WidgetSlot.drawing(.artwork, CGRect(x: ((width - side) / 2).rounded(), y: edge, width: side, height: side))
        cover.edges = cover.frame
        return [cover] + slots
    }
}
