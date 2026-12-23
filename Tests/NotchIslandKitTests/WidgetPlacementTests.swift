import CoreGraphics
import Foundation
import Testing
@testable import NotchIslandKit

/// What Customize changes and where that puts the parts (`WidgetPlacement`), at the size it was made at and
/// at others.
@MainActor struct WidgetPlacementTests {
    static func widget(_ kind: IslandWidgetKind, _ size: GridSize? = nil) -> IslandWidget {
        let size = size ?? kind.defaultSize
        return IslandWidget(kind: kind, frame: GridRect(column: 0, row: 0, width: size.width, height: size.height), options: kind.defaultOptions)
    }

    static func frames(_ widget: IslandWidget) -> [ElementID: CGRect] {
        Dictionary(uniqueKeysWithValues: WidgetPlacement.parts(of: widget, in: WidgetLayoutTests.room(widget)).map { ($0.id, $0.frame) })
    }

    private func isNear(_ a: CGRect?, _ b: CGRect?, within: CGFloat = 0.6) -> Bool {
        guard let a, let b else { return a == b }
        return abs(a.minX - b.minX) <= within && abs(a.minY - b.minY) <= within && abs(a.width - b.width) <= within && abs(a.height - b.height) <= within
    }

    /// A part put somewhere is there, and no other has moved.
    @Test(arguments: IslandWidgetKind.allCases) func putsAPartWhereItIsTold(_ kind: IslandWidgetKind) {
        let widget = Self.widget(kind)
        guard !widget.isOneElement else { return }
        let room = WidgetLayoutTests.room(widget), before = Self.frames(widget)
        for (id, frame) in before {
            var moved = widget
            let place = frame.offsetBy(dx: 3, dy: -2)
            WidgetPlacement.set(id, to: place, in: &moved, room: room)
            let after = Self.frames(moved)
            #expect(isNear(after[id], place), "\(kind.rawValue) \(id.rawValue) moved")
            // (Of a title and an artist the one without a box of its own keeps off the other.)
            let beside = widget.sharingTexts.contains(id) ? Set(widget.sharingTexts) : [id]
            #expect(after.filter { !beside.contains($0.key) }.allSatisfy { isNear($0.value, before[$0.key]) }, "\(kind.rawValue) \(id.rawValue): others moved")
            var sized = widget
            let large = CGRect(x: frame.minX, y: frame.minY, width: frame.width * 1.25, height: frame.height * 1.25)
            WidgetPlacement.set(id, to: large, in: &sized, room: room)
            #expect(isNear(Self.frames(sized)[id], large), "\(kind.rawValue) \(id.rawValue) sized: \(String(describing: Self.frames(sized)[id])) for \(large)")
            // Put back, it is as the widget comes.
            sized.resetPart(id)
            #expect(isNear(Self.frames(sized)[id], frame), "\(kind.rawValue) \(id.rawValue) reset")
        }
    }

    /// Written down at another size (`rebased`), a widget is drawn there as it was.
    @Test(arguments: IslandWidgetKind.allCases) func isDrawnTheSameOnceWrittenDown(_ kind: IslandWidgetKind) {
        var widget = Self.widget(kind)
        guard !widget.isOneElement else { return }
        let room = WidgetLayoutTests.room(widget)
        for (index, (id, frame)) in Self.frames(widget).sorted(by: { $0.key.rawValue < $1.key.rawValue }).enumerated() {
            WidgetPlacement.set(id, to: CGRect(x: frame.minX + CGFloat(index % 3) * 2, y: frame.minY + 1, width: frame.width * 1.1, height: frame.height * 1.1), in: &widget, room: room)
        }
        for item in WidgetLayoutTests.cases(kind) where item.widget.options == kind.defaultOptions {
            var other = widget
            other.frame = item.widget.frame
            let drawn = Self.frames(other)
            let written = WidgetPlacement.rebased(other, in: item.room)
            #expect(written.designSize == other.frame.size)
            for (id, frame) in Self.frames(written) {
                #expect(isNear(frame, drawn[id], within: 1.1), "\(item.name) \(id.rawValue): \(frame) for \(String(describing: drawn[id]))")
            }
        }
    }

