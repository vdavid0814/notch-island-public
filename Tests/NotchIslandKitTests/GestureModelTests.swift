import AppKit
import Testing
@testable import NotchIslandKit

/// What the editor's gestures write, for every part of every kind at every size: a press alone changes nothing, a drag
/// moves its part by whole points, a handle its own edges and no other. In a process of its own as `TextFuzzTests`
/// are (`NI_DRIVE`): a kind at every size holds the main actor for longer than other suites can wait.
@Suite(.enabled(if: ProcessInfo.processInfo.environment["NI_DRIVE"] != nil)) @MainActor struct GestureModelTests {
    static func edited(_ widget: IslandWidget) -> EditedParts {
        let room = WidgetLayoutTests.room(widget)
        let shown = WidgetPlacement.parts(of: widget, in: room).reduce(into: [ElementID: ShownPart]()) { result, part in
            if part.text != nil {
                let text = part.text?.widest ?? "Sample 12:45"
                result[part.id] = .text(text, part: part.told, points: WidgetText.fitted(part, text: text).points)
            } else if part.button != nil {
                result[part.id] = .button(symbol: "play.fill", part: part.told, icon: WidgetButton.symbolFrame("play.fill", in: part))
            }
        }
        return EditedParts(widget, room: room, shown: shown)
    }

    static func widgets(_ kind: IslandWidgetKind) -> [IslandWidget] {
        let lower = kind.minimumSize, upper = kind.maximumSize
        return (lower.height...upper.height).flatMap { height in
            (lower.width...upper.width).flatMap { width in
                [kind.defaultOptions, Set(kind.options)].map {
                    IslandWidget(kind: kind, frame: GridRect(column: 0, row: BoardGrid.standard.rows - height, width: width, height: height), options: $0)
                }
            }
        }.filter { !$0.isOneElement }
    }

    func name(_ widget: IslandWidget, _ id: ElementID) -> String {
        "\(widget.kind.rawValue) \(widget.frame.width)x\(widget.frame.height) \(widget.options.count) \(id.rawValue)"
    }
    func r(_ rect: CGRect) -> String { String(format: "(%.2f %.2f %.2fx%.2f)", rect.minX, rect.minY, rect.width, rect.height) }
    func margins(_ edited: EditedParts) -> CGRect { edited.room.letters.offsetBy(dx: edited.room.padding, dy: edited.room.padding) }

    /// Whether the text would be cut in a box there.
    func isLeast(_ id: ElementID, in frame: CGRect, _ edited: EditedParts) -> Bool {
        guard var part = edited.parts[id], let text = edited.text(id) else { return false }
        part.frame.size = CGSize(width: frame.width - part.plate.width + part.frame.width, height: frame.height - part.plate.height + part.frame.height)
        return WidgetText.fitted(part, text: text).isCut
    }

    @Test(arguments: IslandWidgetKind.allCases) func aPressChangesNothing(_ kind: IslandWidgetKind) {
        for widget in Self.widgets(kind) {
            let edited = Self.edited(widget)
            for (id, frame) in edited.frames {
                let others = edited.frames.filter { $0.key != id }.map(\.value)
                var drag = ElementDrag(id: id, base: frame, start: .zero, others: others, bounds: edited.room.outer, margins: margins(edited), release: 0.6)
                drag.move(by: .zero)
                #expect(drag.offset == .zero, "\(name(widget, id)): \(r(frame)) moved by \(drag.offset) in \(edited.room.outer)")
                let start = edited.outlines[id]!
                for handle in ResizeHandle.allCases {
                    var resize = ElementResize(id: id, horizontal: handle.horizontal, vertical: handle.vertical, start: start, others: others,
                                               bounds: edited.room.outer, margins: margins(edited), release: 0.6)
                    resize.move(by: .zero, keepsRatio: edited.keepsShape(id))
                    #expect(resize.frame == start, "\(name(widget, id)) \(handle): \(r(start)) became \(r(resize.frame)) in \(edited.room.outer)")
                }
            }
        }
    }

    @Test(arguments: IslandWidgetKind.allCases) func aHandleMovesItsOwnEdges(_ kind: IslandWidgetKind) {
        for widget in Self.widgets(kind) {
            let edited = Self.edited(widget)
            for (id, _) in edited.frames {
                let start = edited.outlines[id]!
                for handle in ResizeHandle.allCases {
                    for move in [CGSize(width: -9, height: -7), CGSize(width: 6, height: 5), CGSize(width: 1, height: -1)] {
                        var resize = ElementResize(id: id, horizontal: handle.horizontal, vertical: handle.vertical, start: start, others: [],
                                                   bounds: edited.room.outer, release: 0.6)
                        resize.move(by: move, keepsRatio: edited.keepsShape(id))
                        guard resize.frame != start else { continue }
                        let after = edited.putting(id, at: resize.frame)
                        let now = after.frames[id]!
                        let d = max(abs(now.minX - resize.frame.minX), abs(now.maxX - resize.frame.maxX),
                                    abs(now.minY - resize.frame.minY), abs(now.maxY - resize.frame.maxY))
                        if d > 1, isLeast(id, in: resize.frame, edited) {
                            // Too small for its text at its smallest, a box stops where that is whole: at the edges it is not held by.
                            let held = [handle.horizontal < 0 ? abs(now.maxX - start.maxX) : abs(now.minX - start.minX),
                                        handle.vertical < 0 ? abs(now.maxY - start.maxY) : abs(now.minY - start.minY)].max()!
                            let most = start.union(resize.frame)
                            #expect(held <= 1 && now.width <= most.width + 1 && now.height <= most.height + 1,
                                    "\(name(widget, id)) \(handle) \(move): \(r(start)) to \(r(resize.frame)), stopped at \(r(now))")
                        } else {
                            #expect(d <= 1, "\(name(widget, id)) \(handle) \(move): \(r(start)) to \(r(resize.frame)), is \(r(now))")
                        }
                        for (other, frame) in edited.frames where other != id {
                            #expect(after.frames[other] == frame,
                                    "\(name(widget, id)) \(handle): \(other.rawValue) went from \(r(frame)) to \(r(after.frames[other]!))")
                        }
                    }
                }
            }
        }
    }

    @Test(arguments: IslandWidgetKind.allCases) func aDragMovesItsPart(_ kind: IslandWidgetKind) {
        for widget in Self.widgets(kind) {
            let edited = Self.edited(widget)
            for (id, frame) in edited.frames {
                // As far as a drag goes: to the widget's edge.
                let across = min(7, max(edited.room.outer.width - frame.maxX, 0))
                let after = edited.moving([id], by: CGSize(width: across, height: -3))
                var moved = frame.offsetBy(dx: across, dy: -3)
                // A cover at the widget's edges is seen as far as the widget goes.
                if kind.spec.images.contains(id), widget.imageLook(of: id).fit != .own { moved = moved.intersection(CGRect(origin: .zero, size: edited.room.outer)) }
                #expect(after.frames[id] == moved, "\(name(widget, id)): \(r(frame)) is \(r(after.frames[id]!))")
                let back = after.moving([id], by: CGSize(width: -across, height: 3))
                #expect(back.frames[id] == frame, "\(name(widget, id)): \(r(frame)) came back at \(r(back.frames[id]!))")
                for (other, was) in edited.frames where other != id { #expect(after.frames[other] == was, "\(name(widget, id)): \(other.rawValue)") }
            }
        }
    }
}
