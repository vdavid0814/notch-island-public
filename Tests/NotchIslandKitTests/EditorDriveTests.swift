import AppKit
import Testing
@testable import NotchIslandKit

extension Driven {
    /// Customize's editor driven by mouse and key events: what a gesture writes, and what is drawn while it goes on.
    @Suite(.serialized) @MainActor struct EditorDriveTests {
        static let shape = ElementID(rawValue: "figure.a")
        static func figure(_ kind: WidgetFigure.Kind, turn: Double = 0) -> (inout IslandWidget) -> Void {
            { widget in
                var figure = WidgetFigure(id: shape, kind: kind)
                figure.rotation = turn
                widget.figures = [figure]
            }
        }

        /// A symbol alone keeps to its handle: at every step as large as the drag has made it, its other corner still.
        /// (Its outline was read from the last drawing, already resized: it shrank and grew at every other step.)
        @Test func sizesASymbolAlone() async {
            // (Without the line the buttons are off the widget's edge: there is room for it to grow.)
            let stage = EditorStage(.nowPlaying, 7, 3) { $0.buttonLooks[.playbackButtons] = .plain; $0.options.remove(.progress) }
            await stage.settle(200)
            await stage.click(stage.middle(.playbackButtons))
            #expect(stage.editing.selected == .playbackButtons)
            let start = stage.editing.parts[.playbackButtons]!, corner = stage.place(.bottomTrailing, of: .playbackButtons)
            var seen: [CGRect] = []
            await stage.drag(from: corner, to: stage.path(corner, by: CGSize(width: 12, height: 12), steps: 8)) {
                seen.append(stage.editing.parts[.playbackButtons]!)
            }
            #expect(zip(seen, seen.dropFirst()).allSatisfy { $0.width <= $1.width })
            // (An outline is on whole points.)
            #expect(seen.allSatisfy { abs($0.minX - start.minX) <= 1 && abs($0.minY - start.minY) <= 1 }, "\(start) \(seen)")
            #expect(seen.last!.width >= start.width + 11 && stage.edited.frames[.playbackButtons] == seen.last)
        }

        /// Picking a part that reaches past the widget with a click leaves it there.
        @Test func aClickMovesNothing() async {
            let stage = EditorStage(.nowPlaying, 7, 3) {
                $0.designSize = $0.frame.size
                $0.offsets[.playbackButtons] = ElementOffset(x: 0, y: 20)
            }
            await stage.settle(200)
            let before = stage.widget
            await stage.click(stage.middle(.playbackButtons))
            #expect(stage.editing.selected == .playbackButtons && stage.widget == before)
            let handle = stage.place(.leading, of: .playbackButtons)
            await stage.click(handle)
            #expect(stage.widget == before)
        }

        /// Parts picked together move together, and one step back undoes it.
        @Test func movesAGroup() async {
            let stage = EditorStage(.nowPlaying, 7, 3)
            await stage.settle(200)
            let ids: Set<ElementID> = [.previousButton, .playbackButtons, .nextButton], before = stage.widget, start = stage.edited.frames
            stage.editing.group = ids
            stage.editing.selected = .playbackButtons
            await stage.settle()
            let from = stage.middle(.nextButton)
            await stage.drag(from: from, to: stage.path(from, by: CGSize(width: -9, height: -5)))
            let end = stage.edited.frames, move = end[.nextButton]!.minX - start[.nextButton]!.minX
            #expect(move < -5)
            for id in ids { #expect(end[id]!.minX - start[id]!.minX == move && end[id]!.size == start[id]!.size) }
            #expect(end.filter { !ids.contains($0.key) } == start.filter { !ids.contains($0.key) })
            #expect(stage.editing.undoStack == [before])
            let moved = stage.widget
            let back = stage.editing.undo(from: moved)!
            stage.model.editedWidgets.update(stage.id) { $0 = back }
            await stage.settle()
            #expect(stage.widget == before && stage.editing.undoStack.isEmpty)
            #expect(stage.editing.redo(from: before) == moved)
        }

        /// The first shape on a widget at another size than its kind's own is as large as its panel made it (what it
        /// set was read as set at the kind's size, and scaled).
        @Test func sizesAShapeInItsPanel() async {
            for size in [(4, 3), (7, 3), (9, 3)] {
                let stage = EditorStage(.nowPlaying, size.0, size.1, change: Self.figure(.square))
                await stage.settle(200)
                stage.editing.selected = Self.shape
                await stage.settle(100)
                let start = stage.editing.parts[Self.shape]!
                // The canvas of the panel: 16 in, the controls and their gap beside it; the shape in its middle.
                let canvas = CGRect(x: 16, y: EditorStage.editorHeight + 10 + 16,
                                    width: EditorStage.size.width - 32 - 18 - ButtonSymbolPanel.controlsWidth, height: 250 - 32)
                let span = hypot(start.width, start.height), zoom = max(1, min((canvas.width - 92) / span, (canvas.height - 92) / span, 8))
                let from = CGPoint(x: canvas.midX + start.width * zoom / 2 + 2, y: canvas.midY)
                await stage.drag(from: from, to: stage.path(from, by: CGSize(width: 5 * zoom / stage.scale, height: 0)))
                let end = stage.edited.frames[Self.shape]!
                #expect(abs(end.width - start.width - 10) <= 1 && abs(end.midX - start.midX) <= 1 && end.height == start.height,
                        "\(size): \(start) is \(end)")
            }
        }

