import CoreGraphics
import Testing
@testable import NotchIslandKit

/// Now Playing's title and artist, however long: how they share their room, and that nothing leaps in Customize as one of
/// them gets a place of its own.
@MainActor struct SharedTitlesTests {
    nonisolated struct Song: Sendable, CustomTestStringConvertible {
        var title: String
        var artist: String
        var testDescription: String { title }
    }

    nonisolated static let songs = [
        Song(title: "Halo", artist: "Sia"), Song(title: "Smells Like Teen Spirit", artist: "The Neighbourhood"),
        Song(title: "I Secretly Made a Viral Game", artist: "Daniel Sams, Kristine Oakwood & Kin"),
        Song(title: "Every Little Thing She Does Is Magic", artist: "Florence + the Machine & Calvin Harris"),
        Song(title: "Bohemian Rhapsody", artist: "Royal Philharmonic Orchestra & London Symphony"),
        Song(title: "Hotel California - Live On MTV, 1994", artist: "Eagles"), Song(title: "Under Pressure - Remastered 2011", artist: "Queen & David Bowie"),
        Song(title: "Shut Up and Drive / Umbrella", artist: "Rihanna"), Song(title: "Où es-tu maintenant ?", artist: "Françoise Hardy"),
        Song(title: "Supercalifragilisticexpialidocious", artist: "Julie Andrews & Dick Van Dyke"),
        Song(title: "Peer Gynt Suite No. 1, Op. 46: I. Morning Mood", artist: "Berliner Philharmoniker & Herbert von Karajan"),
        Song(title: "残酷な天使のテーゼ (Director's Edit Version)", artist: "高橋洋子"),
    ]
    nonisolated static let sizes = [(2, 1), (3, 1), (5, 1), (7, 1), (9, 1), (2, 2), (3, 2), (4, 2), (5, 2), (7, 2), (2, 3), (3, 3), (4, 3), (5, 3), (7, 3), (9, 3)]
        .map { GridSize(width: $0, height: $1) }

    static func widget(_ size: GridSize, _ change: (inout IslandWidget) -> Void = { _ in }) -> IslandWidget {
        var widget = WidgetPlacementTests.widget(.nowPlaying, size)
        change(&widget)
        return widget
    }

    /// The widget with the song, as Customize edits it.
    static func edited(_ widget: IslandWidget, _ song: Song, scale: IslandScale = .standard) -> EditedParts {
        let room = SongTexts.fit(song.title, artist: song.artist, of: widget, in: WidgetLayoutTests.room(widget, scale: scale), keepsParts: true)
        let texts = [ElementID.trackInfo: room.song?.title ?? "", .artist: room.song?.artist ?? ""]
        let shown = WidgetPlacement.parts(of: widget, in: room).reduce(into: [ElementID: ShownPart]()) { result, part in
            if part.text != nil, let text = texts[part.id] {
                result[part.id] = .text(text, part: part.told, points: WidgetText.fitted(part, text: text).points)
            } else if part.button != nil {
                result[part.id] = .button(symbol: "play.fill", part: part.told, icon: CGRect(origin: .zero, size: part.frame.size))
            }
        }
        return EditedParts(widget, room: room, shown: shown)
    }

    static func name(_ size: GridSize, _ song: Song) -> String { "\(size.width)×\(size.height) \(song.title)" }

    // MARK: One of them set apart

    /// Lines set to as many as it has, a title is about as large as it was, on them.
    @Test(arguments: songs) func asManyLinesAsItHasChangeLittle(_ song: Song) throws {
        for size in Self.sizes where size.height > 1 {
            let edited = Self.edited(Self.widget(size), song)
            guard let was = edited.fitted(.trackInfo), was.lines.count == 2, !was.isCut else { continue }
            let now = try #require(edited.styling(.trackInfo) { $0.maxLines = 2 }.fitted(.trackInfo))
            #expect(now.lines.count == 2 && now.points > was.points * 0.97, "\(Self.name(size, song)): \(was.points) then \(now.points) on \(now.lines.count)")
        }
    }

    /// What Customize outlines is what the widget draws, with a long title too.
    @Test func theEditorHasTheWidgetsRoom() throws {
        let model = AppModel(), editing = ElementEditing(), song = Self.songs[2], widget = Self.widget(GridSize(width: 7, height: 3))
        let room = SongTexts.fit(song.title, artist: song.artist, of: widget, in: model.editedRoom(of: widget), keepsParts: true)
        editing.shown.room = room
        let edited = editing.edited(widget, in: model)
        #expect(room.song != nil && edited.room == room)
        let drawn = WidgetPlacement.parts(of: widget, in: room)
        #expect(drawn.count > 3 && drawn.allSatisfy { edited.parts[$0.id] == $0 })
    }

    // MARK: Lines clicked through

    /// Each number of lines is what it is, whichever was clicked before it; and the box never runs down over the artist.
    @Test(arguments: [16.0, 24, 32], songs.prefix(4)) func linesInAnyOrder(_ height: Double, _ song: Song) throws {
        let model = AppModel(), editing = ElementEditing()
        for size in [GridSize(width: 7, height: 3), GridSize(width: 4, height: 2)] {
            let plain = Self.edited(Self.widget(size), song)
            let own = try #require(plain.outlines[.trackInfo])
            let start = plain.putting(.trackInfo, at: CGRect(x: own.minX, y: max(own.maxY - height, 4), width: own.width, height: height), isSized: true)
            (editing.shown.room, editing.shown.parts) = (nil, start.shown)
            func click(_ order: [Int?]) -> EditedParts {
                start.with(order.reduce(start.widget) { editing.setting(lines: $1, of: .trackInfo, in: $0, model) })
            }
            let artist = try #require(start.frames[.artist])
            for order in [[1], [2], [3], [4], [2, 1], [4, 1], [1, 2, 3, 4, 1], [1, 2, 1, 2], [nil, 1, 2, nil, 1, 2]] as [[Int?]] {
                let after = click(order), alone = click([order[order.count - 1]])
                #expect(after.widget == alone.widget, "\(Self.name(size, song)) \(height) pt \(order)")
                let box = try #require(after.frames[.trackInfo]), was = try #require(start.frames[.trackInfo])
                // (On more lines than there is room for over it, they are to be read still.)
                let isTight = size.height < 3 && (order.last.flatMap { $0 } ?? 1) > 2
                #expect(isTight || box.maxY <= max(was.maxY, artist.minY) + 0.5, "\(Self.name(size, song)) \(height) pt \(order): \(was) to \(box), the artist at \(artist)")
            }
            #expect(click([2, nil]).widget == start.widget)
        }
    }
}
