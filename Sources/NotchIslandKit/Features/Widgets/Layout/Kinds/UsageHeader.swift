import AppKit
import SwiftUI

/// The header the battery's chart, its bars and its list of apps share: what the widget is about at its
/// leading end, the day at the other, all on one baseline — the same sizes in widgets as tall, so the
/// three read as one row side by side on a page.
///
/// Its height is that of a small round-ended button in the widget's corner (Usage by App's title is
/// one): the letters stand on the button's middle, concentric with the corner.
nonisolated struct UsageHeader {
    /// A title that is a button: its capsule, and the room between the letters and the capsule's ends.
    static let capsuleHeight: CGFloat = 20
    static let capsuleInset: CGFloat = 8.5
    /// Between a title and the figure after it, and the least before the day at the other end.
    private static let gap = LayoutKit.gap, dayGap: CGFloat = 4
    /// "100%" as wide as a figure is set at one point of size (San Francisco is set wider at small sizes), and "Today" at
    /// one of the day's: the least room either is given.
    static let figureShare: CGFloat = 2.88
    private static let dayShare: CGFloat = 2.92
    /// How much smaller a title may be set to stand beside the figure in a narrow widget.
    private static let leastTitle: CGFloat = 0.88

    /// How large its letters are: larger in a taller widget, where its width has the room.
    struct Sizes: Equatable {
        var title: CGFloat = 12, value: CGFloat = 15, day: CGFloat = 12

        /// Those of a widget as tall, the largest first.
        static func of(_ room: WidgetRoom) -> [Sizes] {
            let title = LayoutKit.points(room.height, 0.1, 12...13.5), least = Sizes()
            let large = Sizes(title: title, value: LayoutKit.points(room.height, 0.155, 15...20), day: title)
            let middle = Sizes(title: min(title, 12.5), value: min(large.value, 16), day: min(title, 12.5))
            return [large, middle, least]
        }
    }

    /// A title: its wordings (the widest gives it its room, so the rest of the header stays where it is),
    /// on a capsule or not.
    struct Title {
        var id: ElementID
        var texts: [String]
        var isButton = false

        func width(_ size: CGFloat) -> CGFloat {
            (texts.map { TextMeasure.width($0, size: size, weight: .semibold) }.max() ?? 0).rounded(.up)
        }
    }

    var slots: [WidgetSlot] = []
    /// Where what is under the header starts.
    var bottom: CGFloat
    /// The day is shown at wider sizes only: here the title and the figure need its room.
    var isWithoutDay = false

    /// The parts shown, from the leading end: the last of several stands at the trailing one. Where they do not fit
    /// beside each other they are smaller, then the day is left out (what is under the header says which it is), and last
    /// the title.
    init(title: Title? = nil, value: ElementID? = nil, day: ElementID? = nil, in room: WidgetRoom) {
        bottom = room.textMargin
        guard title != nil || value != nil || day != nil else { return }
        // Without a background there is no corner to stand in: at the edge its other letters have.
        let inset = min(room.inset(.topLeading, part: Self.capsuleHeight), room.textMargin)
        let end = room.width - room.textMargin
        let start = title?.isButton == true ? inset + Self.capsuleInset : room.textMargin
        let after = title?.isButton == true ? Self.capsuleInset : 0
        func fits(_ sizes: Sizes, title: Title?, day: ElementID?, least: CGFloat = 1) -> Bool {
            let widths = [title.map { start - room.textMargin + $0.width(sizes.title) * least + after },
                          value.map { _ in sizes.value * Self.figureShare }, day.map { _ in sizes.day * Self.dayShare }].compactMap(\.self)
            let gaps = (title != nil && value != nil ? Self.gap : 0) + (day != nil && widths.count > 1 ? Self.dayGap : 0)
            return widths.count < 2 || widths.reduce(0, +) + gaps <= end - room.textMargin
        }
        // Beside a figure, sized for the longest title the family has: the battery's chart and its bars read alike.
        let named = title.map { value == nil || $0.isButton ? $0 : Title(id: $0.id, texts: $0.texts + [DailyUsageWidget.title]) }
        let sizes = Sizes.of(room).first { fits($0, title: named, day: day) } ?? Sizes()
        let hasDay = fits(sizes, title: title, day: day) || !fits(sizes, title: title, day: nil, least: Self.leastTitle)
        let shownDay = hasDay ? day : nil, shownTitle = !hasDay || fits(sizes, title: title, day: day) ? title : nil
        isWithoutDay = day != nil && shownDay == nil

        let baseline = inset + Self.capsuleHeight / 2 + LayoutKit.band(sizes.title) / 2
        bottom = baseline + LayoutKit.sectionGap
        var x = room.textMargin
        func add(_ id: ElementID, _ slot: TextSlot, width: CGFloat) {
            let band = LayoutKit.band(slot.size)
            slots.append(.text(id, CGRect(x: x, y: baseline - band, width: max(width, 1), height: band), slot))
            x += width
        }
        if let shownTitle {
            x = start
            let rest = value != nil && shownDay == nil ? Self.gap + sizes.value * Self.figureShare : 0
            add(shownTitle.id, .name(sizes.title, vertical: .bottom), width: min(shownTitle.width(sizes.title), end - rest - start))
            x += after + (value == nil ? Self.dayGap : Self.gap)
            if shownTitle.isButton { bottom = inset + Self.capsuleHeight + (room.height > 100 ? 8 : 6) }
        }
        if let value {
            let isLast = shownDay == nil
            add(value, .value(sizes.value, alignment: isLast && !slots.isEmpty ? .trailing : .leading, vertical: .bottom, tone: .accent, widest: "100%"),
                width: isLast ? end - x : sizes.value * Self.figureShare)
            x += Self.dayGap
        }
        if let shownDay {
            add(shownDay, .caption(sizes.day, alignment: slots.isEmpty ? .leading : .trailing, vertical: .bottom), width: end - x)
        }
    }
}

nonisolated extension WidgetRoom {
    /// The room under a header, to the margins letters keep: the chart's (its axis's letters stand at its
    /// edges) or the list's. A little less down to a corner rounder than a widget's own.
    func under(_ header: UsageHeader) -> CGRect {
        let bottom = height - max(letterInset(.bottomLeading), letterInset(.bottomTrailing))
        return CGRect(x: textMargin, y: header.bottom, width: max(width - 2 * textMargin, 1), height: max(bottom - header.bottom, 1))
    }
}
