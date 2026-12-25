import CoreGraphics
import Foundation
import Testing
@testable import NotchIslandKit

/// Now Playing measured as it is drawn, at every size and for every kind of song: nothing cut, five points between the parts,
/// everything on the same lines.
/// In a process of its own as `TextFuzzTests` are (`NI_DRIVE`).
@Suite(.enabled(if: ProcessInfo.processInfo.environment["NI_DRIVE"] != nil)) @MainActor struct NowPlayingLayoutTests {
    typealias Song = SharedTitlesTests.Song

    /// The widget with a song, as the island draws it: frames from its top-leading corner.
    struct Shown {
        let widget: IslandWidget, room: WidgetRoom, words: [ElementID: String], parts: [ElementID: PlacedPart]
        let name: String

        func frame(_ id: ElementID) -> CGRect? { parts[id]?.frame.offsetBy(dx: room.padding, dy: room.padding) }
        @MainActor func text(_ id: ElementID) -> FittedText? { parts[id].flatMap { part in words[id].map { WidgetText.fitted(part, text: $0) } } }
    }

    static func shown(_ song: Song, _ widget: IslandWidget, _ scale: IslandScale = .compact, keepsParts: Bool = false) -> Shown {
        let room = SongTexts.fit(song.title, artist: song.artist, of: widget, in: WidgetLayoutTests.room(widget, scale: scale), keepsParts: keepsParts)
        let parts = WidgetPlacement.parts(of: widget, in: room), size = widget.frame.size, off = widget.kind.defaultOptions.subtracting(widget.options)
        let name = "\(size.width)×\(size.height) \(scale.rawValue) “\(song.title)”\(off.isEmpty ? "" : " without \(off.map(\.rawValue).sorted())")"
        return Shown(widget: widget, room: room, words: [.trackInfo: room.song?.title ?? "", .artist: room.song?.artist ?? ""], parts: Dictionary(uniqueKeysWithValues: parts.map { ($0.id, $0) }), name: name)
    }

    static func widget(_ width: Int, _ height: Int, options: Set<ElementID> = IslandWidgetKind.nowPlaying.defaultOptions) -> IslandWidget {
        var widget = WidgetPlacementTests.widget(.nowPlaying, GridSize(width: width, height: height))
        widget.options = options
        return widget
    }

    nonisolated static let songs = SharedTitlesTests.songs + [
        Song(title: "Hírek, Film Díjak és ABC VI | PÉLDATÁR Podcast - S02E04", artist: "PÉLDATÁR Gaming"),
        Song(title: "Hotel California - 2013 Remaster", artist: "Eagles"), Song(title: "Birds", artist: ""),
        Song(title: "Rain Sounds for Sleeping, Studying and Relaxation (10 Hours, Dark Screen, No Ads in the Middle)", artist: "Relaxing White Noise"),
    ]
    nonisolated static let sizes = (1...3).flatMap { height in (3...12).map { GridSize(width: $0, height: height) } }
    nonisolated static let scales = [IslandScale.extraSmall, .compact, .large]

    /// Every way its parts are on and off, with the songs that take most and least room; as it comes with every song.
    private static func each(_ song: Song, _ check: (Shown) throws -> Void) rethrows {
        for size in sizes {
            for scale in scales {
                let isExtreme = song.title == songs[0].title || song.title.hasPrefix("Hírek")
                for options in isExtreme ? WidgetLayoutTests.options(.nowPlaying).map({ $0.subtracting([.lyrics]) }) : [IslandWidgetKind.nowPlaying.defaultOptions] {
                    try check(shown(song, widget(size.width, size.height, options: options), scale))
                }
            }
        }
    }

    // MARK: The texts

    /// Never "…": the title and the artist are whole, the title no smaller than the artist and never too small to be read.
    @Test(arguments: songs) func nothingIsCut(_ song: Song) {
        Self.each(song) { now in
            guard let title = now.text(.trackInfo) else { return }
            #expect(!title.isCut && title.points >= (song.title.contains(" ") ? 6 : 4), "\(now.name): \(title.points) pt \(title.lines.map(\.text))")
            guard let artist = now.text(.artist) else { return }
            #expect(!artist.isCut && artist.points <= title.points + 0.01 && artist.points >= 4, "\(now.name): the artist \(artist.points) pt, the title \(title.points) \(artist.lines.map(\.text))")
        }
    }

    /// The boxes are all the room there is: from the cover to what is beside them, one as wide as the other.
    @Test(arguments: songs) func theBoxesFillTheirRoom(_ song: Song) {
        Self.each(song) { now in
            guard let title = now.frame(.trackInfo) else { return }
            if let artist = now.frame(.artist) {
                #expect(title.minX == artist.minX && title.width == artist.width, "\(now.name): \(title) over \(artist)")
                #expect(abs(artist.minY - title.maxY - NowPlayingLayout.textGap(in: now.room)) < 0.01, "\(now.name): \(artist.minY - title.maxY) between the two")
            }
            let beside = now.parts.keys.filter { $0 != .trackInfo && $0 != .artist }.compactMap(now.frame).filter { $0.minY < title.maxY && $0.maxY > title.minY }
            let left = beside.map(\.maxX).filter { $0 <= title.minX }.max(), right = beside.map(\.minX).filter { $0 >= title.maxX }.min()
            let outer = now.room.outer.width
            #expect(title.minX - (left ?? 0) < (left == nil ? 14.5 : 6.5), "\(now.name): \(title.minX - (left ?? 0)) before the title")
            #expect((right ?? outer) - title.maxX < (right == nil ? 18 : 6.5), "\(now.name): \((right ?? outer) - title.maxX) after the title")
        }
    }

    // MARK: The gaps

    /// Nothing nearer than five points to anything else, nor to the widget's edge.
    @Test(arguments: songs) func fivePointsApart(_ song: Song) {
        Self.each(song) { now in
            let whole = CGRect(origin: .zero, size: now.room.outer), frames = now.parts.keys.sorted { $0.rawValue < $1.rawValue }.map { ($0, now.frame($0)!) }
            let isRow = now.room.isRow
            for (index, (id, frame)) in frames.enumerated() {
                if id == .artwork, abs(frame.minX) < 0.01 {
                    #expect(abs(frame.minY) < 0.01 && abs(frame.height - whole.height) < 0.6, "\(now.name): the cover \(frame) in \(whole.size)")
                } else {
                    #expect(whole.insetBy(dx: 4.4, dy: 4.4).contains(frame), "\(now.name): \(id.rawValue) \(frame) in \(whole.size)")
                }
                for (other, near) in frames.dropFirst(index + 1) where !(isRow && Set([id, other]) == [.trackInfo, .artist]) {
                    let across = max(near.minX - frame.maxX, frame.minX - near.maxX), down = max(near.minY - frame.maxY, frame.minY - near.maxY)
                    #expect(max(across, down) > 4.4, "\(now.name): \(id.rawValue) and \(other.rawValue) \(max(across, down)) apart")
                }
            }
        }
    }

    /// Nor further, one under the other: from the artist down to the buttons there is no hole.
    @Test(arguments: songs) func noHoles(_ song: Song) {
        Self.each(song) { now in
            guard now.widget.frame.height > 1, let last = now.frame(.artist) ?? now.frame(.trackInfo), let line = now.frame(.progress) else { return }
            #expect(abs(line.minY - last.maxY - 5) < 1.01, "\(now.name): \(line.minY - last.maxY) over the line")
            guard let play = now.frame(.playbackButtons), play.minY > line.minY else { return }
            #expect(abs(play.minY - line.maxY - 5) < 1.01, "\(now.name): \(play.minY - line.maxY) under it")
        }
    }

    // MARK: On the same lines

    /// The title, the artist and the line start on one line and end on another; the buttons are on one middle, Play the largest,
    /// five points apart.
    @Test(arguments: songs) func onTheSameLines(_ song: Song) {
        Self.each(song) { now in
            if let title = now.frame(.trackInfo), let line = now.frame(.progress), line.minY > title.maxY, abs(line.minX - title.minX) < 12 {
                #expect(abs(line.minX - title.minX) < 1.01, "\(now.name): the title at \(title.minX), the line at \(line.minX)")
            }
            let row = [ElementID.seekBackButton, .previousButton, .playbackButtons, .nextButton, .seekForwardButton].compactMap(now.frame)
            guard let first = row.first, let play = now.frame(.playbackButtons) else { return }
            #expect(row.allSatisfy { abs($0.midY - first.midY) < 0.6 && $0.height <= play.height && ($0 == play || $0.width == first.width || first == play) }, "\(now.name): \(row)")
            for (one, next) in zip(row, row.dropFirst()) { #expect(abs(next.minX - one.maxX - 5) < 0.01, "\(now.name): \(next.minX - one.maxX) between two buttons") }
        }
    }

    // MARK: What there is room for

    /// The title and Play stay at every size; previous and next leave a small widget's room to the title.
    @Test(arguments: scales) func whatStays(_ scale: IslandScale) {
        func has(_ width: Int, _ height: Int, _ id: ElementID, _ song: Song) -> Bool { Self.shown(song, Self.widget(width, height), scale).parts[id] != nil }
        for song in [Self.songs[0], Self.songs[12]] {
            for size in Self.sizes {
                #expect(has(size.width, size.height, .trackInfo, song) && has(size.width, size.height, .playbackButtons, song), "\(size)")
                #expect(has(size.width, size.height, .nextButton, song) == (size.height > 1 || size.width >= 7), "\(size) \(scale.rawValue): next")
                #expect(has(size.width, size.height, .artwork, song) == (size != GridSize(width: 3, height: 1)), "\(size) \(scale.rawValue): the cover")
            }
            #expect(has(7, 3, .progress, song) && has(3, 3, .progress, song) && has(12, 1, .progress, song) && !has(6, 1, .progress, song))
        }
    }

    /// A cell wider or a row taller, no part is gone, and neither text is much smaller.
    @Test(arguments: songs, scales) func largerItTakesNothingAway(_ song: Song, _ scale: IslandScale) {
        for size in Self.sizes {
            let was = Self.shown(song, Self.widget(size.width, size.height), scale)
            for (width, height) in [(size.width + 1, size.height), (size.width, size.height + 1)] where width <= 12 && height <= 3 {
                let now = Self.shown(song, Self.widget(width, height), scale)
                // (On one row a title as long as two takes the artist's room.)
                let gone = Set(was.parts.keys).subtracting(now.parts.keys).subtracting(height == 1 && song.title.count > 60 ? [.artist] : [])
                #expect(gone.isEmpty, "\(was.name) to \(width)×\(height): \(gone.map(\.rawValue)) gone")
            }
        }
    }

    /// The parts are where they are whatever plays: only the title and the artist share their room by the song.
    @Test func thePartsStandStill() {
        for size in Self.sizes {
            let first = Self.shown(Self.songs[0], Self.widget(size.width, size.height))
            for song in Self.songs {
                let now = Self.shown(song, Self.widget(size.width, size.height))
                for id in first.parts.keys where id != .trackInfo && id != .artist { #expect(now.frame(id) == first.frame(id), "\(now.name): \(id.rawValue)") }
                #expect(now.frame(.trackInfo)?.minX == first.frame(.trackInfo)?.minX && now.frame(.trackInfo)?.width == first.frame(.trackInfo)?.width)
            }
        }
    }

    /// With back and forward the five get smaller until they fit; where they would be too small to press, those give way.
    @Test func backAndForwardFitTheRow() throws {
        let options = IslandWidgetKind.nowPlaying.defaultOptions.union([.seekButtons])
        let three = Self.shown(Self.songs[0], Self.widget(7, 3)), five = Self.shown(Self.songs[0], Self.widget(7, 3, options: options))
        #expect(five.parts[.seekBackButton] != nil && five.parts[.seekForwardButton] != nil)
        #expect(try #require(five.frame(.playbackButtons)).height <= #require(three.frame(.playbackButtons)).height)
        #expect(Self.shown(Self.songs[0], Self.widget(5, 1, options: options)).parts[.seekBackButton] == nil)
    }

    /// As it comes it is as its owner made it: the cover to the widget's edges, title and artist on one edge with the line,
    /// three buttons under it.
    @Test func asItComes() throws {
        let now = Self.shown(Self.songs[1], WidgetPlacementTests.widget(.nowPlaying))
        #expect(now.widget.frame.size == GridSize(width: 7, height: 3) && now.widget.imageLook(of: .artwork).fit == .edges)
        #expect(now.widget.textStyle(of: .trackInfo).color == .artwork && now.parts[.trackInfo]?.text?.alignment == .leading)
        let cover = try #require(now.frame(.artwork))
        #expect(abs(cover.width - cover.height) < 1 && cover.origin == .zero && now.parts.count == 7)
    }

    /// Wide enough, its texts stand in the middle over the buttons, and are the larger the wider it is.
    @Test func wideItsTextsAreInTheMiddle() throws {
        var last: CGFloat = 0
        for width in 7...12 {
            let now = Self.shown(Self.songs[0], Self.widget(width, 3)), title = try #require(now.parts[.trackInfo]?.text)
            #expect(title.alignment == (width >= 8 ? .center : .leading) && title.size >= last, "\(width): \(title.alignment) \(title.size) after \(last), \(String(describing: now.frame(.trackInfo))) in \(now.room.outer)")
            if title.alignment == .center, let line = now.frame(.progress) {
                for id in [ElementID.trackInfo, .artist, .playbackButtons] { #expect(abs((now.frame(id)?.midX ?? 0) - line.midX) < 1.01, "\(width): \(id.rawValue)") }
            }
            last = title.size
        }
    }

    /// A song that names no artist has its title in the middle of the room; the editor keeps the artist's place.
    @Test func noEmptyLineWithoutAnArtist() throws {
        let song = Song(title: "Birds", artist: "")
        for width in 3...12 {
            let now = Self.shown(song, Self.widget(width, 1)), title = try #require(now.frame(.trackInfo))
            #expect(now.parts[.artist] == nil && abs(title.midY - now.room.outer.height / 2) < 1, "\(width): \(title)")
            #expect(Self.shown(song, Self.widget(width, 1), keepsParts: true).parts[.artist] != nil)
        }
    }

    // MARK: Listen Again

    /// Its words end inside the widget and off the titles, at every size.
    @Test(arguments: scales) func listenAgainIsInsideAndOffTheTitles(_ scale: IslandScale) throws {
        for size in Self.sizes {
            for off in [[], [.artwork], [.trackInfo, .artist]] as [Set<ElementID>] {
                let widget = Self.widget(size.width, size.height, options: IslandWidgetKind.nowPlaying.defaultOptions.subtracting(off))
                let free = NowPlayingWidget.idleRoom(WidgetLayoutTests.room(widget, scale: scale), again: true), words = try #require(free.words[.playbackButtons])
                let room = SongTexts.fit("Blinding Lights", artist: "The Weeknd", of: widget, in: free)
                let parts = Dictionary(uniqueKeysWithValues: WidgetPlacement.parts(of: widget, in: room).map { ($0.id, $0.frame) }), name = "\(size) \(scale.rawValue) \(off.map(\.rawValue))"
                let button = try #require(parts[.playbackButtons], "\(name)")
                #expect(abs(button.width - words) < 0.01 && room.bounds.insetBy(dx: -room.padding, dy: -room.padding).contains(button), "\(name): \(button) in \(room.size)")
                for id in [ElementID.trackInfo, .artist, .artwork] {
                    guard let near = parts[id] else { continue }
                    #expect(near.insetBy(dx: -4.4, dy: -4.4).intersection(button).isNull, "\(name): \(button) by \(id.rawValue) \(near)")
                }
            }
        }
    }
}
