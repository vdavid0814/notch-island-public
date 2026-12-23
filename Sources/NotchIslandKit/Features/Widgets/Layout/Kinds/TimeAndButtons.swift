import SwiftUI

/// A time and the buttons that start, stop and clear it, as the timer and the stopwatch both have them: on one line, the
/// time at the buttons' end or between them, or the time large over the buttons.
nonisolated struct TimeAndButtons {
    let widget: IslandWidget
    let room: WidgetRoom
    /// nil: switched off.
    let time: ElementID?
    /// The widest it comes to read: it keeps its size as it runs.
    let widest: String

    /// Where a button stands: one, or those that take turns there (+1 while the timer waits, Cancel while it counts).
    /// One with nothing to do now is left out, its place kept: nothing moves as it comes.
    typealias Place = [ElementID]

    /// The same with its buttons as they come: which layout a size has goes by those, so that a button made larger in
    /// Customize does not turn it into another one, with what was arranged by hand in it lost.
    var plain: TimeAndButtons {
        var widget = widget
        widget.buttonLooks = [:]
        return TimeAndButtons(widget: widget, room: room, time: time, widest: widest)
    }

    /// The buttons in a corner of a taller widget, by the room left for them.
    private static let sides: ClosedRange<CGFloat> = 24...44
    /// Between a button and the time beside it, at least, and between two buttons where the time needs the room.
    private static let gap: CGFloat = 5

    // MARK: On one line

    /// `places` from the leading end, the first the main button, and the time at the trailing one, all on the widget's
    /// middle; what is free between the two, for something to stand there. With no time, all of it after the buttons.
    /// `isFilled`: something does, and the time has its own width alone.
    func onMiddle(_ places: [Place], isFilled: Bool = false) -> (slots: [WidgetSlot], free: ClosedRange<CGFloat>) {
        let side = room.isRow ? room.rowButton().height : LayoutKit.points(room.height, 0.58, 32...56).rounded()
        let from = room.isRow ? room.rowInset : room.textMargin, y = (room.height - side) / 2
        var line = line(places, side: side, from: from, y: y)
        let end = room.width - room.textMargin, size = room.isRow ? rowSize : LayoutKit.points(room.height, 0.62, 18...72)
        guard let time else { return (line.slots, line.end...max(end, line.end)) }
        if line.end + Self.gap + width(size) > end { line = self.line(places, side: side, from: from, y: y, gap: Self.gap) }
        let free = line.end...max(end - width(size).rounded(.up), line.end)
        let start = min(isFilled ? free.upperBound : line.end + Self.gap, end - 1)
        let frame = CGRect(x: start, y: 0, width: end - start, height: room.height)
        return (line.slots + [slot(time, frame, size, alignment: .trailing)], free)
    }

    /// The same with nothing between: without its time, the buttons in the middle.
    func row(_ places: [Place]) -> [WidgetSlot] {
        time == nil ? alone(shown(places), side: room.rowButton().height) : onMiddle(places).slots
    }

    private var rowSize: CGFloat { LayoutKit.points(room.height, 0.84, 18...52) }

    /// The same under something as tall as `top`, in the widget's bottom corners, each as far in from the side as from the
    /// bottom. Where the time would be small beside the buttons, they get smaller first.
    func atEnds(_ places: [Place], under top: CGFloat) -> [WidgetSlot] {
        guard let time else { return alone(shown(places), side: Self.tall(room.height - top).rounded(), top: top) }
        let ends = ends(places, under: top)
        let inset = inset(ends.side)
        let frame = CGRect(x: room.width - inset - ends.left, y: room.height - inset - ends.side, width: ends.left, height: ends.side)
        // About as tall as the buttons it stands on their own bottom; clearly smaller, it would seem to have slipped down.
        let isLow = endSize(places, under: top) * LayoutKit.capHeight > ends.side * 0.62
        return ends.line.slots + [slot(time, frame, ends.size, alignment: .trailing,
                                       vertical: isLow ? .bottom : .center)]
    }

    /// How large the time is seen there.
    func endSize(_ places: [Place], under top: CGFloat) -> CGFloat {
        let ends = ends(places, under: top)
        return ends.size * min(ends.left / width(ends.size), 1)
    }

    private func ends(_ places: [Place], under top: CGFloat) -> (line: Line, side: CGFloat, left: CGFloat, size: CGFloat) {
        let space = room.height - top, size = LayoutKit.points(space, 0.84, 18...52)
        // (Made larger in Customize, down to the same.)
        let larger = places.joined().map { widget.buttonLook(of: $0).size }.max() ?? 1
        let most = min(Self.tall(space), room.width * 0.22).rounded(), least = max(most * 0.7, 26) / max(larger, 1)
        func line(_ side: CGFloat, gap: CGFloat = LayoutKit.buttonGap) -> Line {
            let inset = inset(side)
            return self.line(places, side: side, from: inset, y: room.height - inset - side, gap: gap, anchor: .bottomLeading)
        }
        // On three rows the time has room enough, or a line of its own: nothing comes closer for it.
        let isClose = room.height < 100, gap = isClose ? Self.gap : LayoutKit.gap
        var side = most, buttons = line(side)
        func left() -> CGFloat { max(room.width - inset(side) - buttons.end - gap, 1) }
        // Its figures about as tall as the buttons beside them.
        while side > least, width(min(size, side * 0.9)) > left() {
            side -= 1
            buttons = line(side)
        }
        if isClose, width(min(size, side * 0.9)) > left() { buttons = line(side, gap: Self.gap) }
        return (buttons, side, left(), size)
    }

    /// Whether the time stands better in the middle, `first` at its leading side and `last` at its trailing one: on one row
    /// where much would be empty beside it at the end, in a taller widget where it is about as large as over them.
    func isMiddle(_ first: ElementID, _ last: [Place]) -> Bool {
        guard time != nil, !last.isEmpty else { return false }
        let free = onMiddle([[first]] + last).free
        return room.isRow ? free.upperBound - free.lowerBound > Self.mostEmpty * room.outer.width : middle(first, last).width >= width(LayoutKit.points(room.height, 0.54, 28...72)) * 0.9
    }

    /// `first` at the leading end and `last` at the trailing one, the time large in the widget's own middle.
    func between(_ first: ElementID, _ last: [Place]) -> [WidgetSlot] {
        let fit = middle(first, last), y = (room.height - fit.side) / 2
        let main = WidgetSlot.button(first, CGRect(x: fit.inset, y: y, width: fit.side, height: fit.side), ButtonSlot(anchor: .leading, capsule: fit.capsule))
        let frame = CGRect(x: (room.width - fit.width) / 2, y: 0, width: fit.width, height: room.height)
        let text = time.map { slot($0, frame, fit.size, alignment: .center) }
        return [main] + line(last, side: fit.side, from: room.width - fit.inset - fit.last, y: y, capsule: fit.capsule).slots + [text].compactMap { $0 }
    }

    /// How large the time and the buttons beside it are, and how wide the time's room is.
    private struct Middle { var size, side, capsule, inset, last, width: CGFloat }

    /// The time as large as the height holds it, a little less in a widget that is no wider than it needs, the buttons large
    /// too; where there is less room, first those that are capsules are less wide, all alike, then all of them are smaller.
    private func middle(_ first: ElementID, _ last: [Place]) -> Middle {
        let most = room.isRow ? room.rowButton().height : LayoutKit.points(room.height, 0.58, 32...56).rounded()
        let least = room.isRow ? most : (most * 0.78).rounded()
        let share = min(0.7 + max(room.width / room.height - 3.55, 0) * 0.146, 0.84)
        var fit = Middle(size: room.isRow ? rowSize : LayoutKit.points(room.height, share, 18...72), side: most, capsule: WidgetPlacement.capsuleRatio,
                         inset: room.isRow ? room.rowInset : room.textMargin, last: 0, width: 1)
        while true {
            fit.last = last.reduce(-LayoutKit.buttonGap) { $0 + LayoutKit.buttonGap + width(of: $1, side: fit.side, capsule: fit.capsule) }
            let ends = max(room.buttonWidth(widget, first, side: fit.side, capsule: fit.capsule), fit.last)
            fit.width = max(room.width - 2 * (fit.inset + ends + Self.gap), 1)
            if fit.width >= width(fit.size) { return fit }
            if fit.capsule > Self.leastCapsule { fit.capsule -= 0.05 } else if fit.side > least { fit.side -= 1 } else { return fit }
        }
    }

    /// As much of a row's width may be empty between the buttons and the time.
    private static let mostEmpty: CGFloat = 0.24
    /// The least a capsule is wider than tall: it is still seen to be one.
    private static let leastCapsule: CGFloat = 1.25

    // MARK: One over the other

    /// How large the time is over its buttons, where the width holds it.
    private var overSize: CGFloat { LayoutKit.points(room.height, room.height < 100 ? 0.63 : 0.54, 28...72) }

    /// The time large in the middle over `places`, the first in the leading corner and the last in the trailing one; one
    /// button under the middle of it, and with no time all of them in the middle.
    func over(_ places: [Place]) -> [WidgetSlot] {
        // As large as under a timer's ruler.
        let side = fitting(places, side: Self.tall(room.height - TimerLayout.rulerHeight(room) - 4).rounded())
        guard let time else { return alone(shown(places), side: side) }
        // (Large figures, in the middle, come a little nearer the top than letters in its corner.)
        let corners = corners(places, side: side), top = room.textMargin - 1, height = max(corners.top - LayoutKit.sectionGap + 1 - top, 1)
        let rect = CGRect(x: room.textMargin, y: top, width: max(room.width - 2 * room.textMargin, 1), height: height)
        return [slot(time, rect, overSize, alignment: .center)] + corners.slots
    }

    /// The same under something as tall as what is left: the time `size` large, right over the buttons, `side` tall.
    func low(_ places: [Place], size: CGFloat, side: CGFloat) -> [WidgetSlot] {
        let corners = corners(places, side: fitting(places, side: side)), band = LayoutKit.band(size)
        guard let time else { return corners.slots }
        return [slot(time, CGRect(x: room.textMargin, y: corners.top - LayoutKit.sectionGap - 2 - band, width: max(room.width - 2 * room.textMargin, 1), height: band),
                     size, alignment: .center)] + corners.slots
    }

    /// `places` along the bottom, `side` tall, from one corner to the other; one alone in the middle. And their top.
    private func corners(_ places: [Place], side: CGFloat) -> (slots: [WidgetSlot], top: CGFloat) {
        let shown = shown(places), inset = inset(side), top = room.height - inset - side
        var end = -LayoutKit.buttonGap, slots: [WidgetSlot] = []
        for (index, place) in shown.enumerated() {
            // (Its shape grows into the widget from the corner it is in.)
            let share: CGFloat = shown.count == 1 ? 0.5 : CGFloat(index) / CGFloat(shown.count - 1)
            let left = max(inset + (room.width - 2 * inset - side) * share, end + LayoutKit.buttonGap)
            slots += place.map { .button($0, CGRect(x: left, y: top, width: side, height: side), ButtonSlot(anchor: UnitPoint(x: share, y: 1))) }
            end = left + width(of: place, side: side)
        }
        return (slots, top)
    }

    /// Buttons with no time beside them: in the middle — of the widget, or of what is under `top`.
    private func alone(_ places: [Place], side: CGFloat, top: CGFloat = 0) -> [WidgetSlot] {
        let side = fitting(places, side: side), widths = places.map { width(of: $0, side: side) }
        var x = (room.width - widths.reduce(0, +) - LayoutKit.buttonGap * CGFloat(places.count - 1)) / 2
        let y = top > 0 ? room.height - inset(side) - side : (room.height - side) / 2
        return zip(places, widths).flatMap { place, wide -> [WidgetSlot] in
            defer { x += wide + LayoutKit.buttonGap }
            let frame = CGRect(x: x + (wide - side) / 2, y: y, width: side, height: side)
            return place.map { .button($0, frame) }
        }
    }

    // MARK: Its parts

    private func slot(_ id: ElementID, _ frame: CGRect, _ size: CGFloat, alignment: TextStyle.Alignment = .leading,
                      vertical: TextStyle.VerticalAlignment = .center) -> WidgetSlot {
        .text(id, frame, .value(size, alignment: alignment, vertical: vertical, weight: .regular, tone: .accent, widest: widest))
    }

    /// How wide the time is at its widest, `points` large.
    func width(_ points: CGFloat) -> CGFloat { TextMeasure.width(widest, size: points, weight: .regular, isFigure: true) }

    private static func tall(_ space: CGFloat) -> CGFloat { min(max(space * 0.86, sides.lowerBound), sides.upperBound) }

    /// `side`, or as much smaller as `places` need to stand beside each other.
    private func fitting(_ places: [Place], side: CGFloat) -> CGFloat {
        let gaps = LayoutKit.buttonGap * CGFloat(places.count - 1) + 2 * max(0, LayoutKit.closest - room.padding)
        return min(side, ((room.width - gaps) / max(places.reduce(0) { $0 + width(of: $1, side: 1) }, 1)).rounded(.down))
    }

    private typealias Line = (slots: [WidgetSlot], end: CGFloat)

    /// `places` in a line from `x` on, `side` tall: the buttons with something to do now, and where its last place ends.
    /// On a widget's middle they keep to that, in its corner to the corner: one Customize made smaller stays in line.
    private func line(_ places: [Place], side: CGFloat, from start: CGFloat, y: CGFloat, gap: CGFloat = LayoutKit.buttonGap,
                      anchor: UnitPoint = .leading, capsule: CGFloat = WidgetPlacement.capsuleRatio) -> Line {
        var slots: [WidgetSlot] = [], x = start, end = start
        for place in places {
            slots += shown(place).map { .button($0, CGRect(x: x, y: y, width: side, height: side), ButtonSlot(anchor: anchor, capsule: capsule)) }
            end = x + width(of: place, side: side, capsule: capsule).rounded()
            x = end + gap
        }
        return (slots, end)
    }

    /// Those with something to do now.
    private func shown(_ place: Place) -> Place { place.filter { !room.hidden.contains($0) } }
    private func shown(_ places: [Place]) -> [Place] { places.map(shown).filter { !$0.isEmpty } }

    /// The wider of those that take turns.
    private func width(of place: Place, side: CGFloat, capsule: CGFloat = WidgetPlacement.capsuleRatio) -> CGFloat {
        place.map { room.buttonWidth(widget, $0, side: side, capsule: capsule) }.max() ?? 0
    }

    /// How far in buttons in a taller widget's bottom corners stand, `side` tall: as the rounder of the two asks.
    private func inset(_ side: CGFloat) -> CGFloat {
        max(room.inset(.bottomLeading, part: side), room.inset(.bottomTrailing, part: side), LayoutKit.closest - room.padding, 0)
    }
}
