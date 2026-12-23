import AppKit
import Testing
@testable import NotchIslandKit

extension Driven {
    /// The panel under the editor for a line, a ring or a ruler, driven: every part in it can be picked, a click moves
    /// nothing, a drag moves the part pressed and no other.
    @Suite(.serialized) @MainActor struct InnerPanelDriveTests {
        nonisolated static let kinds = IslandWidgetKind.allCases.filter { !($0.spec.progressBars + $0.spec.rulers).isEmpty }

        /// A text sized by a handle is as large as the handle was taken, the opposite edge where it was.
        @Test(arguments: kinds) func sizesWhatIsInside(_ kind: IslandWidgetKind) async {
            let spec = kind.spec, size = kind.defaultSize
            for part in spec.progressBars + spec.rulers {
                for (handle, x, y) in [("trailing", 1, 0), ("leading", -1, 0), ("bottom", 0, 1), ("top", 0, -1)] {
                    let stage = EditorStage(kind, size.width, size.height, plus: spec.rulers.isEmpty ? [] : [.rulerUnit])
                    await stage.settle(150)
                    stage.editing.selected = part
                    await stage.settle(150)
                    guard let target = stage.edited.parts[part]?.frame.size else { continue }
                    let view = CGSize(width: EditorStage.size.width - 32 - InnerPartsPanel.controlsWidth - 14, height: 250 - 32)
                    let zoom = max(0.5, min((view.width - 40) / target.width, (view.height - 32) / target.height, 6))
                    let before = stage.widget
                    for inner in stage.inner.frames.keys {
                        stage.model.editedWidgets.update(stage.id) { $0 = before }
                        stage.editing.innerPart = inner
                        await stage.settle(80)
                        let start = stage.inner.frames[inner]!
                        guard let at = PanelHandles.shown(round: start).first(where: { $0.x == x && $0.y == y }) else { continue }
                        let place = PanelHandles.position(of: at, round: start)
                        let from = CGPoint(x: EditorStage.innerCorner.x + place.x, y: EditorStage.innerCorner.y + place.y)
                        // Inwards: outwards there may be no room.
                        let by = CGSize(width: -CGFloat(x) * 5 * zoom, height: -CGFloat(y) * 3 * zoom)
                        var steps: [CGRect] = []
                        await stage.drag(from: from, to: (1...5).map {
                            CGPoint(x: from.x + by.width * CGFloat($0) / 5, y: from.y + by.height * CGFloat($0) / 5)
                        }) {
                            steps.append(stage.inner.frames[inner]!)
                        }
                        await stage.settle(80)
                        let end = stage.inner.frames[inner]!
                        let changed = steps.filter { abs($0.width - start.width) > 0.1 || abs($0.height - start.height) > 0.1 }
                        #expect(!changed.isEmpty, "\(kind) \(inner) \(handle): nothing")
                        func still(_ frame: CGRect) -> CGFloat { (x == 1 ? frame.minX : x == -1 ? frame.maxX : y == 1 ? frame.minY : frame.maxY) / zoom }
                        // Where it was, once it is on whole points.
                        #expect(changed.allSatisfy { abs(still($0) - still(changed.first ?? end)) < 0.1 },
                                "\(kind) \(inner) \(handle): \(changed.map(still)) from \(still(start))")
                        let asked = x != 0 ? 5 : 3, first = changed.first ?? end
                        let less = (x != 0 ? first.width - end.width : first.height - end.height) / zoom
                        #expect(less <= CGFloat(asked) && less >= CGFloat(asked) - 2.1, "\(kind) \(inner) \(handle): \(less) less of \(asked)")
                    }
                }
            }
        }

        @Test(arguments: kinds) func picksAndMovesWhatIsInside(_ kind: IslandWidgetKind) async {
            let spec = kind.spec, size = kind.defaultSize
            for part in spec.progressBars + spec.rulers {
                let stage = EditorStage(kind, size.width, size.height, plus: spec.rulers.isEmpty ? [] : [.rulerUnit])
                await stage.settle(150)
                stage.editing.selected = part
                await stage.settle(150)
                guard stage.editing.selected == part, let target = stage.edited.parts[part]?.frame.size else { continue }
                let view = CGSize(width: EditorStage.size.width - 32 - InnerPartsPanel.controlsWidth - 14, height: 250 - 32)
                let zoom = max(0.5, min((view.width - 40) / target.width, (view.height - 32) / target.height, 6))
                let corner = CGPoint(x: 16, y: EditorStage.editorHeight + 10 + 16)
                let before = stage.widget
                var found: [InnerPart: [CGPoint]] = [:]
                for y in stride(from: 6, to: view.height, by: 9) {
                    for x in stride(from: 6, to: view.width, by: 14) {
                        let point = CGPoint(x: corner.x + x, y: corner.y + y)
                        stage.send(.leftMouseDown, point)
                        stage.send(.leftMouseUp, point)
                        await stage.settle(4)
                        if let inner = stage.editing.innerPart { found[inner, default: []].append(point) }
                    }
                }
                #expect(stage.widget == before, "\(kind) \(part): clicks changed it")
                let wanted = Set((spec.rulers.contains(part) ? [] : [InnerPart.line]) + stage.widget.innerTexts(of: part).map { .text($0) })
                #expect(wanted.subtracting(found.keys).isEmpty, "\(kind) \(part): \(wanted.subtracting(found.keys)) can not be picked")
                for (inner, places) in found {
                    // A press well inside it, off its handles.
                    let from = places[places.count / 2]
                    stage.model.editedWidgets.update(stage.id) { $0 = before }
                    stage.editing.innerPart = nil
                    await stage.settle(60)
                    let side: CGFloat = from.x > corner.x + view.width / 2 ? -1 : 1
                    await stage.drag(from: from, to: (1...6).map { CGPoint(x: from.x + side * 8 * zoom * CGFloat($0) / 6, y: from.y) })
                    await stage.settle(60)
                    let after = stage.widget
                    let moved = after.offset(of: inner, in: part)
                    for other in wanted where other != inner {
                        #expect(after.offset(of: other, in: part) == before.offset(of: other, in: part), "\(kind) \(part): \(other) moved with \(inner)")
                    }
                    // The line fills the drawing across: it stays inside.
                    if inner != .line { #expect(moved.x * side >= 3 && moved.y == 0, "\(kind) \(part): \(inner) moved by \(moved)") }
                }
            }
        }
    }
}
