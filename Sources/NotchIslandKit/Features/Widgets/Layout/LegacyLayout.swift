import SwiftUI

/// A part of a widget where the layouts of version 5 had it: what the offsets, scales and boxes set
/// before version 6 were counted from.
nonisolated struct LegacyPart: Equatable, Sendable, Identifiable {
    var id: ElementID
    /// The room it was laid out in, in the widget's inside; a scale stretched it from its top-leading corner.
    var frame: CGRect
    var content = Content.drawing()
    /// The ring it was drawn in, moved and stretched with it.
    var ring: ElementID?
    /// The texts in a drawing — a dial's, a load's, a graph's — and how large they came out, where no size was set.
    var texts: [ElementID: CGFloat] = [:]

    nonisolated enum Content: Equatable, Sendable {
        /// Drawn in its frame; a ring's line `reach` past it on every side.
        case drawing(reach: CGFloat = 0)
        /// A line in the middle of its frame, whose height says nothing: a slider.
        case line
        /// A load's bar in the middle of its frame, between its name and its value.
        case load
        /// The playback line, its times under it.
        case scrubber
        /// A graph over the key to its lines.
        case graph
        /// A month: `rows` rows of cells, a number in the middle of each.
        case days(rows: Int)
        /// The timer's ruler, its pointer and what kept that off the marks taking `pointer` of its height.
        case ruler(pointer: CGFloat)
        case text(LegacyText)
        case button(LegacyButton)
    }
}

/// How a text was set where it was not styled.
nonisolated struct LegacyText: Equatable, Sendable {
    var size: CGFloat
    var weight = NSFont.Weight.regular
    var alignment = TextStyle.Alignment.leading
    /// How far it shrank before it was cut, as a share of its size.
    var least: CGFloat = 0.7
    var lines = 1
    /// What it reads (a control's name), or about; two, the shortest and the longest, where that is anything
    /// (a title). In a box of its own it was as large as what it read fitted that.
    var readings: [String]
    /// The widest it comes to read, where that took more than its frame: today's type leaves room for it.
    var widest: String?
    /// A box of its own ended where the text did (the timer's time); elsewhere it began where its letters did.
    var hangsFromTrailing = false
}

/// How a button was drawn: the size its look went by, and how it was without a look.
nonisolated struct LegacyButton: Equatable, Sendable {
    /// What a look's shape and symbol were shares of (`LegacyButtonLook`).
    var points: CGFloat
    /// Its usual symbol.
    var symbol: String
    /// The circle it was on without a look; nil: a symbol alone.
    var circle: CGFloat?
    /// Its symbol's size without a look.
    var icon: CGFloat
}