        /// A shape on a widget of one cell is moved and sized; the part that is the widget is not.
        @Test func movesAShapeOnOneCell() async {
            let stage = EditorStage(.wifi, 1, 1, change: Self.figure(.disc))
            await stage.settle(200)
            let start = stage.edited.frames, from = stage.middle(Self.shape)
            await stage.drag(from: from, to: stage.path(from, by: CGSize(width: 7, height: 6)))
            let end = stage.edited.frames
            #expect(end[Self.shape] == start[Self.shape]?.offsetBy(dx: 7, dy: 6), "\(start) \(end)")
            let corner = stage.place(.topLeading, of: Self.shape)
            await stage.drag(from: corner, to: stage.path(corner, by: CGSize(width: 4, height: 4)))
            #expect(stage.edited.frames[Self.shape]!.width == end[Self.shape]!.width - 4)
            #expect(stage.edited.frames[.controlButton] == start[.controlButton] && stage.widget.offsets[.controlButton] == nil)
        }

        /// The widget changed under a drag — another size, the dragged part switched off, undone — ends well.
        @Test func changedUnderADrag() async {
            let stage = EditorStage(.nowPlaying, 7, 3)
            await stage.settle(200)
            let from = stage.middle(.trackInfo)
            stage.send(.leftMouseDown, from)
            for point in stage.path(from, by: CGSize(width: 12, height: 4)) { stage.send(.leftMouseDragged, point); await stage.settle(20) }
            #expect(stage.model.editedWidgets.setFrame(GridRect(column: 0, row: 0, width: 4, height: 3), for: stage.id))
            await stage.settle(60)
            stage.send(.leftMouseUp, from)
            await stage.settle(60)
            #expect(stage.widget.frame.width == 4)
            let whole = CGRect(origin: .zero, size: stage.natural).insetBy(dx: -1, dy: -1)
            for (id, frame) in stage.edited.frames { #expect(whole.contains(frame), "\(id) \(frame) in \(whole)") }

            // (Held where it was as the title was taken from beside it.)
            let was = stage.widget.offsets[.artist]
            let next = stage.middle(.artist)
            stage.send(.leftMouseDown, next)
            for point in stage.path(next, by: CGSize(width: 12, height: 4)) { stage.send(.leftMouseDragged, point); await stage.settle(20) }
            stage.model.editedWidgets.update(stage.id) { $0.options.remove(.artist) }
            await stage.settle(60)
            #expect(stage.editing.selected == nil)
            stage.send(.leftMouseUp, next)
            await stage.settle(60)
            #expect(!stage.widget.shows(.artist) && stage.widget.offsets[.artist] == was, "\(stage.widget.offsets)")
        }

        /// Arrows, copy, paste and Delete, with the editor focused by a click.
        @Test func keys() async {
            let stage = EditorStage(.nowPlaying, 4, 3, change: Self.figure(.disc))
            await stage.settle(200)
            await stage.click(stage.middle(Self.shape))
            let start = stage.edited.frames[Self.shape]!
            stage.key("\u{F703}", 124, .shift)
            await stage.settle(60)
            #expect(stage.edited.frames[Self.shape] == start.offsetBy(dx: 10, dy: 0))
            stage.key("\u{F701}", 125, .option)
            await stage.settle(60)
            #expect(stage.edited.frames[Self.shape] == start.offsetBy(dx: 10, dy: 1))
            stage.key("c", 8, .command)
            stage.key("v", 9, .command)
            await stage.settle(500)
            #expect(stage.widget.figures.count == 2)
            let copy = stage.editing.selected!
            #expect(copy != Self.shape && stage.edited.frames[copy] == start.offsetBy(dx: 16, dy: 7), "\(String(describing: stage.edited.frames[copy]))")
            stage.key("\u{7F}", 51, [])
            await stage.settle(500)
            #expect(stage.widget.figures.map(\.id) == [Self.shape] && stage.editing.selected == nil)
        }

        /// A shape never moved, copied and pasted at a size other than the widget's own: beside it, as large, nothing else moved.
        @Test func pastesAtAnotherSize() async {
            for (width, height) in [(4, 3), (9, 3), (7, 3)] {
                let stage = EditorStage(.nowPlaying, width, height, change: Self.figure(.disc))
                await stage.settle(200)
                await stage.click(stage.middle(Self.shape))
                let before = stage.edited.frames, start = before[Self.shape]!
                stage.key("c", 8, .command)
                stage.key("v", 9, .command)
                await stage.settle(500)
                let copy = stage.editing.selected!, after = stage.edited.frames
                #expect(copy != Self.shape && after[copy] == start.offsetBy(dx: 6, dy: 6), "\(width)x\(height) \(start) \(after[copy]!)")
                for (id, frame) in before { #expect(after[id] == frame, "\(width)x\(height) \(id.rawValue) \(frame) \(after[id]!)") }
            }
        }

        /// A symbol sized in the panel under the editor, and the symbol of a button that has a shape moved there.
        @Test func sizesAndMovesASymbolInItsPanel() async {
            for look in [ButtonLook.plain, ButtonLook(material: .solid, shape: .circle, fill: .automatic)] {
                let stage = EditorStage(.nowPlaying, 7, 3) { $0.buttonLooks[.playbackButtons] = look }
                await stage.settle(200)
                stage.editing.selected = .playbackButtons
                await stage.settle(100)
                let before = stage.widget, button = stage.edited.button(.playbackButtons)!, hasShape = look.material.hasShape
                let canvas = CGRect(x: 16, y: EditorStage.editorHeight + 10 + 16,
                                    width: EditorStage.size.width - 32 - 18 - ButtonSymbolPanel.controlsWidth, height: 250 - 32)
                let icon = button.icon.offsetBy(dx: button.part.frame.minX, dy: button.part.frame.minY)
                let target = hasShape ? button.part.frame : button.part.frame.union(icon).insetBy(dx: -4, dy: -4)
                let zoom = max(1, min((canvas.width - 40) / target.width, (canvas.height - 40) / target.height, 7))
                let middle = CGPoint(x: canvas.midX + (icon.midX - target.midX) * zoom, y: canvas.midY + (icon.midY - target.midY) * zoom)
                let from = CGPoint(x: middle.x + icon.width * zoom / 2 + 2, y: middle.y)
                await stage.click(from)
                #expect(stage.widget == before)
                // Twice as far from the middle: twice as large, all the way under the pointer.
                await stage.drag(from: from, to: (1...6).map { CGPoint(x: from.x + (from.x - middle.x) * CGFloat($0) / 6, y: from.y) })
                await stage.settle(60)
                let was = before.buttonLook(of: .playbackButtons), scale = stage.widget.buttonLook(of: .playbackButtons).iconScale
                #expect(abs(scale - 2 * was.iconScale) < 0.06)
                guard hasShape else { continue }
                stage.model.editedWidgets.update(stage.id) { $0 = before }
                await stage.settle(60)
                await stage.drag(from: middle, to: (1...6).map { CGPoint(x: middle.x + 0.25 * button.part.frame.width * zoom * CGFloat($0) / 6, y: middle.y) })
                await stage.settle(60)
                let offset = stage.widget.buttonLook(of: .playbackButtons).iconOffset
                #expect(abs(offset.x - was.iconOffset.x - 0.25) < 0.03)
                #expect(offset.y == was.iconOffset.y)
            }
        }

        /// A dot and a thin line, picked: still moved by their middles, sized by handles that do not cover each other.
        @Test func movesASmallShape() async {
            for (kind, scale) in [(WidgetFigure.Kind.disc, 0.2), (.line, 1)] {
                let stage = EditorStage(.nowPlaying, 7, 3) {
                    Self.figure(kind)(&$0)
                    $0.scales[Self.shape] = ElementScale(x: scale, y: scale)
                    $0.designSize = $0.frame.size
                }
                await stage.settle(200)
                await stage.click(stage.middle(Self.shape))
                #expect(stage.editing.selected == Self.shape)
                let start = stage.edited.frames[Self.shape]!, from = stage.middle(Self.shape)
                await stage.drag(from: from, to: stage.path(from, by: CGSize(width: 9, height: 20)))
                // A line it passed may hold it a little.
                let moved = stage.edited.frames[Self.shape]!
                #expect(moved.size == start.size && abs(moved.minX - start.minX - 9) <= 3 && abs(moved.minY - start.minY - 20) <= 3,
                        "\(kind) \(start) \(moved)")
                let screen = CGRect(origin: stage.onStage(moved.origin), size: CGSize(width: start.width * stage.scale, height: start.height * stage.scale))
                let outline = ResizeHandle.outline(round: screen, size: ElementGuides.handleSize)
                let places = ResizeHandle.shown(on: screen, size: ElementGuides.handleSize).map { $0.position(on: outline) }
                for (index, place) in places.enumerated() {
                    for other in places.dropFirst(index + 1) {
                        #expect(max(abs(place.x - other.x), abs(place.y - other.y)) >= ElementGuides.handleSize, "\(kind) \(places)")
                    }
                }
                let trailing = ResizeHandle.trailing.position(on: outline)
                await stage.drag(from: trailing, to: stage.path(trailing, by: CGSize(width: 10, height: 0)))
                let end = stage.edited.frames[Self.shape]!
                #expect(abs(end.width - start.width - 10) <= 3 && end.height == start.height, "\(kind) \(start) \(end)")
            }
        }
    }
}
