import CoreGraphics
import Foundation
import Testing
@testable import NotchIslandKit

/// Every kind arranged in Customize and taken to every size it has: whole there, in line as it was — and back at its own
/// size exactly what was set.
@MainActor struct WidgetResizeTests {
    static func at(_ widget: IslandWidget, _ width: Int, _ height: Int) -> IslandWidget {
        widget.landed(on: GridRect(column: 0, row: BoardGrid.standard.rows - height, width: width, height: height))
    }

    static func parts(_ widget: IslandWidget) -> [ElementID: PlacedPart] {
        Dictionary(uniqueKeysWithValues: WidgetPlacement.parts(of: widget, in: WidgetLayoutTests.room(widget)).map { ($0.id, $0) })
    }

    static func sizes(_ kind: IslandWidgetKind) -> [GridSize] {
        let lower = kind.minimumSize, upper = kind.maximumSize
        return (lower.height...upper.height).flatMap { height in (lower.width...upper.width).map { GridSize(width: $0, height: height) } }
    }

    /// The widget as it comes with one of its parts moved, sized or given a box, each in turn; and with all of them moved.
    static func arranged(_ kind: IslandWidgetKind) -> [(name: String, widget: IslandWidget)] {
        let size = kind.defaultSize, plain = at(WidgetPlacementTests.widget(kind), size.width, size.height)
        let edited = GestureModelTests.edited(plain), outer = edited.room.outer
        var result: [(String, IslandWidget)] = []
        for (id, frame) in edited.frames.sorted(by: { $0.key.rawValue < $1.key.rawValue }) where !plain.isFixed(id) {
            guard let part = edited.parts[id] else { continue }
            let toMiddle = CGSize(width: frame.midX > outer.width / 2 ? -4 : 4, height: frame.midY > outer.height / 2 ? -3 : 3)
            result.append(("\(id.rawValue) moved", edited.moving([id], by: toMiddle).widget))
            if part.text != nil {
                result.append(("\(id.rawValue) larger", edited.styling(id) { $0.size = Double((part.text?.size ?? 12) * 1.15).rounded() }.widget))
                result.append(("\(id.rawValue) boxed", edited.putting(id, at: frame.insetBy(dx: 2, dy: -1), isSized: true).widget))
            } else {
                result.append(("\(id.rawValue) sized", edited.putting(id, at: frame.insetBy(dx: 2, dy: 2), isSized: true).widget))
            }
        }
        if edited.frames.count > 1 { result.append(("all moved", edited.moving(Set(edited.frames.keys), by: CGSize(width: 0, height: -2)).widget)) }
        return result.filter { $0.1 != plain }
    }

    private static func anchor(_ part: PlacedPart) -> CGFloat? {
        guard let text = part.text else { return nil }
        return switch part.style.alignment ?? text.alignment {
        case .leading, .justified: part.frame.minX
        case .center: part.frame.midX
        case .trailing: part.frame.maxX
        }
    }

    private static func over(_ a: PlacedPart, _ b: PlacedPart, _ room: WidgetRoom) -> CGFloat {
        let both = WidgetPlacement.trimmed(a, in: room).frame.intersection(WidgetPlacement.trimmed(b, in: room).frame)
        return both.isNull ? 0 : min(both.width, both.height)
    }

