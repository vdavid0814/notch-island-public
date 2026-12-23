import AppKit

/// The Home the tour's widget steps build, widget by widget: Now Playing, Timer, Screen Recording and
/// System, each Added as it comes (its plate too, which the tour's plate step lowers) and changed by
/// Customize's steps alone (`look`); System stays as it comes.
///
/// Then the page the tour makes, for the battery: Battery Chart, Daily Usage, Usage by App, Battery and
/// Battery Health, their plates at 20 %.
@MainActor enum TourBlueprint {
    static let home = board([
        (.nowPlaying, GridRect(column: 0, row: 0, width: 7, height: 3)),
        (.timer, GridRect(column: 7, row: 0, width: 5, height: 2)),
        (.screenRecording, GridRect(column: 7, row: 2, width: 2, height: 1)),
        (.systemStats, GridRect(column: 9, row: 2, width: 3, height: 1)),
    ])
    static let battery = board([
        (.batteryChart, GridRect(column: 0, row: 0, width: 5, height: 3)),
        (.batteryUsage, GridRect(column: 5, row: 0, width: 4, height: 2)),
        (.appUsage, GridRect(column: 9, row: 0, width: 3, height: 3)),
        (.battery, GridRect(column: 5, row: 2, width: 2, height: 1)),
        (.batteryHealth, GridRect(column: 7, row: 2, width: 2, height: 1)),
    ], plates: 0.2)

    /// Each widget as it comes, with what the tour's steps change on it.
    private static func board(_ widgets: [(IslandWidgetKind, GridRect)], plates: Double? = nil) -> WidgetBoard {
        WidgetBoard(widgets: widgets.map { kind, frame in
            var widget = IslandWidget(kind: kind, frame: frame, options: kind.defaultOptions)
            widget.backgroundOpacity = plates
            for step in TourFocus.allCases { dress(&widget, after: step) }
            return widget
        }, grid: BoardGrid(columns: 12, rows: 3, gap: 5))
    }

    /// The widget of `kind` on either, as it has it: place, parts and look.
    static func widget(_ kind: IslandWidgetKind) -> IslandWidget? { home.first(of: kind) ?? battery.first(of: kind) }

    /// The widget of `kind` as its Add step puts it on its board: in its place, or where a later step
    /// moves it from, as it comes — but for what a later step sets, the other way for now: the elements it
    /// switches, and the looks a widget has by itself (`undressed`).
    static func added(_ kind: IslandWidgetKind) -> IslandWidget? {
        guard let goal = widget(kind) else { return nil }
        var widget = IslandWidget(kind: kind, frame: start(kind) ?? goal.frame, options: kind.defaultOptions, id: WidgetID())
        widget.backgroundOpacity = goal.backgroundOpacity
        for element in TourFocus.switched(on: kind) {
            if element.on { widget.options.remove(element.id) } else { widget.options.insert(element.id) }
        }
        undress(&widget)
        return widget
    }

    /// Now Playing has the looks its steps make from the first: here without them, for the steps to show how
    /// they are made.
    private static func undress(_ widget: inout IslandWidget) {
        guard widget.kind == .nowPlaying else { return }
        var cover = widget.imageLook(of: .artwork), title = widget.textStyle(of: .trackInfo)
        var artist = widget.textStyle(of: .artist), line = widget.progressLook(of: .progress)
        (cover.fit, title.color, artist.isBold, line.fillColor) = (.own, .automatic, false, .automatic)
        widget.setImageLook(cover, of: .artwork)
        widget.setTextStyle(title, of: .trackInfo)
        widget.setTextStyle(artist, of: .artist)
        widget.setProgressLook(line, of: .progress)
    }

    /// Where an Add step puts `kind` when that is not its place, for a later step to put it there:
    /// Battery Chart at its kind's own size (made bigger), Battery beside where it goes (moved).
    static func start(_ kind: IslandWidgetKind) -> GridRect? {
        switch kind {
        case .batteryChart: GridRect(column: 0, row: 0, width: kind.defaultSize.width, height: kind.defaultSize.height)
        case .battery: GridRect(column: 7, row: 2, width: 2, height: 1)
        default: nil
        }
    }

    /// Where a stage step wants its widget: Battery Chart's size, Battery's place (outlined there).
    static func goal(_ focus: TourFocus?) -> GridRect? {
        switch focus {
        case .resizeChart: widget(.batteryChart)?.frame
        case .moveBattery: widget(.battery)?.frame
        default: nil
        }
    }

    // MARK: Customize's steps

    /// What a step in Customize asks for: whether a widget has it in its room (by the user's hand, a
    /// slider near enough), and that change alone, made: on the boards above, and before a step opened by
    /// its link, to try it. The tour itself never sets any of it.
    struct Look {
        let isDone: @MainActor (IslandWidget, WidgetRoom) -> Bool
        let apply: @MainActor (inout IslandWidget) -> Void
    }