    /// Taken along to any other size, what was placed inside the widget is still inside it.
    @Test(arguments: IslandWidgetKind.allCases) func staysInsideAtOtherSizes(_ kind: IslandWidgetKind) {
        var widget = Self.widget(kind)
        guard !widget.isOneElement else { return }
        let room = WidgetLayoutTests.room(widget)
        for (id, frame) in Self.frames(widget) where room.bounds.insetBy(dx: 4, dy: 4).contains(frame) {
            WidgetPlacement.set(id, to: frame.offsetBy(dx: 3, dy: 3), in: &widget, room: room)
        }
        for item in WidgetLayoutTests.cases(kind) where item.widget.options == kind.defaultOptions {
            var other = widget
            other.frame = item.widget.frame
            let edge = item.room.bounds.insetBy(dx: -item.room.padding - 0.5, dy: -item.room.padding - 0.5)
            for (id, frame) in Self.frames(other) where frame.width <= edge.width && frame.height <= edge.height {
                #expect(edge.contains(frame), "\(item.name) \(id.rawValue): \(frame)")
            }
        }
    }

    /// The size its parts were placed at is stored with it, in cells and in points, and read back.
    @Test func theDesignSizeIsStored() throws {
        var widget = Self.widget(.nowPlaying)
        #expect(widget.effectiveDesignSize == IslandWidgetKind.nowPlaying.defaultSize)
        widget.designSize = GridSize(width: 6, height: 2)
        widget.designPoints = CGSize(width: 280, height: 88)
        let read = try JSONDecoder().decode(IslandWidget.self, from: JSONEncoder().encode(widget))
        #expect(read.designSize == widget.designSize && read.designPoints == widget.designPoints)
    }

    /// Laid out another way (three rows, then one), where the parts were placed means nothing: they are
    /// where that layout has them, their looks kept.
    @Test func laidOutAnotherWayThePlacesGo() throws {
        var widget = Self.widget(.nowPlaying, GridSize(width: 7, height: 3))
        let room = WidgetLayoutTests.room(widget)
        let title = try #require(Self.frames(widget)[.trackInfo])
        widget.textStyles[.trackInfo, default: .plain].isBold = true
        WidgetPlacement.set(.trackInfo, to: CGRect(x: title.minX - 20, y: 50, width: 90, height: 30), in: &widget, room: room)
        widget.frame.height = 1
        var plain = widget
        plain.offsets = [:]
        plain.textStyles = [:]
        #expect(Self.frames(widget) == Self.frames(plain))
        let part = WidgetPlacement.parts(of: widget, in: WidgetLayoutTests.room(widget)).first { $0.id == .trackInfo }
        #expect(part?.style.isBold == true && part?.style.box == nil)
        // Back at its size, all is as it was placed.
        widget.frame.height = 3
        #expect(Self.frames(widget)[.trackInfo]?.width == 90)
    }

    /// Laid out another way, a shape added is still where it was put, in its own proportions; one across the
    /// widget still reaches across it.
    @Test func laidOutAnotherWayAShapeStays() throws {
        let id = ElementID(rawValue: "figure.test")
        var widget = Self.widget(.nowPlaying, GridSize(width: 7, height: 3))
        widget.figures = [WidgetFigure(id: id, kind: .square)]
        let room = WidgetLayoutTests.room(widget)
        WidgetPlacement.set(id, to: CGRect(x: room.width - 40, y: 10, width: 30, height: 30), in: &widget, room: room)
        WidgetPlacement.set(.trackInfo, to: CGRect(x: 150, y: 50, width: 90, height: 30), in: &widget, room: room)
        widget.frame.height = 1
        let low = WidgetLayoutTests.room(widget), after = Self.frames(widget), shape = try #require(after[id])
        #expect(abs((low.width - shape.maxX) - 10) < 1 && abs(shape.width - shape.height) < 0.01, "\(shape) in \(low.size)")
        #expect(shape.height < 15 && low.bounds.contains(shape), "\(shape) in \(low.size)")
        var line = Self.widget(.nowPlaying, GridSize(width: 7, height: 3))
        line.figures = widget.figures
        WidgetPlacement.set(id, to: CGRect(x: 10, y: 60, width: room.width - 20, height: 2), in: &line, room: room)
        let thick = try #require(Self.frames(line)[id]).height
        line.frame.width = 5
        let narrow = WidgetLayoutTests.room(line), across = try #require(Self.frames(line)[id])
        #expect(abs(across.height - thick) < 0.01 && abs(narrow.width - across.width - 20) < 8, "\(across) in \(narrow.size)")
        #expect(after[.trackInfo] == Self.frames(widget.withoutPlacement)[.trackInfo])
        // Written down there, it is where it was drawn.
        #expect(isNear(Self.frames(WidgetPlacement.rebased(widget, in: low))[id], shape))
    }