    /// At no size is a part over another, out of the widget, or off the line it stood in, that was not so where it was
    /// arranged, or is so in the widget as it comes.
    @Test(arguments: IslandWidgetKind.allCases) func staysTogetherAtEverySize(_ kind: IslandWidgetKind) {
        let plain = WidgetPlacementTests.widget(kind), own = Dictionary(uniqueKeysWithValues: Self.sizes(kind).map { ($0, Self.parts(Self.at(plain, $0.width, $0.height))) })
        for (name, widget) in Self.arranged(kind) {
            let made = Self.parts(widget), room = WidgetLayoutTests.room(widget)
            for size in Self.sizes(kind) where size != widget.frame.size {
                let there = Self.at(widget, size.width, size.height), roomThere = WidgetLayoutTests.room(there), now = Self.parts(there), comes = own[size] ?? [:]
                let outer = roomThere.bounds.insetBy(dx: -roomThere.padding - 1.1, dy: -roomThere.padding - 1.1)
                let what = "\(kind.rawValue) \(name), to \(size.width)×\(size.height)"
                #expect(Set(now.keys) == Set(comes.keys), "\(what): \(now.keys.map(\.rawValue).sorted())")
                let list = now.values.sorted { $0.id.rawValue < $1.id.rawValue }
                for (index, part) in list.enumerated() {
                    let wasOut = made[part.id].map { !room.bounds.insetBy(dx: -room.padding - 0.5, dy: -room.padding - 0.5).contains(WidgetPlacement.trimmed($0, in: room).frame) } ?? false
                    #expect(wasOut || outer.contains(WidgetPlacement.trimmed(part, in: roomThere).frame), "\(what): \(part.id.rawValue) \(part.frame) in \(roomThere.size)")
                    for other in list.dropFirst(index + 1) {
                        let was = made[part.id].flatMap { a in made[other.id].map { Self.over(a, $0, room) } } ?? 0
                        let its = comes[part.id].flatMap { a in comes[other.id].map { Self.over(a, $0, roomThere) } } ?? 0
                        let far = Self.over(part, other, roomThere)
                        #expect(far <= max(was * 1.6, its) + 1.5, "\(what): \(part.id.rawValue) \(far) over \(other.id.rawValue)")
                        // In one line as it comes there, and where it was arranged: in line.
                        guard let a = Self.anchor(part), let b = Self.anchor(other), let ownA = comes[part.id].flatMap(Self.anchor), let ownB = comes[other.id].flatMap(Self.anchor),
                              let madeA = made[part.id].flatMap(Self.anchor), let madeB = made[other.id].flatMap(Self.anchor), abs(ownA - ownB) < 1 else { continue }
                        #expect(abs(a - b) <= max(abs(madeA - madeB), 0.5) + 0.6, "\(what): \(part.id.rawValue) and \(other.id.rawValue) \(a - b) out of line")
                    }
                }
            }
        }
    }

    /// Resized, changed there, and resized back: each part exactly where it was put, whatever was set elsewhere.
    @Test(arguments: IslandWidgetKind.allCases) func isAsItWasLeftBackAtItsSize(_ kind: IslandWidgetKind) {
        for (name, widget) in Self.arranged(kind) {
            let made = Self.parts(widget), own = widget.frame.size
            for size in Self.sizes(kind) where size != own {
                #expect(Self.at(Self.at(widget, size.width, size.height), own.width, own.height) == widget.landed(on: Self.at(widget, own.width, own.height).frame), "\(kind.rawValue) \(name)")
                // A part put elsewhere there.
                var there = Self.at(widget, size.width, size.height)
                let room = WidgetLayoutTests.room(there)
                guard let part = WidgetPlacement.parts(of: there, in: room).first(where: { !there.isFixed($0.id) }) else { continue }
                WidgetPlacement.set(part.id, to: part.frame.offsetBy(dx: 5, dy: -4), in: &there, room: room)
                let left = Self.parts(there), back = Self.at(there, own.width, own.height), again = Self.at(back, size.width, size.height)
                #expect(Self.parts(back).mapValues(\.frame) == made.mapValues(\.frame), "\(kind.rawValue) \(name), by \(size.width)×\(size.height)")
                #expect(Self.parts(again).mapValues(\.frame) == left.mapValues(\.frame), "\(kind.rawValue) \(name), \(size.width)×\(size.height) once more")
            }
        }
    }

