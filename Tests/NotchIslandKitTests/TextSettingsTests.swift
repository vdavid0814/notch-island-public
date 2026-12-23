import CoreGraphics
import Foundation
import Testing
@testable import NotchIslandKit

/// A text's settings in Customize, over every kind of widget: a number set is the number shown, a size set is the
/// size drawn, and nothing else moves.
@MainActor struct TextSettingsTests {
    /// Every text of `kind` with something to read in it: figures their widest reading, others a title of two words.
    static func edited(_ kind: IslandWidgetKind) -> EditedParts {
        let widget = WidgetPlacementTests.widget(kind)
        let texts = WidgetPlacement.parts(of: widget, in: WidgetLayoutTests.room(widget)).reduce(into: [ElementID: String]()) { texts, part in
            if let slot = part.text { texts[part.id] = slot.hasEvenDigits ? slot.widest ?? "88" : "Bohemian Rhapsody" }
        }
        return EditedPartsTests.edited(widget, texts: texts)
    }

    static func texts(_ edited: EditedParts) -> [ElementID] { edited.parts.values.filter { $0.text != nil }.map(\.id).sorted { $0.rawValue < $1.rawValue } }

    /// Set larger, a text grows to the side it is free on: its first letter stays where it stood, off the cover or
    /// the symbol beside it.
    @Test(arguments: IslandWidgetKind.allCases) func aLargerTextStaysInItsPlace(_ kind: IslandWidgetKind) throws {
        let edited = Self.edited(kind)
        for id in Self.texts(edited) where !edited.widget.isFixed(id) {
            let slot = try #require(edited.parts[id]?.text), before = try #require(edited.exact[id])
            for size in [slot.size * 1.3, slot.size * 2] {
                let after = try #require(edited.styling(id) { $0.size = Double(size) }.exact[id])
                let move: CGFloat = switch slot.alignment {
                case .leading, .justified: after.minX - before.minX
                case .center: after.midX - before.midX
                case .trailing: after.maxX - before.maxX
                }
                #expect(abs(move) < 1.5, "\(kind) \(id.rawValue) at \(size): \(before) then \(after)")
            }
        }
    }

    /// The number typed is the number it has; a larger frame never makes the letters smaller, and the frame it had
    /// leaves them as they are.
    @Test(arguments: IslandWidgetKind.allCases) func aNumberTypedIsTheNumberShown(_ kind: IslandWidgetKind) throws {
        let edited = Self.edited(kind)
        for id in Self.texts(edited) where !edited.widget.isFixed(id) {
            let frame = try #require(edited.outlines[id]), fitted = try #require(edited.fitted(id)), points = fitted.points
            // (One too long for its room is cut there: that says nothing.)
            guard !fitted.isCut else { continue }
            for more: CGFloat in [0, 1, 10] {
                let wider = edited.sizing(id, width: frame.width + more), taller = edited.sizing(id, height: frame.height + more)
                #expect(wider.outlines[id]?.width == frame.width + more && taller.outlines[id]?.height == frame.height + more, "\(kind) \(id.rawValue) +\(more)")
                for after in [wider, taller] {
                    let now = try #require(after.fitted(id)?.points)
                    #expect(now >= points - 0.5, "\(kind) \(id.rawValue) +\(more): \(points) then \(now)")
                }
            }
        }
    }

    /// Now Playing's title is as large as its room lets it be: set larger still, it is whole all the same, and off the artist; smaller,
    /// the artist stays as it is.
    @Test func aTextOnTwoLinesIsNeverCut() throws {
        let widget = WidgetPlacementTests.widget(.nowPlaying, GridSize(width: 7, height: 3))
        let edited = EditedPartsTests.edited(widget, texts: [.trackInfo: "I Was Made For Lovin' You (from The Fall Guy)", .artist: "YUNGBLUD"])
        #expect(try #require(edited.fitted(.trackInfo)).lines.count == 2)
        let was = try #require(edited.fitted(.artist)).points
        for size in [8.0, 12, 18, 24, 40] {
            let after = edited.styling(.trackInfo) { $0.size = size }, title = try #require(after.fitted(.trackInfo)), artist = try #require(after.fitted(.artist))
            #expect(!title.isCut && !artist.isCut && title.points <= CGFloat(size) && artist.points <= was + 0.01, "\(size): \(title.points), \(artist.points)")
            #expect(try #require(after.exact[.trackInfo]).maxY + 4.9 <= #require(after.exact[.artist]).minY)
        }
    }