/// The layouts of version 5, as far as they say where a part was: each a formula of the widget's room, as
/// its view had them. Kept only to read what earlier versions placed; nothing is drawn by them.
nonisolated struct LegacyLayout: Equatable, Sendable {
    /// Every part it drew.
    var parts: [LegacyPart] = []
    /// Tells apart the ways a kind was laid out: what was placed in one meant nothing in another.
    var arrangement = 0
    /// How wide its titles' room was, where that did not grow as the widget did (beside a cover).
    var titleWidth: CGFloat?

    subscript(_ id: ElementID) -> LegacyPart? { parts.first { $0.id == id } }

    /// `widget`'s parts in `room`: none where it was drawn in a way there is no more.
    static func layout(_ widget: IslandWidget, _ room: WidgetRoom) -> LegacyLayout {
        guard room.width > 0, room.height > 0 else { return LegacyLayout() }
        if let control = widget.kind.control { return self.control(control, widget, room) }
        if widget.kind.level != nil { return level(widget, room) }
        if widget.kind.isReadout { return readout(widget, room) }
        return switch widget.kind {
        case .nowPlaying: nowPlaying(widget, room)
        case .timer: timer(widget, room)
        case .stopwatch: stopwatch(widget, room)
        case .dateTime: dateTime(widget, room)
        case .battery: battery(widget, room)
        case .clipboard: clipboard(widget, room)
        case .systemStats: system(widget, room)
        case .fanControl: fans(widget, room)
        case .batteryChart: batteryChart(widget, room)
        case .batteryUsage: dailyUsage(widget, room)
        case .appUsage: appUsage(widget, room)
        case .shelf: shelf(widget, room)
        case .monthCalendar: month(widget, room)
        case .analogClock: clockFace(widget, room)
        default: LegacyLayout()
        }
    }

    // MARK: What they were built from

    /// A size that grew with the room, in whole points.
    static func points(_ room: CGFloat, _ ratio: CGFloat, _ range: ClosedRange<CGFloat>) -> CGFloat {
        min(max(room * ratio, range.lowerBound), range.upperBound).rounded()
    }

    private static func isRow(_ room: WidgetRoom) -> Bool { room.height < 44 }

    /// The circle of the system's own buttons, in its size for a row `height` tall.
    private static func circle(_ height: CGFloat) -> CGFloat { height >= 48 ? 32 : height >= 34 ? 24 : height >= 24 ? 20 : 16 }

    /// The line of a ring `diameter` wide: its middle on the ring's edge, half of it past that.
    static func ringLine(_ diameter: CGFloat) -> CGFloat { max(3, diameter * 0.1) }

    private mutating func add(_ id: ElementID, _ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat,
                              _ content: LegacyPart.Content = .drawing(), in ring: ElementID? = nil) {
        parts.append(LegacyPart(id: id, frame: CGRect(x: x, y: y, width: max(width, 1), height: max(height, 1)), content: content, ring: ring))
    }

    /// Lines of text over one another from `y`, `width` wide.
    private mutating func stack(_ texts: [(ElementID, LegacyText)], x: CGFloat, y: CGFloat, width: CGFloat, spacing: CGFloat) {
        var y = y
        for (id, text) in texts {
            let height = LegacyType.lineHeight(text.size) * CGFloat(text.lines)
            add(id, x, y, width, height, .text(text))
            y += height + spacing
        }
    }

    private static func height(of texts: [(ElementID, LegacyText)], spacing: CGFloat) -> CGFloat {
        texts.reduce(0) { $0 + LegacyType.lineHeight($1.1.size) * CGFloat($1.1.lines) } + spacing * CGFloat(max(texts.count - 1, 0))
    }

    /// Buttons on symbols of `points`, `spacing` apart in a row from `x`, around `middle`.
    private mutating func row(_ buttons: [(id: ElementID, symbol: String, size: CGSize)], points: CGFloat, x: CGFloat, middle: CGFloat, spacing: CGFloat) {
        var x = x
        for button in buttons {
            add(button.id, x, middle - button.size.height / 2, button.size.width, button.size.height,
                .button(LegacyButton(points: points, symbol: button.symbol, icon: points)))
            x += button.size.width + spacing
        }
    }

    // MARK: Now Playing

    private static func nowPlaying(_ widget: IslandWidget, _ room: WidgetRoom) -> LegacyLayout {
        let w = room.width, h = room.height, isRow = isRow(room)
        var layout = LegacyLayout(arrangement: isRow ? 0 : 1)
        let showsCover = widget.shows(.artwork) && (isRow ? w >= 150 : w - h >= 110)
        if showsCover { layout.add(.artwork, 0, 0, h, h) }
        let x = showsCover ? h + (isRow || h < 90 ? 8 : 12) : 0
        layout.titleWidth = w - x
        // The buttons: 15 points on a row, 20 under the titles, or as many as the room holds.
        let own: CGFloat = isRow ? 15 : 20, space = isRow ? w - x - 90 - 8 : w - x
        let showsSkips = widget.shows(.skipButtons) && w >= 170
        let shown = CGFloat((showsSkips ? 2 : 0) + (widget.shows(.playbackButtons) ? 1 : 0))
        func fitting(_ count: CGFloat) -> CGFloat { count > 0 ? space / (count * 1.4 + count - 1) : own }
        let showsSeek = widget.shows(.seekButtons) && fitting(shown + 2) >= 11
        let points = showsSeek ? min(own, fitting(shown + 2)) : isRow ? own : max(min(own, fitting(shown).rounded(.down)), 9)
        func button(_ id: ElementID, _ symbol: String) -> (id: ElementID, symbol: String, size: CGSize) {
            (id, symbol, LegacySymbol.size(symbol, points: points))
        }
        var buttons: [(id: ElementID, symbol: String, size: CGSize)] = []
        if showsSeek { buttons.append(button(.seekBackButton, "gobackward.\(widget.effectiveSeekSeconds)")) }
        if showsSkips { buttons.append(button(.previousButton, "backward.fill")) }
        if widget.shows(.playbackButtons) { buttons.append(button(.playbackButtons, "play.fill")) }
        if showsSkips { buttons.append(button(.nextButton, "forward.fill")) }
        if showsSeek { buttons.append(button(.seekForwardButton, "goforward.\(widget.effectiveSeekSeconds)")) }
        let height = buttons.map(\.size.height).max() ?? 0
        let width = buttons.reduce(0) { $0 + $1.size.width } + points * CGFloat(max(buttons.count - 1, 0))
        layout.row(buttons, points: points, x: isRow ? w - width : x + (w - x - width) / 2, middle: isRow ? h / 2 : h - height / 2, spacing: points)
        if !isRow, h >= 84, widget.shows(.progress) { layout.add(.progress, x, h - height - 4 - 31, w - x, 31, .scrubber) }
        // The titles: over one another, or on one line where there is room for no more.
        let measure = isRow ? h * 2.4 : h
        var titles: [(ElementID, LegacyText)] = []
        if widget.shows(.trackInfo) {
            titles.append((.trackInfo, LegacyText(size: Self.points(measure, 0.12, 12...20), weight: .semibold, least: 0.75,
                                                  readings: ["Harbour Light", "Morning in the Harbour (Live)"])))
        }
        if widget.shows(.artist) {
            titles.append((.artist, LegacyText(size: Self.points(measure, 0.1, 11...16), least: 0.85, readings: ["Anna Lane", "The Harbour City Band"])))
        }
        if titles.count == 2, h < (isRow ? 34 : 70) {
            // The artist right after the title, only where that was short: no place of its own.
            titles.removeLast()
        }
        layout.stack(titles, x: x, y: isRow ? (h - Self.height(of: titles, spacing: 2)) / 2 : 0, width: isRow ? w - x - 8 - width : w - x, spacing: 2)
        return layout
    }

    // MARK: Timer, Stopwatch, Date & Time

    private static func timer(_ widget: IslandWidget, _ room: WidgetRoom) -> LegacyLayout {
        var layout = LegacyLayout()
        let w = room.width, h = room.height
        let spacing: CGFloat = h < 66 ? 3 : 6
        let ruler = min((h >= 100 ? 44 : 22) + 14, h - 18 - spacing).rounded(.down)
        let showsRuler = widget.shows(.ruler) && ruler >= 18
        layout.arrangement = showsRuler ? 1 : 0
        if showsRuler { layout.add(.ruler, 0, 0, w, ruler, .ruler(pointer: ruler < 30 ? 7 : 11.5)) }
        let row = showsRuler ? h - ruler - spacing : h
        let side = min(max(row * 0.82, 22), 40).rounded()
        // Down in the widget's corners, each as far in from the side as from the bottom.
        let leading = ConcentricGeometry.cornerInset(radius: room.corners.bottomLeading, part: side, padding: room.padding, closest: 3)
        let trailing = ConcentricGeometry.cornerInset(radius: room.corners.bottomTrailing, part: side, padding: room.padding, closest: 3)
        var x = leading
        for id in [.timerActions] + (widget.shows(.addMinute) ? [.addMinute] : []) + [ElementID.timerCancel] {
            let symbol = id == .timerActions ? "play.fill" : id == .addMinute ? "plus" : "xmark"
            layout.add(id, x, h - leading - side, side, side,
                       .button(LegacyButton(points: (side / 1.35).rounded(), symbol: symbol, circle: side, icon: side * 0.4)))
            x += side + 8
        }
        if widget.shows(.readout) {
            let em = LegacyType.width(widget.shows(.timerHours) ? "00:00:00" : "000:00", weight: .regular, hasEvenDigits: true)
            let size = max(min(points(row, 0.72, 12...44), (w * 0.62 / em).rounded(.down)), 10)
            let baseline = h - trailing
            layout.add(.readout, x, baseline - LegacyType.baseline(size), w - trailing - x, LegacyType.lineHeight(size),
                       .text(LegacyText(size: size, alignment: .trailing, least: 0.5, readings: ["5:00"], hangsFromTrailing: true)))
        }
        return layout
    }

    private static func stopwatch(_ widget: IslandWidget, _ room: WidgetRoom) -> LegacyLayout {
        var layout = LegacyLayout()
        let w = room.width, h = room.height
        let points = points(h, 0.42, 12...20)
        // Restyled, on symbols.
        let circle = circle(h)
        var end = w
        let buttons = [(ElementID.stopwatchButton, "play.fill", CGSize(width: circle - 0.5, height: circle + 1)),
                       (.resetButton, "arrow.counterclockwise", CGSize(width: circle + 1.5, height: circle + 4))]
        for (id, symbol, own) in buttons where id == .stopwatchButton || widget.shows(id) {
            let isPlain = widget.buttonLooks[id] == nil, size = isPlain ? own : LegacySymbol.size(symbol, points: points)
            layout.add(id, end - size.width, (h - size.height) / 2, size.width, size.height,
                       .button(LegacyButton(points: points, symbol: symbol, circle: isPlain ? circle : nil, icon: circle * 0.5)))
            end -= size.width + 8
        }
        if widget.shows(.readout) {
            let size = min(Self.points(h, 0.55, 15...40), w * 0.65 / 2.4), height = LegacyType.lineHeight(size)
            layout.add(.readout, 0, (h - height) / 2, end, height, .text(LegacyText(size: size, least: 0.5, readings: ["0:00"])))
        } else {
            // Without the time, in the middle.
            for index in layout.parts.indices { layout.parts[index].frame.origin.x -= (end + 8) / 2 }
        }
        return layout
    }

    private static func dateTime(_ widget: IslandWidget, _ room: WidgetRoom) -> LegacyLayout {
        let w = room.width - 8, h = room.height, isTall = h >= 56
        var layout = LegacyLayout(arrangement: isTall ? 1 : 0)
        let time = LegacyText(size: min(points(isTall ? h * 0.62 : h, 0.8, 13...48), w / 2.9), weight: .semibold, least: 0.6, readings: ["22:58"])
        let date = LegacyText(size: points(h, isTall ? 0.18 : 0.42, 9...17), weight: .medium, least: 1, readings: [longestDate])
        let texts = [(ElementID.dateLine, date), (.readout, time)].filter { widget.shows($0.0) }
        if isTall {
            layout.stack(texts, x: 4, y: h - height(of: texts, spacing: 0), width: w, spacing: 0)
            return layout
        }
        // The date beside the time where its longest wording fits, both in the middle; else the time alone.
        let timeWidth = 2.9 * time.size
        let dateWidth = LegacyType.width(longestDate, size: date.size, weight: .medium)
        let isBeside = texts.count == 2 && timeWidth + 8 + dateWidth <= w
        let whole = isBeside ? timeWidth + 8 + dateWidth : timeWidth
        let height = LegacyType.lineHeight(time.size), x = 4 + (w - whole) / 2
        if widget.shows(.readout) { layout.add(.readout, x, (h - height) / 2, isBeside ? timeWidth : w + 4 - x, height, .text(time)) }
        if widget.shows(.dateLine), isBeside || texts.count == 1 {
            let baseline = (h - height) / 2 + LegacyType.baseline(time.size), line = LegacyType.lineHeight(date.size)
            if isBeside {
                layout.add(.dateLine, x + timeWidth + 8, baseline - LegacyType.baseline(date.size), dateWidth, line, .text(date))
            } else {
                var centred = date
                centred.alignment = .center
                layout.add(.dateLine, 4, (h - line) / 2, w, line, .text(centred))
            }
        }
        return layout
    }

    /// A Wednesday in September: about as long as a date comes to be written.
    private static let longestDate = Date(timeIntervalSince1970: 1_758_715_200).formatted(.dateTime.weekday(.wide).day().month(.wide))

    // MARK: Readouts

    private static func readout(_ widget: IslandWidget, _ room: WidgetRoom) -> LegacyLayout {
        let w = room.width - 8, h = room.height, isTall = h >= 56
        var layout = LegacyLayout(arrangement: isTall ? 1 : 0)
        let showsSymbol = widget.shows(.symbol)
        let symbol = LegacyButton(points: points(h, isTall ? 0.18 : 0.4, 9...18), symbol: widget.kind.spec.symbol, icon: points(h, isTall ? 0.18 : 0.4, 9...18))
        // Its weight went by whether it was restyled.
        let own = LegacySymbol.size(symbol.symbol, points: symbol.points, weight: widget.buttonLooks[.symbol] == nil ? .semibold : .regular)
        let reading = reading(widget.kind), em = LegacyType.width(reading.widest, weight: .semibold, hasEvenDigits: true)
        let fit = ((w - (!isTall && showsSymbol ? symbol.points * 1.3 + 6 : 0)) / em).rounded(.down)
        let value = LegacyText(size: max(min(points(isTall ? h * 0.6 : h, 0.62, 12...40), fit), 9), weight: .semibold, least: 0.6,
                               readings: [reading.usual], widest: reading.widest)
        let caption = LegacyText(size: points(h, isTall ? 0.16 : 0.34, 9...13), weight: .medium, readings: ["Rome", "Maximum Capacity"])
        let valueHeight = LegacyType.lineHeight(value.size), captionHeight = LegacyType.lineHeight(caption.size)
        var x: CGFloat = 4
        let middle: CGFloat
        if isTall {
            layout.add(.value, 4, h - valueHeight, w, valueHeight, .text(value))
            middle = h - valueHeight - 2 - max(showsSymbol ? own.height : 0, widget.shows(.label) ? captionHeight : 0) / 2
        } else {
            middle = h / 2
        }
        if showsSymbol {
            layout.add(.symbol, x, middle - own.height / 2, own.width, own.height, .button(symbol))
            x += own.width + (isTall ? 4 : 6)
        }
        if !isTall {
            let width = LegacyType.width(reading.usual, size: value.size, weight: .semibold, hasEvenDigits: true)
            layout.add(.value, x, middle - valueHeight / 2, w - 2 - x, valueHeight, .text(value))
            // The caption after the value, only where all of it fits.
            guard widget.shows(.label), x + width + 6 + caption.size * 5 <= 4 + w else { return layout }
            layout.parts[layout.parts.count - 1].frame.size.width = width
            x += width + 6
        }
        if widget.shows(.label) { layout.add(.label, x, middle - captionHeight / 2, 4 + w - x, captionHeight, .text(caption)) }
        return layout
    }

    /// About what a readout reads, and the widest it came to: its value was sized for that.
    private static func reading(_ kind: IslandWidgetKind) -> (usual: String, widest: String) {
        switch kind {
        case .worldClock: ("22:58", "22:58")
        case .memory: ("12.6 GB", "88.88 GB")
        case .diskSpace: ("288 GB", "888.8 GB")
        case .uptime: ("3d 12h", "88d 23h")
        case .batteryTime: ("3h 12m", "23h 58m")
        case .batteryCycles: ("188", "8888")
        case .batteryPower: ("−8.8 W", "−88.8 W")
        case .batteryTemperature, .chipTemperature: ("38°", "188°")
        case .charger: ("68 W", "188 W")
        default: ("88%", "100%")
        }
    }

    // MARK: Controls

    private static func control(_ control: WidgetControl, _ widget: IslandWidget, _ room: WidgetRoom) -> LegacyLayout {
        var layout = LegacyLayout()
        // As it is most of the time: Wi-Fi on, a recording not.
        let w = room.width, h = room.height, symbol = control.symbol(on: [.system(.wifi), .system(.bluetooth)].contains(control))
        let showsName = widget.shows(.controlName)
        let showsStatus = widget.shows(.controlStatus) && widget.kind.spec.element(.controlStatus) != nil
        let isTall = h >= 50, isNarrow = isTall && w < h * 1.6
        guard showsName || showsStatus, !WidgetMetrics.isRound(widget), isTall || w >= h * 1.6 else {
            let points = min(w, h, 56) * 0.46
            let size = LegacySymbol.size(symbol, points: points, weight: widget.buttonLooks[.controlButton] == nil ? .semibold : .regular)
            layout.add(.controlButton, (w - size.width) / 2, (h - size.height) / 2, size.width, size.height,
                       .button(LegacyButton(points: points, symbol: symbol, icon: points)))
            return layout
        }
        layout.arrangement = isNarrow ? 1 : 2
        let side = (isNarrow ? min(w * 0.58, h * 0.58, 56) : isTall ? min(h * 0.8, w * 0.36, 68) : min(h, max(24, w * 0.42), 48)).rounded()
        let inset = isNarrow ? 0 : max(0, (h - side) / 2).rounded()
        layout.add(.controlButton, inset, isNarrow ? 0 : (h - side) / 2, side, side,
                   .button(LegacyButton(points: side * 0.42, symbol: symbol, circle: side, icon: side * 0.42)))
        let x = isNarrow ? 0 : inset + side + max(4, side * 0.2)
        let texts = LegacyLabel.texts(control, showsName: showsName, showsStatus: showsStatus, width: w - x - 2,
                                      height: isNarrow ? h - side - 4 : h, room: isNarrow ? h - side : h)
        // A name in a box of its own took one line, whatever it held.
        let stacked = texts.map { id, text in
            var text = text
            if widget.textStyle(of: id).box != nil { text.lines = 1 }
            return (id, text)
        }
        let height = Self.height(of: stacked, spacing: 0)
        layout.stack(stacked, x: x, y: isNarrow ? max(h - height, side + 8) : (h - height) / 2, width: w - x, spacing: 0)
        // Under a button, no nearer to it than that: the name gave way.
        if isNarrow, h - height < side + 8, layout.parts.count > 2 {
            layout.parts[2].frame.origin.y = h - layout.parts[2].frame.height
            let left = layout.parts[2].frame.minY - layout.parts[1].frame.minY
            layout.parts[1].frame.size.height = left
            if case .text(var name) = layout.parts[1].content {
                // In a lower line smaller: in halves, to its least.
                let least = name.size * name.least
                while name.lines == 1, name.size > least, LegacyType.lineHeight(name.size) > left { name.size = max(name.size - 0.5, least) }
                layout.parts[1].content = .text(name)
            }
        }
        return layout
    }

    // MARK: Levels, Battery

    private static func level(_ widget: IslandWidget, _ room: WidgetRoom) -> LegacyLayout {
        var layout = LegacyLayout()
        let w = room.width, h = room.height, symbol = widget.kind.spec.symbol
        if w < h * 1.6 {
            let side = min(w, h), showsValue = widget.shows(.levelValue) && side >= 44
            layout.add(.levelSlider, (w - side) / 2, (h - side) / 2, side, side, .drawing(reach: ringLine(side) / 2))
            // A symbol over a value in the middle, moved with the ring.
            let points = side * (showsValue ? 0.24 : 0.34), icon = LegacyButton(points: points, symbol: symbol, icon: points)
            let value = LegacyText(size: side * 0.18, weight: .semibold, alignment: .center, least: 0.6, readings: ["88%"], widest: "100%")
            let size = widget.shows(.levelIcon)
                ? LegacySymbol.size(symbol, points: points, weight: widget.buttonLooks[.levelIcon] == nil ? .semibold : .regular) : .zero
            let height = showsValue ? LegacyType.lineHeight(value.size) : 0, inside = side - 2.8 * ringLine(side)
            let top = (h - size.height - height) / 2
            if widget.shows(.levelIcon) { layout.add(.levelIcon, (w - size.width) / 2, top, size.width, size.height, .button(icon), in: .levelSlider) }
            if showsValue { layout.add(.levelValue, (w - inside) / 2, top + size.height, inside, height, .text(value), in: .levelSlider) }
            return layout
        }
        layout.arrangement = 1
        var x: CGFloat = 4, end = w - 4
        if widget.shows(.levelIcon), w >= 90 {
            let points = points(h, 0.42, 13...22), height = LegacySymbol.size(symbol, points: points).height
            layout.add(.levelIcon, x, (h - height) / 2, points * 1.3, height, .button(LegacyButton(points: points, symbol: symbol, icon: points)))
            x += points * 1.3 + 8
        }
        if widget.shows(.levelValue), w >= 150 {
            let value = LegacyText(size: points(h, 0.3, 11...15), alignment: .trailing, readings: ["88%"], widest: "100%")
            let height = LegacyType.lineHeight(value.size)
            layout.add(.levelValue, end - 34, (h - height) / 2, 34, height, .text(value))
            end -= 34 + 8
        }
        layout.add(.levelSlider, x, h / 2 - 7, end - x, 14, .line)
        return layout
    }

    private static func battery(_ widget: IslandWidget, _ room: WidgetRoom) -> LegacyLayout {
        let w = room.width, h = room.height
        let showsBattery = widget.shows(.batteryGlyph), showsPercentage = widget.shows(.percentage), showsTime = widget.shows(.timeRemaining)
        let isRing = w < h * 1.4, isTall = h >= 70
        var layout = LegacyLayout(arrangement: isRing ? 0 : isTall ? 1 : 2)
        let isAlone = !showsBattery && !showsPercentage, left = "3h 12m left"
        let time = LegacyText(size: isAlone ? max(min(points(h, 0.32, 11...18), (w / 5.6).rounded(.down)), 9) : isRing ? 11 : points(h, 0.18, 10...15),
                              alignment: isTall && !isRing ? .leading : .center, least: 0.8, readings: [left])
        let figure = LegacyText(size: max(min(points(h, 0.42, 13...34), ((w - 8) / 2.6).rounded(.down)), 10), weight: .semibold,
                                alignment: isTall && !isRing ? .leading : .center, least: 0.6, readings: ["88%"], widest: "100%")
        let timeHeight = LegacyType.lineHeight(time.size)
        if isRing, showsBattery {
            let hasTime = showsTime && h - min(w, h) >= 14
            let side = max(min(w, h - (hasTime ? 16 : 0)), 20), whole = side + (hasTime ? 4 + timeHeight : 0)
            let ring = CGRect(x: (w - side) / 2, y: (h - whole) / 2, width: side, height: side)
            let line = ringLine(side), hasShape = widget.buttonLook(of: .batteryRing).material.hasShape
            let percentage = max(side * 0.22, 8), showsNumber = showsPercentage && side >= 40
            let icon = showsNumber ? min(side * 0.2, max(6, side * 0.46 - percentage)) : side * 0.34
            layout.parts.append(LegacyPart(id: .batteryRing, frame: ring, content: .button(LegacyButton(
                points: hasShape ? (side - 2 * line) / 1.35 : icon, symbol: "laptopcomputer", icon: icon))))
            if showsNumber {
                // Under the symbol; under a restyled button's middle.
                let height = LegacyType.lineHeight(percentage)
                let top = widget.buttonLooks[.batteryRing] == nil
                    ? ring.midY + (LegacySymbol.size("laptopcomputer", points: icon, weight: .semibold).height - height) / 2
                    : ring.midY + side * 0.2 - height / 2
                let inside = side - 2 * line
                let text = LegacyText(size: percentage, weight: .semibold, alignment: .center, least: 0.6, readings: ["88%"], widest: "100%")
                layout.add(.percentage, ring.midX - inside / 2, top, inside, height, .text(text), in: .batteryRing)
            }
            if hasTime { layout.add(.timeRemaining, 0, ring.maxY + 4, w, timeHeight, .text(time)) }
            return layout
        }
        // The battery (or its figure), the time beside it, or under it in a tall widget.
        let hasTime = showsTime && (isRing || w >= 110 || isTall || isAlone)
        let share: CGFloat = !hasTime || isTall ? 1 : 0.5
        let glyph = max(min(points(h, isTall ? 0.3 : 0.5, 11...34), (w - 8) * share / 2.35, h * (isTall ? 0.5 : 0.8)), 9)
        let isStacked = isTall || isRing, spacing: CGFloat = isRing ? 4 : isTall ? 6 : 8
        let number = CGSize(width: LegacyType.width("88%", size: figure.size, weight: .semibold, hasEvenDigits: true),
                            height: LegacyType.lineHeight(figure.size))
        let first = showsBattery ? CGSize(width: glyph * 2.42, height: glyph) : showsPercentage ? number : nil
        let timeWidth = LegacyType.width(left, size: time.size, weight: .regular)
        if isStacked {
            var y = (h - (first?.height ?? 0) - (first != nil && hasTime ? spacing : 0) - (hasTime ? timeHeight : 0)) / 2
            if let first {
                if showsBattery {
                    layout.add(.batteryGlyph, 0, y, first.width, first.height)
                } else {
                    layout.add(.percentage, 0, y, w, first.height, .text(figure))
                }
                y += first.height + spacing
            }
            if hasTime { layout.add(.timeRemaining, 0, y, w, timeHeight, .text(time)) }
        } else {
            let whole = (first?.width ?? 0) + (first != nil && hasTime ? spacing : 0) + (hasTime ? timeWidth : 0)
            var x = max((w - whole) / 2, 0)
            if let first {
                layout.add(showsBattery ? .batteryGlyph : .percentage, x, (h - first.height) / 2, first.width, first.height,
                           showsBattery ? .drawing() : .text(figure))
                x += first.width + spacing
            }
            if hasTime { layout.add(.timeRemaining, x, (h - timeHeight) / 2, min(timeWidth, w - x), timeHeight, .text(time)) }
        }
        return layout
    }

    // MARK: Clipboard, System, Fan Control

    private static func clipboard(_ widget: IslandWidget, _ room: WidgetRoom) -> LegacyLayout {
        var layout = LegacyLayout()
        let count = widget.config.count ?? (widget.frame.height <= 1 ? 1 : widget.frame.height == 2 ? 3 : 5), pitch = min(room.height / CGFloat(count), 30)
        let text = LegacyText(size: max(min(pitch * 0.46, 12.5), 4), weight: .medium, least: 0.75,
                              readings: ["Thank you!", "https://www.example.com/a/page"]), height = LegacyType.lineHeight(text.size)
        for row in 1...count {
            let middle = room.height / 2 + (CGFloat(row) - CGFloat(count + 1) / 2) * pitch
            layout.add(.clipText(row), 4, middle - height / 2, room.width - 8, height, .text(text))
            guard widget.shows(.clipSymbols), widget.config.symbolRows?.contains(row) ?? true else { continue }
            let points = text.size * 0.85, isPlain = widget.buttonLooks[.clipSymbol(row)] == nil
            let size = LegacySymbol.size("doc.on.doc", points: points)
            let width = isPlain ? points * 1.5 : size.width
            layout.add(.clipSymbol(row), 4, middle - size.height / 2, width, size.height,
                       .button(LegacyButton(points: points, symbol: "doc.on.doc", icon: points)))
        }
        return layout
    }

    private static func system(_ widget: IslandWidget, _ room: WidgetRoom) -> LegacyLayout {
        var layout = LegacyLayout()
        let w = room.width, h = room.height
        let loads = [ElementID.cpuLoad, .gpuLoad, .memoryLoad].filter(widget.shows), count = CGFloat(loads.count)
        guard count > 0 else { return layout }
        if h < 56 {
            // A bar each, side by side where they are long enough.
            let isBeside = w >= 100 * max(count, 2), gap: CGFloat = count > 2 ? 1 : 3
            layout.arrangement = isBeside ? 1 : 2
            let row = isBeside || count < 2 ? h : (h - gap * (count - 1)) / count
            let text = points(row, count > 2 ? 0.8 : 0.42, (count > 2 ? 7 : 8)...13), height = max(LegacyType.lineHeight(text), 14)
            let width = isBeside ? (w - 8 - 12 * (count - 1)) / count : w - 8
            for (index, load) in loads.enumerated() {
                let along = CGFloat(index)
                layout.add(load, 4 + (isBeside ? along * (width + 12) : 0),
                           isBeside ? (h - height) / 2 : (h - count * height - (count - 1) * gap) / 2 + along * (height + gap), width, height, .load)
                layout.setTexts(of: load, name: text, value: text, scale: widget.scale(of: load))
            }
            return layout
        }
        let gap = min(max(h * 0.12, 6), 14)
        let dial = widget.shows(.statsDials) ? max(min(h * 0.94, (w - gap * (count - 1)) / count), 16) : 0
        let used = dial > 0 ? count * (dial + gap) : 0
        let graph = widget.shows(.statsGraph) && w - used >= 150
        layout.arrangement = 3 + (dial > 0 ? 1 : 0) + (graph ? 2 : 0)
        guard dial > 0 || graph else {
            // Rings, their names inside: bars now, but where today's are as well.
            layout.arrangement = 0
            guard SystemStatsLayout.style(widget, room) == .ring else { return layout }
            let side = min(h - 4, w / count - 10) * 0.86, whole = count * (side + 10) - 10
            for (index, load) in loads.enumerated() {
                layout.add(load, (w - whole) / 2 + CGFloat(index) * (side + 10), (h - side) / 2, side, side, .drawing(reach: ringLine(side) / 2))
                layout.setTexts(of: load, name: side * 0.14, value: side * 0.22, scale: widget.scale(of: load))
            }
            return layout
        }
        layout.addDials(loads, side: dial, gap: gap, graph: graph ? .statsGraph : nil, of: widget, in: room)
        return layout
    }

    private static func fans(_ widget: IslandWidget, _ room: WidgetRoom) -> LegacyLayout {
        var layout = LegacyLayout()
        let w = room.width, h = room.height
        // On one row a dial has its texts beside it now.
        guard !isRow(room) else { return layout }
        let gap = min(max(h * 0.12, 6), 14), dial = max(min(h * 0.94, w), 16)
        let dials: [ElementID] = widget.shows(.tempDial) && w - dial >= gap + dial ? [.fanDial, .tempDial] : [.fanDial]
        let graph = widget.shows(.tempGraph) && w - CGFloat(dials.count) * (dial + gap) >= 80
        layout.arrangement = dials.count + (graph ? 2 : 0)
        layout.addDials(dials, side: dial, gap: gap, graph: graph ? .tempGraph : nil, of: widget, in: room)
        return layout
    }

    /// Dials in a row and the graph after them; alone, in the middle.
    private mutating func addDials(_ dials: [ElementID], side: CGFloat, gap: CGFloat, graph: ElementID?, of widget: IslandWidget, in room: WidgetRoom) {
        let shown = side > 0 ? dials : []
        let whole = CGFloat(shown.count) * (side + gap) - gap
        var x = graph == nil ? (room.width - whole) / 2 : 0
        for id in shown {
            add(id, x, (room.height - side) / 2, side, side)
            setTexts(of: id, name: Self.points(side, 0.095, 7...12), value: Self.points(side, 0.2, 8...26), scale: widget.scale(of: id))
            x += side + gap
        }
        guard let graph else { return }
        add(graph, x, 0, room.width - x, room.height, .graph)
        // Resized, it was drawn anew: its captions by its height.
        let text = graph == .tempGraph ? ElementID.tempGraphText : .statsGraphText
        parts[parts.count - 1].texts = [text: Self.points(room.height * widget.scale(of: graph).y, 0.075, 8...11)]
    }

    /// The name and the value in the part added last, stretched with it.
    private mutating func setTexts(of id: ElementID, name: CGFloat, value: CGFloat, scale: ElementScale) {
        for (part, size) in [(ProgressLook.Part.elapsed, name), (.remaining, value)] {
            if let text = part.textID(in: id) { parts[parts.count - 1].texts[text] = size * min(scale.x, scale.y) }
        }
    }

    // MARK: The battery's charts

    private static func batteryChart(_ widget: IslandWidget, _ room: WidgetRoom) -> LegacyLayout {
        var layout = LegacyLayout()
        let w = room.width, h = room.height
        let today = String(localized: "Today")
        let all = [(ElementID.value, LegacyText(size: 12, weight: .semibold, readings: ["88%"], widest: "100%")),
                   (.label, LegacyText(size: 11, weight: .medium, readings: [today]))]
        let texts = h >= 70 ? all.filter { widget.shows($0.0) } : []
        var x: CGFloat = 2
        for (id, text) in texts {
            let width = id == .value ? LegacyType.width("88%", size: text.size, weight: .semibold, hasEvenDigits: true) : 5 * text.size
            layout.add(id, x, LegacyType.baseline(12) - LegacyType.baseline(text.size), width, LegacyType.lineHeight(text.size), .text(text))
            x += width + 6
        }
        let top: CGFloat = texts.isEmpty ? 0 : 18
        layout.add(.chart, 2, top, w - 4, h - top)
        return layout
    }

    private static func dailyUsage(_ widget: IslandWidget, _ room: WidgetRoom) -> LegacyLayout {
        var layout = LegacyLayout()
        let w = room.width, h = room.height
        let value = LegacyText(size: points(h, 0.16, 12...18), weight: .semibold, alignment: .trailing, readings: ["88%"])
        let today = String(localized: "Today")
        let hasHeader = widget.shows(.label) || widget.shows(.value) || widget.shows(.usageDay)
        let header = hasHeader ? (value.size * 1.25).rounded(.up) : 0
        // On one baseline, the day and the percentage from the trailing end, as wide as they come to read.
        let baseline = (header - LegacyType.lineHeight(value.size)) / 2 + LegacyType.baseline(value.size)
        var end = w
        func place(_ id: ElementID, _ text: LegacyText, _ x: CGFloat, _ width: CGFloat) {
            layout.add(id, x, baseline - LegacyType.baseline(text.size), width, LegacyType.lineHeight(text.size), .text(text))
        }
        if widget.shows(.usageDay) {
            let day = LegacyText(size: points(h, 0.1, 9...11), weight: .medium, alignment: .trailing, readings: [today])
            place(.usageDay, day, end - day.size * 6, day.size * 6)
            end -= LegacyType.width(today, size: day.size, weight: .medium) + 5
        }
        if widget.shows(.value) {
            let width = LegacyType.width("100%", size: value.size, weight: .semibold, hasEvenDigits: true)
            place(.value, value, end - width, width)
            end -= width + 9
        }
        if widget.shows(.label) {
            place(.label, LegacyText(size: points(h, 0.12, 10...13), weight: .semibold, readings: [String(localized: "Daily Usage")]), 0, end)
        }
        layout.add(.chart, 0, header + (hasHeader ? 4 : 0), w, h - header - (hasHeader ? 4 : 0))
        return layout
    }
}

