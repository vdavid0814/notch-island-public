import AppKit
import SwiftUI

/// The room a widget's parts are laid out in: its inside (less the padding round it), and what the
/// layout needs to know of the widget round it.
nonisolated struct WidgetRoom: Equatable, Sendable {
    /// The widget's inside, in points.
    var size: CGSize
    /// From the inside to the widget's edge.
    var padding: CGFloat = WidgetMetrics.padding
    /// The widget's own corners: parts in them are concentric with them.
    var corners: RectangleCornerRadii = .uniform(WidgetMetrics.cornerRadius)
    /// Between two cells of its board: by it, how large the widget is at another size (`WidgetPlacement.designRoom`).
    var gap: CGFloat = BoardGrid.standard.gap
    /// Parts switched on that have nothing to show now (Cancel while no timer runs): the layout may
    /// give their room to others.
    var hidden: Set<ElementID> = []
    /// Buttons that say a word now instead of showing a symbol (Listen Again), by how wide it is.
    var words: [ElementID: CGFloat] = [:]
    /// How large a text that reads something else every time (a song's title) is whole on one line of its room, on two
    /// and more, in points; 0: too small to read. Told by the widget as it draws them, for those that share a room
    /// by what they need of it; empty: not known, laid out for a short one, with room for a long one's second line.
    var whole: [ElementID: [CGFloat]] = [:]
    /// The song Now Playing names, and what its title and artist need of their room (`SongTexts`); nil: laid out for any.
    var song: SongRoom?

    var width: CGFloat { size.width }
    var height: CGFloat { size.height }
    var bounds: CGRect { CGRect(origin: .zero, size: size) }
    /// The widget with its padding.
    var outer: CGSize { CGSize(width: size.width + 2 * padding, height: size.height + 2 * padding) }

    /// The inside of a widget `outer` large.
    init(outer: CGSize, padding: CGFloat, corners: RectangleCornerRadii = .uniform(WidgetMetrics.cornerRadius), hidden: Set<ElementID> = []) {
        size = CGSize(width: max(0, outer.width - 2 * padding), height: max(0, outer.height - 2 * padding))
        self.padding = padding
        self.corners = corners
        self.hidden = hidden
    }

    init(size: CGSize, padding: CGFloat = WidgetMetrics.padding, corners: RectangleCornerRadii = .uniform(WidgetMetrics.cornerRadius)) {
        self.size = size
        self.padding = padding
        self.corners = corners
    }

    func hiding(_ parts: Set<ElementID>) -> WidgetRoom {
        var room = self
        room.hidden.formUnion(parts)
        return room
    }

    /// Whether `widget` draws `part` in this room: switched on and with something to show.
    func shows(_ part: ElementID, of widget: IslandWidget) -> Bool { widget.shows(part) && !hidden.contains(part) }
}

/// A song's title and artist in Now Playing's room.
nonisolated struct SongRoom: Equatable, Sendable {
    /// In the words that are shown (`SongTitle`).
    var title: String
    var artist: String
    /// In all the words the player has for it.
    var full: Names?
    /// How tall a box each of the two needs in the room they share, where it is not read in the ones every song has; nil: it is.
    var titleBox: CGFloat?
    var artistBox: CGFloat?
    /// The artist's letters are never larger: as large as the title's by themselves (`SongTexts.limit`).
    var artistLimit: CGFloat?
    /// Boxes too small for this song, as large as it needs them.
    var boxes: [ElementID: CGRect] = [:]

    /// It in another room, not fitted there.
    var unfitted: SongRoom { SongRoom(title: title, artist: artist, full: full) }

    nonisolated struct Names: Equatable, Sendable {
        var title: String
        var artist: String
    }
}