    /// Put Back: its place and its size, whatever set them, the look kept.
    @Test func putsBackItsSize() {
        let edited = EditedPartsTests.nowPlaying
        var widget = edited.styling(.trackInfo) { ($0.size, $0.isBold) = (30, true) }.moving([.trackInfo], by: CGSize(width: 4, height: 6)).widget
        #expect(widget.isMoved(.trackInfo))
        widget.putBack(.trackInfo)
        #expect(!widget.isMoved(.trackInfo) && widget.textStyle(of: .trackInfo).isBold && edited.with(widget).frames[.trackInfo]?.origin == edited.frames[.trackInfo]?.origin)
        // Only its size set: that is something to put back too.
        #expect(edited.styling(.artist) { $0.size = 9 }.widget.isMoved(.artist))
    }

    /// Cut, without a size of its own: as large as the box gives a short text, a longer one cut there; Auto changes
    /// nothing about it.
    @Test func cutsAtTheBoxsSize() throws {
        let boxed = EditedPartsTests.edited(EditedPartsTests.nowPlaying.widget, texts: [.trackInfo: "Halo"]).sizing(.trackInfo, width: 160, height: 34)
        let cut = boxed.styling(.trackInfo) { $0.overflow = .truncate }
        #expect(cut.fitted(.trackInfo)?.points == boxed.fitted(.trackInfo)?.points)
        let part = try #require(cut.parts[.trackInfo]), long = WidgetText.fitted(part, text: "Every Little Thing She Does Is Magic, All of It")
        #expect(long.isCut && long.points == cut.fitted(.trackInfo)?.points)
    }

    /// A figure is never cut: a title's look pasted on it neither.
    @Test func aFigureIsNeverCut() {
        let slot = TextSlot.value(20, widest: "+88.8W")
        var style = TextStyle.plain
        (style.size, style.overflow) = (30, .truncate)
        let fitted = TextFit.fit("+42.6W", in: CGSize(width: 50, height: 24), style: style, slot: slot, isBox: false)
        #expect(!fitted.isCut && fitted.lines.first?.isCut == false && fitted.points < 30)
    }

    /// A look pasted with a size gets the room for it, as the slider gives it.
    @Test func aPastedSizeHasItsRoom() throws {
        let edited = EditedPartsTests.nowPlaying.sizing(.artist, width: 60, height: 14)
        var widget = edited.widget
        let source = EditedPartsTests.nowPlaying.styling(.trackInfo) { $0.size = 22 }.widget
        #expect(widget.paste(.trackInfo, from: source, onto: [.artist]) == .styled)
        let pasted = edited.with(widget).styling(.artist) { _ in }
        #expect(abs((pasted.fitted(.artist)?.points ?? 0) - 22) <= 0.25, "\(String(describing: pasted.fitted(.artist)?.points))")
    }

    /// A text in a box, its widget made narrower: as readable as it would be without one.
    @Test func aBoxKeepsItsTextReadable() throws {
        let start = EditedPartsTests.edited(WidgetPlacementTests.widget(.wifi, GridSize(width: 4, height: 1)), texts: [.controlName: "Wi-Fi"])
        var widget = start.boxing(.controlName).widget
        widget.frame.width = 2
        let edited = EditedPartsTests.edited(widget, texts: [.controlName: "Wi-Fi"])
        #expect((edited.fitted(.controlName)?.points ?? 0) >= 9, "\(String(describing: edited.fitted(.controlName)))")
    }