// MARK: The kinds mostly one part

nonisolated private extension LegacyLayout {
    static func appUsage(_ widget: IslandWidget, _ room: WidgetRoom) -> LegacyLayout {
        var layout = LegacyLayout()
        let w = room.width, h = room.height
        let title = LegacyText(size: points(h, 0.12, 10...13), weight: .semibold, readings: [AppUsageWidget.title(widget)])
        let day = LegacyText(size: points(h, 0.1, 9...11), weight: .medium, alignment: .trailing, least: 1, readings: [String(localized: "Today")])
        let hasHeader = widget.shows(.label) || widget.shows(.usageDay), header = hasHeader ? (title.size * 1.4).rounded(.up) : 0
        // The title on a small capsule, the day on its baseline.
        let line = LegacyType.lineHeight(title.size), top = (header - line) / 2
        if widget.shows(.label) { layout.add(.label, 8, top, LegacyType.width(title.readings[0], size: title.size, weight: .semibold), line, .text(title)) }
        if widget.shows(.usageDay) {
            let height = LegacyType.lineHeight(day.size), baseline = top + LegacyType.baseline(title.size)
            layout.add(.usageDay, w - day.size * 6, widget.shows(.label) ? baseline - LegacyType.baseline(day.size) : (header - height) / 2,
                       day.size * 6, height, .text(day))
        }
        // Its rows no further apart than 24, from the top; now half of what is between two is over the first and under the last.
        let list = hasHeader ? header + 4 : 0, gap = AppUsageLayout.rowGap
        layout.add(.appList, 0, list + gap / 2, w, min(h - list, CGFloat(widget.config.count ?? 5) * 24) - gap)
        return layout
    }

    static func shelf(_ widget: IslandWidget, _ room: WidgetRoom) -> LegacyLayout {
        let w = room.width, h = room.height, side = min(h - 34, 64).rounded(.down), showsFiles = widget.shows(.previews) && side >= 22
        var layout = LegacyLayout(arrangement: showsFiles ? 1 : 0)
        // The files over a row of the tray, the count and, at its end, the buttons.
        if showsFiles { layout.add(.previews, 0, 0, w, ShelfLayout.files(widget.config.count ?? 3, in: CGSize(width: w, height: side)).side) }
        let under = max(20, h - side - 6), row = showsFiles ? under : h, middle = h - row / 2
        let symbol = points(side >= 22 ? under : h, 0.42, 11...15)
        var end = w
        for (id, name) in [(ElementID.shelfClear, "xmark"), (.shelfAirDrop, DrawnSymbol.airDropName)] where widget.shows(.shelfActions) && w >= 160 {
            let circle = circle(row), isPlain = widget.buttonLooks[id] == nil
            let size = isPlain ? CGSize(width: circle + 1.5, height: circle + 0.5) : LegacySymbol.size(name, points: symbol)
            layout.add(id, end - size.width, middle - size.height / 2, size.width, size.height,
                       .button(LegacyButton(points: symbol, symbol: name, circle: isPlain ? circle : nil, icon: circle * 0.5)))
            end -= size.width + 6
        }
        if widget.shows(.shelfCount) {
            let button = LegacyButton(points: symbol, symbol: "tray.full.fill", icon: symbol)
            let tray = LegacySymbol.size(button.symbol, points: symbol, weight: widget.buttonLooks[.shelfTray] == nil ? .medium : .regular)
            layout.add(.shelfTray, 0, middle - tray.height / 2, tray.width, tray.height, .button(button))
            let count = LegacyText(size: points(row, 0.42, 11...15), weight: .medium, least: 1, readings: ["8 items"])
            let height = LegacyType.lineHeight(count.size)
            layout.add(.shelfCount, tray.width + 6, middle - height / 2, end - tray.width - 6, height, .text(count))
        }
        return layout
    }

    static func month(_ widget: IslandWidget, _ room: WidgetRoom) -> LegacyLayout {
        let w = room.width, h = room.height, showsDays = widget.shows(.monthGrid), showsTitle = widget.shows(.label) && (h >= 70 || !showsDays)
        var layout = LegacyLayout(arrangement: showsTitle ? 1 : 0)
        let title = LegacyText(size: points(h, 0.1, 10...14), weight: .semibold, readings: ["September 2026"])
        let line = (title.size * 1.3).rounded(.up), top = showsTitle ? line + 3 : 0
        if showsTitle { layout.add(.label, 4, (line - LegacyType.lineHeight(title.size)) / 2, w - 4, LegacyType.lineHeight(title.size), .text(title)) }
        guard showsDays else { return layout }
        // Most months are five weeks.
        let rows = widget.shows(.monthWeekdays) ? 6 : 5, scale = widget.scale(of: .monthGrid)
        layout.add(.monthGrid, 0, top, w, h - top, .days(rows: rows))
        let size = max(min((h - top) / CGFloat(rows) * 0.62, w / 7 * 0.5, 13), 5)
        layout.parts[layout.parts.count - 1].texts = [.monthDays: size * min(scale.x, scale.y)]
        return layout
    }

    static func clockFace(_ widget: IslandWidget, _ room: WidgetRoom) -> LegacyLayout {
        let w = room.width, h = room.height
        // The caption beside the dial, under it, or none.
        let isBeside = widget.shows(.label) && w >= h * 1.8, isUnder = widget.shows(.label) && !isBeside && h >= 70
        var layout = LegacyLayout(arrangement: isBeside ? 1 : isUnder ? 2 : 0)
        let caption = LegacyText(size: points(min(w, h), 0.12, 9...13), weight: .medium, alignment: isBeside ? .leading : .center, readings: ["Budapest"])
        let line = LegacyType.lineHeight(caption.size)
        let side = max(isBeside ? min(h, w * 0.5) : min(w, h - (isUnder ? (caption.size * 1.3).rounded(.up) + 2 : 0)), 8)
        let top = (h - side - (isUnder ? 2 + line : 0)) / 2
        let hasShape = widget.buttonLook(of: .face).material.hasShape
        layout.add(.face, isBeside ? 0 : (w - side) / 2, top, side, side,
                   .button(LegacyButton(points: hasShape ? (side / 1.35).rounded() : side, symbol: "clock", circle: side, icon: side)))
        if isBeside { layout.add(.label, side + 8, (h - line) / 2, w - side - 8, line, .text(caption)) }
        if isUnder { layout.add(.label, 0, top + side + 2, w, line, .text(caption)) }
        return layout
    }
}