    /// A widget nobody arranged is at each size as it comes there, wherever it was before.
    @Test(arguments: IslandWidgetKind.allCases) func anUntouchedOneIsAsItComes(_ kind: IslandWidgetKind) {
        for size in Self.sizes(kind) {
            var fresh = IslandWidget(kind: kind, frame: Self.at(WidgetPlacementTests.widget(kind), size.width, size.height).frame, options: kind.defaultOptions)
            var been = WidgetPlacementTests.widget(kind)
            for step in Self.sizes(kind).prefix(3) + [size] { been = Self.at(been, step.width, step.height) }
            (fresh.id, been.id) = (.legacy(kind), .legacy(kind))
            // (It knows the size it had last.)
            (been.designSize, been.designPoints) = (nil, nil)
            #expect(fresh == been, "\(kind.rawValue) \(size.width)×\(size.height)")
        }
    }

    // MARK: What each size keeps

    private func title(_ change: (inout TextStyle) -> Void, _ widget: inout IslandWidget) {
        var style = widget.textStyle(of: .trackInfo)
        change(&style)
        widget.setTextStyle(style, of: .trackInfo)
    }

    /// Colours and type are the widget's at every size; places and sizes each size's own.
    @Test func looksAreSharedPlacesAreNot() {
        var widget = Self.at(WidgetPlacementTests.widget(.nowPlaying), 7, 3)
        WidgetPlacement.set(.nextButton, to: Self.parts(widget)[.nextButton]!.frame.offsetBy(dx: 6, dy: -2), in: &widget, room: WidgetLayoutTests.room(widget))
        let place = Self.parts(widget)[.nextButton]?.frame
        var there = Self.at(widget, 5, 2)
        let room = WidgetLayoutTests.room(there)
        there = WidgetPlacement.rebased(there, in: room)
        title({ ($0.color, $0.isItalic, $0.size) = (.custom(.rgb(1, 0, 0)), true, 11) }, &there)
        let back = Self.at(there, 7, 3), style = back.textStyle(of: .trackInfo)
        #expect(style.color == .custom(.rgb(1, 0, 0)) && style.isItalic && style.size == nil)
        #expect(Self.parts(back)[.nextButton]?.frame == place)
        #expect(Self.at(back, 5, 2).textStyle(of: .trackInfo).size == 11)
    }

    /// Stored and read, it still knows how it was arranged at each size; no more of them than it keeps.
    @Test func everySizeIsStored() throws {
        var widget = WidgetPlacementTests.widget(.nowPlaying)
        for (index, size) in Self.sizes(.nowPlaying).enumerated() {
            widget = Self.at(widget, size.width, size.height)
            let room = WidgetLayoutTests.room(widget)
            guard let part = WidgetPlacement.parts(of: widget, in: room).first(where: { $0.id == .trackInfo }) else { continue }
            WidgetPlacement.set(part.id, to: part.slot.frame.offsetBy(dx: CGFloat(index % 5) + 1, dy: 0), in: &widget, room: room)
        }
        #expect(widget.arrangements.count == WidgetArrangement.limit)
        let read = try JSONDecoder().decode(IslandWidget.self, from: JSONEncoder().encode(widget))
        #expect(read == widget)
        for kept in widget.arrangements {
            #expect(Self.parts(Self.at(read, kept.size.width, kept.size.height)).mapValues(\.frame) == Self.parts(Self.at(widget, kept.size.width, kept.size.height)).mapValues(\.frame))
        }
    }

    /// The board and Undo: a corner dragged out and back leaves the widget as it was.
    @Test func theBoardTakesItThereAndBack() throws {
        var widget = Self.at(WidgetPlacementTests.widget(.battery), 2, 2)
        widget.frame = GridRect(column: 0, row: 0, width: 2, height: 2)
        let first = try #require(Self.parts(widget).keys.sorted { $0.rawValue < $1.rawValue }.first)
        WidgetPlacement.set(first, to: Self.parts(widget)[first]!.frame.offsetBy(dx: 3, dy: 2), in: &widget, room: WidgetLayoutTests.room(widget))
        var board = WidgetBoard(widgets: [widget])
        for (width, height) in [(4, 2), (3, 1), (2, 1), (2, 2)] {
            let isDone = board.setFrame(GridRect(column: 0, row: 0, width: width, height: height), for: widget.id)
            #expect(isDone, "\(width)×\(height)")
        }
        let back = try #require(board.widget(widget.id))
        #expect(Self.parts(back).mapValues(\.frame) == Self.parts(widget).mapValues(\.frame))
    }
}

