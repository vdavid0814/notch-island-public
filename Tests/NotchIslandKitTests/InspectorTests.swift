import AppKit
import SwiftUI
import Testing
@testable import NotchIslandKit

/// Customize's inspector and panels: what their controls offer is what the widget draws, and what they put back is all of it.
@MainActor struct InspectorTests {
    static func edited(_ widget: IslandWidget, texts: [ElementID: String] = EditedPartsTests.texts) -> EditedParts { EditedPartsTests.edited(widget, texts: texts) }

    static func control(_ look: ButtonLook? = nil) -> IslandWidget {
        var widget = WidgetPlacementTests.widget(.wifi, GridSize(width: 1, height: 1))
        widget.buttonLooks[.controlButton] = look
        return widget
    }

    // MARK: Shapes

    /// Sized in the panel under the editor on a widget with nothing placed yet, at a size that is not its
    /// kind's own (wider; one row, laid out another way): exactly as large as it was made there.
    @Test(arguments: [GridSize(width: 9, height: 3), GridSize(width: 7, height: 1)]) func aShapeIsAsLargeAsItIsMade(_ size: GridSize) throws {
        let figure = WidgetFigure(id: ElementID(rawValue: "figure.test"), kind: .square)
        var widget = WidgetPlacementTests.widget(.nowPlaying, size)
        #expect(widget.frame.size != widget.kind.defaultSize)
        widget.figures = [figure]
        let model = AppModel()
        model.editedWidgets.replace(with: WidgetBoard(widgets: [widget]))
        let stored = try #require(model.editedWidgets.board.widget(widget.id))
        FigurePanel.resize(figure, to: ElementScale(x: 2, y: 3), in: stored, model: model)
        let sized = try #require(model.editedWidgets.board.widget(widget.id))
        let room = model.editedRoom(of: sized)
        let frame = try #require(WidgetPlacement.parts(of: sized, in: room).first { $0.id == figure.id }).frame
        #expect(abs(frame.width - 56) < 0.01 && abs(frame.height - 84) < 0.01, "\(frame)")
        #expect(abs(frame.midX - room.width / 2) < 0.01 && abs(frame.midY - room.height / 2) < 0.01, "\(frame)")
    }

    /// On a widget that is one button, a shape added is moved and sized; the button stays all of it.
    @Test func aShapeOnOneCellIsPlaced() throws {
        let figure = WidgetFigure(id: ElementID(rawValue: "figure.test"), kind: .square)
        var widget = Self.control()
        widget.figures = [figure]
        let before = Self.edited(widget), button = try #require(before.frames[.controlButton])
        let place = CGRect(x: 4, y: 6, width: 14, height: 12)
        let after = before.putting(figure.id, at: place).putting(.controlButton, at: button.offsetBy(dx: 5, dy: 5))
        #expect(after.frames[figure.id] == place)
        #expect(after.frames[.controlButton] == button && !after.widget.isMoved(.controlButton))
    }

    /// Reset Element puts a shape's colour, corners, fill and turn back too, and is on when only they changed.
    @Test func aShapeIsPutBackAsAdded() {
        let id = ElementID(rawValue: "figure.test")
        var widget = WidgetPlacementTests.widget(.nowPlaying)
        widget.figures = [WidgetFigure(id: id, kind: .square)]
        #expect(!widget.isPartChanged(id))
        widget.figures = [WidgetFigure(id: id, kind: .square, color: .custom(.rgb(1, 0, 0)), corners: .sharp, isFilled: true, rotation: 30)]
        #expect(widget.isPartChanged(id))
        widget.resetPart(id)
        #expect(widget.figures == [WidgetFigure(id: id, kind: .square)] && !widget.isPartChanged(id))
    }

    // MARK: Buttons

    /// One cell that is its button: whatever its shape and size, it never reaches over the widgets round it, and
    /// every step of Size up to its room is seen.
    @Test(arguments: ButtonLook.Shape.allCases) func aCellsButtonStaysInIt(_ shape: ButtonLook.Shape) throws {
        var last: CGFloat = 0
        for size in stride(from: 0.5, through: 1, by: 0.1) {
            var look = ButtonLook(material: .solid, shape: shape)
            look.size = size
            let edited = Self.edited(Self.control(look)), frame = try #require(edited.frames[.controlButton])
            #expect(CGRect(origin: .zero, size: edited.room.outer).insetBy(dx: -0.5, dy: -0.5).contains(frame), "\(shape) \(size): \(frame)")
            #expect(frame.width > last, "\(shape) \(size): \(frame.width) after \(last)")
            last = frame.width
        }
    }

    // MARK: Texts

    /// The size set on a text without a box is the size it has, where the widget has room for it; Auto, the widget's.
    @Test(arguments: IslandWidgetKind.allCases) func aSizeIsWhatIsAskedFor(_ kind: IslandWidgetKind) throws {
        let widget = WidgetPlacementTests.widget(kind)
        for part in WidgetPlacement.parts(of: widget, in: WidgetLayoutTests.room(widget)) where part.text != nil {
            let edited = Self.edited(widget, texts: [part.id: "8"]), own = try #require(edited.points(part.id))
            for size in stride(from: 6.0, through: min(max(Double(own) * 1.5, 7).rounded(), edited.sizes(of: part.id).upperBound), by: 1) {
                let set = edited.styling(part.id) { $0.size = size }
                #expect(set.fitted(part.id)?.points == CGFloat(size), "\(kind) \(part.id.rawValue): \(size)")
                #expect(set.styling(part.id) { $0.size = nil }.fitted(part.id)?.points == own, "\(kind) \(part.id.rawValue): \(size), then Auto")
            }
        }
    }

