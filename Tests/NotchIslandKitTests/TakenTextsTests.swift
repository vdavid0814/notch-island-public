import CoreGraphics
import Foundation
import Testing
@testable import NotchIslandKit

/// Now Playing's title or artist taken in Customize: moved, sized, set at a size or cut. What is taken is what is seen — its box
/// — nothing leaps, and put back, both are as they were.
/// In a process of its own as `TextFuzzTests` are (`NI_DRIVE`).
@Suite(.enabled(if: ProcessInfo.processInfo.environment["NI_DRIVE"] != nil)) @MainActor struct TakenTextsTests {
    typealias Song = SharedTitlesTests.Song
    nonisolated static let songs = SharedTitlesTests.songs + [Song(title: "Hírek, Film Díjak és ABC VI | PÉLDATÁR Podcast - S02E04", artist: "PÉLDATÁR Gaming")]
    nonisolated static let sizes = [(3, 1), (6, 1), (9, 1), (3, 2), (4, 2), (6, 2), (8, 2), (3, 3), (4, 3), (5, 3), (7, 3), (10, 3)].map { GridSize(width: $0, height: $1) }
    private static let texts: [(ElementID, other: ElementID)] = [(.trackInfo, .artist), (.artist, .trackInfo)]

    private static func each(_ song: Song, _ check: (String, EditedParts, ElementID, ElementID) throws -> Void) rethrows {
        for size in sizes {
            let edited = SharedTitlesTests.edited(SharedTitlesTests.widget(size), song)
            for (id, other) in texts where edited.parts[id] != nil && edited.parts[other] != nil { try check("\(SharedTitlesTests.name(size, song)) \(id.rawValue)", edited, id, other) }
        }
    }

    /// Every way to take `id`, by as little as can be.
    private static func ways(_ edited: EditedParts, _ id: ElementID) -> [(name: String, after: EditedParts)] {
        guard let outline = edited.outlines[id] else { return [] }
        return [("moved", edited.moving([id], by: CGSize(width: 1, height: 0))), ("nudged exactly", edited.moving([id], by: CGSize(width: 0.5, height: 0), isExact: true)),
                ("sized", edited.putting(id, at: outline, isSized: true)), ("typed", edited.placing(id, x: outline.minX + 1))]
    }

    /// Outlined, held and lined up by its box: the frame it is drawn in, never its letters.
    @Test(arguments: songs) func theBoxIsWhatIsSeen(_ song: Song) {
        Self.each(song) { name, edited, id, _ in
            guard let box = edited.parts[id]?.frame.offsetBy(dx: edited.room.padding, dy: edited.room.padding) else { return }
            #expect(edited.exact[id] == box && edited.outlines[id] == box && edited.edges[id] == box, "\(name): \(box), outlined \(String(describing: edited.outlines[id]))")
            #expect(box == EditedParts.whole(box), "\(name): \(box) off the whole points")
        }
    }

    /// Both stay just where and as large as they were.
    @Test(arguments: songs) func nothingLeaps(_ song: Song) throws {
        try Self.each(song) { name, edited, id, other in
            for (way, after) in Self.ways(edited, id) {
                for text in [id, other] {
                    let was = try #require(edited.fitted(text)), now = try #require(after.fitted(text))
                    #expect(now.points == was.points && now.lines.map(\.text) == was.lines.map(\.text) && !now.isCut, "\(name) \(way): \(text.rawValue) \(was.points) on \(was.lines.count) to \(now.points) on \(now.lines.count)")
                }
                #expect(after.exact[other] == edited.exact[other] && after.exact[id]?.size == edited.exact[id]?.size, "\(name) \(way): \(edited.exact) to \(after.exact)")
                #expect(abs((after.exact[id]?.minX ?? 0) - (edited.exact[id]?.minX ?? 0)) < 1.01 && after.exact[id]?.minY == edited.exact[id]?.minY, "\(name) \(way)")
                for part in edited.parts.keys where part != id { #expect(after.exact[part] == edited.exact[part], "\(name) \(way): \(part.rawValue)") }
            }
        }
    }

    /// Put back or reset, both are as they were, and nothing is left behind in the widget; the other one never looked changed.
    @Test(arguments: songs) func putBackBothAreAsTheyWere(_ song: Song) {
        Self.each(song) { name, edited, id, other in
            for (way, after) in Self.ways(edited, id) {
                #expect(!after.widget.isMoved(other) && !after.widget.isPartChanged(other) && after.widget.isMoved(id), "\(name) \(way)")
                var back = after.widget, reset = after.widget
                back.putBack(id)
                reset.resetPart(id)
                for widget in [back, reset] {
                    #expect(widget.held.isEmpty && widget.offsets.isEmpty && widget.textStyles.isEmpty && edited.with(widget).exact == edited.exact, "\(name) \(way): \(widget.offsets) \(widget.textStyles)")
                }
            }
        }
    }

    /// Only set another way — a size, lines, a colour — the two share their room still.
    @Test(arguments: songs) func aStyleTakesNothing(_ song: Song) {
        Self.each(song) { name, edited, id, _ in
            for after in [edited.styling(id) { $0.size = 12 }, edited.styling(id) { $0.maxLines = 1 }, edited.styling(id) { $0.isItalic = true }] {
                #expect(after.widget.offsets.isEmpty && after.widget.held.isEmpty && !after.widget.isSetApart(id), "\(name)")
                #expect(after.fitted(id)?.isCut == false, "\(name): \(String(describing: after.fitted(id)))")
            }
        }
    }

    /// One put back while the other was moved by hand: that one stays.
    @Test func theOtherIsPutBackAlone() throws {
        let edited = SharedTitlesTests.edited(SharedTitlesTests.widget(GridSize(width: 7, height: 3)), Self.songs[2])
        let both = edited.moving([.artist], by: CGSize(width: 9, height: 0)).moving([.trackInfo], by: CGSize(width: -3, height: 2))
        #expect(both.widget.held.isEmpty && both.widget.isMoved(.artist) && both.widget.isMoved(.trackInfo))
        var widget = both.widget
        widget.putBack(.trackInfo)
        #expect(edited.with(widget).frames[.artist] == both.frames[.artist] && widget.isMoved(.artist) && !widget.isMoved(.trackInfo))
        widget.putBack(.artist)
        #expect(edited.with(widget).exact == edited.exact && widget.held.isEmpty)
    }

    /// Lined up with the widget or with each other: there at the first click, and the second moves nothing.
    @Test(arguments: songs) func linedUpAtOnce(_ song: Song) {
        Self.each(song) { name, edited, id, other in
            for edge in EditedParts.Edge.allCases {
                for ids in [[id], [id, other]] as [Set<ElementID>] {
                    let once = edited.aligning(ids, to: edge), twice = once.aligning(ids, to: edge)
                    #expect(once.frames == twice.frames, "\(name) \(ids.count) \(edge): \(once.frames) then \(twice.frames)")
                    if ids.count == 1, let now = once.exact[id] { #expect(CGRect(origin: .zero, size: edited.room.outer).insetBy(dx: -0.5, dy: -0.5).contains(now), "\(name) \(edge): \(now)") }
                }
            }
        }
    }

    /// The number typed is the number shown.
    @Test(arguments: songs) func theNumberTyped(_ song: Song) throws {
        try Self.each(song) { name, edited, id, _ in
            let was = try #require(edited.outlines[id])
            let across = try #require(edited.placing(id, x: was.minX - 2).outlines[id]), up = try #require(edited.placing(id, y: was.minY - 2).outlines[id])
            #expect(across.origin == CGPoint(x: was.minX - 2, y: was.minY) && up.origin == CGPoint(x: was.minX, y: was.minY - 2), "\(name): \(was) to \(across), \(up)")
        }
    }

    /// Placed with one song, any other is whole too: in its box, or in one that reaches into the free room round it — off
    /// everything else, inside the widget. Its letters are never larger than the title's, but as much as
    /// they were with the first where the title was made smaller by hand.
    @Test(arguments: sizes) func theNextSongFitsToo(_ size: GridSize) throws {
        for first in [Self.songs[0], Self.songs[3], Self.songs[12]] {
            let start = SharedTitlesTests.edited(SharedTitlesTests.widget(size), first)
            for (id, _) in Self.texts {
                guard let box = start.outlines[id] else { continue }
                let moved = start.moving([id], by: CGSize(width: 2, height: 0)).widget
                let small = start.putting(id, at: CGRect(x: box.minX, y: box.minY, width: max(box.width / 2, 24), height: max((box.height / 2).rounded(), 9)), isSized: true).widget
                for (way, widget) in [("moved", moved), ("small", small)] {
                    let made = SharedTitlesTests.edited(widget, first), share = try max(#require(made.fitted(.artist)).points / #require(made.fitted(.trackInfo)).points, 1)
                    for song in Self.songs {
                        let now = SharedTitlesTests.edited(widget, song), name = "\(SharedTitlesTests.name(size, song)) after \(first.title), \(id.rawValue) \(way)"
                        let title = try #require(now.fitted(.trackInfo)), artist = try #require(now.fitted(.artist))
                        #expect(!title.isCut && !artist.isCut, "\(name): \(title.lines.map(\.text)) \(title.points), \(artist.lines.map(\.text)) \(artist.points) in \(now.exact)")
                        #expect(artist.points <= title.points * share + 0.26, "\(name): \(artist.points) over \(title.points)")
                        for (text, frame) in now.exact where text == .trackInfo || text == .artist {
                            #expect(CGRect(origin: .zero, size: now.room.outer).insetBy(dx: -2.5, dy: 0).contains(frame), "\(name): \(text.rawValue) \(frame)")
                            for (other, near) in now.exact where other != text {
                                let shared = frame.intersection(near)
                                #expect(shared.isNull || min(shared.width, shared.height) < 2.5, "\(name): \(text.rawValue) \(frame) on \(other.rawValue) \(near)")
                            }
                        }
                    }
                }
            }
        }
    }

    /// A box stays where it was put with every song: the same, or for one it is too small for, as much larger.
    @Test(arguments: sizes) func aPlacedBoxStays(_ size: GridSize) throws {
        let start = SharedTitlesTests.edited(SharedTitlesTests.widget(size), Self.songs[0])
        for (id, _) in Self.texts where start.parts[id] != nil {
            let moved = start.moving([id], by: CGSize(width: 2, height: 0)), box = try #require(moved.exact[id])
            for song in Self.songs {
                let now = try #require(SharedTitlesTests.edited(moved.widget, song).exact[id])
                #expect(now == box || now.insetBy(dx: -0.01, dy: -0.01).contains(box), "\(SharedTitlesTests.name(size, song)) \(id.rawValue): \(box) then \(now)")
            }
        }
    }

    /// Whose box is whose is stored with the widget, and only where there is one.
    @Test func heldIsStored() throws {
        let edited = SharedTitlesTests.edited(SharedTitlesTests.widget(GridSize(width: 7, height: 3)), Self.songs[4])
        let moved = edited.moving([.trackInfo], by: CGSize(width: 3, height: 0)).widget
        #expect(moved.held == [.artist])
        #expect(try JSONDecoder().decode(IslandWidget.self, from: JSONEncoder().encode(moved)) == moved)
        #expect(!String(decoding: try JSONEncoder().encode(edited.widget), as: UTF8.self).contains("held"))
    }

    /// Made larger, a box has larger letters.
    @Test func aLargerBoxHasLargerLetters() throws {
        let edited = SharedTitlesTests.edited(SharedTitlesTests.widget(GridSize(width: 7, height: 3)), Self.songs[0]), box = try #require(edited.outlines[.trackInfo])
        let larger = edited.putting(.trackInfo, at: CGRect(x: box.minX, y: box.minY, width: box.width, height: box.height * 1.4), isSized: true)
        #expect(try #require(larger.fitted(.trackInfo)).points > #require(edited.fitted(.trackInfo)).points * 1.2)
    }
}
