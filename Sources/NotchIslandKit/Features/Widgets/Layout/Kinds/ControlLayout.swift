import SwiftUI

/// A control (Wi-Fi and its kin, Siri, Screen Recording, the camera while it is off), arranged as Control Center's
/// modules and Home's tiles are. Alone, the widget is its button. With words, it is a tile: on one row the button with
/// them beside it, in a long one the state at the other end; two rows tall the button in the top corner and they in the
/// bottom one; one cell wide they are under it in the middle. Where a wide one has little to say, the button and its words
/// are a group in the middle, as a push button's are, and two rows tall as much larger. Siri and the camera, which stand
/// for something large, are a group over three rows too.
///
/// At each size every control has one size for its name and one for its state (`type`), so a board of them is one set:
/// a name too long for that is said in fewer words (`names`), then set a little smaller, and never cut. Where the sound plays
/// is of any length: its room is shared by what its name needs (`WidgetRoom.whole`).
nonisolated enum ControlLayout {
    enum Arrangement: Int { case alone, row, tall, column, list, group, wideGroup, field }

    static func layout(_ control: WidgetControl, _ widget: IslandWidget, _ room: WidgetRoom) -> WidgetLayout {
        let label = Label(control, widget, room), arrangement = arrangement(control, label, widget, room)
        let type = type(arrangement, control, room)
        let slots = switch arrangement {
        case .alone: [alone(widget, room)]
        case .row: row(label, room, type)
        case .field: row(label.field, room, type)
        case .list: list(label, room, type)
        case .tall: tall(label, room, type)
        case .column: column(label, room)
        case .group: group(label, room)
        case .wideGroup: wideGroup(label, room, type)
        }
        return WidgetLayout(arrangement: arrangement.rawValue, slots: slots)
    }

    private static func arrangement(_ control: WidgetControl, _ label: Label, _ widget: IslandWidget, _ room: WidgetRoom) -> Arrangement {
        let outer = room.outer
        guard !label.isEmpty, !WidgetMetrics.isRound(widget) else { return .alone }
        guard room.height >= leastTall else {
            guard outer.width >= outer.height * 1.6 else { return .alone }
            // Longer than two cells, Siri's row is its field.
            if control == .assistant { return isNarrow(room) ? .row : .field }
            // (Where the sound plays is of any length: there is no room for a second text at the other end.)
            if label.first?.isQuiet == true { return isNarrow(room) ? .row : .wideGroup }
            guard isLong(room), !label.saysDevice else { return .row }
            if label.second == nil { return fillsRow(label, room, type(.row, control, room)) ? .row : .wideGroup }
            return ListRow(label, room, type(.list, control, room)).isGood ? .list : .row
        }
        // In one cell a device's name would be cut: without the control's own, its button says it.
        if outer.width < leastTile { return label.saysDevice && label.second == nil ? .alone : .column }
        // (Nor is that name's room known before it is.)
        if isWide(room) { return label.saysDevice ? .row : .wideGroup }
        return outer.height >= leastLarge ? .group : .tall
    }

    /// An inside at least this tall is more than one row, on the largest island too.
    private static let leastTall: CGFloat = 56
    /// A widget at least this tall is three rows, on the smallest island too.
    private static let leastLarge: CGFloat = 116
    /// Narrower than this (one cell) there is no room for a name beside or under a button's leading edge.
    private static let leastTile: CGFloat = 64
    /// Two cells of one row: a few letters' room beside the button.
    static func isNarrow(_ room: WidgetRoom) -> Bool { room.height < leastTall && room.outer.width < room.outer.height * 2.6 }
    /// Four cells of one row: as long as a list's.
    private static func isLong(_ room: WidgetRoom) -> Bool { room.height < leastTall && room.outer.width >= room.outer.height * 4 }

    /// Wide enough for the words beside a large button.
    private static func isWide(_ room: WidgetRoom) -> Bool { room.outer.width >= room.outer.height * 1.65 }

    // MARK: How large it is said

    /// How large the letters of the first text and the second are.
    typealias TypeSizes = (size: CGFloat, small: CGFloat)

    /// Every control's at that size of widget, in `arrangement`: larger as the widget is, and no larger than leaves the
    /// longer names beside them looking like the same kind of thing.
    private static func type(_ arrangement: Arrangement, _ control: WidgetControl, _ room: WidgetRoom) -> TypeSizes {
        let outer = room.outer, tall = outer.height
        if room.height < leastTall {
            if isNarrow(room) { return (LayoutKit.points(tall, 0.31, 12...14.5), LayoutKit.points(tall, 0.26, 10...12.5)) }
            // (Siri's field is one line whatever its length.)
            guard isLong(room) || arrangement == .field else { return (LayoutKit.points(tall, 0.343, 13...16.5), LayoutKit.points(tall, 0.28, 11...13.5)) }
            return (LayoutKit.points(tall, 0.366, 14...17.5), LayoutKit.points(tall, arrangement == .list ? 0.317 : 0.293, 11.5...15.5))
        }
        switch arrangement {
        case .tall where isWideTile(room): return (LayoutKit.points(room.height, 0.2175, 16...22), LayoutKit.points(room.height, 0.1625, 12...17))
        case .tall: return (LayoutKit.points(room.height, 0.169, 13...18), LayoutKit.points(room.height, 0.1375, 10.5...14.5))
        default:
            var size = LayoutKit.points(tall, 0.227, 17...30)
            // Siri's stands for more than its neighbours' do: as large as they are, it grows with the widget where they do not.
            if control == .assistant { size = LayoutKit.points(min(tall * 0.32, tall >= leastLarge ? .infinity : outer.width * 0.108), 1, 17...34) }
            return (size, LayoutKit.points(tall, 0.17, 13...22))
        }
    }

    /// How large the first text of `control` is made to be in `widget`: a device's name is measured for that.
    static func size(_ control: WidgetControl, _ widget: IslandWidget, _ room: WidgetRoom) -> CGFloat {
        type(arrangement(control, Label(control, widget, room), widget, room), control, room).size
    }

    // MARK: What it says

    /// What a widget calls `control`, from the longest: in fewer words only where the whole name could not be read, and in
    /// words that say what it is by themselves. One cell wide it is one of the name's own words (`isCell`); where none is
    /// one that says it ("Drop", "Desk"), there is none: the symbol says it better.
    static func names(_ control: WidgetControl, _ widget: IslandWidget, _ room: WidgetRoom) -> [String] {
        let all = control.names
        guard room.outer.width >= leastTile || room.height < leastTall else {
            switch control {
            case .camera, .screenRecording, .system(.bluetooth), .system(.airDrop), .system(.missionControl), .system(.showDesktop), .system(.screenshot):
                // One placed by hand is there.
                return widget.isSetApart(.controlName) ? all.suffix(1) : []
            // (Its two words are short enough for a line each.)
            case .system(.trueTone): return [control.title]
            default: return all.suffix(1)
            }
        }
        switch control {
        case .system(.screenshot): return [control.title, String(localized: "Capture")]
        case .system(.lowPowerMode): return [String(localized: "Low Power")]
        case .system(.microphone), .system(.calculator): return isNarrow(room) ? all.suffix(1) : [control.title]
        // (Under a device's name two cells wide it is one word whatever the device is.)
        case .system(.soundOutput): return widget.shows(.controlStatus) && room.height >= leastTall && !isWideTile(room) ? all.suffix(1) : all
        case .assistant: return all
        case .screenRecording:
            guard !isNarrow(room) else { return [String(localized: "Record")] }
            return isWide(room) && room.height >= leastTall ? [control.title] : [String(localized: "Recording")]
        default: return [control.title]
        }
    }

    /// What it says of `control` while it is on and off: beside its name in the words that go with that, by itself in the
    /// two every switch has.
    static func states(_ control: WidgetControl, isNamed: Bool) -> (on: String, off: String) {
        guard !isNamed, control == .system(.microphone) else { return (control.status(on: true), control.status(on: false)) }
        return (String(localized: "On"), String(localized: "Off"))
    }

    /// The words on a control: its name, and what there is to say of it now, under it in smaller ones. Of the sound's
    /// output the device is what one looks for, so that is the first of the two.
    private struct Label {
        struct Text {
            var id: ElementID
            var wordings: [String]
            /// Secondary, as a caption: a state with no name over it.
            var isQuiet = false
            /// What else it reads, where that is of another width: it stands in the middle between the two.
            var other: String?
            /// How large it is whole on one line, on two and more; nil: known by its wordings.
            var whole: [CGFloat]?
        }

        var first: Text?
        var second: Text?
        /// Its first line is where the sound plays.
        var saysDevice = false
        /// The second is a running time.
        var isTime: Bool
        /// It is a field to click into, in a field's own type.
        var isField = false

        var isEmpty: Bool { first == nil }

        init(_ control: WidgetControl, _ widget: IslandWidget, _ room: WidgetRoom) {
            let names = widget.shows(.controlName) ? ControlLayout.names(control, widget, room) : []
            let name = names.isEmpty ? nil : Text(id: .controlName, wordings: names)
            let showsState = widget.shows(.controlStatus) && control.hasState
            isTime = control == .screenRecording
            if control == .system(.soundOutput), showsState {
                // Its name is the system's: as long as the widget says it is, or as the one most Macs play through.
                first = Text(id: .controlStatus, wordings: ["Speakers"], whole: room.whole[.controlStatus])
                (second, saysDevice) = (name, true)
            } else {
                let states = ControlLayout.states(control, isNamed: name != nil), isOnLonger = !isTime && states.on.count >= states.off.count
                let state = showsState ? Text(id: .controlStatus, wordings: [isOnLonger ? states.on : states.off], isQuiet: name == nil,
                                              other: isOnLonger ? states.off : isTime ? nil : states.on) : nil
                (first, second) = name == nil ? (state, nil) : (name, state)
            }
        }

        /// How wide the second is, `size` large, at its widest: a recording's time, one of some minutes, or of hours (`isLong`).
        func secondWidth(_ size: CGFloat, isLong: Bool = false) -> CGFloat {
            guard let second else { return 0 }
            return TextMeasure.width(isTime ? isLong ? "0:00:00" : "00:00" : second.wordings.first ?? "", size: size, weight: .medium).rounded(.up) + 1
        }

        /// How the second is set.
        func caption(_ size: CGFloat, _ alignment: TextStyle.Alignment) -> TextSlot {
            var slot = TextSlot.caption(size, alignment: alignment)
            slot.hasEvenDigits = isTime
            return slot
        }

        /// In one cell, where no device's name goes: what it is.
        var narrow: Label {
            guard saysDevice, let name = second else { return self }
            var label = self
            (label.first, label.second, label.saysDevice) = (name, nil, false)
            return label
        }

        var alone: Label {
            var label = self
            label.second = nil
            return label
        }

        var field: Label {
            var label = self
            label.isField = true
            return label
        }
    }

    /// The two set in a room: how large, on how many lines, and how tall they are together.
    private struct Block {
        var label: Label
        /// The first's words as the room has them.
        var text = ""
        var size: CGFloat
        var lines = 1
        /// The second's size and its room from the first; 0 where it is not shown.
        var small: CGFloat = 0
        var gap: CGFloat = 0

        var height: CGFloat { LayoutKit.band(size, lines: lines) + (small > 0 ? gap + LayoutKit.band(small) : 0) }

        /// The largest the second is set at, `width` wide: the sound's own name, in the words there are for that room.
        static func most(_ small: CGFloat, _ label: Label, width: CGFloat) -> CGFloat {
            guard label.saysDevice, let second = label.second else { return small }
            let wording = Wording(second.wordings, width: width, size: small, lines: 1, weight: .medium, good: 0.95)
            return (small * wording.share * 4).rounded(.down) / 4
        }

        /// How wide the letters are, at their widest; a state by itself half way between its two.
        var width: CGFloat {
            let weight: NSFont.Weight = label.isField ? .regular : label.first?.isQuiet == true ? .medium : .semibold
            func width(_ text: String) -> CGFloat { Wording.width(text, size: size, lines: lines, weight: weight) }
            let first = label.first?.other.map { (width(text) + width($0)) / 2 } ?? width(text)
            return max(first, small > 0 ? label.secondWidth(small) : 0)
        }

        /// Its first text and its second as wide as they come to be.
        var most: CGFloat { max(width, label.first?.other.map { Wording.width($0, size: size, lines: 1, weight: .medium) } ?? 0,
                                Wording.width(text, size: size, lines: lines, weight: label.isField ? .regular : .semibold)) }

        /// How a row, a tile and a cell set theirs.
        struct Rule {
            /// At most this many lines of the first alone, and with the second under it.
            var lines = 2
            var linesOverSecond = 2
            /// Down to this share of its size the first is not said in fewer words.
            var good = Wording.good
            /// Fewer words, or smaller ones, with the second under them rather than all of them, large, without it.
            var keepsSecond = true
            /// On another line for letters this much larger.
            var gain = Wording.gain
            /// How wide a line may be whose edge is that far from the room's middle: less where the widget is round.
            var reach: ((CGFloat) -> CGFloat)?
        }

        /// `label` in a room `width` wide and `height` tall, the first text `size` large, the second `small`; both as much
        /// smaller as it takes to go in, and where the first would be too small for that, the second gives way.
        init(_ label: Label, width: CGFloat, height: CGFloat, size: CGFloat, small: CGFloat = 0, rule: Rule = Rule()) {
            (self.label, self.size) = (label, size)
            guard let first = label.first else { return }
            if let whole = first.whole {
                fit(whole, height: height, small: Self.most(small, label, width: width), rule: rule)
                return
            }
            let empty = self
            /// The fewest lines, or more for letters clearly larger.
            func best(_ lines: Int, small: CGFloat, wordedFor worded: Int) -> Block {
                let text = Wording(first.wordings, width: width, size: size, lines: worded, good: rule.good).text
                let ways = Wording.points(text, width: width, size: size, lines: lines).enumerated().map { index, points in
                    var way = empty
                    (way.text, way.size, way.lines, way.small) = (text, points, index + 1, min(small, points + Self.lead))
                    return way.squeezed(into: height).within(rule.reach)
                }
                return ways.dropFirst().reduce(ways[0]) { $1.size >= $0.size * rule.gain ? $1 : $0 }
            }
            self = best(rule.lines, small: 0, wordedFor: rule.lines)
            guard label.second != nil, small > 0 else { return }
            let both = best(rule.linesOverSecond, small: small, wordedFor: rule.keepsSecond ? rule.linesOverSecond : rule.lines)
            guard both.size >= max(size * rule.good, Wording.least), rule.keepsSecond || self.size < both.size * Wording.gain else { return }
            self = both
        }

        /// The second is larger than the first by no more than this, which the first's weight makes up for.
        private static let lead: CGFloat = 0.5

        /// It set as much smaller as it takes to be no taller than `most`, on quarter points: the second, small already,
        /// gives way the least.
        private func squeezed(into most: CGFloat) -> Block {
            func quarters(_ points: CGFloat) -> CGFloat { (points * 4).rounded(.down) / 4 }
            var block = self
            block.gap = small * 0.5
            let factor = min(most / max(block.height, 1), 1)
            (block.small, block.gap) = (quarters(small * max(factor, 0.93)), block.gap * factor)
            let left = most - (small > 0 ? block.gap + LayoutKit.band(block.small) : 0)
            block.size = quarters(min(size, left / LayoutKit.band(1, lines: lines)))
            block.small = min(block.small, block.size + Self.lead)
            return block
        }

        /// It set as much smaller as it takes for its first text to end before the widget's round end: its first line by the
        /// height of small letters, of which most are, its last by where they stand.
        private func within(_ reach: ((CGFloat) -> CGFloat)?) -> Block {
            guard let reach else { return self }
            var block = self
            while block.size > Wording.lowest {
                let edge = block.height / 2 - (block.lines == 1 ? block.size * 0.18 : 0)
                guard Wording.width(text, size: block.size, lines: lines) > reach(edge) else { break }
                block.size -= 0.25
                block.small = min(block.small, block.size + Self.lead)
            }
            return block
        }

        /// The first is `whole` at these sizes on one line, on two and more (`WidgetRoom.whole`): on another line for
        /// letters clearly larger, on a third where they would be small on two, and as large as goes in with the second
        /// under it, or, where it is larger without, alone. One that could not be read even so is cut.
        private mutating func fit(_ whole: [CGFloat], height: CGFloat, small: CGFloat, rule: Rule) {
            let empty = self
            func best(_ lines: Int, small: CGFloat) -> Block {
                let ways = whole.prefix(lines).enumerated().map { index, points in
                    var way = empty
                    (way.lines, way.size, way.small) = (index + 1, min(points, size), min(small, points))
                    return way.squeezed(into: height)
                }
                return ways.dropFirst().reduce(ways.first ?? empty) { best, next in
                    let isBetter = Wording.isGood(best.size, of: size) ? best.lines == 1 && next.size >= best.size * Wording.gain : next.size > best.size
                    return isBetter ? next : best
                }
            }
            let both = best(rule.linesOverSecond, small: label.second == nil ? 0 : small), alone = best(rule.lines, small: 0)
            self = Wording.isGood(both.size, of: size) || alone.size < both.size * 1.12 ? both : alone
            guard self.size < Wording.lowest else { return }
            (self.size, self.lines) = (Wording.least, rule.lines)
            while self.lines > 1, self.height > height { self.lines -= 1 }
        }

        /// Its texts from `top` down.
        func slots(x: CGFloat, top: CGFloat, width: CGFloat, alignment: TextStyle.Alignment = .leading) -> [WidgetSlot] {
            guard let first = label.first else { return [] }
            let band = LayoutKit.band(size, lines: lines)
            var slots: [WidgetSlot] = [.text(first.id, CGRect(x: x, y: top, width: width, height: band), title(first, alignment))]
            if small > 0, let second = label.second {
                slots.append(.text(second.id, CGRect(x: x, y: top + band + gap, width: width, height: LayoutKit.band(small)), label.caption(small, alignment)))
            }
            return slots
        }

        func title(_ text: Label.Text, _ alignment: TextStyle.Alignment) -> TextSlot {
            var slot = text.isQuiet || label.isField
                ? TextSlot.caption(size, alignment: alignment, lines: lines) : .name(size, alignment: alignment, lines: lines)
            if label.isField { slot.weight = .regular }
            // (A size it is whole at is its size; one cut is not made smaller too.)
            slot.least = text.whole == nil ? min(size * 0.75, Wording.least) : size
            slot.isExact = text.whole != nil
            return slot
        }
    }

    // MARK: Alone

    /// The button is the widget: over all of it where it is one cell wide or one row, a round one in the
    /// middle of a larger one.
    private static func alone(_ widget: IslandWidget, _ room: WidgetRoom) -> WidgetSlot {
        let whole = room.bounds.insetBy(dx: -room.padding, dy: -room.padding)
        let side = min(whole.width, whole.height)
        let isWhole = whole.width < leastTile || room.height < leastTall
        // Restyled, it is a button of its own in the widget.
        let isWidget = isWhole && widget.buttonLooks[.controlButton] == nil
        let length = isWhole ? side : min(side * 0.62, 72).rounded()
        let size = isWidget && !WidgetMetrics.isRound(widget) ? whole.size : CGSize(width: length, height: length)
        let frame = CGRect(x: (room.width - size.width) / 2, y: (room.height - size.height) / 2, width: size.width, height: size.height)
        return .button(.controlButton, frame, ButtonSlot(symbolShare: 0.46, isWidget: isWidget, keepsFrame: isWidget))
    }

    // MARK: On one line

    /// The button at the start of a row, as far from the widget's side as from its top and bottom, and where the texts
    /// beside it start and end: about as far from it as from the widget's round end.
    private static func rowButton(_ room: WidgetRoom) -> (frame: CGRect, start: CGFloat, end: CGFloat) {
        let outer = room.outer, isRow = room.height < leastTall
        let side = isRow ? room.rowButton().height : largeButton(room)
        let inset = isRow ? room.rowInset : largeMargin(room) - room.padding
        let frame = CGRect(x: inset, y: (room.height - side) / 2, width: side, height: side)
        return (frame, frame.maxX + (outer.height * (isRow ? 0.11 : 0.13)).rounded(), room.width + room.padding - (isRow ? 5 : LayoutKit.textInset))
    }

    /// Beside its words, two rows tall and more.
    private static func largeButton(_ room: WidgetRoom) -> CGFloat { min(room.outer.height * 0.57, 80).rounded() }

    /// From the widget's side to that button, and from its words to the other side: where they take all of the room.
    private static func largeMargin(_ room: WidgetRoom) -> CGFloat { (room.outer.height * 0.14).rounded() }

    private static func row(_ label: Label, _ room: WidgetRoom, _ type: TypeSizes) -> [WidgetSlot] {
        let (button, start, end) = rowButton(room), isRow = room.height < leastTall, isNarrow = isNarrow(room)
        let height = isRow ? room.outer.height - 12 : room.height - 2 * room.textMargin
        // In two cells a device's name has all of the room, on two lines, and a name is whole before the state is said too.
        let rule = Block.Rule(lines: isRow ? 2 : 3, linesOverSecond: isRow ? 1 : 3,
                              good: !isRow ? Wording.good : isNarrow ? 0.67 : 0.74, keepsSecond: !isNarrow,
                              gain: isRow && !isNarrow ? 1.17 : Wording.gain,
                              reach: isRow ? { roundEnd(room, at: $0) - start } : nil)
        let block = Block(isNarrow && label.saysDevice ? label.alone : label, width: end - start, height: height, size: type.size, small: type.small, rule: rule)
        // (A state by itself, a word of two or three letters, stands in the middle of what the button leaves.)
        return [.button(.controlButton, button)] + block.slots(x: start, top: (room.height - block.height) / 2, width: end - start,
                                                               alignment: label.first?.isQuiet == true ? .center : .leading)
    }

    /// How far a line of letters may go whose edge is `away` from a row's middle: about as far from the round end as the
    /// button at the other end looks, and no further than any goes.
    private static func roundEnd(_ room: WidgetRoom, at away: CGFloat) -> CGFloat {
        let outer = room.outer, round = min(room.corners.topTrailing, room.corners.bottomTrailing, outer.height / 2)
        let radius = max(round - 3.5, 0), down = max(away - (outer.height / 2 - round), 0)
        return outer.width - room.padding - round + max(radius * radius - down * down, 0).squareRoot()
    }

    /// A name with no state so long that it takes the whole row, but for the little a state would stand in: it starts where
    /// every row does. In the middle, a few points further in, it looked like one that had slipped.
    private static func fillsRow(_ label: Label, _ room: WidgetRoom, _ type: TypeSizes) -> Bool {
        let (_, start, end) = rowButton(room), block = Block(label, width: end - start, height: room.height, size: type.size)
        return start + block.width + room.padding > room.outer.width * 0.85
    }

    /// The state at the far end, on the name's own line: a row of a list.
    private struct ListRow {
        var button: CGRect
        var start: CGFloat
        var end: CGFloat
        /// The state's size and its room.
        var small: CGFloat
        var state: CGFloat
        var block: Block
        /// Where the name ends.
        var nameEnd: CGFloat { end - state - LayoutKit.buttonGap }
        private var size: CGFloat

        init(_ label: Label, _ room: WidgetRoom, _ type: TypeSizes) {
            (button, start, _) = rowButton(room)
            end = room.width + room.padding - LayoutKit.textInset
            (size, small) = type
            state = label.secondWidth(small, isLong: true)
            block = Block(label.alone, width: max(end - state - LayoutKit.buttonGap - start, 1), height: room.height, size: size, rule: Block.Rule(lines: 1))
        }

        /// Its name is about as large beside the state as its neighbours': else the two are over each other.
        var isGood: Bool { block.size >= size * 0.86 }
    }

    private static func list(_ label: Label, _ room: WidgetRoom, _ type: TypeSizes) -> [WidgetSlot] {
        let row = ListRow(label, room, type)
        guard let first = label.first, let second = label.second else { return [] }
        // No larger than the name, where that is set smaller to fit; and on its line, not in its middle.
        let small = min(row.small, row.block.size), down = (LayoutKit.band(row.block.size) - LayoutKit.band(small)) / 2
        return [.button(.controlButton, row.button),
                .text(first.id, CGRect(x: row.start, y: 0, width: row.nameEnd - row.start, height: room.height), row.block.title(first, .leading)),
                .text(second.id, CGRect(x: row.end - row.state, y: down, width: row.state, height: room.height), label.caption(small, .trailing))]
    }

    // MARK: Taller

    /// A tile wider than tall has room for a larger name on one line.
    private static func isWideTile(_ room: WidgetRoom) -> Bool { room.outer.width >= room.outer.height * 1.35 }

    /// The button in the top corner, in its curve; the texts down to the bottom one.
    private static func tall(_ label: Label, _ room: WidgetRoom, _ type: TypeSizes) -> [WidgetSlot] {
        // Three lines of text still go under it, two cells wide.
        let side = min(isWideTile(room) ? .infinity : room.width * 0.4, room.height * 0.45, 56).rounded()
        let button = room.rect(CGSize(width: side, height: side), in: .topLeading)
        let bottom = room.height - room.letterInset(.bottomLeading) + 1, width = room.width - 2 * room.textMargin
        let block = Block(label, width: width, height: bottom - button.maxY - 5, size: type.size, small: type.small,
                          rule: Block.Rule(gain: isWideTile(room) ? Wording.gain : taller))
        return [.button(.controlButton, button)] + block.slots(x: room.textMargin, top: bottom - block.height, width: width)
    }

    /// Two rows tall there is room for a name's second line: it has one rather than smaller letters.
    private static let taller: CGFloat = 1.08

    /// One cell wide: the button in the round end, as far from it as from the sides, the texts in the middle of the rest;
    /// taller, all of it together in the middle.
    private static func column(_ label: Label, _ room: WidgetRoom) -> [WidgetSlot] {
        let outer = room.outer, side = min(outer.width - 12, 44).rounded()
        let isLong = outer.height > outer.width * 2.8
        // Letters come nearer the sides than elsewhere: there is no other room.
        let margin: CGFloat = 4.5, width = outer.width - 2 * margin
        let size = LayoutKit.points(outer.width, isLong ? 0.325 : 0.29, 10.5...15)
        let small = LayoutKit.points(outer.width, isLong ? 0.29 : 0.265, 9.5...13)
        // (A name of two words has a line for each, and its button says whether it is on.)
        let block = Block(label.narrow, width: width, height: outer.height - side - 24, size: size, small: small,
                          rule: Block.Rule(linesOverSecond: 1, keepsSecond: false))
        let gap = outer.width * 0.32, edge = (outer.width - side) / 2
        let top = isLong ? (outer.height - side - gap - block.height) / 2 : edge
        let words = isLong ? top + side + gap : top + side + (outer.height - top - side - block.height) / 2
        return [.button(.controlButton, CGRect(x: (room.width - side) / 2, y: top - room.padding, width: side, height: side))]
            + block.slots(x: margin - room.padding, top: words - room.padding, width: width, alignment: .center)
    }

    // MARK: In the middle

    /// The button over its words, together in the middle.
    private static func group(_ label: Label, _ room: WidgetRoom) -> [WidgetSlot] {
        // With one text under it there is more room for the button.
        let outer = room.outer, isAlone = label.second == nil
        let side = min(outer.height * (isAlone ? 0.52 : 0.4), outer.width * (isAlone ? 0.62 : 0.52), 84).rounded()
        let size = LayoutKit.points(min(side * (isAlone ? 0.35 : 0.41), room.width * 0.2), 1, 13...24), small = LayoutKit.points(size, 0.8, 10.5...19)
        let gap = max(side * 0.19, 7).rounded()
        let block = Block(label, width: room.width - 2 * room.textMargin, height: room.height - side - gap, size: size, small: small,
                          rule: Block.Rule(lines: 1, linesOverSecond: 1))
        // No wider than its words: a box made round them in Customize is in the middle too.
        let width = min(block.width.rounded(.up) + 2 * LayoutKit.gap, room.width - 2 * room.textMargin)
        let top = (room.height - side - gap - block.height) / 2
        return [.button(.controlButton, CGRect(x: (room.width - side) / 2, y: top, width: side, height: side))]
            + block.slots(x: (room.width - width) / 2, top: top + side + gap, width: width, alignment: .center)
    }

    /// Low and wide: the words beside the button, together in the middle; over three rows on one line, which is large there.
    private static func wideGroup(_ label: Label, _ room: WidgetRoom, _ type: TypeSizes) -> [WidgetSlot] {
        let outer = room.outer, isRow = room.height < leastTall
        let side = isRow ? room.rowButton().height : largeButton(room)
        let gap = isRow ? (outer.height * 0.16).rounded() : min(outer.height * 0.14, 14).rounded()
        let margin = isRow ? room.rowInset + room.padding : largeMargin(room), most = outer.width - 2 * margin - side - gap
        let block = Block(label, width: most, height: isRow ? outer.height - 12 : room.height - 2 * room.textMargin, size: type.size, small: type.small,
                          rule: Block.Rule(lines: outer.height >= leastLarge ? 1 : 2, gain: isRow ? Wording.gain : taller))
        let words = min(block.width.rounded(.up) + 1, most), x = (room.width - side - gap - words) / 2
        return [.button(.controlButton, CGRect(x: x, y: (room.height - side) / 2, width: side, height: side))]
            + block.slots(x: x + side + gap, top: (room.height - block.height) / 2, width: min(max(block.most.rounded(.up) + 1, words), most))
    }
}