/// A control's name and state as its tile set them in version 5: over one another, the name alone, or the
/// name on two lines — whichever kept the name about as large.
nonisolated enum LegacyLabel {
    private static let lineHeight: CGFloat = 1.2

    static func texts(_ control: WidgetControl, showsName: Bool, showsStatus: Bool, width: CGFloat, height: CGFloat,
                      room: CGFloat) -> [(ElementID, LegacyText)] {
        let width = max(width, 1), height = max(height, 1)
        let design = LegacyLayout.points(room, showsName && showsStatus ? 0.34 : 0.4, 10...15), small = (design * 0.85).rounded()
        func fitting(_ text: String, _ weight: NSFont.Weight, _ upper: CGFloat) -> CGFloat {
            let one = LegacyType.width(text, weight: weight)
            return one > 0 ? min(upper, (width / one * 4).rounded(.down) / 4) : upper
        }
        func state(_ upper: CGFloat) -> (ElementID, LegacyText) {
            (.controlStatus, LegacyText(size: min(small, fitting(Self.longestState(control), .regular, upper)),
                                        readings: [String(localized: "On"), Self.longestState(control)]))
        }
        guard showsName else { return [state(height / lineHeight)] }
        let title = control.title
        func name(_ size: CGFloat, lines: Int = 1) -> (ElementID, LegacyText) {
            (.controlName, LegacyText(size: size, weight: .semibold, lines: lines, readings: [title]))
        }
        var choices: [[(ElementID, LegacyText)]] = []
        if showsStatus {
            let share = design / (design + small)
            choices.append([name(fitting(title, .semibold, min(design, height * share / lineHeight))), state(height * (1 - share) / lineHeight)])
        }
        choices.append([name(fitting(title, .semibold, min(design, height / lineHeight)))])
        if let (first, second) = twoLines(title) {
            let longer = second.count > first.count ? second : first
            let across = min(fitting(first, .semibold, design), fitting(second, .semibold, design))
            choices.append([name(min(across, fitting(longer, .semibold, height / (2 * lineHeight))), lines: 2)])
        }
        let sizes = choices.map { $0[0].1.size }, best = sizes.max() ?? 0
        let pick = sizes.firstIndex { $0 >= best * 0.88 && $0 >= 8 } ?? sizes.firstIndex(of: best) ?? 0
        return choices[pick]
    }

    /// What its state read in version 5, the longer of its two.
    private static func longestState(_ control: WidgetControl) -> String {
        switch control {
        case .system(let system): system.longestStatus
        case .assistant: String(localized: "Open")
        case .screenRecording: String(localized: "Recording")
        case .camera: String(localized: "Off")
        }
    }

    /// The name broken where its longer line is shortest.
    private static func twoLines(_ title: String) -> (String, String)? {
        let words = title.split(separator: " ").map(String.init)
        guard words.count >= 2 else { return nil }
        return (1..<words.count).map { (words[..<$0].joined(separator: " "), words[$0...].joined(separator: " ")) }
            .min { max($0.0.count, $0.1.count) < max($1.0.count, $1.1.count) }
    }
}

nonisolated extension ElementScale {
    /// `frame` stretched as version 5 stretched a part: from the top-leading corner of `room`, the part's own.
    func stretched(_ frame: CGRect, in room: CGRect) -> CGRect {
        CGRect(x: room.minX + (frame.minX - room.minX) * x, y: room.minY + (frame.minY - room.minY) * y, width: frame.width * x, height: frame.height * y)
    }
}