/// Where a widget's layout puts one of its parts, and how it sets it: what Customize's changes start
/// from. The layout is a function of the widget and its room alone, so the widget, its editor and its tests all
/// see the same places. It never goes by what a value reads now — nothing moves as that changes; what little it
/// has to know (the words on a button, how long a song's title is) its room says.
nonisolated struct WidgetSlot: Equatable, Sendable, Identifiable {
    var id: ElementID
    /// In the widget's inside, from its top-leading corner.
    var frame: CGRect
    var content: Content = .drawing
    /// A line bent round: a ring, a dial.
    var isRound = false
    /// A picture's frame where it is set to reach the widget's edges (`ImageLook.Fit.edges`): to those it is by, past
    /// them where it is cut. nil: a square as tall as the widget at its leading edge.
    var edges: CGRect?

    nonisolated enum Content: Equatable, Sendable {
        /// A part that draws itself in its frame: a line, a ring, a chart, a picture, a list.
        case drawing
        case text(TextSlot)
        case button(ButtonSlot)
    }

    var text: TextSlot? { if case .text(let slot) = content { slot } else { nil } }
    var button: ButtonSlot? { if case .button(let slot) = content { slot } else { nil } }

    static func text(_ id: ElementID, _ frame: CGRect, _ slot: TextSlot) -> WidgetSlot {
        WidgetSlot(id: id, frame: frame, content: .text(slot))
    }

    static func button(_ id: ElementID, _ frame: CGRect, _ slot: ButtonSlot = ButtonSlot()) -> WidgetSlot {
        WidgetSlot(id: id, frame: frame, content: .button(slot))
    }

    static func drawing(_ id: ElementID, _ frame: CGRect, isRound: Bool = false) -> WidgetSlot {
        WidgetSlot(id: id, frame: frame, isRound: isRound)
    }
}