/// Which of a text's wordings goes into a room, and how it is set there: the longest that is as large as it is made to
/// be, or a little smaller. Known without what it reads now, so a layout can go by it.
nonisolated struct Wording: Equatable {
    var text: String
    /// Its size there, as a share of the one asked for.
    var share: CGFloat
    var lines: Int

    /// No name is set smaller than this, in points, while it can be said in fewer words.
    static let least: CGFloat = 8.75
    /// Nor any at all: smaller, none can be read (`TextFit`).
    static let lowest: CGFloat = 7
    /// Down to this share of its size a text is no shorter for it: better a little smaller than in other words.
    static let good: CGFloat = 0.69
    /// On two lines only for letters this much larger.
    static let gain: CGFloat = 1.25

    /// Whether a text made to be `size` large may be set at `points`, not in other words.
    static func isGood(_ points: CGFloat, of size: CGFloat, good: CGFloat = good) -> Bool { points >= max(size * good, least) }

    init(_ wordings: [String], width: CGFloat, size: CGFloat, lines: Int, weight: NSFont.Weight = .semibold, good: CGFloat = good) {
        let all = wordings.map { text in
            let points = Self.points(text, width: width, size: size, lines: lines, weight: weight)
            let isFolded = points.count > 1 && points[1] >= points[0] * Self.gain
            return Wording(text: text, share: points[isFolded ? 1 : 0] / size, lines: isFolded ? 2 : 1)
        }
        self = all.first { Self.isGood($0.share * size, of: size, good: good) } ?? all.max { $0.share < $1.share } ?? Wording(text: "", share: 1, lines: 1)
    }

    /// The longest of `wordings` that is whole at `size`: the one a layout set at it.
    static func set(_ wordings: [String], width: CGFloat, size: CGFloat, lines: Int, weight: NSFont.Weight = .semibold) -> String {
        let shares = wordings.map { (points($0, width: width, size: size, lines: lines, weight: weight).max() ?? 0) / max(size, 1) }
        let largest = shares.max() ?? 1
        return zip(wordings, shares).first { $1 >= min(largest, 0.97) }?.0 ?? ""
    }

    private init(text: String, share: CGFloat, lines: Int) {
        (self.text, self.share, self.lines) = (text, share, lines)
    }

    /// How large `text` is whole on one line `width` wide, and on two where it has the words for them; no larger than `size`.
    static func points(_ text: String, width: CGFloat, size: CGFloat, lines: Int, weight: NSFont.Weight = .semibold) -> [CGFloat] {
        (1...max(lines, 1)).prefix(min(max(text.split(separator: " ").count, 1), 2)).map { lines in
            // (Smaller letters are spaced wider: nearer to it with each step.)
            (0..<3).reduce(size) { points, _ in min(points * width / max(Self.width(text, size: points, lines: lines, weight: weight), 1), size) }
        }
    }

    /// How wide it is on one line, or broken in two where the longer is shortest.
    static func width(_ text: String, size: CGFloat, lines: Int, weight: NSFont.Weight = .semibold) -> CGFloat {
        func width(_ part: String) -> CGFloat { TextMeasure.width(part, size: size, weight: weight) }
        let words = text.split(separator: " ")
        guard lines > 1, words.count > 1 else { return width(text) }
        return (1..<words.count).map { max(width(words[..<$0].joined(separator: " ")), width(words[$0...].joined(separator: " "))) }.min() ?? width(text)
    }
}
