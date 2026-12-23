import SwiftUI

/// How a song's title and artist share Now Playing's room (`NowPlayingLayout`), whatever they are called.
///
/// - **Whole, always.** On one line or on more, as large as there is room for; only what is added to a title goes ("(feat. …)",
///   "- Remastered"), where all of it would be set much smaller, and the last of many performers. (Set to Cut in Customize,
///   a text is at its one size instead.)
/// - **In the same two boxes whatever plays** (`NowPlayingLayout`): shared out otherwise only for a song not to be read in them, or
///   at a size set in Customize that has no room there.
/// - **The title comes first**: the artist's letters are never larger than its by themselves. Whatever is done to one of the two
///   in Customize, the other stays as it is seen, unless it is in the way (`limit`).
/// - **A box is as large as its text needs.** One made in Customize that a longer title cannot be read in as well as the one it
///   was made with reaches into the free room round it, five points off what is there. With that one it is just as it was made.
@MainActor enum SongTexts {
    /// The smallest letters that are read at a glance: smaller only where there is no more room.
    private static let readable: CGFloat = 9

    /// `room` told of the song, in the words `widget` shows there. `keepsParts`: every part is there though it has nothing to show
    /// (Customize's editor).
    static func fit(_ title: String, artist: String, of widget: IslandWidget, in room: WidgetRoom, keepsParts: Bool = false) -> WidgetRoom {
        var room = room
        let isApart = widget.sharingTexts.contains(where: widget.isSetApart), hasTitle = widget.shows(.trackInfo)
        // A song that names no artist has no empty line under its title.
        if artist.isEmpty, hasTitle, !keepsParts, !isApart { room.hidden.insert(.artist) }
        let names = SongRoom.Names(title: title, artist: artist)
        func set(_ title: String, _ artist: String) -> Fitted { fitted(SongRoom(title: title, artist: artist, full: names), widget, room) }
        let titles = titles(names, of: widget)
        let name = made(.trackInfo, titles + titles.compactMap(SongTitle.name), of: widget) ?? wording(of: titles, on: widget, in: room) {
            let now = set($0, artist)
            return now.title.map { ($0, now.size) }
        }
        let by = made(.artist, artists(names, of: widget), of: widget) ?? performers(artists(names, of: widget)) {
            let now = set(name, $0)
            return now.artist.map { ($0, now.title?.points) }
        }
        var now = set(name, by)
        // On one row a title too long to be read over its artist has the artist's room as well, one no one could read there.
        if room.isRow, !keepsParts, !isApart, !widget.hasPlacedParts, let artist = now.artist, let song = now.song, let title = now.title, title.points < 8 || artist.points < 5.5 {
            let alone = fitted(song, widget, room.hiding([.artist]))
            if let larger = alone.title, title.isCut && !larger.isCut || larger.points >= title.points * 1.15 || artist.points < 5.5 { now = alone }
        }
        return now.room
    }

    // MARK: In which words

    /// The title in fewer and fewer words; set to Cut, in all of them.
    private static func titles(_ song: SongRoom.Names, of widget: IslandWidget) -> [String] {
        (widget.textStyle(of: .trackInfo).overflow == .truncate ? [song.title] : SongTitle.wordings(song.title, by: song.artist)).map(whole)
    }

    /// The artist, then without the last performer, the last two…
    private static func artists(_ song: SongRoom.Names, of widget: IslandWidget) -> [String] {
        widget.textStyle(of: .artist).overflow == .truncate ? [song.artist] : Array(sequence(first: song.artist, next: SongTitle.withoutLast))
    }

