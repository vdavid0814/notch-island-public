import Foundation
import Testing
@testable import NotchIslandKit

@Suite struct ButtonLookTests {
    private func widget() -> IslandWidget {
        IslandWidget(kind: .nowPlaying, frame: GridRect(column: 0, row: 0, width: 7, height: 3),
                     options: IslandWidgetKind.nowPlaying.defaultOptions)
    }

    /// A button's look is kept with the widget, and comes back as it was.
    @Test func aLookIsStoredWithTheWidget() throws {
        var look = ButtonLook()
        look.material = .glass
        look.shape = .capsule
        look.corners = .rounded
        look.fill = .colour
        look.fillColor = IslandTheme.RGB(red: 0.2, green: 0.4, blue: 1)
        look.size = 1.25
        look.iconScale = 1.3
        look.iconOffset = ElementOffset(x: 0.1, y: -0.05)
        look.iconEdges = .sharp
        look.iconFill = .none
        var widget = widget()
        widget.setButtonLook(look, of: .playbackButtons)
        let decoded = try JSONDecoder().decode(IslandWidget.self, from: JSONEncoder().encode(widget))
        #expect(decoded.buttonLook(of: .playbackButtons) == look)
        #expect(decoded == widget)
    }

    /// The widget's own look is no look; a look on a part that is not a button, or a kind without
    /// buttons, is dropped.
    @Test func onlyButtonsKeepALook() {
        var widget = widget()
        var look = ButtonLook()
        look.material = .solid
        widget.setButtonLook(.glass, of: .playbackButtons)
        #expect(widget.buttonLooks.isEmpty)
        widget.buttonLooks[.trackInfo] = look
        widget.buttonLooks[.nextButton] = look
        widget.sanitize()
        #expect(widget.buttonLooks.keys.sorted { $0.rawValue < $1.rawValue } == [.nextButton])
    }

    /// The symbol's size and place stay within what the panel offers.
    @Test func theSymbolStaysInside() {
        var look = ButtonLook()
        look.iconScale = 9
        look.iconOffset = ElementOffset(x: 3, y: -.infinity)
        look.sanitize()
        #expect(look.iconScale == ButtonLook.iconScales.upperBound)
        #expect(look.iconOffset == .zero)
        look.iconOffset = ElementOffset(x: 3, y: -2)
        look.size = 0.1
        look.sanitize()
        #expect(look.iconOffset == ElementOffset(x: 0.5, y: -0.5))
        #expect(look.size == ButtonLook.sizes.lowerBound)
    }

    /// A look stored by a later version (a material this one does not know) reads as far as it can.
    @Test func unknownValuesFallBack() throws {
        let json = #"{"material":"metal","shape":"capsule","iconScale":1.5}"#
        let look = try JSONDecoder().decode(ButtonLook.self, from: Data(json.utf8))
        #expect(look.material == .regular)
        #expect(look.shape == .capsule)
        #expect(look.iconScale == 1.5)
    }

    /// A circle with sharp corners is a square, with rounded ones a rounded square; round, a circle.
    @Test func cornersMakeTheShape() {
        #expect(ButtonLook.Corners.sharp.radius(height: 40) == 0)
        #expect(ButtonLook.Corners.rounded.radius(height: 40) > 0)
        #expect(ButtonLook.Corners.rounded.radius(height: 40) < 20)
        #expect(ButtonLook.Corners.round.radius(height: 40) == 20)
    }

    /// The Play button of Now Playing 7 × 3 in `look`.
    @MainActor private func play(_ change: (inout ButtonLook) -> Void) throws -> PlacedPart {
        var widget = widget(), look = widget.buttonLook(of: .playbackButtons)
        change(&look)
        widget.setButtonLook(look, of: .playbackButtons)
        return try #require(WidgetPlacement.parts(of: widget, in: WidgetLayoutTests.room(widget)).first { $0.id == .playbackButtons })
    }

    /// A shape made larger is still inside its widget; about its middle as long as it fits.
    @MainActor @Test func aButtonStaysInsideItsWidget() throws {
        let room = WidgetLayoutTests.room(widget())
        let own = try play { $0.material = .glass }, large = try play { $0.material = .glass; $0.size = 1.6 }
        #expect(large.frame.width > own.frame.width)
        #expect(large.frame.maxY <= room.height + room.padding - WidgetPlacement.edgeInset + 0.01)
        #expect(abs(large.frame.midX - own.frame.midX) <= 1)
    }

    /// A symbol on a shape is smaller than one alone; the shape's own size makes the shape larger and
    /// leaves the symbol; the whole button made larger takes both.
    @MainActor @Test func aShapeKeepsItsSymbolsSize() throws {
        let glass = try play { $0.material = .glass }, wide = try play { $0.material = .glass; $0.size = 1.5 }
        let alone = try play { $0.material = .regular }
        func points(_ part: PlacedPart, _ symbol: String = "play.fill") -> CGFloat { WidgetButton.symbolPoints(symbol, in: part) }
        #expect(points(glass) < points(alone))
        #expect(wide.frame.width > glass.frame.width && points(wide) == points(glass))
        // Back and forward, a circle with its seconds, fill their shape more.
        #expect(points(glass, "gobackward.15") > points(glass))
        var widget = widget()
        widget.scales[.playbackButtons] = ElementScale(x: 1.5, y: 1.5)
        let scaled = try #require(WidgetPlacement.parts(of: widget, in: WidgetLayoutTests.room(widget)).first { $0.id == .playbackButtons })
        #expect(scaled.frame.width > glass.frame.width && points(scaled) > points(glass))
    }
}