    /// A very large text keeps its size as that is set by hand.
    @Test func aVeryLargeTextKeepsItsSize() throws {
        var widget = WidgetPlacementTests.widget(.timer, GridSize(width: 8, height: 5))
        var style = TextStyle()
        style.box = TextStyle.BoxSize(width: 340, height: 110)
        style.size = 100
        widget.textStyles[.readout] = style
        widget.designSize = widget.frame.size
        let edited = Self.edited(widget, texts: [.readout: "5:00"]), drawn = try #require(edited.fitted(.readout)?.points)
        #expect(drawn >= 100 && edited.sizes(of: .readout).upperBound >= Double(drawn), "\(drawn) \(edited.sizes(of: .readout))")
        #expect(edited.styling(.readout) { $0.size = Double(drawn.rounded(.down)) }.fitted(.readout)?.points == drawn.rounded(.down))
    }

    /// Reset on a text inside a line: its place too, not only its type.
    @Test func anInnerTextIsPutBackWhole() {
        var widget = WidgetPlacementTests.widget(.nowPlaying)
        widget.setOffset(ElementOffset(x: 9, y: 4), of: .text(.elapsedTime), in: .progress)
        widget.textStyles[.elapsedTime] = { var style = TextStyle(); style.isBold = true; style.box = .init(width: 40, height: 12); return style }()
        widget.resetText(.elapsedTime, in: .progress)
        #expect(!widget.isPlaced(.text(.elapsedTime), in: .progress) && widget.textStyle(of: .elapsedTime) == .plain && !widget.isPartChanged(.progress))
    }

    /// The days' Size slider ends where their cells do: set larger, the numbers are drawn at its end.
    @Test(arguments: [false, true]) func theDaysSizeEndsAtTheirCells(_ hasMarks: Bool) async throws {
        var widget = WidgetPlacementTests.widget(.monthCalendar)
        if hasMarks { widget.dayGridLooks[.monthGrid, default: .plain].day.material = .solid }
        widget.textStyles[.monthDays] = { var style = TextStyle(); style.size = 90; return style }()
        let model = AppModel(), editing = ElementEditing()
        model.editedWidgets.replace(with: WidgetBoard(widgets: [widget]))
        let stored = try #require(model.editedWidgets.board.widget(widget.id))
        let window = CustomizeHost.window(stored.id, model: model, editing: editing)
        try await Task.sleep(for: .milliseconds(300))
        let edited = editing.edited(stored, in: model), drawn = try #require(edited.points(.monthDays))
        #expect(edited.shown[.monthDays]?.most == Double(drawn.rounded(.down)) && drawn < 40, "\(edited.shown[.monthDays]?.most) of \(drawn)")
    }

    // MARK: Taken back

    /// Changed and changed back, a widget is as it was: Reset Widget and Before have nothing to do.
    @Test func aChangeTakenBackLeavesNothing() throws {
        let widget = WidgetPlacementTests.widget(.nowPlaying, GridSize(width: 9, height: 3))
        let model = AppModel()
        model.editedWidgets.replace(with: WidgetBoard(widgets: [widget]))
        for isBold in [true, false] {
            let now = try #require(model.editedWidgets.board.widget(widget.id))
            model.editInPoints(now) { $0.setTextStyle({ var style = now.textStyle(of: .trackInfo); style.isBold = isBold; return style }(), of: .trackInfo) }
        }
        #expect(model.editedWidgets.board.widget(widget.id) == widget)
    }

    // MARK: Its bars

    /// A button's inspector, with the widest bar of choices there is (its five fills): every bar inside the panel,
    /// none of its names cut.
    @Test func barsFitThePanel() async throws {
        let model = AppModel(), editing = ElementEditing()
        let widget = WidgetPlacementTests.widget(.nowPlaying)
        model.editedWidgets.replace(with: WidgetBoard(widgets: [widget]))
        let window = CustomizeHost.window(widget.id, model: model, editing: editing), host = try #require(window.contentView)
        try await Task.sleep(for: .milliseconds(200))
        editing.selected = .playbackButtons
        func bars(_ view: NSView) -> [NSSegmentedControl] { (view as? NSSegmentedControl).map { [$0] } ?? view.subviews.flatMap(bars) }
        func isSpread(_ bar: NSSegmentedControl) -> Bool { bar.width(forSegment: 0) > 0 }
        // Measured a turn after they are in the window; other tests may hold the main thread.
        for _ in 0..<100 where !bars(host).contains(where: { $0.segmentCount == ButtonLook.Fill.allCases.count }) || !bars(host).allSatisfy(isSpread) { try await Task.sleep(for: .milliseconds(100)) }
        let found = bars(host)
        #expect(found.contains { $0.segmentCount == ButtonLook.Fill.allCases.count })
        for bar in found {
            let names = (0..<bar.segmentCount).map { bar.label(forSegment: $0) ?? "" }
            // What the bar is laid out as wide as, once spread.
            #expect(bar.intrinsicContentSize.width <= ElementInspector.innerWidth + 0.5, "\(names): \(bar.intrinsicContentSize.width)")
            let font = bar.font ?? .systemFont(ofSize: NSFont.systemFontSize)
            for (index, name) in names.enumerated() where bar.width(forSegment: index) > 0 {
                #expect((name as NSString).size(withAttributes: [.font: font]).width <= bar.width(forSegment: index), "\(name) of \(names)")
            }
        }
    }
}
