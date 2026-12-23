import CoreGraphics
import Testing
@testable import NotchIslandKit

/// Every kind's layout, at every size it takes and with every part on and off: what each of them keeps to,
/// however a widget is made.
@MainActor struct WidgetLayoutTests {
    /// A widget and the inside it is laid out in on an island of `scale`.
    struct Case {
        let widget: IslandWidget
        let room: WidgetRoom
        let scale: IslandScale

        var name: String {
            "\(widget.kind.rawValue) \(widget.frame.width)×\(widget.frame.height) \(scale.rawValue) [\(widget.options.map(\.rawValue).sorted().joined(separator: " "))]"
        }
    }

    static func room(_ widget: IslandWidget, scale: IslandScale = .standard) -> WidgetRoom {
        let layout = IslandLayout(notch: CGSize(width: 185, height: 32), scale: scale)
        let size = WidgetBoardGeometry(size: WidgetsSettingsPage.boardSize(layout), grid: .standard).laidSize(for: widget.frame)
        return IslandWidgetView.room(widget, size: size, board: WidgetBoardShape(grid: .standard, cornerRadius: ConcentricGeometry.boardCornerRadius(layout)))
    }

    /// As it comes, with everything on, with nothing on, and with each part switched the other way.
    static func options(_ kind: IslandWidgetKind) -> [Set<ElementID>] {
        let own = kind.defaultOptions
        return [own, Set(kind.options), []] + kind.options.map { own.symmetricDifference([$0]) }
    }

    static func cases(_ kind: IslandWidgetKind, scales: [IslandScale] = [.standard]) -> [Case] {
        let lower = kind.minimumSize, upper = kind.maximumSize
        return (lower.height...upper.height).flatMap { height in
            (lower.width...upper.width).flatMap { width in
                options(kind).flatMap { options in
                    scales.map { scale in
                        // In the board's bottom corner, whose curve is the roundest.
                        let frame = GridRect(column: 0, row: BoardGrid.standard.rows - height, width: width, height: height)
                        let widget = IslandWidget(kind: kind, frame: frame, options: options)
                        return Case(widget: widget, room: room(widget, scale: scale), scale: scale)
                    }
                }
            }
        }
    }

    /// Each part once, only those the widget shows, and none past the widget's edge.
    @Test(arguments: IslandWidgetKind.allCases) func partsAreInsideTheWidget(_ kind: IslandWidgetKind) {
        for item in Self.cases(kind, scales: [.extraSmall, .standard, .large]) {
            let slots = WidgetLayouts.layout(item.widget, item.room).slots
            #expect(Set(slots.map(\.id)).count == slots.count, "\(item.name): a part twice")
            let edge = item.room.bounds.insetBy(dx: -item.room.padding - 0.5, dy: -item.room.padding - 0.5)
            for slot in slots {
                #expect(edge.contains(slot.frame), "\(item.name): \(slot.id.rawValue) \(slot.frame) in \(item.room.size)")
                #expect(slot.frame.width >= 4 && slot.frame.height >= 3, "\(item.name): \(slot.id.rawValue) is \(slot.frame.size)")
                #expect(kind.spec.movable.contains(slot.id), "\(item.name): \(slot.id.rawValue) cannot be picked in Customize")
            }
        }
    }

    /// No text or button over another, nor half over a drawing: inside a ring, or clear of it.
    @Test(arguments: IslandWidgetKind.allCases) func partsAreClearOfEachOther(_ kind: IslandWidgetKind) {
        for item in Self.cases(kind, scales: [.extraSmall, .standard, .large]) {
            let slots = WidgetLayouts.layout(item.widget, item.room).slots
            for (index, slot) in slots.enumerated() {
                for other in slots.dropFirst(index + 1) {
                    let shared = slot.frame.intersection(other.frame)
                    guard !shared.isNull, shared.width > 0.6, shared.height > 0.6 else { continue }
                    // (The timer's +1 and Cancel take turns in one place.)
                    if Set([slot.id, other.id]) == [.addMinute, .timerCancel], slot.frame == other.frame { continue }
                    func holds(_ outer: WidgetSlot, _ inner: WidgetSlot) -> Bool {
                        (outer.content == .drawing || kind.spec.rings.contains(outer.id)) && outer.frame.insetBy(dx: -0.6, dy: -0.6).contains(inner.frame)
                    }
                    let isInside = holds(slot, other) || holds(other, slot)
                    #expect(isInside, "\(item.name): \(slot.id.rawValue) \(slot.frame) and \(other.id.rawValue) \(other.frame)")
                }
            }
        }
    }