/// How a widget sets one of its texts, before Customize changes it.
///
/// Its frame is measured in letters, not in lines: the top of the frame is the top of the capitals,
/// its bottom the last baseline (what hangs under the baseline hangs under the frame). So two texts,
/// or a text and a button, line up by what is seen. (One with a `box` is measured with all of its letters.)
nonisolated struct TextSlot: Equatable, Hashable, Sendable {
    /// As large as this where it fits, in points; a longer text as much smaller as it takes to be whole
    /// (`overflow`). One too long to be read whole is cut at `least`, about three quarters: smaller, it no
    /// longer goes with what is beside it.
    var size: CGFloat
    var least: CGFloat = 8
    /// What gives where a text is too long, until Customize says (`overflow(_:isBox:)`): a list's lines are all as
    /// large, and cut.
    var overflow = TextStyle.Overflow.shrink
    var weight: NSFont.Weight = .regular
    var design: TextStyle.Design = .standard
    var alignment: TextStyle.Alignment = .leading
    var vertical: TextStyle.VerticalAlignment = .center
    /// At most this many lines: more than one only where it keeps the letters larger.
    var lines = 1
    /// Its size and its lines are for what it reads now (`WidgetRoom.whole`): set on just those.
    var isExact = false
    /// Its frame is a box as Customize's are, so tall: the text goes on as many lines as there is room for, whole with what
    /// hangs under it, and the editor outlines and lines up the box, not the letters. nil: a line of the widget's.
    var box: CGFloat?
    /// Its letters are never larger than this by themselves.
    var limit: CGFloat?
    /// It shares its room with another text by how long each is (a song's title and artist, `SongTexts`): its box is what it
    /// has, also at a size that was set.
    var sharesRoom = false
    var tone: Tone = .primary
    /// Figures all as wide, so a running number does not wobble.
    var hasEvenDigits = false
    /// The widest text it comes to show: sized for it, so the letters keep their size as it changes.
    var widest: String?
    /// What the text ends in where that is only its unit ("%", " GB"): set smaller and dimmer on its line, and
    /// counted half in what stands in the middle.
    var unit: String?
    /// So is every unit after a figure ("3d 4h", "9:41 PM"), whatever they are in the user's language.
    var hasSmallUnits = false

    /// A unit's size to its figure's.
    static let unitShare: CGFloat = 0.54

    /// The end of `text` that is its `unit`: on a line of its own, that without the space before it.
    static func unit(_ unit: String?, in text: String) -> String? {
        guard let unit, !text.hasSuffix(unit) else { return unit }
        let alone = unit.trimmingCharacters(in: .whitespaces)
        return text == alone ? alone : nil
    }

    /// The parts of `text` set as units: its `unit`, or each word right after a figure, with the space between them.
    func units(in text: String) -> [Range<String.Index>] {
        guard hasSmallUnits else {
            return Self.unit(unit, in: text).map { [text.index(text.endIndex, offsetBy: -$0.count)..<text.endIndex] } ?? []
        }
        return text.matches(of: /\d(\s?°?\p{L}+)/).map { $0.output.1.startIndex..<$0.output.1.endIndex }
    }

    /// The size a text set at `points` (by Customize) is cut at where it is too long to be whole: as much smaller
    /// as the widget's own is.
    func least(at points: CGFloat) -> CGFloat { min(points, size) * min(least / size, 1) }

    /// What gives where a text is too long, in `style`: in a box Customize gave it, one of a list is on its own.
    func overflow(_ style: TextStyle, isBox: Bool) -> TextStyle.Overflow { style.overflow ?? (isBox && box == nil ? .shrink : overflow) }

    /// The largest they grow by themselves, in a box Customize gave them: still a part of this widget.
    var most: CGFloat { size * (hasEvenDigits ? 3.5 : 2) }

    /// That in one `height` tall: where its layout gave it a box already, as much larger as Customize made it taller.
    func most(in height: CGFloat) -> CGFloat {
        guard let box else { return most }
        return min(size * min(max(height / max(box, 1), 1), hasEvenDigits ? 3.5 : 1.5), limit ?? .infinity)
    }

    nonisolated enum Tone: Hashable, Sendable {
        /// The widget's main text.
        case primary
        /// Its captions, dimmer.
        case secondary
        /// In the widget's own colour (the timer's orange).
        case accent
    }

    /// A figure: the value a widget is about.
    static func value(_ size: CGFloat, alignment: TextStyle.Alignment = .leading, vertical: TextStyle.VerticalAlignment = .center,
                      weight: NSFont.Weight = .semibold, tone: Tone = .primary, widest: String? = nil, unit: String? = nil) -> TextSlot {
        TextSlot(size: size, least: 9, weight: weight, design: .rounded, alignment: alignment, vertical: vertical, tone: tone,
                 hasEvenDigits: true, widest: widest, unit: unit)
    }

    /// A name: what the widget, or its main part, is called.
    static func name(_ size: CGFloat, alignment: TextStyle.Alignment = .leading, vertical: TextStyle.VerticalAlignment = .center,
                     lines: Int = 1) -> TextSlot {
        TextSlot(size: size, least: max(size * 0.72, 8), weight: .semibold, alignment: alignment, vertical: vertical, lines: lines)
    }

    /// A caption: a word beside or over the value.
    static func caption(_ size: CGFloat, alignment: TextStyle.Alignment = .leading, vertical: TextStyle.VerticalAlignment = .center,
                        lines: Int = 1) -> TextSlot {
        TextSlot(size: size, least: max(size * 0.75, 7.5), weight: .medium, alignment: alignment, vertical: vertical, lines: lines, tone: .secondary)
    }
}

/// How a widget draws one of its buttons, before Customize changes it. Its frame is the button's
/// round shape; a symbol without a shape stands in it.
nonisolated struct ButtonSlot: Equatable, Hashable, Sendable {
    /// Where it keeps to as it is made larger, smaller or wider, and where a symbol alone stands: a
    /// button in the widget's bottom-leading corner grows from that corner.
    var anchor: UnitPoint = .center
    /// The symbol's size without a shape, as a share of the frame's shorter side.
    var symbolShare: CGFloat = 0.62
    /// Its size on a shape; nil: every button's (`WidgetButton.shapedShare`).
    var shapedShare: CGFloat?
    /// Its width to its height as a capsule.
    var capsule = WidgetPlacement.capsuleRatio
    /// How large its shape is, where that is not its frame's shorter side: a symbol alone keeps a small
    /// room beside its text, and a shape behind it reaches over that.
    var shapeSide: CGFloat?
    /// The widget itself is the button (one cell): its background is the button's shape.
    var isWidget = false
    /// It keeps its frame whatever its look's shape and size: a ring or a dial, with the look inside it.
    var keepsFrame = false
}

