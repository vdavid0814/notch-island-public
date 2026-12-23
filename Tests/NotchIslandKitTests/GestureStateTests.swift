import AppKit
import Testing
@testable import NotchIslandKit

/// The same on parts already changed: shapes, turned or not, boxed texts, plain and wide buttons, grown covers, parts
/// partly outside the widget.
@MainActor struct GestureStateTests {
    let model = GestureModelTests()

    static func states() -> [(String, IslandWidget)] {
        var result: [(String, IslandWidget)] = []
        func add(_ name: String, _ kind: IslandWidgetKind, _ width: Int, _ height: Int, _ change: (inout IslandWidget) -> Void) {
            var widget = IslandWidget(kind: kind, frame: GridRect(column: 0, row: 0, width: width, height: height), options: kind.defaultOptions)
            change(&widget)
            widget.sanitize()
            result.append((name, widget))
        }
        for kind in WidgetFigure.Kind.allCases {
            for turn in [0.0, 30, 45, 90] {
                add("shape \(kind.rawValue) \(turn)", .nowPlaying, 7, 3) { widget in
                    var figure = WidgetFigure(id: ElementID(rawValue: "figure.a"), kind: kind)
                    figure.rotation = turn
                    widget.figures = [figure]
                }
            }
        }
        for fit in ImageLook.Fit.allCases {
            add("cover \(fit.rawValue)", .nowPlaying, 7, 3) { $0.imageLooks[.artwork] = ImageLook(keepsShape: true, fit: fit) }
        }
        add("boxed", .nowPlaying, 7, 3) {
            var style = TextStyle.plain
            style.box = TextStyle.BoxSize(width: 90, height: 30)
            style.background = ElementBackground(kind: .plate)
            $0.textStyles[.trackInfo] = style
            style.box = nil
            $0.textStyles[.artist] = style
        }
        for material in ButtonLook.Material.allCases {
            for shape in ButtonLook.Shape.allCases {
                add("button \(material.rawValue) \(shape.rawValue)", .nowPlaying, 7, 3) {
                    var look = ButtonLook(material: material, shape: shape, fill: .automatic)
                    look.size = 1.4
                    look.iconOffset = ElementOffset(x: 0.2, y: -0.1)
                    look.iconScale = 1.3
                    $0.buttonLooks[.playbackButtons] = look
                    $0.buttonLooks[.nextButton] = look
                }
            }
        }
        add("outside", .nowPlaying, 7, 3) {
            $0.designSize = $0.frame.size
            $0.offsets[.trackInfo] = ElementOffset(x: -150, y: -30)
            $0.offsets[.nextButton] = ElementOffset(x: 60, y: 30)
            $0.offsets[.playbackButtons] = ElementOffset(x: 0, y: 25)
        }
        add("from another size", .nowPlaying, 6, 3) {
            $0.designSize = GridSize(width: 8, height: 3)
            $0.offsets[.trackInfo] = ElementOffset(x: 10, y: 5)
            $0.scales[.artwork] = ElementScale(x: 0.8, y: 0.8)
        }
        return result
    }

    @Test func gesturesOnChangedParts() {
        for (name, widget) in Self.states() {
            let edited = GestureModelTests.edited(widget)
            for (id, frame) in edited.frames {
                var drag = ElementDrag(id: id, base: frame, start: .zero, others: [], bounds: edited.room.outer, release: 0.6)
                drag.move(by: .zero)
                #expect(drag.offset == .zero,
                        "PRESS \(name) \(id.rawValue): \(model.r(frame)) moved by \(drag.offset.x) \(drag.offset.y) in \(edited.room.outer)")
                let start = edited.outlines[id]!
                for handle in ResizeHandle.allCases {
                    for move in [CGSize.zero, CGSize(width: -9, height: -7), CGSize(width: 6, height: 5)] {
                        var resize = ElementResize(id: id, horizontal: handle.horizontal, vertical: handle.vertical, start: start, others: [],
                                                   bounds: edited.room.outer, release: 0.6)
                        resize.move(by: move, keepsRatio: edited.keepsShape(id))
                        if move == .zero {
                            #expect(resize.frame == start, "HANDLE PRESS \(name) \(id.rawValue) \(handle): \(model.r(start)) became \(model.r(resize.frame))")
                            continue
                        }
                        guard resize.frame != start else { continue }
                        let after = edited.putting(id, at: resize.frame), now = after.frames[id]!
                        // A cover over the whole widget is seen as far as the widget goes, and stays over it from top to bottom.
                        if name == "cover fill" && id == .artwork {
                            #expect(abs(now.minX - resize.frame.minX) <= 1 && abs(now.maxX - resize.frame.maxX) <= 1, "SIZE \(name) \(handle) \(move)")
                            #expect(now.minY == 0 && now.maxY == edited.room.outer.height, "SIZE \(name) \(handle) \(move)")
                            continue
                        }
                        let d = max(abs(now.minX - resize.frame.minX), abs(now.maxX - resize.frame.maxX),
                                    abs(now.minY - resize.frame.minY), abs(now.maxY - resize.frame.maxY))
                        #expect(d <= 1, "SIZE \(name) \(id.rawValue) \(handle) \(move): \(model.r(start)) to \(model.r(resize.frame)), is \(model.r(now))")
                    }
                }
                let after = edited.moving([id], by: CGSize(width: 7, height: -3))
                var moved = frame.offsetBy(dx: 7, dy: -3)
                if id == .artwork, widget.imageLook(of: id).fit != .own {
                    // Seen as far as the widget goes.
                    if name == "cover fill" { moved = frame.offsetBy(dx: 7, dy: 0) }
                    moved = moved.intersection(CGRect(origin: .zero, size: edited.room.outer))
                }
                #expect(after.frames[id] == moved, "MOVE \(name) \(id.rawValue): \(model.r(frame)) is \(model.r(after.frames[id]!))")
            }
        }
    }
}