    /// The first of `titles` that is read well as `set` has it, on a line or two, and how large it would be; none is: the last. Too
    /// small to be read even so, it is without what a video says of itself after its name ("… | The Late Show").
    private static func wording(of titles: [String], on widget: IslandWidget, in room: WidgetRoom, _ set: (String) -> (FittedText, CGFloat)?) -> String {
        var last = titles.first ?? ""
        for title in titles {
            last = title
            guard let (text, size) = set(title) else { return last }
            if !text.isCut, text.lines.count <= (room.width < 118 ? 3 : 2), text.points >= min(size * 0.8, 12) { return title }
        }
        guard widget.textStyle(of: .trackInfo).overflow != .truncate, let (small, _) = set(last), small.isCut || small.points < 8 || small.lines.count > (room.isRow ? 2 : small.points < 10 ? 4 : .max),
              let name = SongTitle.name(last), let (next, _) = set(name), isBetter(next, small) else { return last }
        return name
    }

    /// The first of `artists` that is read well as `set` has it, over it a title so large: as many performers go as it takes, no
    /// more. None is: the one read best.
    private static func performers(_ artists: [String], _ set: (String) -> (FittedText, CGFloat?)?) -> String {
        guard var best = artists.first, var (text, _) = set(best) else { return artists.first ?? "" }
        for (index, artist) in artists.enumerated() {
            guard let (next, title) = set(artist) else { break }
            if isBetter(next, text) { (best, text) = (artist, next) }
            if !next.isCut, next.points >= min(7.5, index == 0 ? .infinity : title ?? .infinity) { return artist }
        }
        return best
    }

    /// Whether a text is better read as `next` than as `was`: whole, or larger.
    private static func isBetter(_ next: FittedText, _ was: FittedText) -> Bool { was.isCut != next.isCut ? was.isCut : next.points > was.points }

    /// The one of `wordings` the box of `id` was made with, at this size.
    private static func made(_ id: ElementID, _ wordings: [String], of widget: IslandWidget) -> String? {
        guard widget.arrangedSize == widget.frame.size, !widget.isRelooked, let words = widget.textStyle(of: id).box?.words else { return nil }
        return wordings.first { sum($0) == words }
    }

    /// The same for the same words, on every Mac (FNV-1a): the words themselves are no one else's to read in a saved board.
    private static func sum(_ words: String) -> Int { Int(words.utf8.reduce(UInt32(2_166_136_261)) { ($0 ^ UInt32($1)) &* 16_777_619 }) }