/// A title said shorter where its room is little.
struct SongTitleTests {
    @Test func onlyWhatSaysNothingOfTheSongIsLeftOut() {
        #expect(SongTitle.wordings("I Was Made For Lovin' You (from The Fall Guy) - Orchestral Version").last == "I Was Made For Lovin' You")
        #expect(SongTitle.wordings("Under Pressure - Remastered 2011").last == "Under Pressure")
        for title in ["Hula Girl", "(I Can't Get No) Satisfaction", "Shut Up and Drive / Umbrella", "Live and Let Die", "Mambo No. 5 (A Little Bit of...)"] {
            #expect(SongTitle.wordings(title) == [title], "\(SongTitle.wordings(title))")
        }
        #expect(SongTitle.wordings("Remastered") == ["Remastered"] && SongTitle.wordings("") == [""])
    }

    /// A video names the performer first: the song is what is left, never the performer alone.
    @Test(arguments: [
        ("Luis Fonsi - Despacito ft. Daddy Yankee", "LuisFonsiVEVO", "Despacito"), ("Queen – Radio Ga Ga (Official Video)", "Queen Official", "Radio Ga Ga"),
        ("Mark Ronson - Uptown Funk (Official Video) ft. Bruno Mars", "MarkRonsonVEVO", "Uptown Funk"), ("R. Kelly - Ignition Remix", "R. Kelly", "Ignition Remix"),
        ("The Weeknd - Blinding Lights (Official Audio)", "The Weeknd", "Blinding Lights"), ("Oasis - Live Forever", "Oasis", "Live Forever"),
        ("Simon & Garfunkel - The Sound of Silence (from The Concert in Central Park)", "Simon & Garfunkel", "The Sound of Silence"),
        ("Coldplay - Yellow", "Some Uploader", "Coldplay - Yellow"), ("Luis Fonsi - Despacito ft. Daddy Yankee", "", "Luis Fonsi - Despacito"),
    ])
    func theSongIsNeverLeftOut(_ title: String, _ artist: String, _ song: String) {
        #expect(SongTitle.wordings(title, by: artist).last == song, "\(SongTitle.wordings(title, by: artist))")
    }

    /// Words of an addition in a song's own name are that name's.
    @Test(arguments: ["With or Without You", "Alone with Me", "Live Forever", "Live Like You Were Dying", "Letters from Home", "Radio Ga Ga", "Video Killed the Radio Star",
                      "Straight from the Heart", "Walk On - Don't Look Back", "Don't You (Forget About Me)"])
    func aNameIsNoAddition(_ title: String) {
        #expect(SongTitle.wordings(title, by: "Somebody") == [title], "\(SongTitle.wordings(title, by: "Somebody"))")
    }

    /// The whole title first, each after it shorter.
    @Test(arguments: ["Hotel California - Live On MTV, 1994", "残酷な天使のテーゼ (Director's Edit Version)", "A (feat. B) [Deluxe Edition] - 2011 Remaster"])
    func eachIsShorter(_ title: String) {
        let ways = SongTitle.wordings(title)
        #expect(ways.first == title && ways.allSatisfy { !$0.isEmpty })
        #expect(zip(ways, ways.dropFirst()).allSatisfy { $0.count > $1.count })
    }
}

/// Where the playback line and its times are in their room.
struct ScrubberPlacesTests {
    @Test func theTimesAreUnderTheLineAtEveryHeight() {
        for height in stride(from: CGFloat(22), through: 60, by: 1) {
            let places = ScrubberPlaces(height: height)
            #expect(places.line - 3 >= -0.01 && places.times >= places.line + 3 + 3.9, "\(height): \(places)")
            #expect(places.times + LayoutKit.band(10) <= height + 0.01, "\(height): \(places)")
        }
    }
}
