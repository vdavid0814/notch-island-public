import CoreGraphics
import Foundation
import Testing
@testable import NotchIslandKit

/// Now Playing with the song's words in it: at every size everything has its room, and what was arranged by hand without them
/// is as it was once they are gone.
@MainActor struct SongWithWordsTests {
    typealias Song = SharedTitlesTests.Song
    typealias Shown = NowPlayingLayoutTests.Shown

    nonisolated static let songs = [Song(title: "Island Lights", artist: "The Notches"), Song(title: "Birds", artist: ""),
                                    Song(title: "Hírek, Game Awards és GTA VI | APUTEST Podcast - S06E11", artist: "APUTEST Gaming")]
    nonisolated static let sizes = (1...3).flatMap { height in (3...12).map { GridSize(width: $0, height: height) } }

    /// As it comes, with everything on, without each part, and with the words alone.
    private static var options: [Set<ElementID>] {
        let own = IslandWidgetKind.nowPlaying.defaultOptions.union([.lyrics])
        return [own, own.union([.seekButtons]), [.lyrics], [.lyrics, .trackInfo], [.lyrics, .playbackButtons]] + own.subtracting([.lyrics]).sorted { $0.rawValue < $1.rawValue }.map { own.subtracting([$0]) }
    }

    /// The sizes with room for the words beside everything the widget comes with; the others are as without them.
    nonisolated static func hasRoom(_ size: GridSize) -> Bool { size.width >= 8 && size.height >= 2 }