    /// No line starts with the sign between two names, nor with a number that belongs to the word before it ("GTA VI", "Part 2").
    private static func whole(_ title: String) -> String {
        title.replacingOccurrences(of: #" (?=[|–—-] |([IVX]{2,4}|\d{1,3})\b)"#, with: "\u{00A0}", options: .regularExpression)
    }

    /// `room` with its song fitted again, for `widget` as it is now.
    static func refit(_ room: WidgetRoom, of widget: IslandWidget) -> WidgetRoom { room.song.map { fitted($0.unfitted, widget, room).room } ?? room }

    // MARK: One song in a room

    /// A room told of a song, and how its texts are set there.
    private struct Fitted {
        var room: WidgetRoom
        var title: FittedText?
        var artist: FittedText?
        /// How large the title would be.
        var size: CGFloat = 0

        var song: SongRoom? { room.song }
    }

    /// The last ones: a widget is drawn again and again with one song, and every step of a drag asks for the same.
    private static var known: [(song: SongRoom, widget: IslandWidget, room: WidgetRoom, fitted: Fitted)] = []

    private static func fitted(_ song: SongRoom, _ widget: IslandWidget, _ room: WidgetRoom) -> Fitted {
        var room = room
        room.song = song
        if let last = known.first(where: { $0.song == song && $0.room == room && $0.widget == widget }) { return last.fitted }
        let fitted = make(song, widget, room)
        // (One of many performers is tried with fewer and fewer of them.)
        if known.count >= 64 { known.removeFirst(16) }
        known.append((song, widget, room, fitted))
        return fitted
    }

    private static func make(_ song: SongRoom, _ widget: IslandWidget, _ room: WidgetRoom) -> Fitted {
        var now = Fitted(room: room)
        // How the two share their room goes by the song, not by how one of them is styled: that leaves the other as it is.
        let plain = plain(widget), isApart = widget.sharingTexts.contains(where: widget.isSetApart)
        shareOut(song, plain, &now.room, isStyled: false)
        let own = isApart ? nil : part(.trackInfo, plain, now.room).map { WidgetText.fitted($0, text: song.title).points }
        // (A size taken along from another size of the widget is no larger either.)
        now.room.song?.artistLimit = own
        if plain != widget { shareOut(song, widget, &now.room, isStyled: true) }
        grow(.trackInfo, song.title, widget, &now.room)
        let title = part(.trackInfo, widget, now.room)
        now.title = title.map { WidgetText.fitted($0, text: song.title) }
        now.size = title.map { CGFloat($0.style.size ?? Double($0.text?.size ?? 0)) } ?? 0
        let most = isApart ? limit(under: now.title, title, part(.artist, widget, now.room), song, widget) : own
        now.room.song?.artistLimit = most
        grow(.artist, song.artist, widget, &now.room)
        now.artist = part(.artist, widget, now.room).map { WidgetText.fitted($0, text: song.artist) }
        return now
    }

    /// `widget` with its song's texts in the type they come in.
    private static func plain(_ widget: IslandWidget) -> IslandWidget {
        var result = widget
        for id in widget.sharingTexts {
            guard var style = widget.textStyles[id] else { continue }
            let own = widget.kind.spec.standardText(of: id)
            (style.size, style.maxLines, style.isBold, style.isItalic, style.design) = (own.size, own.maxLines, own.isBold, own.isItalic, own.design)
            result.setTextStyle(style, of: id)
        }
        return result
    }

    /// The room of `song`'s texts shared out by how long they are, where they are not read in the boxes they have there.
    private static func shareOut(_ song: SongRoom, _ widget: IslandWidget, _ room: inout WidgetRoom, isStyled: Bool) {
        guard let title = part(.trackInfo, widget, room), let artist = part(.artist, widget, room) else { return }
        // (A size set at another size of the widget is taken along: here it is no more than the most it would be.)
        let isHere = widget.arrangedSize.map { $0 == widget.frame.size } ?? true
        // (Shared out already, it is so again only for the one that has a style of its own now.)
        func isMissing(_ text: String, _ part: PlacedPart, from least: CGFloat) -> Bool {
            if isStyled, part.style.typeOnly == widget.kind.spec.standardText(of: part.id).typeOnly, part.style.size == nil, part.style.maxLines == nil { return false }
            return !isRead(text, part, from: isStyled ? TextFit.lowest : least, isHere)
        }
        guard isMissing(song.title, title, from: readable) || isMissing(song.artist, artist, from: readable - 1) else { return }
        let area = title.slot.frame.union(artist.slot.frame)
        let boxes = share(area, gap: NowPlayingLayout.textGap(in: room), Text(song.title, title, in: area, isHere), Text(song.artist, artist, in: area, isHere))
        room.song?.titleBox = boxes.0
        room.song?.artistBox = boxes.1
    }

    /// Whether `text` is whole in the box every song has there, as large as was set or at least `least`.
    private static func isRead(_ text: String, _ part: PlacedPart, from least: CGFloat, _ isHere: Bool) -> Bool {
        let fitted = WidgetText.fitted(part, text: text)
        if part.text?.overflow(part.style, isBox: true) == .truncate { return fitted.points >= CGFloat(part.style.size ?? 0) - TextFit.step }
        let wanted = isHere ? part.style.size.map { CGFloat($0) } : nil
        return !fitted.isCut && fitted.points >= (wanted ?? min(least, part.text?.size ?? least)) - TextFit.step
    }

    /// The largest the artist's letters are under `fitted`, the title: no larger than it. Not smaller for a title Customize made
    /// smaller: as they were seen when that was done, and with another song in the same proportion.
    private static func limit(under fitted: FittedText?, _ title: PlacedPart?, _ artist: PlacedPart?, _ song: SongRoom, _ widget: IslandWidget) -> CGFloat? {
        guard let fitted, let title else { return nil }
        guard let name = title.style.box, let by = artist?.style.box, let was = name.letters, let letters = by.letters, was > 0 else {
            return fitted.points
        }
        if widget.arrangedSize == widget.frame.size, name.words == sum(song.title), by.words == sum(song.artist) { return CGFloat(letters) }
        return fitted.points * max(CGFloat(letters / was), 1)
    }

    /// `widget` with its two boxes noted as they are seen with the song in `room`, where they were made with another: one
    /// sized or styled now leaves the other as it is.
    static func noted(_ widget: IslandWidget, in room: WidgetRoom) -> IslandWidget {
        guard let song = room.song, widget.arrangedSize == widget.frame.size, !widget.isRelooked else { return widget }
        var result = widget
        for (id, text) in [(ElementID.trackInfo, song.title), (.artist, song.artist)] where widget.sharingTexts.contains(id) {
            guard var box = widget.textStyle(of: id).box, box.words != sum(text), let part = part(id, widget, room) else { continue }
            (box.letters, box.words) = (Double(WidgetText.fitted(part, text: text).points), sum(text))
            result.textStyles[id]?.box = box
        }
        return result
    }

    private static func part(_ id: ElementID, _ widget: IslandWidget, _ room: WidgetRoom) -> PlacedPart? {
        WidgetPlacement.parts(of: widget, in: room).first { $0.id == id }
    }

    // MARK: Sharing a room

    /// One of the two, and how large its letters are at most on so many lines.
    private struct Text {
        var text: String
        var style: TextStyle
        var slot: TextSlot
        /// How large it would be.
        var size: CGFloat
        /// That was set in Customize, at this size: the other one gives way.
        var isSet: Bool
        /// How large it is whole on one line, on two…; 0: not to be read.
        var whole: [CGFloat]

        /// (In the style it has at this size: one set at another is taken along.)
        init(_ text: String, _ part: PlacedPart, in area: CGRect, _ isHere: Bool) {
            self.text = text
            style = part.style.typeOnly
            slot = part.text ?? TextSlot(size: 1)
            isSet = part.style.size != nil && isHere
            size = part.style.size.map { CGFloat($0) } ?? slot.size
            slot.size = size
            let set = part.style.maxLines, slot = slot, style = style
            func whole(_ lines: Int) -> [CGFloat] { TextFit.whole(text, width: part.slot.frame.width, lines: lines, style: style, slot: slot) }
            if slot.overflow(style, isBox: true) == .truncate {
                self.whole = Array(repeating: size, count: set ?? 1)
            } else {
                var sizes = whole(set ?? 4)
                // Lines set are given up where nobody could read them (`TextFit`); a very long text goes on as many as there are.
                if set != nil, (sizes.last ?? 0) < TextFit.lowest { sizes = whole(4) }
                if (sizes.last ?? 0) < SongTexts.readable, sizes.count == 4 { sizes = whole(min(max(Int(area.height / (6 * LayoutKit.linePitch)), 4), 10)) }
                self.whole = sizes
            }
        }

        func share(_ lines: Int) -> CGFloat { TextFit.share(of: text, lines: lines, style: style, slot: slot) }
        /// How tall its box is, on a whole point: up, so its letters are as large as said.
        func box(_ points: CGFloat, _ lines: Int, rounded: FloatingPointRoundingRule = .up) -> CGFloat { (points * share(lines) - TextFit.slack).rounded(rounded) }
    }

    /// How tall the title's box and the artist's are in `area`: on as many lines each as makes both read best.
    private static func share(_ area: CGRect, gap: CGFloat, _ title: Text, _ artist: Text) -> (CGFloat, CGFloat) {
        let free = area.height - gap
        var best: (score: CGFloat, title: CGFloat, artist: CGFloat) = (-.infinity, title.box(title.size, 1), artist.box(artist.size, 1))
        for (i, whole) in title.whole.enumerated() where whole > 0 {
            for (j, other) in artist.whole.enumerated() where other > 0 {
                let above = title.share(i + 1), below = artist.share(j + 1)
                var name = whole, by = min(artist.isSet || title.isSet ? other : min(other, whole), NowPlayingLayout.mostOfArtist(area) / below)
                if name * above + by * below > free {
                    // Both as much smaller — the artist to where it is still read, one set at a size last.
                    let factor = free / (name * above + by * below)
                    if title.isSet, !artist.isSet { by = max((free - name * above) / below, min(by, 7)) } else if !artist.isSet || title.isSet { by = max(by * factor, min(by, 8)) }
                    name = min((free - by * below) / above, name)
                    if by > name, !artist.isSet || name < 7 { (name, by) = (free / (above + below), free / (above + below)) }
                }
                guard name > 1, by > 1 else { continue }
                // Small letters, on many lines above all, are hard to read.
                let small = max(readable - name, 0) * 0.1 * CGFloat(max(i, 1)) + max(readable - 1 - by, 0) * 0.15
                // A size set in Customize before all else.
                let less = (title.isSet ? 1 - name / title.size : 0) + (artist.isSet ? 1 - by / artist.size : 0)
                let score = name / title.size + 0.45 * by / artist.size - 0.05 * CGFloat(i) - 0.12 * CGFloat(j) - small - 2 * less
                if score > best.score { best = (score, title.box(name, i + 1), artist.box(by, j + 1, rounded: title.isSet && !artist.isSet ? .down : .up)) }
            }
        }
        return (best.title, best.artist)
    }

    // MARK: A box too small

    /// The box of a text placed by hand that this song cannot be read in as it would be without one, reaching into the room
    /// round it.
    private static func grow(_ id: ElementID, _ text: String, _ widget: IslandWidget, _ room: inout WidgetRoom) {
        guard widget.sharingTexts.contains(where: widget.isSetApart) else { return }
        let whole = CGRect(origin: CGPoint(x: -room.padding, y: -room.padding), size: room.outer), parts = WidgetPlacement.parts(of: widget, in: room)
        guard let part = parts.first(where: { $0.id == id }), let slot = part.text, slot.overflow(part.style, isBox: true) == .shrink else { return }
        func points(_ frame: CGRect) -> CGFloat {
            var part = part
            part.frame = frame
            let fitted = WidgetText.fitted(part, text: text)
            return fitted.isCut ? 0 : fitted.points
        }
        let own = CGRect(origin: .zero, size: CGSize(width: part.slot.frame.width, height: slot.box ?? part.slot.frame.height))
        let now = points(part.frame), wanted = min(readable, points(own), CGFloat(part.style.box?.letters ?? .infinity))
        // (Sizes go in steps: one less is as large.)
        guard now < wanted - TextFit.step else { return }
        let others = parts.filter { $0.id != id }.map(\.plate)
        let ways = ways(from: part.frame, in: whole.insetBy(dx: NowPlayingLayout.gap, dy: NowPlayingLayout.gap), others, part)
        // As little larger as makes it read well; else as large as there is room for.
        if let way = ways.first(where: { points($0) >= wanted }) {
            var low: CGFloat = 0, high: CGFloat = 1
            for _ in 0..<7 {
                let middle = (low + high) / 2
                if points(part.frame.towards(way, by: middle)) >= wanted { high = middle } else { low = middle }
            }
            room.song?.boxes[id] = part.frame.towards(way, by: high).integral.intersection(way)
        } else if let way = ways.max(by: { points($0) < points($1) }), points(way) > now {
            room.song?.boxes[id] = way
        }
    }

    /// `frame`, a box made smaller in Customize than `part`'s, or as little of the way back to that one as `text` is whole in.
    static func holding(_ text: String, _ frame: CGRect, instead part: PlacedPart) -> CGRect {
        guard let slot = part.text, slot.box != nil, slot.overflow(part.style, isBox: true) == .shrink else { return frame }
        func isWhole(_ frame: CGRect) -> Bool {
            var there = part
            there.frame = frame
            return !WidgetText.fitted(there, text: text).isCut
        }
        func back(_ share: CGFloat) -> CGRect { frame.towards(part.frame, by: share) }
        guard !isWhole(frame), isWhole(part.frame) else { return frame }
        var low: CGFloat = 0, high: CGFloat = 1
        for _ in 0..<9 {
            let middle = (low + high) / 2
            if isWhole(back(middle)) { high = middle } else { low = middle }
        }
        // Out to whole points, as every box is, but no edge past the one it had. (A little higher so than it was tried, a box can be
        // one its letters come back up to their smallest in, which take more width: then a little further back.)
        func box(_ share: CGFloat) -> CGRect { back(share).integral.intersection(back(share).union(part.frame)) }
        let share = stride(from: high, to: 1, by: 0.02).first { isWhole(box($0)) } ?? 1
        return box(share)
    }

    /// The room `id` may have in Customize without coming over what is beside it: across, and then up and down. The other
    /// text, `held` in a box no one set, gives up to half of that.
    static func around(_ id: ElementID, _ parts: [ElementID: PlacedPart], in room: WidgetRoom, held: Set<ElementID>) -> CGRect? {
        guard let part = parts[id] else { return nil }
        let whole = CGRect(origin: CGPoint(x: -room.padding, y: -room.padding), size: room.outer).insetBy(dx: NowPlayingLayout.gap, dy: NowPlayingLayout.gap)
        let others = parts.values.filter { $0.id != id }.map { other in
            guard held.contains(other.id) else { return other.plate }
            let half = min(max((other.frame.height / 2).rounded(.up), 8), other.frame.height)
            return CGRect(x: other.frame.minX, y: other.frame.midY < part.frame.midY ? other.frame.minY : other.frame.maxY - half, width: other.frame.width, height: half)
        }
        return ways(from: part.frame, in: whole, others, part)[6].union(part.frame)
    }

    /// `other` as far as `frame` leaves it: five points off it, over it or under it.
    static func givingWay(_ other: CGRect, to frame: CGRect, gap: CGFloat) -> CGRect {
        guard other.minX < frame.maxX, other.maxX > frame.minX, other.minY < frame.maxY + gap, other.maxY > frame.minY - gap else { return other }
        let isOver = other.midY < frame.midY, top = isOver ? other.minY : max(other.minY, frame.maxY + gap), bottom = isOver ? min(other.maxY, frame.minY - gap) : other.maxY
        return bottom - top < 7 ? other : CGRect(x: other.minX, y: top, width: other.width, height: bottom - top)
    }

    /// `widget` with the boxes of `ids` just made in Customize, for the song in `room`: which words it has there and how large,
    /// noted. `isSized`: as many as are read in boxes of that size; else the ones it had.
    static func made(_ ids: Set<ElementID>, in widget: IslandWidget, _ room: WidgetRoom, isSized: Bool) -> (widget: IslandWidget, room: WidgetRoom) {
        guard room.song != nil else { return (widget, room) }
        var room = room, result = widget
        room.song?.boxes = [:]
        let parts = WidgetPlacement.parts(of: widget, in: room)
        for id in widget.sharingTexts where ids.contains(id) {
            guard var part = parts.first(where: { $0.id == id }), var box = widget.textStyle(of: id).box, let song = room.song else { continue }
            // (Sized by hand, the artist fills its box.)
            if isSized, ids.count == 1, case .text(var slot) = part.slot.content {
                slot.limit = nil
                part.slot.content = .text(slot)
            }
            func set(_ text: String) -> FittedText { WidgetText.fitted(part, text: text) }
            var text = id == .trackInfo ? song.title : song.artist
            if isSized, let full = song.full {
                let size = CGFloat(part.style.size ?? Double(part.text?.size ?? 0)), was = set(text)
                let next = id == .trackInfo ? wording(of: titles(full, of: widget), on: widget, in: room) { (set($0), size) } : performers(artists(full, of: widget)) { (set($0), part.text?.limit) }
                if !set(next).isCut || was.isCut { text = next }
            }
            (box.letters, box.words) = (Double(set(text).points), sum(text))
            result.textStyles[id]?.box = box
            if id == .trackInfo { room.song?.title = text } else { room.song?.artist = text }
        }
        return (result, room)
    }

    /// `box` as far as it reaches to one side, to two and to all, in `whole` and off the `others`: first the way its text goes.
    /// (The seventh: across, then up and down.) One with a background has that round it all the way.
    private static func ways(from box: CGRect, in whole: CGRect, _ others: [CGRect], _ part: PlacedPart) -> [CGRect] {
        let gap = NowPlayingLayout.gap, near: CGFloat = 1, round = part.style.background?.insets ?? .zero, inner = box, box = box.insetBy(dx: -round.width, dy: -round.height)
        func across(_ box: CGRect, left: Bool, right: Bool) -> CGRect {
            let beside = others.filter { $0.minY < box.maxY + gap - near && $0.maxY > box.minY - gap + near }
            let low = !left ? box.minX : min(box.minX, beside.filter { $0.maxX <= box.minX + near }.map { $0.maxX + gap }.reduce(whole.minX, max))
            let high = !right ? box.maxX : max(box.maxX, beside.filter { $0.minX >= box.maxX - near }.map { $0.minX - gap }.reduce(whole.maxX, min))
            return CGRect(x: low, y: box.minY, width: high - low, height: box.height)
        }
        func along(_ box: CGRect, up: Bool, down: Bool) -> CGRect {
            let beside = others.filter { $0.minX < box.maxX + gap - near && $0.maxX > box.minX - gap + near }
            let low = !up ? box.minY : min(box.minY, beside.filter { $0.maxY <= box.minY + near }.map { $0.maxY + gap }.reduce(whole.minY, max))
            let high = !down ? box.maxY : max(box.maxY, beside.filter { $0.minY >= box.maxY - near }.map { $0.minY - gap }.reduce(whole.maxY, min))
            return CGRect(x: box.minX, y: low, width: box.width, height: high - low)
        }
        let alignment = part.style.alignment ?? part.text?.alignment ?? .leading, isTop = (part.style.verticalAlignment ?? part.text?.vertical) == .top
        let own = switch alignment {
        case .leading, .justified: across(box, left: false, right: true)
        case .trailing: across(box, left: true, right: false)
        case .center: across(box, left: true, right: true)
        }
        let wide = across(box, left: true, right: true), tall = along(box, up: !isTop, down: isTop)
        return [own, tall, wide, along(box, up: true, down: true), along(own, up: !isTop, down: isTop), along(own, up: true, down: true),
                along(wide, up: true, down: true), across(along(box, up: true, down: true), left: true, right: true)]
            .map { $0.insetBy(dx: round.width, dy: round.height).union(inner) }
    }
}

nonisolated private extension CGRect {
    /// It on its way to be `other`: there at 1.
    func towards(_ other: CGRect, by share: CGFloat) -> CGRect {
        let left = minX + (other.minX - minX) * share, top = minY + (other.minY - minY) * share
        return CGRect(x: left, y: top, width: maxX + (other.maxX - maxX) * share - left, height: maxY + (other.maxY - maxY) * share - top)
    }
}