    /// One cell that is its one part (a control's button, the battery's ring) keeps it where the widget
    /// puts it: what was moved or sized at a larger size is not drawn there.
    @Test func aOneCellWidgetIsItsOnePart() {
        var battery = Self.widget(.battery, GridSize(width: 1, height: 1))
        #expect(battery.isOneElement)
        let own = Self.frames(battery)
        battery.offsets[.batteryRing] = ElementOffset(x: 40, y: 0)
        battery.scales[.batteryRing] = ElementScale(x: 2, y: 2)
        #expect(Self.frames(battery) == own)
        #expect(Self.widget(.wifi, GridSize(width: 1, height: 1)).isOneElement)
        #expect(!Self.widget(.wifi, GridSize(width: 2, height: 1)).isOneElement)
        #expect(!Self.widget(.worldClock, GridSize(width: 1, height: 1)).isOneElement)
    }

    /// A widget nobody changed is its layout.
    @Test(arguments: IslandWidgetKind.allCases) func leavesTheLayoutAlone(_ kind: IslandWidgetKind) {
        let widget = Self.widget(kind), room = WidgetLayoutTests.room(widget)
        for slot in WidgetLayouts.layout(widget, room).slots where !(slot.button != nil && widget.buttonLook(of: slot.id).material.hasShape) {
            let isAtEdges = kind.spec.images.contains(slot.id) && widget.imageLook(of: slot.id).fit == .edges
            #expect(Self.frames(widget)[slot.id] == (isAtEdges ? slot.edges ?? slot.frame : slot.frame), "\(kind.rawValue) \(slot.id.rawValue)")
        }
    }

    /// The texts inside a line are taken along with it: as large, and as far from their places, on a longer one.
    @Test func takesInnerTextsAlong() {
        var widget = Self.widget(.nowPlaying, GridSize(width: 7, height: 3))
        let room = WidgetLayoutTests.room(widget)
        widget.textStyles[.elapsedTime, default: .plain].box = .init(width: 40, height: 12)
        widget.setOffset(ElementOffset(x: 10, y: 4), of: .text(.elapsedTime), in: .progress)
        widget = WidgetPlacement.rebased(widget, in: room)
        var wide = widget
        wide.frame.width = 12
        let part = WidgetPlacement.parts(of: wide, in: WidgetLayoutTests.room(wide)).first { $0.id == .progress }
        let old = WidgetPlacement.parts(of: widget, in: room).first { $0.id == .progress }
        let ratio = (part?.frame.width ?? 0) / (old?.frame.width ?? 1)
        #expect(ratio > 1.5)
        #expect(abs((part?.texts[.elapsedTime]?.box?.width ?? 0) - 40) < 0.5)
        #expect(abs((part?.line.elapsedOffset.x ?? 0) - 10) < 0.5)
        #expect(part?.texts[.elapsedTime]?.box?.height == 12)
    }

    /// Placed on its own inside a line, a text is where its box was put; put back, as the line has it.
    @Test func placesAnInnerText() {
        var widget = Self.widget(.nowPlaying, GridSize(width: 7, height: 3))
        let own = CGRect(x: 94, y: 18, width: 86, height: 8), slot = TextSlot.caption(11, alignment: .trailing, vertical: .top)
        let inner = PlacedPart.innerText(.remainingTime, own, slot, style: nil)
        let box = CGRect(x: 100, y: 10, width: 44, height: 16)
        widget.setBox(box, of: inner, in: .progress)
        let placed = PlacedPart.innerText(.remainingTime, own, slot, style: widget.textStyles[.remainingTime],
                                          offset: widget.offset(of: .text(.remainingTime), in: .progress))
        #expect(isNear(placed.frame, box))
        #expect(widget.isPlaced(.text(.remainingTime), in: .progress))
        widget.putBack(.text(.remainingTime), in: .progress)
        #expect(!widget.isPlaced(.text(.remainingTime), in: .progress) && widget.textStyles[.remainingTime] == nil)
    }
}