    /// Lines and a size, whichever is set first: whole in a widget that is as tall as one of them.
    @Test func linesAndSizeInEitherOrder() {
        let start = EditedPartsTests.edited(WidgetPlacementTests.widget(.wifi, GridSize(width: 3, height: 1)), texts: [.controlName: "Wi-Fi"]).boxing(.controlName)
        let first = start.styling(.controlName) { $0.maxLines = 2 }.styling(.controlName) { $0.size = 20 }
        let second = start.styling(.controlName) { $0.size = 20 }.styling(.controlName) { $0.maxLines = 2 }
        for edited in [first, second] {
            #expect(edited.fitted(.controlName)?.isCut == false && edited.fitted(.controlName)?.points == 20, "\(String(describing: edited.fitted(.controlName)))")
        }
    }

    /// Only opened in Customize (written down in the points of the size it has), a widget looks the same: a text set to be cut too.
    @Test func openingChangesNothing() throws {
        var widget = EditedPartsTests.edited(WidgetPlacementTests.widget(.wifi, GridSize(width: 3, height: 1)), texts: [.controlName: "Wi-Fi", .controlStatus: "On"])
            .styling(.controlName) { $0.overflow = .truncate }.moving([.controlStatus], by: CGSize(width: 3, height: 0)).widget
        widget.frame.height = 2
        let room = WidgetLayoutTests.room(widget)
        let before = WidgetPlacement.parts(of: widget, in: room), after = WidgetPlacement.parts(of: WidgetPlacement.rebased(widget, in: room), in: room)
        for (old, new) in zip(before, after) where old.text != nil {
            #expect(WidgetText.fitted(old, text: "Do Not Disturb Mode") == WidgetText.fitted(new, text: "Do Not Disturb Mode"), "\(old.id.rawValue)")
        }
    }

    /// A damaged board is put right, not the app stopped at every start.
    @Test func damagedNumbersAreHarmless() throws {
        var style = TextStyle.plain
        style.box = TextStyle.BoxSize(width: 100, height: 1e300)
        style.sanitize()
        #expect(TextFit.fit("Title", in: CGSize(width: style.box!.width, height: style.box!.height), style: style, slot: .name(14), isBox: true).lines.count == 1)
        let rect = try JSONDecoder().decode(GridRect.self, from: Data(#"{"column":9223372036854775807,"row":-9223372036854775808,"width":2,"height":1}"#.utf8))
        #expect(rect.maxColumn > rect.column && rect.size == GridSize(width: 2, height: 1))
        #expect(try JSONDecoder().decode(GridRect.self, from: JSONEncoder().encode(GridRect(column: 3, row: 1, width: 4, height: 2))) == GridRect(column: 3, row: 1, width: 4, height: 2))
    }

    /// A figure of zeros after another as long is still zeros (they are measured once, whichever their digits).
    @Test(arguments: [("5:00", "0:00"), ("7%", "0%"), ("23:59", "00:00")]) func zerosStayZeros(_ first: String, _ second: String) {
        let slot = TextSlot(size: 24.5, weight: .regular, hasEvenDigits: true), size = CGSize(width: 123.5, height: 40)
        for text in [first, second] {
            #expect(TextFit.fit(text, in: size, style: .plain, slot: slot, isBox: false).lines[0].text == text)
        }
    }

    /// Every line of a list is as large, whatever is in it.
    @Test func listLinesAreAllAsLarge() {
        let slot = TextSlot(size: 12, least: 12, overflow: .truncate, weight: .medium), size = CGSize(width: 94, height: 9)
        for text in ["Thank you!", "The quick brown fox jumps", "anna@example.com", "https://apple.com"] {
            #expect(TextFit.fit(text, in: size, style: .plain, slot: slot, isBox: false).points == 12, "\(text)")
        }
    }
}