    private static func each(_ song: Song, _ scale: IslandScale, _ check: (Shown, CGRect) throws -> Void) throws {
        for size in sizes {
            for options in options {
                let widget = NowPlayingLayoutTests.widget(size.width, size.height, options: options), now = NowPlayingLayoutTests.shown(song, widget, scale)
                guard widget.hasSongWords else { #expect(now.frame(.lyrics) == nil && !hasRoom(size), "\(now.name)"); continue }
                let words = try #require(now.frame(.lyrics), "\(now.name): no words")
                try check(now, words)
            }
        }
    }

    @Test(arguments: songs, NowPlayingLayoutTests.scales) func everythingHasItsRoom(_ song: Song, _ scale: IslandScale) throws {
        try Self.each(song, scale) { now, words in
            let whole = CGRect(origin: .zero, size: now.room.outer)
            #expect(words.width >= 70 && words.height >= 60, "\(now.name): the words have \(words.size)")
            let frames = now.parts.keys.sorted { $0.rawValue < $1.rawValue }.map { ($0, now.frame($0)!) }
            for (index, (id, frame)) in frames.enumerated() {
                #expect(whole.insetBy(dx: id == .artwork ? -0.01 : 1.9, dy: id == .artwork ? -0.01 : 1.9).contains(frame), "\(now.name): \(id.rawValue) \(frame) in \(whole.size)")
                for (other, near) in frames.dropFirst(index + 1) {
                    let across = max(near.minX - frame.maxX, frame.minX - near.maxX), down = max(near.minY - frame.maxY, frame.minY - near.maxY)
                    #expect(max(across, down) > 4.4, "\(now.name): \(id.rawValue) \(frame) and \(other.rawValue) \(near)")
                }
            }
        }
    }

    /// At a size too small for them it is in every part as without them, though they are switched on.
    @Test(arguments: songs, NowPlayingLayoutTests.scales) func tooSmallItIsAsWithoutThem(_ song: Song, _ scale: IslandScale) {
        for size in Self.sizes where !Self.hasRoom(size) {
            let own = IslandWidgetKind.nowPlaying.defaultOptions
            let on = NowPlayingLayoutTests.shown(song, NowPlayingLayoutTests.widget(size.width, size.height, options: own.union([.lyrics])), scale)
            let off = NowPlayingLayoutTests.shown(song, NowPlayingLayoutTests.widget(size.width, size.height, options: own), scale)
            #expect(on.widget.wantsSongWords && !on.widget.hasSongWords)
            #expect(Set(on.parts.keys) == Set(off.parts.keys) && on.parts.keys.allSatisfy { on.frame($0) == off.frame($0) }, "\(on.name)")
        }
    }

    /// The words cost the player nothing: with them every part is where it is in a widget as wide as the player alone, six cells or
    /// more, and no part is missing. (On a panel of another size, drawn larger or smaller, a cell may be a point longer.)
    @Test(arguments: songs, [IslandScale.standard] + NowPlayingLayoutTests.scales) func thePlayerIsAsItIsWithoutThem(_ song: Song, _ scale: IslandScale) {
        for size in Self.sizes where Self.hasRoom(size) {
            let cells = size.width - NowPlayingLayout.cellsOfWords(in: size.width)
            #expect(cells >= 6 && size.width - cells >= 2)
            for options in Self.options {
                let with = NowPlayingLayoutTests.shown(song, NowPlayingLayoutTests.widget(size.width, size.height, options: options), scale)
                let alone = NowPlayingLayoutTests.shown(song, NowPlayingLayoutTests.widget(cells, size.height, options: options.subtracting([.lyrics])), scale)
                #expect(Set(with.parts.keys).subtracting([.lyrics]) == Set(alone.parts.keys), "\(with.name)")
                for id in alone.parts.keys {
                    guard let now = with.frame(id), let own = alone.frame(id) else { continue }
                    if scale == .standard {
                        let off = [now.minX - own.minX, now.maxX - own.maxX, now.minY - own.minY, now.maxY - own.maxY].map(abs).max() ?? 0
                        #expect(off < 1.6, "\(with.name): \(id.rawValue) \(now), alone \(own)")
                    } else {
                        #expect(now.width > own.width - 1.6, "\(with.name): \(id.rawValue) \(now), alone \(own)")
                    }
                }
            }
        }
    }

    /// The words are at the right, a third of the widget at most, in letters no larger than the title's.
    @Test(arguments: NowPlayingLayoutTests.scales) func theWordsComeSecond(_ scale: IslandScale) throws {
        for size in Self.sizes where Self.hasRoom(size) {
            let now = NowPlayingLayoutTests.shown(Self.songs[0], NowPlayingLayoutTests.widget(size.width, size.height, options: Self.options[0]), scale)
            let words = try #require(now.frame(.lyrics)), title = try #require(now.text(.trackInfo))
            #expect(words.width <= now.room.outer.width * 0.34, "\(now.name): the words have \(words.size)")
            #expect(NowPlayingLayout.wordPoints(in: words.size, isTimed: true) <= title.points, "\(now.name): the title has \(title.points) pt")
            let ends = now.parts.keys.filter { $0 != .lyrics }.compactMap { now.frame($0)?.maxX }.max() ?? 0
            #expect((4.4...12).contains(words.minX - ends), "\(now.name): \(words.minX - ends) between the player and the words")
        }
    }

    /// With nothing to read or to press beside them they have the player's room too.
    @Test(arguments: NowPlayingLayoutTests.scales) func aloneTheyHaveItsRoom(_ scale: IslandScale) throws {
        for size in Self.sizes where Self.hasRoom(size) {
            let now = NowPlayingLayoutTests.shown(Self.songs[0], NowPlayingLayoutTests.widget(size.width, size.height, options: [.lyrics]), scale)
            #expect(try #require(now.frame(.lyrics)).width >= now.room.outer.width - 20, "\(now.name)")
            let beside = NowPlayingLayoutTests.shown(Self.songs[0], NowPlayingLayoutTests.widget(size.width, size.height, options: [.lyrics, .artwork]), scale)
            let words = try #require(beside.frame(.lyrics)), cover = try #require(beside.parts[.artwork]?.slot.edges)
            #expect(words.width >= now.room.outer.width * 0.4 && words.minX >= cover.maxX, "\(beside.name): \(words), \(cover)")
        }
    }

    /// The Lyrics widget is there from two cells on, its words inside it.
    @Test func smallLyrics() throws {
        #expect(IslandWidgetKind.lyrics.spec.minimumSize == GridSize(width: 2, height: 1))
        for size in [GridSize(width: 2, height: 1), GridSize(width: 2, height: 2), GridSize(width: 2, height: 3), GridSize(width: 3, height: 2)] {
            #expect(IslandWidgetKind.lyrics.gallerySizes(on: .standard).contains(size), "\(size)")
            let widget = IslandWidget(kind: .lyrics, frame: GridRect(column: 0, row: 0, width: size.width, height: size.height), options: IslandWidgetKind.lyrics.defaultOptions), room = WidgetLayoutTests.room(widget)
            let words = try #require(WidgetPlacement.parts(of: widget, in: room).first { $0.id == .lyrics }).frame
            #expect(words.minX >= 7.9 - room.padding && words.maxX <= room.width + room.padding - 7.9 && words.width >= 55, "\(size): \(words)")
        }
    }

    /// The names are whole, and Play is there, wherever they are switched on.
    @Test(arguments: songs, NowPlayingLayoutTests.scales) func namesAndPlayStay(_ song: Song, _ scale: IslandScale) throws {
        try Self.each(song, scale) { now, _ in
            if now.widget.shows(.trackInfo) {
                let title = try #require(now.text(.trackInfo), "\(now.name): no title")
                #expect(!title.isCut && title.points >= 6, "\(now.name): \(title.points) pt")
            }
            if now.widget.shows(.playbackButtons) { #expect(now.parts[.playbackButtons] != nil, "\(now.name): no Play") }
            if now.widget.shows(.skipButtons), now.widget.shows(.playbackButtons), now.widget.frame.height == 3 { #expect(now.parts[.nextButton] != nil, "\(now.name): no Next") }
        }
    }

    /// Made smaller than there is room for the words and larger again, it is arranged at each size as it was left there, with them
    /// or without.
    @Test func smallAndLargeAgain() throws {
        for seed in 0..<20 {
            let small = Self.arranged(GridSize(width: 4, height: 3), words: false, seed: seed), wide = GridRect(column: 0, row: 0, width: 8, height: 3)
            var large = small.landed(on: wide)
            large = large.showingSongWords(true)
            large.setOffset(ElementOffset(x: 6, y: 4), of: .artwork)
            large.noteArranged(in: WidgetLayoutTests.room(large))
            #expect(large.hasSongWords)
            var back = large.landed(on: small.frame)
            #expect(!back.hasSongWords && back.wantsSongWords && back.arrangement.parts == small.arrangement.parts, "\(seed)")
            #expect(back.landed(on: wide).arrangement.parts == large.arrangement.parts && back.landed(on: wide).hasSongWords, "\(seed)")
            // Switched off at the small size, they are off at the large one.
            back.options.remove(.lyrics)
            #expect(!back.landed(on: wide).hasSongWords)
        }
    }

    /// Switched on at a size too small, nothing moves; the settings say there is no room, as of any part.
    @Test func switchedOnWhereThereIsNoRoom() throws {
        for size in Self.sizes {
            let widget = NowPlayingLayoutTests.widget(size.width, size.height), room = WidgetLayoutTests.room(widget)
            #expect(WidgetLayouts.hasRoom(for: .lyrics, in: widget, room: room) == Self.hasRoom(size), "\(size)")
        }
        let widget = Self.arranged(GridSize(width: 4, height: 3), words: false, seed: 2)
        var board = WidgetBoard(widgets: [widget], grid: .standard)
        board.setOption(.lyrics, true, for: widget.id)
        let on = try #require(board.widget(widget.id))
        #expect(on.wantsSongWords && !on.hasSongWords && on.offsets == widget.offsets && on.otherArrangements.isEmpty)
        board.setOption(.lyrics, false, for: widget.id)
        #expect(board.widget(widget.id) == widget)
    }

    /// The parts are where they are whatever is sung and whatever it is called.
    @Test func thePartsStandStill() throws {
        for size in Self.sizes {
            let widget = NowPlayingLayoutTests.widget(size.width, size.height, options: Self.options[0])
            let first = NowPlayingLayoutTests.shown(Self.songs[0], widget), other = NowPlayingLayoutTests.shown(Self.songs[2], widget)
            for id in first.parts.keys where id != .trackInfo && id != .artist { #expect(first.frame(id) == other.frame(id), "\(size): \(id.rawValue)") }
        }
    }

    /// The words are off as it comes, and a board stored before there were any has none.
    @Test func offUntilTurnedOn() {
        #expect(!IslandWidgetKind.nowPlaying.defaultOptions.contains(.lyrics))
        #expect(NowPlayingLayoutTests.shown(Self.songs[0], NowPlayingLayoutTests.widget(7, 3)).parts[.lyrics] == nil)
    }

    // MARK: Arranged by hand

    /// `widget` with something placed by hand, at the size it has.
    private static func arranged(_ size: GridSize, words: Bool, seed: Int) -> IslandWidget {
        var random = FuzzRandom(UInt64(seed + 1)), widget = NowPlayingLayoutTests.widget(size.width, size.height)
        if words { widget.options.insert(.lyrics) }
        let room = WidgetLayoutTests.room(widget)
        let parts = WidgetPlacement.parts(of: widget, in: room).filter { $0.text == nil }
        for part in parts where Bool.random(using: &random) {
            widget.setOffset(ElementOffset(x: Double(Int.random(in: -9...9, using: &random)), y: Double(Int.random(in: -9...9, using: &random))), of: part.id)
            if Bool.random(using: &random) { widget.scales[part.id] = ElementScale(x: 1.25, y: 0.75) }
        }
        var style = widget.textStyle(of: .trackInfo)
        (style.size, style.maxLines) = (Double(Int.random(in: 9...20, using: &random)), 2)
        widget.setTextStyle(style, of: .trackInfo)
        widget.noteArranged(in: room)
        widget.sanitize()
        return widget
    }

    @Test(arguments: [GridSize(width: 8, height: 3), GridSize(width: 8, height: 2), GridSize(width: 12, height: 2)]) func thereAndBackItIsAsItWas(_ size: GridSize) throws {
        for seed in 0..<40 {
            let widget = Self.arranged(size, words: false, seed: seed), other = widget.showingSongWords(true)
            #expect(other.hasSongWords && !other.hasPlacedParts && other.frame == widget.frame)
            #expect(other.showingSongWords(false) == widget, "\(seed)")
            // Arranged in both, each keeps its own.
            var placed = other
            placed.setOffset(ElementOffset(x: 7, y: -3), of: .artwork)
            placed.noteArranged(in: WidgetLayoutTests.room(placed))
            let back = placed.showingSongWords(false)
            #expect(back.arrangement == widget.arrangement && back.arrangements == widget.arrangements)
            #expect(back.showingSongWords(true) == placed, "\(seed)")
            #expect(try JSONDecoder().decode(IslandWidget.self, from: JSONEncoder().encode(back)) == back)
        }
    }

    /// The switch in the widget's settings and the double click do the same, on the board.
    @Test func switchedOnTheBoard() throws {
        let widget = Self.arranged(GridSize(width: 9, height: 3), words: false, seed: 3)
        var board = WidgetBoard(widgets: [widget], grid: .standard)
        board.setOption(.lyrics, true, for: widget.id)
        let on = try #require(board.widget(widget.id))
        #expect(on == widget.showingSongWords(true))
        board.setOption(.lyrics, false, for: widget.id)
        #expect(board.widget(widget.id) == widget)
        // Another switch leaves both arrangements alone.
        board.setOption(.lyrics, true, for: widget.id)
        board.setOption(.progress, false, for: widget.id)
        board.setOption(.lyrics, false, for: widget.id)
        #expect(board.widget(widget.id)?.offsets == widget.offsets && board.widget(widget.id)?.shows(.progress) == false)
        // A widget put there whole is that one.
        board.update(widget.id) { $0 = on }
        #expect(board.widget(widget.id) == on)
    }

    /// Resized while its words are shown, it is arranged at its old size as it was without them.
    @Test func resizedWithTheWords() throws {
        let widget = Self.arranged(GridSize(width: 8, height: 3), words: false, seed: 5)
        let larger = widget.showingSongWords(true).landed(on: GridRect(column: 0, row: 0, width: 10, height: 3))
        let back = larger.landed(on: widget.frame).showingSongWords(false)
        #expect(back.arrangement == widget.arrangement)
        // At the larger size it is taken along from that one, as if it had been made larger without them.
        let there = larger.showingSongWords(false), room = WidgetLayoutTests.room(there)
        let asEver = widget.landed(on: larger.frame)
        #expect(WidgetPlacement.parts(of: there, in: room).map(\.frame) == WidgetPlacement.parts(of: asEver, in: room).map(\.frame))
    }

    /// A shape added to it stays where it is.
    @Test func shapesStay() throws {
        var widget = NowPlayingLayoutTests.widget(8, 3)
        let figure = WidgetFigure.new(.square)
        widget.figures = [figure]
        widget.setOffset(ElementOffset(x: 21, y: 8), of: figure.id)
        widget.noteArranged(in: WidgetLayoutTests.room(widget))
        let other = widget.showingSongWords(true), room = WidgetLayoutTests.room(widget)
        let before = try #require(WidgetPlacement.parts(of: widget, in: room).first { $0.id == figure.id }), after = try #require(WidgetPlacement.parts(of: other, in: room).first { $0.id == figure.id })
        #expect(before.frame == after.frame)
        var back = other.showingSongWords(false)
        // (Where it is with the words is kept too.)
        #expect(back.otherArrangements.count == 1)
        back.otherArrangements = []
        #expect(back == widget)
    }

    // MARK: When they are there

    private typealias State = NowPlayingWordsState
    private static func state(_ state: LyricsCenter.State, isOn: Bool = true, isHidden: Bool = false, canAsk: Bool = true, hadWords: Bool = true) -> State {
        State(isOn: isOn, isHidden: isHidden, canAsk: canAsk, state, hadWords: hadWords)
    }

    @Test func onlyForASongThatHasThem() {
        let timed = LyricsCenter.State.found(.timed(LyricsDemo.lines)), plain = LyricsCenter.State.found(.plain(LyricsDemo.lines.map(\.text)))
        #expect(Self.state(timed).isShown && Self.state(timed).canSwitch)
        #expect(!Self.state(timed, isHidden: true).isShown && Self.state(timed, isHidden: true).canSwitch)
        #expect(Self.state(plain).isShown && Self.state(plain).canSwitch)
        for none in [LyricsCenter.State.missing, .browser, .notASong, .found(.instrumental), .unreachable] { #expect(!Self.state(none).isShown, "\(none)") }
        // A video, a podcast: not even while nothing is known.
        for any in [timed, .off, .idle, .searching] { #expect(Self.state(any, canAsk: false) == Self.state(.missing)) }
    }

    /// Off in the widget's settings there are none, and nothing offers them.
    @Test func offInTheSettingsNothingOffersThem() {
        let timed = LyricsCenter.State.found(.timed(LyricsDemo.lines))
        for any in [timed, .found(.plain(LyricsDemo.lines.map(\.text))), .idle, .searching, .off, .unreachable, .missing] {
            for isHidden in [false, true] {
                let state = Self.state(any, isOn: false, isHidden: isHidden)
                #expect(!state.isShown && !state.canSwitch, "\(any)")
            }
        }
    }

    /// Put away, they are on in the settings all the same, and laid out as before; switched off and on there, they are back.
    @Test func putAwayIsNotOff() throws {
        var widget = NowPlayingLayoutTests.widget(8, 3)
        widget.options.insert(.lyrics)
        var board = WidgetBoard(widgets: [widget], grid: .standard)
        board.update(widget.id) { $0.hidesSongWords = true }
        let away = try #require(board.widget(widget.id))
        #expect(away.hidesSongWords && away.shows(.lyrics) && away.hasSongWords && away.arrangements == widget.arrangements)
        // Kept from one launch to the next.
        #expect(try JSONDecoder().decode(IslandWidget.self, from: JSONEncoder().encode(away)).hidesSongWords)
        board.setOption(.lyrics, false, for: widget.id)
        #expect(board.widget(widget.id)?.hidesSongWords == false)
        board.setOption(.lyrics, true, for: widget.id)
        #expect(board.widget(widget.id)?.hidesSongWords == false && board.widget(widget.id)?.shows(.lyrics) == true)
    }

    /// From one song to the next it keeps its room until it is known.
    @Test func betweenSongsItStaysAsItIs() {
        for state in [LyricsCenter.State.idle, .searching] {
            #expect(Self.state(state).isShown && !Self.state(state, hadWords: false).isShown)
        }
    }

    /// Turned on here and off in Settings, it says so; on nowhere, there is nothing to click.
    @Test func offInSettings() {
        #expect(Self.state(.off).isShown && Self.state(.off).canSwitch)
        #expect(!Self.state(.off, isOn: false).isShown && !Self.state(.off, isOn: false).canSwitch)
    }
}