    static func look(_ focus: TourFocus) -> Look? {
        switch focus {
        case .coverFit:
            Look(isDone: { widget, _ in widget.imageLook(of: .artwork).fit == .edges }, apply: { widget in
                var look = widget.imageLook(of: .artwork)
                look.fit = .edges
                widget.setImageLook(look, of: .artwork)
            })
        case .titleColour: text(.trackInfo, \.color, .artwork)
        case .artistBold: text(.artist, \.isBold, true)
        case .progressColour:
            Look(isDone: { widget, _ in widget.progressLook(of: .progress).fillColor == .artwork }, apply: { widget in
                var look = widget.progressLook(of: .progress)
                look.fillColor = .artwork
                widget.setProgressLook(look, of: .progress)
            })
        case .playPlace: larger(.playbackButtons)
        case .timerElements:
            Look(isDone: { widget, _ in widget.shows(.timerSeconds) && !widget.shows(.rulerUnit) },
                 apply: { $0.options.insert(.timerSeconds); $0.options.remove(.rulerUnit) })
        case .cancelSize: share(.timerCancel, \.size, 0.8)
        case .recordingColour:
            button(.controlButton, isDone: { $0.fill == .colour && isRed($0.fillColor) },
                   apply: { $0.fill = .colour; $0.fillColor = IslandTheme.RGB(red: 1, green: 0.23, blue: 0.19) })
        case .recordingSymbol: share(.controlButton, \.iconScale, 1.3)
        default: nil
        }
    }

    /// `focus` asked for this and `widget`, laid out in `room`, has it.
    static func isDone(_ focus: TourFocus, _ widget: IslandWidget, in room: WidgetRoom) -> Bool { look(focus)?.isDone(widget, room) ?? false }

    /// What `focus` leaves on `widget`.
    static func dress(_ widget: inout IslandWidget, after focus: TourFocus) {
        guard focus.customizes == widget.kind || focus.elements.first?.kind == widget.kind else { return }
        for element in focus.elements {
            if element.on { widget.options.insert(element.id) } else { widget.options.remove(element.id) }
        }
        look(focus)?.apply(&widget)
    }

    /// Where a step wants its part, in the widget's points: outlined in the editor.
    static func goal(_ part: ElementID, in edited: EditedParts) -> CGRect? {
        edited.parts[part].map { EditedParts.whole(larger($0, in: edited.room).offsetBy(dx: edited.room.padding, dy: edited.room.padding)) }
    }

    /// An eighth larger on every side than its layout has it, off the widget's edge.
    private static func larger(_ part: PlacedPart, in room: WidgetRoom) -> CGRect {
        let frame = part.slot.frame.insetBy(dx: -part.slot.frame.width / 8, dy: -part.slot.frame.height / 8)
        return frame.offsetBy(dx: 0, dy: min(room.height + room.padding - 1 - frame.maxY, 0))
    }

    /// `part` made that large by hand, as near as one gets it on the outline.
    private static func larger(_ part: ElementID) -> Look {
        Look(isDone: { widget, room in
            guard let now = WidgetPlacement.parts(of: widget, in: room).first(where: { $0.id == part }) else { return false }
            let goal = larger(now, in: room)
            return [now.frame.minX - goal.minX, now.frame.maxX - goal.maxX, now.frame.minY - goal.minY, now.frame.maxY - goal.maxY]
                .allSatisfy { abs($0) <= 2.5 }
        }, apply: { widget in
            // At its size on a page's own cells: on any other island it is taken along (`WidgetPlacement`).
            let room = WidgetRoom(outer: WidgetZoom.designSize(span: widget.frame.size), padding: WidgetMetrics.padding(for: widget))
            guard let now = WidgetPlacement.parts(of: widget, in: room).first(where: { $0.id == part }) else { return }
            WidgetPlacement.set(part, to: larger(now, in: room), in: &widget, room: room)
        })
    }

    private static func text<Value: Equatable>(_ part: ElementID, _ path: WritableKeyPath<TextStyle, Value>, _ value: Value) -> Look {
        Look(isDone: { widget, _ in widget.textStyle(of: part)[keyPath: path] == value }, apply: { widget in
            var style = widget.textStyle(of: part)
            style[keyPath: path] = value
            widget.setTextStyle(style, of: part)
        })
    }

    private static func button(_ part: ElementID, isDone: @escaping (ButtonLook) -> Bool, apply: @escaping (inout ButtonLook) -> Void) -> Look {
        Look(isDone: { widget, _ in isDone(widget.buttonLook(of: part)) }, apply: { widget in
            var look = widget.buttonLook(of: part)
            apply(&look)
            widget.setButtonLook(look, of: part)
        })
    }

    /// A slider of a button's at `value` (it goes by 5 % at a time).
    private static func share(_ part: ElementID, _ path: WritableKeyPath<ButtonLook, Double>, _ value: Double) -> Look {
        button(part, isDone: { abs($0[keyPath: path] - value) < 0.026 }, apply: { $0[keyPath: path] = value })
    }

    /// A colour a person would call red: neither the mixer's pink beside it nor its orange.
    static func isRed(_ rgb: IslandTheme.RGB?) -> Bool {
        guard let rgb else { return false }
        let color = NSColor(srgbRed: rgb.red, green: rgb.green, blue: rgb.blue, alpha: 1)
        return !(0.04...0.975).contains(color.hueComponent) && color.saturationComponent > 0.5 && color.brightnessComponent > 0.4
    }
}
