import CoreGraphics
import Foundation
import Testing
@testable import NotchIslandKit

/// Now Playing in what an owner and a player do to it: parts switched off, buttons of another shape or size, a text moved and the
/// widget resized, the music stopped, titles no one would think of. Nothing cut, nothing over anything, five points between.
/// In a process of its own as `TextFuzzTests` are (`NI_DRIVE`).
@Suite(.enabled(if: ProcessInfo.processInfo.environment["NI_DRIVE"] != nil)) @MainActor struct NowPlayingSituationsTests {
    typealias Song = SharedTitlesTests.Song
    typealias Shown = NowPlayingLayoutTests.Shown
    nonisolated static let halo = Song(title: "Halo", artist: "Sia"), long = Song(title: "Hírek, Film Díjak és ABC VI | PÉLDATÁR Podcast - S02E04", artist: "PÉLDATÁR Gaming")
    nonisolated static let magic = Song(title: "Every Little Thing She Does Is Magic", artist: "Florence + the Machine & Calvin Harris")
    nonisolated static let orchestra = Song(title: "Bohemian Rhapsody", artist: "Royal Philharmonic Orchestra & London Symphony Orchestra")
    private static let sizes = NowPlayingLayoutTests.sizes, buttons: Set<ElementID> = [.seekBackButton, .previousButton, .playbackButtons, .nextButton, .seekForwardButton]

    /// What is nearer than `gap` to something else or to the edge, in words; nil: nothing.
    private static func fault(_ now: Shown, gap: CGFloat = 4.4, edge: CGFloat = 2.9) -> String? {
        let whole = CGRect(origin: .zero, size: now.room.outer), ids = now.parts.keys.sorted { $0.rawValue < $1.rawValue }
        for (index, id) in ids.enumerated() {
            guard let part = now.parts[id], let own = now.frame(id) else { continue }
            func round(_ id: ElementID, _ frame: CGRect) -> CGRect {
                guard let insets = now.parts[id]?.style.background?.insets else { return frame }
                return frame.insetBy(dx: -insets.width, dy: -insets.height)
            }
            let frame = round(id, own)
            // (The words go to the widget's top and bottom, softly.)
            if !(id == .artwork && part.frame == part.slot.edges), !whole.insetBy(dx: edge, dy: id == .lyrics ? min(edge, 1.9) : edge).contains(frame) { return "\(now.name): \(id.rawValue) \(frame) in \(whole.size)" }
            for other in ids.dropFirst(index + 1) {
                guard let near = now.frame(other).map({ round(other, $0) }) else { continue }
                let off = max(near.minX - frame.maxX, frame.minX - near.maxX, near.minY - frame.maxY, frame.minY - near.maxY)
                let least = now.room.isRow && Set([id, other]) == [.trackInfo, .artist] ? 1.9 : gap
                if off < least { return "\(now.name): \(id.rawValue) \(frame) and \(other.rawValue) \(near), \(off) apart" }
            }
        }
        return nil
    }

    private static func cut(_ now: Shown) -> String? {
        for id in [ElementID.trackInfo, .artist] where now.parts[id] != nil && now.words[id]?.isEmpty == false {
            if let text = now.text(id), text.isCut { return "\(now.name): \(id.rawValue) cut at \(text.points) \(text.lines.map(\.text))" }
        }
        return nil
    }

    // MARK: Switched off, other shapes, other sizes

    /// Play is there whenever it is switched on, whatever else is not; nothing over anything.
    @Test(arguments: NowPlayingLayoutTests.scales) func playIsAlwaysThere(_ scale: IslandScale) {
        for options in WidgetLayoutTests.options(.nowPlaying) where options.contains(.playbackButtons) {
            for size in Self.sizes {
                let now = NowPlayingLayoutTests.shown(Self.long, NowPlayingLayoutTests.widget(size.width, size.height, options: options), scale)
                #expect(now.parts[.playbackButtons] != nil, "\(now.name): no Play")
                #expect(Self.fault(now) == nil && Self.cut(now) == nil, "\(Self.fault(now) ?? Self.cut(now) ?? "")")
            }
        }
    }

    /// A button of another shape or size has its room, and so has a text's background.
    @Test(arguments: ["capsule Play", "large Play", "small Play", "circles", "large sides", "symbols", "solid", "plates", "none", "no background, no cover"]) func looksHaveTheirRoom(_ look: String) {
        for scale in NowPlayingLayoutTests.scales {
            for size in Self.sizes {
                for song in [Self.halo, Self.long] {
                    var widget = NowPlayingLayoutTests.widget(size.width, size.height)
                    func set(_ ids: [ElementID], _ change: (inout ButtonLook) -> Void) {
                        for id in ids {
                            var look = widget.buttonLook(of: id)
                            change(&look)
                            widget.setButtonLook(look, of: id)
                        }
                    }
                    let sides: [ElementID] = [.previousButton, .nextButton]
                    switch look {
                    case "capsule Play": set([.playbackButtons]) { $0.shape = .capsule }
                    case "large Play": set([.playbackButtons]) { $0.size = 1.5 }
                    case "small Play": set([.playbackButtons]) { $0.size = 0.5 }
                    case "circles": set(sides) { $0.shape = .circle }
                    case "large sides": set(sides) { $0.size = 1.2 }
                    case "symbols": set(sides + [.playbackButtons]) { $0.material = .regular }
                    case "solid": set(sides + [.playbackButtons]) { $0.material = .solid }
                    case "plates":
                        for id in [ElementID.trackInfo, .artist] {
                            var style = widget.textStyle(of: id)
                            style.background = ElementBackground()
                            widget.setTextStyle(style, of: id)
                        }
                    case "none": widget.background = .none
                    default:
                        widget.background = .none
                        widget.options.remove(.artwork)
                    }
                    let now = NowPlayingLayoutTests.shown(song, widget, scale), isBare = widget.background == .none
                    #expect(now.parts[.playbackButtons] != nil && Self.fault(now, edge: isBare ? -0.01 : 2.9) == nil, "\(look) \(Self.fault(now, edge: isBare ? -0.01 : 2.9) ?? "\(now.name): no Play")")
                    #expect(Self.cut(now) == nil, "\(look) \(Self.cut(now) ?? "")")
                    let row = now.parts.filter { Self.buttons.contains($0.key) }.values
                    #expect(row.allSatisfy { abs($0.frame.midY - (row.first?.frame.midY ?? 0)) < 0.6 }, "\(look) \(now.name): not on one middle")
                }
            }
        }
    }

    /// Without its texts there is no hole in it: the parts one under the other are five points apart.
    @Test func noHoleWithoutTexts() {
        let options = IslandWidgetKind.nowPlaying.defaultOptions.subtracting([.trackInfo, .artist])
        for scale in NowPlayingLayoutTests.scales {
            let now = NowPlayingLayoutTests.shown(Self.halo, NowPlayingLayoutTests.widget(3, 3, options: options), scale)
            guard let cover = now.frame(.artwork), let line = now.frame(.progress), let play = now.frame(.playbackButtons) else { Issue.record("\(now.name)"); continue }
            #expect(abs(line.minY - cover.maxY - 5) < 1.01 && abs(play.minY - line.maxY - 5) < 1.01 && abs(cover.midX - now.room.outer.width / 2) < 1.01, "\(now.name): \(cover) \(line) \(play)")
        }
    }

    // MARK: What is played

    /// Names no one thought of: never cut, no sign left at an end, the artist readable.
    @Test func strangeNames() {
        let crowd = "Michael Jackson, Lionel Richie, Stevie Wonder, Paul Simon, Kenny Rogers, James Ingram, Tina Turner, Billy Joel, Diana Ross, Dionne Warwick, Willie Nelson & Al Jarreau"
        let songs = [Song(title: "We Are the World", artist: crowd), Song(title: "Halo", artist: crowd), Song(title: "Mozart: Requiem", artist: "Wiener Philharmoniker, Herbert von Karajan, Anna Tomowa-Sintow, Helga Müller Molinari, Vinson Cole & Paata Burchuladze"),
                     Song(title: "Screen_Recording_2026-12-23_at_15.27.41_final_export_v2.mov", artist: ""), Song(title: "my_long_file_name_without_spaces_recorded_on_tuesday.mp3", artist: "Sia"),
                     Song(title: "Supercalifragilisticexpialidocious", artist: "Julie Andrews"), Song(title: String(repeating: "a", count: 60), artist: "Sia"),
                     Song(title: "Dua Lipa - Levitating | Official Music Video", artist: "Dua Lipa"), Song(title: "Halo - Official Video", artist: "Beyoncé"),
                     Song(title: "Symphony No. 9 in D Minor, Op. 125 “Choral”: IV. Finale. Ode an die Freude: Presto – Allegro assai – Allegro assai vivace, alla marcia – Andante maestoso – Allegro energico", artist: "Sia"),
                     Song(title: "What Happens When Every Empire Falls at the Very Same Time, and Why Nobody Living Through It Ever Notices Until Much, Much Later (With a Historian Who Has Spent Forty Years on Exactly That)", artist: "Sia")]
        for song in songs {
            for size in Self.sizes {
                for scale in NowPlayingLayoutTests.scales {
                    let now = NowPlayingLayoutTests.shown(song, NowPlayingLayoutTests.widget(size.width, size.height), scale)
                    #expect(Self.cut(now) == nil && Self.fault(now) == nil, "\(Self.cut(now) ?? Self.fault(now) ?? "")")
                    let title = now.words[.trackInfo] ?? ""
                    #expect(title.last.map { !"|–—-:/ ".contains($0) } == true, "\(now.name): “\(title)”")
                    guard let artist = now.text(.artist), let name = now.text(.trackInfo) else { continue }
                    // (A title of a hundred words and more takes what there is.)
                    let least: CGFloat = title.count > 120 ? 4.5 : size.height == 1 ? 5.5 : 7
                    #expect(artist.points >= min(name.points, least) - 0.05, "\(now.name): \(artist.points) under \(name.points) \(artist.lines.map(\.text))")
                }
            }
        }
    }

    @Test func aTitleEndsInNoSign() {
        #expect(SongTitle.wordings("Halo - Official Video").last == "Halo" && SongTitle.wordings("Umbrella - ft. JAY-Z").last == "Umbrella")
        #expect(SongTitle.wordings("Dua Lipa - Levitating | Official Music Video", by: "Dua Lipa").last == "Levitating")
        let item = NowPlayingItem(title: "Live from Paris\r\nSecond  Night\u{2028}", artist: " ", album: "Paris\r2026", duration: 1, artworkData: nil, bundleIdentifier: nil)
        #expect(NowPlayingWidget.title(item) == "Live from Paris Second Night" && NowPlayingWidget.subtitle(item) == "Paris 2026")
    }

    // MARK: Moved by hand

    private static func edited(_ size: GridSize, _ song: Song) -> EditedParts { SharedTitlesTests.edited(SharedTitlesTests.widget(size), song) }

    /// As the board draws `widget` with `song`, on the island it was edited for.
    private static func drawn(_ widget: IslandWidget, _ song: Song) -> Shown { NowPlayingLayoutTests.shown(song, widget, .standard) }

    /// `widget` another size, as the board makes it.
    private static func resized(_ widget: IslandWidget, _ size: GridSize) -> IslandWidget {
        widget.landed(on: GridRect(column: widget.frame.column, row: widget.frame.row, width: size.width, height: size.height))
    }

    /// One small change at one size leaves every other size as tidy as it comes.
    @Test(arguments: [GridSize(width: 7, height: 3), GridSize(width: 5, height: 3), GridSize(width: 5, height: 2), GridSize(width: 6, height: 1), GridSize(width: 10, height: 3)]) func aSmallChangeKeepsTheGaps(_ made: GridSize) {
        for (id, move) in [(ElementID.trackInfo, CGSize(width: 0, height: -1)), (.trackInfo, CGSize(width: 4, height: 0)), (.artist, CGSize(width: 1, height: 0)), (.artist, CGSize(width: 0, height: 1))] {
            let widget = Self.edited(made, Self.halo).moving([id], by: move).widget
            for size in Self.sizes where size != made {
                for song in [Self.halo, Self.long, Self.magic] {
                    let now = Self.drawn(Self.resized(widget, size), song)
                    // (Moved four points nearer to the edge there, it may be as near to it here.)
                    let fault = Self.fault(now, gap: move.width > 1 ? 0.9 : 3.4, edge: move.width > 1 ? 0.9 : 2.9) ?? Self.cut(now)
                    #expect(fault == nil, "\(made) \(id.rawValue) \(move): \(fault ?? "")")
                }
            }
            #expect(Self.resized(Self.resized(widget, GridSize(width: 4, height: 2)), made).offsets == widget.offsets)
        }
    }

    /// A symbol sized with its button is as large at a size its widget is taken along to, on another island too.
    @Test func aSymbolGoesWithItsButton() throws {
        var widget = SharedTitlesTests.widget(GridSize(width: 7, height: 3))
        widget.scales[.nextButton] = ElementScale(x: 0.5, y: 1)
        var look = widget.buttonLook(of: .nextButton)
        look.iconScale = 1.8
        widget.setButtonLook(look, of: .nextButton)
        let room = WidgetLayoutTests.room(widget)
        (widget.designSize, widget.designPoints) = (widget.frame.size, room.outer)
        func points(_ widget: IslandWidget, _ scale: IslandScale) throws -> CGFloat {
            let part = try #require(WidgetPlacement.parts(of: widget, in: WidgetLayoutTests.room(widget, scale: scale)).first { $0.id == .nextButton })
            return WidgetButton.symbolPoints("forward.fill", in: part) / part.unit
        }
        let own = try points(widget, .standard)
        var wider = widget
        wider.frame.width = 8
        #expect(try abs(points(widget, .large) - own) < 0.01 && abs(points(widget, .compact) - own) < 0.01 && abs(points(wider, .standard) - own) < 0.01)
    }

    /// The other text switched off, one moved by hand stays where it was put, unless something else has the room.
    @Test(arguments: SharedTitlesTests.songs) func theOtherSwitchedMovesNothing(_ song: Song) throws {
        for size in TakenTextsTests.sizes {
            for (id, other) in [(ElementID.trackInfo, ElementID.artist), (.artist, .trackInfo)] {
                let moved = Self.edited(size, song).moving([id], by: CGSize(width: 2, height: 0)).widget, both = Self.drawn(moved, song)
                guard let was = both.frame(id) else { continue }
                var off = moved
                off.options.remove(other)
                let alone = Self.drawn(off, song)
                // (With the room to itself it may name more of its performers.)
                guard alone.words[id] == both.words[id], alone.parts[.artwork]?.frame == both.parts[.artwork]?.frame else { continue }
                let now = try #require(alone.frame(id))
                #expect(abs(now.minX - was.minX) < 0.01 && abs(now.minY - was.minY) < 0.01, "\(size) “\(song.title)” without \(other.rawValue): \(was) to \(now)")
            }
        }
    }

    /// The only text there is, moved a point: just that. Its letters are as large, and nothing else goes anywhere.
    @Test(arguments: SharedTitlesTests.songs + [halo, magic]) func aloneItOnlyMoves(_ song: Song) throws {
        for size in Self.sizes {
            for (id, other) in [(ElementID.trackInfo, ElementID.artist), (.artist, .trackInfo)] {
                var widget = SharedTitlesTests.widget(size)
                widget.options.remove(other)
                let edited = SharedTitlesTests.edited(widget, song), was = Self.drawn(widget, song), now = Self.drawn(edited.moving([id], by: CGSize(width: 1, height: 0)).widget, song)
                guard let before = was.text(id), let after = now.text(id) else { continue }
                #expect(abs(before.points - after.points) < 0.26 && before.lines.count == after.lines.count, "\(was.name) \(id.rawValue): \(before.points) then \(after.points)")
                for (part, frame) in was.parts.mapValues(\.frame) {
                    let there = now.parts[part]?.frame ?? .null, move: CGFloat = part == id ? 1 : 0
                    #expect(abs(there.minX - frame.minX - move) < 0.51 && abs(there.minY - frame.minY) < 0.51 && abs(there.width - frame.width) < 1.01, "\(was.name) \(id.rawValue) moved: \(part.rawValue) \(frame) to \(there)")
                }
            }
        }
    }

    /// Anything else switched, or a button of another shape or size, once a text was moved by hand: nothing comes over
    /// anything, everything is whole, and switched back it is all as it was.
    @Test(arguments: SharedTitlesTests.songs + [halo, magic, long]) func whatChangesRoundATextMovesIt(_ song: Song) {
        let switches: [ElementID] = [.artwork, .progress, .skipButtons, .seekButtons, .playbackButtons, .trackInfo, .artist]
        let looks: [(ElementID, (inout ButtonLook) -> Void)] = [(.playbackButtons, { $0.size = 1.5 }), (.playbackButtons, { $0.size = 1.2 }), (.playbackButtons, { $0.shape = .capsule }),
                                                                 (.previousButton, { $0.shape = .circle }), (.nextButton, { $0.size = 1.2 })]
        for size in Self.sizes {
            for (id, off) in [(ElementID.trackInfo, ElementID?.none), (.artist, nil), (.trackInfo, .artist), (.artist, .trackInfo)] {
                var widget = SharedTitlesTests.widget(size)
                if let off { widget.options.remove(off) }
                let own = SharedTitlesTests.edited(widget, song)
                guard own.parts[id] != nil else { continue }
                let moved = own.moving([id], by: CGSize(width: 1, height: 0)).widget, was = Self.drawn(moved, song)
                func check(_ what: String, _ change: (inout IslandWidget) -> Void, back: (inout IslandWidget) -> Void) {
                    var (after, plain) = (moved, widget)
                    change(&after)
                    change(&plain)
                    let now = Self.drawn(after, song), untouched = Self.drawn(plain, song)
                    // (Where the widget as it comes is as tight, so may this be.)
                    if let fault = Self.fault(now, gap: 0.9, edge: 1.9) ?? Self.cut(now), Self.fault(untouched, gap: 0.9, edge: 1.9) ?? Self.cut(untouched) == nil {
                        Issue.record("\(id.rawValue) moved, \(what): \(fault)")
                    }
                    // Written down there, it is drawn just so.
                    let written = Self.drawn(SharedTitlesTests.edited(after, song).taking([id]).widget, song)
                    for (part, frame) in now.parts.mapValues(\.frame) where part != .playbackButtons {
                        let there = written.parts[part]?.frame ?? .null
                        #expect(abs(there.minX - frame.minX) < 1.01 && abs(there.minY - frame.minY) < 1.01 && abs(there.width - frame.width) < 2.01, "\(now.name) \(id.rawValue) moved, \(what), taken: \(part.rawValue) \(frame) to \(there)")
                    }
                    back(&after)
                    #expect(Self.drawn(after, song).parts == was.parts, "\(was.name) \(id.rawValue) moved, \(what) and back")
                }
                for part in switches where part != id && part != off {
                    check("\(part.rawValue) switched") { $0.options.formSymmetricDifference([part]) } back: { $0.options.formSymmetricDifference([part]) }
                }
                for (index, (button, change)) in looks.enumerated() where was.parts[button] != nil {
                    let old = moved.buttonLooks[button]
                    check("\(button.rawValue) look \(index)") { widget in
                        var look = widget.buttonLook(of: button)
                        change(&look)
                        widget.setButtonLook(look, of: button)
                    } back: { $0.buttonLooks[button] = old }
                }
            }
        }
    }

    /// A background behind a text that was moved is no larger than its box was: over nothing, and in the widget.
    @Test(arguments: SharedTitlesTests.songs + [halo]) func aBackgroundStaysInItsBox(_ song: Song) throws {
        for size in Self.sizes {
            for id in [ElementID.trackInfo, .artist] {
                let own = Self.edited(size, song)
                guard own.parts[id] != nil else { continue }
                let moved = own.moving([id], by: CGSize(width: 0, height: size.height == 1 ? 0 : 1))
                for corners in ElementBackground.Corners.allCases {
                    let after = moved.styling(id) { $0.background = ElementBackground(corners: corners) }, now = Self.drawn(after.widget, song)
                    if let fault = Self.fault(now, gap: 0.9, edge: 1.9) ?? Self.cut(now), Self.fault(Self.drawn(moved.widget, song), gap: 0.9, edge: 1.9) == nil { Issue.record("\(id.rawValue) \(corners.rawValue): \(fault)") }
                    let back = after.styling(id) { $0.background = nil }
                    let was = try #require(moved.parts[id]).frame, there = try #require(back.parts[id]).frame
                    // (One too low for its background has the room the other gave it.)
                    #expect(there == was || was.height < 13 && there.insetBy(dx: -0.51, dy: -0.51).contains(was) && there.height < 14, "\(now.name) \(id.rawValue) \(corners.rawValue): \(String(describing: moved.parts[id]?.frame)) to \(String(describing: back.parts[id]?.frame))")
                }
            }
        }
    }

    /// And it stays off everything, with another song, at another size and with something else on the widget.
    @Test(arguments: SharedTitlesTests.songs + [halo, magic, long]) func aBackgroundGoesAlong(_ song: Song) {
        for (index, size) in Self.sizes.enumerated() {
            for id in [ElementID.trackInfo, .artist] {
                for corners in [ElementBackground.Corners.capsule, .rounded] {
                    let widget = Self.edited(size, Self.halo).moving([id], by: CGSize(width: 0, height: size.height == 1 ? 0 : 1)).styling(id) { $0.background = ElementBackground(corners: corners) }.widget
                    guard Self.fault(Self.drawn(widget, Self.halo), gap: 0.9, edge: 1.9) == nil else { continue }
                    func check(_ what: String, _ change: (inout IslandWidget) -> Void) {
                        var after = widget
                        change(&after)
                        let now = Self.drawn(after, song)
                        if let fault = Self.fault(now, gap: 0.9, edge: 1.9) ?? Self.cut(now) { Issue.record("\(size) \(id.rawValue) \(corners.rawValue), \(what): \(fault)") }
                    }
                    check("as it is") { _ in }
                    for part in [ElementID.artwork, .progress, .skipButtons] { check("\(part.rawValue) switched") { $0.options.formSymmetricDifference([part]) } }
                    for step in [1, 7, 13] {
                        let next = Self.sizes[(index + step) % Self.sizes.count]
                        check("at \(next)") { $0 = Self.resized($0, next) }
                    }
                }
            }
        }
    }

    /// A size set at one size of the widget is no more than that anywhere else: the title first, and the artist to be read.
    @Test(arguments: SharedTitlesTests.songs + [halo, magic, long]) func aSizeSetElsewhereComesSecond(_ song: Song) throws {
        for made in [GridSize(width: 7, height: 3), GridSize(width: 12, height: 3), GridSize(width: 6, height: 3), GridSize(width: 8, height: 2)] {
            for (id, points) in [(ElementID.artist, 13.0), (.artist, 17), (.trackInfo, 18), (.trackInfo, 23)] {
                let there = Self.edited(made, song).styling(id) { $0.size = points }.widget, set = Self.drawn(there, song)
                guard let first = set.text(.trackInfo), let second = set.text(.artist), second.points <= first.points,
                      id != .artist || CGFloat(points) <= set.parts[.trackInfo]?.text?.size ?? 0 else { continue }
                for size in Self.sizes where size != made {
                    let now = Self.drawn(Self.resized(there, size), song), own = Self.drawn(SharedTitlesTests.widget(size), song)
                    guard let title = now.text(.trackInfo), let artist = now.text(.artist), let plain = own.text(.artist) else { continue }
                    #expect(!title.isCut && !artist.isCut && artist.points <= title.points + 0.26, "\(made) \(id.rawValue) \(points): \(now.name) \(title.points) over \(artist.points)")
                    #expect(artist.points >= min(plain.points, 7.5) * 0.85, "\(made) \(id.rawValue) \(points): \(now.name) artist \(artist.points), \(plain.points) as it comes")
                    // Changed there by something else, it is as it was.
                    let next = Self.drawn(SharedTitlesTests.edited(now.widget, song).styling(id) { $0.isUnderlined = true }.widget, song)
                    #expect(abs((next.text(.trackInfo)?.points ?? 0) - title.points) < 0.51 && abs((next.text(.artist)?.points ?? 0) - artist.points) < 0.51, "\(made) \(id.rawValue) \(points): \(now.name) \(title.points)/\(artist.points) then \(next.text(.trackInfo)?.points ?? 0)/\(next.text(.artist)?.points ?? 0)")
                }
            }
        }
    }

    /// Moved while a song plays that needs it larger, a box is as large as it was set still.
    @Test func aBoxMovedIsAsItWasSet() throws {
        for size in [GridSize(width: 7, height: 3), GridSize(width: 5, height: 3), GridSize(width: 8, height: 2)] {
            let edited = Self.edited(size, Self.halo), frame = try #require(edited.outlines[.trackInfo])
            let small = edited.putting(.trackInfo, at: CGRect(x: frame.minX, y: frame.minY, width: 50, height: 18), isSized: true).widget
            let box = try #require(small.textStyle(of: .trackInfo).box)
            let playing = SharedTitlesTests.edited(small, Self.magic), was = Self.drawn(small, Self.magic)
            for moved in [playing.moving([.trackInfo], by: CGSize(width: 1, height: 0)), playing.moving([.artist], by: CGSize(width: 1, height: 0)), playing.taking([.trackInfo])] {
                #expect(moved.widget.textStyle(of: .trackInfo).box == box, "\(size): \(box) to \(String(describing: moved.widget.textStyle(of: .trackInfo).box))")
                let now = Self.drawn(moved.widget, Self.magic), points = try (#require(was.text(.trackInfo)).points, #require(now.text(.trackInfo)).points)
                #expect(abs(points.0 - points.1) < 1.01, "\(size): \(points)")
            }
        }
    }

    /// A size set on a text puts it over nothing it was not over.
    @Test(arguments: SharedTitlesTests.songs + [magic]) func aSizeSetCoversNothing(_ song: Song) {
        for size in TakenTextsTests.sizes {
            for first in [ElementID.trackInfo, .artist] where Self.edited(size, song).parts[first] != nil {
                let moved = Self.edited(size, song).moving([first], by: CGSize(width: 1, height: 0))
                for id in [ElementID.trackInfo, .artist] {
                    for points in [8.0, 10, 12, 14, 24] {
                        let after = moved.styling(id) { $0.size = points }
                        guard let frame = after.parts[id]?.frame else { continue }
                        for (other, part) in after.parts where other != id {
                            let was = moved.parts[id]!.frame.intersection(moved.parts[other]!.frame), now = frame.intersection(part.frame)
                            #expect(now.isNull || min(now.width, now.height) <= (was.isNull ? 0 : min(was.width, was.height)) + 0.51, "\(size) “\(song.title)” \(id.rawValue) at \(points): \(frame) over \(other.rawValue) \(part.frame)")
                        }
                    }
                }
            }
        }
    }

    /// One put back while the other keeps its place is off it.
    @Test(arguments: SharedTitlesTests.songs + [long]) func putBackItIsOffTheOther(_ song: Song) throws {
        for size in TakenTextsTests.sizes where size.height > 1 {
            for (id, other) in [(ElementID.trackInfo, ElementID.artist), (.artist, .trackInfo)] {
                let both = Self.edited(size, song).moving([other], by: CGSize(width: 1, height: 0)).moving([id], by: CGSize(width: 1, height: 0))
                for reset in [false, true] {
                    var widget = both.widget
                    if reset { widget.resetPart(id) } else { widget.putBack(id) }
                    let now = both.with(widget), here = try #require(now.parts[id]).frame, there = try #require(now.parts[other]).frame
                    #expect(there == both.parts[other]?.frame, "\(size) “\(song.title)”: \(other.rawValue) moved")
                    #expect(here.intersection(there).height < 0.01 || here.intersection(there).isNull, "\(size) “\(song.title)” \(id.rawValue): \(here) over \(there)")
                    #expect(now.fitted(id)?.isCut == false, "\(size) “\(song.title)” \(id.rawValue) cut")
                }
            }
        }
    }

    /// Moved a point, both texts have the words they had, as large.
    @Test(arguments: SharedTitlesTests.songs + [magic, orchestra, long]) func aMoveKeepsTheWords(_ song: Song) {
        for size in Self.sizes {
            let own = Self.edited(size, song), was = NowPlayingLayoutTests.shown(song, own.widget, .standard, keepsParts: true)
            for id in [ElementID.trackInfo, .artist] where own.parts[id] != nil {
                let now = Self.drawn(own.moving([id], by: CGSize(width: 1, height: 0)).widget, song)
                for text in [ElementID.trackInfo, .artist] {
                    guard let before = was.text(text), let after = now.text(text) else { continue }
                    #expect(was.words[text] == now.words[text] && abs(before.points - after.points) < 0.51, "\(was.name) \(id.rawValue) moved: “\(was.words[text] ?? "")” \(before.points) then “\(now.words[text] ?? "")” \(after.points)")
                }
            }
        }
    }

    /// What is typed is what is seen: too small for the text, the box stops where it is whole.
    @Test(arguments: SharedTitlesTests.songs + [magic, orchestra]) func whatIsTypedIsShown(_ song: Song) throws {
        for size in Self.sizes {
            for id in [ElementID.trackInfo, .artist] {
                for value: CGFloat in [6, 10, 20, 40, 70] {
                    for (after, isWidth) in [(Self.edited(size, song).sizing(id, width: value), true), (Self.edited(size, song).sizing(id, height: value), false)] {
                        guard let box = after.widget.textStyle(of: id).box, let frame = after.parts[id]?.frame else { continue }
                        #expect(abs(box.width - Double(frame.width)) < 0.51 && abs(box.height - Double(frame.height)) < 0.51, "\(size) “\(song.title)” \(id.rawValue) \(isWidth ? "width" : "height") \(value): \(box) drawn \(frame)")
                        #expect(after.fitted(id)?.isCut == false, "\(size) “\(song.title)” \(id.rawValue) \(value): cut in \(frame)")
                        // And with the song played to it again, all its performers offered.
                        let drawn = try #require(Self.drawn(after.widget, song).parts[id]).frame
                        #expect(abs(drawn.width - frame.width) < 0.51 && abs(drawn.height - frame.height) < 0.51, "\(size) “\(song.title)” \(id.rawValue) \(isWidth ? "width" : "height") \(value): \(frame) on the board \(drawn)")
                    }
                }
            }
        }
    }

    // MARK: The music stopped

    /// Arranged by hand, with Listen Again: inside the widget, and its words over nothing.
    @Test func listenAgainAfterAChange() throws {
        for scale in NowPlayingLayoutTests.scales {
            for size in Self.sizes {
                for id in [ElementID.trackInfo, .artist, .playbackButtons, .progress] {
                    let own = Self.edited(size, Self.halo)
                    guard own.parts[id] != nil else { continue }
                    let widget = own.moving([id], by: CGSize(width: 1, height: 0)).widget
                    let free = NowPlayingWidget.idleRoom(WidgetLayoutTests.room(widget, scale: scale), again: true), idle = NowPlayingWidget.idle(widget, in: free)
                    let room = SongTexts.fit("Bohemian Rhapsody", artist: "Queen", of: idle, in: free), parts = WidgetPlacement.parts(of: idle, in: room)
                    let whole = room.bounds.insetBy(dx: -room.padding, dy: -room.padding), button = try #require(parts.first { $0.id == .playbackButtons }).frame
                    for part in parts {
                        #expect(whole.insetBy(dx: -0.5, dy: -0.5).contains(part.frame), "\(size) \(scale.rawValue) \(id.rawValue) moved: \(part.id.rawValue) \(part.frame) in \(whole)")
                        if part.id != .playbackButtons { #expect(!part.frame.intersects(button.insetBy(dx: 0.51, dy: 0.51)), "\(size) \(scale.rawValue) \(id.rawValue) moved: \(part.id.rawValue) \(part.frame) under \(button)") }
                    }
                }
            }
        }
    }

    // MARK: Short titles, and one text at a time

    /// However short, a title is hardly larger than the artist, and both stand in the boxes any other short song has.
    @Test(arguments: NowPlayingLayoutTests.scales) func aShortTitleIsNoPoster(_ scale: IslandScale) throws {
        let songs = [Self.halo, Song(title: "DIE TRYING", artist: "Drake"), Song(title: "all of me", artist: "21 Savage"), Song(title: "I", artist: "U2")]
        for size in Self.sizes {
            for off: Set<ElementID> in [[], [.progress], [.artwork], [.skipButtons], [.progress, .playbackButtons, .skipButtons]] {
                var boxes: [ElementID: CGRect] = [:]
                for song in songs {
                    let now = NowPlayingLayoutTests.shown(song, NowPlayingLayoutTests.widget(size.width, size.height, options: IslandWidgetKind.nowPlaying.defaultOptions.subtracting(off)), scale)
                    guard let title = now.text(.trackInfo), let artist = now.text(.artist) else { continue }
                    // (One too narrow for its artist has that smaller.)
                    let most = max(artist.points, now.parts[.artist]?.text?.size ?? 0)
                    #expect(title.points >= artist.points && title.points <= max(most * 1.16, most + 1.5), "\(now.name): \(title.points) over \(artist.points)")
                    #expect(title.points <= 26, "\(now.name): \(title.points)")
                    for id in [ElementID.trackInfo, .artist] {
                        #expect(boxes[id] == nil || boxes[id] == now.frame(id), "\(now.name): \(id.rawValue) in \(String(describing: now.frame(id))), not \(String(describing: boxes[id]))")
                        boxes[id] = now.frame(id)
                    }
                }
            }
        }
    }

    /// The buttons beside Play are never bars.
    @Test func theSideButtonsAreCapsules() {
        for size in Self.sizes {
            let now = NowPlayingLayoutTests.shown(Self.halo, NowPlayingLayoutTests.widget(size.width, size.height))
            for id in [ElementID.previousButton, .nextButton] {
                guard let frame = now.frame(id) else { continue }
                #expect(frame.width <= frame.height * 1.6, "\(now.name): \(frame)")
            }
        }
    }

    /// One text made lower, taller, narrower, larger, bold…: the other keeps its letters and its place — also where the boxes were
    /// made while another song played.
    @Test(arguments: SharedTitlesTests.songs + [halo, magic, orchestra, Song(title: "DIE TRYING", artist: "PARTYNEXTDOOR, Drake & Yebba")]) func theOtherIsLeftAlone(_ song: Song) throws {
        for size in [GridSize(width: 7, height: 3), GridSize(width: 5, height: 3), GridSize(width: 4, height: 3), GridSize(width: 10, height: 3), GridSize(width: 5, height: 2), GridSize(width: 8, height: 2), GridSize(width: 6, height: 1)] {
            let fresh = Self.edited(size, song), before = Self.edited(size, Self.halo)
            var starts = [("as it comes", fresh)]
            if let frame = before.outlines[.trackInfo] {
                let lower = before.putting(.trackInfo, at: CGRect(x: frame.minX, y: frame.minY, width: frame.width, height: max((frame.height * 0.6).rounded(), 9)), isSized: true)
                starts.append(("made with Halo", SharedTitlesTests.edited(lower.widget, song)))
            }
            for (what, start) in starts {
                for (id, other) in [(ElementID.trackInfo, ElementID.artist), (.artist, .trackInfo)] {
                    guard let frame = start.outlines[id], let near = start.exact[other], let was = start.fitted(other) else { continue }
                    func check(_ how: String, _ next: EditedParts) {
                        guard let own = next.exact[id], let now = next.fitted(other), let there = next.exact[other] else { return }
                        // (In its way, or on it before: it gives way.)
                        guard own.maxY + 1 <= near.minY || own.minY - 1 >= near.maxY || own.maxX <= near.minX || own.minX >= near.maxX else { return }
                        #expect(abs(now.points - was.points) < 0.01 && now.lines.map(\.text) == was.lines.map(\.text), "\(size) \(song.title), \(what), \(id.rawValue) \(how): \(other.rawValue) \(was.points) then \(now.points)")
                        if start.widget.isSetApart(other) { #expect(abs(there.minY - near.minY) < 1.01 && abs(there.height - near.height) < 1.01, "\(size) \(song.title), \(what), \(id.rawValue) \(how): \(other.rawValue) \(near) then \(there)") }
                    }
                    for height in stride(from: frame.height - 1, through: 8, by: -3) { check("\(height) tall", start.sizing(id, height: height)) }
                    // (Step by step, as a handle is dragged.)
                    var step = start
                    for height in stride(from: frame.height - 2, through: 10, by: -4) { step = step.sizing(id, height: height); check("down to \(height)", step) }
                    for share in [0.8, 0.5] { check("\(share) wide", start.sizing(id, width: (frame.width * share).rounded())) }
                    // (One smaller than that by itself takes the room it needs.)
                    if let own = start.fitted(id), own.points >= 9 { check("9 pt", start.styling(id) { $0.size = 9 }) }
                    check("bold", start.styling(id) { $0.isBold.toggle() })
                    check("one line", start.styling(id) { $0.maxLines = 1 })
                    check("italic", start.styling(id) { $0.isItalic = true })
                }
            }
        }
    }
}