    /// Letters no smaller than can be read, in rooms their letters fit in.
    @Test(arguments: IslandWidgetKind.allCases) func textsAreLegible(_ kind: IslandWidgetKind) {
        for item in Self.cases(kind, scales: [.extraSmall, .standard, .large]) {
            for slot in WidgetLayouts.layout(item.widget, item.room).slots {
                guard let text = slot.text else { continue }
                #expect(text.size >= 8.5, "\(item.name): \(slot.id.rawValue) is set at \(text.size)")
                #expect(slot.frame.height + 0.6 >= LayoutKit.band(text.least), "\(item.name): \(slot.id.rawValue) has \(slot.frame.height) for \(text.least) pt")
                #expect(slot.frame.width >= 12, "\(item.name): \(slot.id.rawValue) is \(slot.frame.width) wide")
            }
        }
    }

    /// A layout is of the widget and its room alone, and as it was asked for: twice the same.
    @Test(arguments: IslandWidgetKind.allCases) func everySizeShowsSomething(_ kind: IslandWidgetKind) {
        for item in Self.cases(kind) where item.widget.options == kind.defaultOptions {
            let layout = WidgetLayouts.layout(item.widget, item.room)
            #expect(!layout.slots.isEmpty, "\(item.name) is empty")
            #expect(layout == WidgetLayouts.layout(item.widget, item.room))
        }
    }

    /// A round button in one of the widget's corners is as far from its side as from its top or bottom.
    @Test(arguments: IslandWidgetKind.allCases) func cornerButtonsAreConcentric(_ kind: IslandWidgetKind) {
        for item in Self.cases(kind) {
            let outer = CGRect(origin: .zero, size: item.room.outer)
            for part in WidgetPlacement.parts(of: item.widget, in: item.room) {
                guard let anchor = part.button?.anchor, part.look.material.hasShape, !item.widget.isOneElement else { continue }
                let frame = part.frame.offsetBy(dx: item.room.padding, dy: item.room.padding)
                // From the corner it belongs to; a second button of a row is farther from it.
                let side = anchor.x == 0 ? frame.minX : outer.maxX - frame.maxX, end = anchor.y == 0 ? frame.minY : outer.maxY - frame.maxY
                guard anchor.x != 0.5, side < 14, end < 14, frame.height < outer.height * 0.8 else { continue }
                #expect(abs(side - end) <= 1.5, "\(item.name): \(part.id.rawValue) is \(side) from the side, \(end) from the end")
            }
        }
    }

    /// The timer's and the stopwatch's time is what is read first: large enough whatever stands beside it,
    /// whole at its widest, its buttons never too small to press.
    @Test(arguments: [IslandWidgetKind.timer, .stopwatch]) func theTimeKeepsItsRoom(_ kind: IslandWidgetKind) throws {
        for item in Self.cases(kind, scales: [.extraSmall, .standard, .large]) where item.widget.shows(.readout) {
            let slots = WidgetLayouts.layout(item.widget, item.room).slots
            let slot = try #require(slots.first { $0.id == .readout }, "\(item.name) has no time"), text = try #require(slot.text)
            let fit = TextFit.fit(text.widest ?? "", in: slot.frame.size, style: TextStyle(), slot: text, isBox: false)
            #expect(!fit.isCut, "\(item.name): its time is cut in \(slot.frame.size)")
            #expect(fit.points >= 12, "\(item.name): its time is \(fit.points) pt")
            for button in slots where button.button != nil {
                #expect(min(button.frame.width, button.frame.height) >= 24, "\(item.name): \(button.id.rawValue) is \(button.frame.size)")
            }
        }
    }
}