/// Every part of a widget in a room. `arrangement` tells apart the ways a kind lays itself out (a row,
/// a column, a ring): between two rooms laid out alike, what Customize placed is taken along.
nonisolated struct WidgetLayout: Equatable, Sendable {
    var arrangement = 0
    var slots: [WidgetSlot] = []

    subscript(_ id: ElementID) -> WidgetSlot? { slots.first { $0.id == id } }
}

// MARK: Boxes

nonisolated extension TextSlot {
    /// How far letters reach over their capitals (an accent) and under their line, as shares of their size: a figure's hardly do.
    fileprivate var reach: (up: CGFloat, down: CGFloat) { hasEvenDigits ? (0.03, Self.figureHang) : (0.19, 0.21) }
    /// A comma's under a figure.
    static let figureHang: CGFloat = 0.1

    /// On how many lines at most it goes by itself: its layout's, and as many as there is room for in a box Customize made taller.
    func mostLines(_ style: TextStyle, isBox: Bool, height: CGFloat) -> Int {
        if let lines = style.maxLines { return lines }
        guard isBox, !hasEvenDigits else { return lines }
        return sharesRoom || box.map { height > $0 * 1.05 } ?? true ? .max : lines
    }

    /// How tall a room so many lines `points` large need: their letters, in a box with what reaches over and under them.
    func height(_ points: CGFloat, lines: Int) -> CGFloat {
        LayoutKit.band(points, lines: lines) + (box == nil ? 0 : (reach.up + reach.down) * points)
    }

    /// The box round a text whose letters stand in `frame`, no further than `free`: they stay where they are in it.
    fileprivate func boxed(_ room: CGRect, free: ClosedRange<CGFloat>) -> CGRect {
        // (A box reaches further under a figure than over it: in the middle of more room than its letters take, up by half of that.)
        let more = vertical == .center ? min((reach.down - reach.up) * size, max(room.height - LayoutKit.band(size), 0)) / 2 : 0
        let frame = room.offsetBy(dx: 0, dy: -max(more, 0))
        // (Letters that start at the top of their room start there in the box: an accent pushes its own line down.)
        let up = vertical == .top ? 0 : reach.up * size
        let top = max(frame.minY - up, min(free.lowerBound, frame.minY)), bottom = min(frame.maxY + reach.down * size, max(free.upperBound, frame.maxY))
        return CGRect(x: frame.minX, y: top, width: frame.width, height: bottom - top)
    }
}

nonisolated extension WidgetSlot {
    /// Where a text's letters may stand in its box, from their capitals to their line.
    var letters: CGRect {
        guard let text, text.box != nil else { return frame }
        let up = text.vertical == .top ? 0 : text.reach.up * text.size, down = text.reach.down * text.size
        return CGRect(x: frame.minX, y: frame.minY + up, width: frame.width, height: max(frame.height - up - down, 1))
    }
}

nonisolated extension WidgetLayout {
    /// Every text in a box from the start, as one Customize gives it: all the room its layout has for it, the same whatever it
    /// reads. It is what is outlined, dragged and lined up; the letters go into it, up to their size.
    func boxed(in room: WidgetRoom) -> WidgetLayout {
        var layout = self
        for index in slots.indices {
            guard var text = slots[index].text, text.box == nil else { continue }
            let frame = slots[index].frame
            // Up and down to five points before the widget's edge — a large figure in its corner, which has only a comma's room
            // under it, all but to that — and half the way to a text over or under it, all of it to anything else.
            let edge = text.hasEvenDigits ? 1 : NowPlayingLayout.gap
            var low = edge - room.padding, high = room.height + room.padding - edge
            for (other, slot) in slots.enumerated() where other != index && slot.frame.minX < frame.maxX && slot.frame.maxX > frame.minX {
                let share: CGFloat = slot.text == nil ? 1 : 0.5
                if slot.frame.maxY <= frame.minY + 0.01 { low = max(low, frame.minY - (frame.minY - slot.frame.maxY) * share) }
                if slot.frame.minY >= frame.maxY - 0.01 { high = min(high, frame.maxY + (slot.frame.minY - frame.maxY) * share) }
            }
            let box = text.boxed(frame, free: min(low, high)...max(low, high))
            text.box = box.height
            layout.slots[index].frame = box
            layout.slots[index].content = .text(text)
        }
        return layout
    }
}
