import SwiftUI

/// The clock face, the base of a dial: its ticks, the hour and minute hands and, switched on, the
/// seconds hand, here or in the city set in Customize; beside it the time in figures and its caption, the
/// city or the user's own (`ClockFaceLayout`). Shapes only, drawn once a minute (once a second with the seconds hand), only
/// while shown.
struct ClockFaceWidget: View {
    let widget: IslandWidget
    let room: WidgetRoom

    @Environment(\.widgetDate) private var fixedDate
    @Environment(\.timeZone) private var here
    @Environment(\.locale) private var locale

    static func zone(_ config: WidgetConfig, here: TimeZone) -> TimeZone {
        config.timeZone.flatMap(TimeZone.init(identifier:)) ?? here
    }

    /// The user's caption, else the city's name.
    static func caption(_ config: WidgetConfig, here: TimeZone) -> String {
        config.label ?? WorldClockWidget.city(zone(config, here: here))
    }

    /// Shorter wordings of it, for a room it does not fit on one line: a word a line; and on a narrow row a
    /// city's initials or first letters, as the iPhone's clocks have them (LA, TOK).
    static func shorter(_ caption: String, isCity: Bool, width: CGFloat) -> [String] {
        let words = caption.split(separator: " ")
        let short = words.count > 1 ? String(words.compactMap(\.first)) : String(caption.prefix(3))
        return (words.count == 2 ? [words.joined(separator: "\n")] : []) + (isCity && width < 60 ? [short.uppercased()] : [])
    }

    var body: some View {
        WidgetCanvas(widget: widget, room: room) { part in
            switch part.id {
            case .face: face(part)
            case .readout: figures(part)
            default: caption(part)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Clock"))
    }

    /// The face alone goes with the time: a second goes over nothing else of the widget.
    @ViewBuilder private func face(_ part: PlacedPart) -> some View {
        if let fixedDate {
            face(part, at: fixedDate)
        } else if widget.shows(.secondsHand) {
            PanelTimelineView(.periodic(from: Date(timeIntervalSinceReferenceDate: 0), by: 1)) { face(part, at: $0.date) }
        } else {
            PanelTimelineView(.everyMinute) { face(part, at: $0.date) }
        }
    }

    /// The caption, whole: in the wording there is room for, the user's own name on the lines its layout divides it into; one
    /// too long for that fades out at its end.
    @ViewBuilder private func caption(_ part: PlacedPart) -> some View {
        let caption = Self.caption(widget.config, here: here), isCity = widget.config.label == nil
        let shorter = Self.shorter(caption, isCity: isCity, width: part.frame.width)
        if let slot = part.text, !part.style.isPlaced {
            let own = isCity ? nil : ClockFaceLayout.lines(of: caption, size: slot.size, weight: slot.weight, width: part.frame.width, most: slot.lines)
            let (shown, text) = WidgetText.shown(part, own?.joined(separator: "\n") ?? caption, shorter: isCity ? shorter : [])
            if WidgetText.fitted(shown, text: text).points >= ClockFaceLayout.leastCaption - 0.01, slot.overflow != .truncate {
                WidgetText(part: shown, text: text)
            } else {
                FadingText(part: Self.fading(part), wording: ClipboardWording(file: caption))
            }
        } else {
            WidgetText(part: part, text: caption, shorter: shorter)
        }
    }

    /// `part` as a text that is not made smaller where it is too long, but fades out.
    private static func fading(_ part: PlacedPart) -> PlacedPart {
        guard var slot = part.text, slot.overflow != .truncate else { return part }
        var part = part
        (slot.size, slot.lines, slot.overflow) = (max(slot.size - 2, ClockFaceLayout.leastCaption), 1, .truncate)
        part.slot.content = .text(slot)
        return part
    }

    /// Once a minute, whatever the seconds hand does.
    @ViewBuilder private func figures(_ part: PlacedPart) -> some View {
        let zone = Self.zone(widget.config, here: here), isShort = part.slot.frame.width < 60 && part.text?.lines == 1
        if let fixedDate {
            TimeFigures(part: part, date: fixedDate, locale: locale, zone: zone, isShort: isShort)
        } else {
            PanelTimelineView(.everyMinute) { TimeFigures(part: part, date: $0.date, locale: locale, zone: zone, isShort: isShort) }
        }
    }

    private func face(_ part: PlacedPart, at date: Date) -> some View {
        ClockFaceButton(part: part, date: date, zone: Self.zone(widget.config, here: here), showsSeconds: widget.shows(.secondsHand))
    }
}

/// The dial as a button (`ButtonLook`, set in Customize as every button is): unstyled, the dial as
/// the widget draws it; restyled, on the plate its look makes — Solid or Liquid Glass, its shape,
/// corners, fill and size — the dial being its symbol: as large and as far from the middle as the
/// symbol is set, its hands in the symbol's colour, with sharp ends where its edges are sharp.
struct ClockFaceButton: View {
    let part: PlacedPart
    let date: Date
    let zone: TimeZone
    let showsSeconds: Bool

    @Environment(\.widgetLayerPass) private var layerPass
    @Environment(\.isElementEditing) private var isEditing
    @Environment(AppModel.self) private var model

    private var look: ButtonLook { part.look }

    /// Its plate, in the part's own points: a circle as large as the part, or a capsule as wide. Without a
    /// shape, the part.
    private var plate: CGRect {
        let whole = min(part.frame.width, part.frame.height), side = look.material.hasShape ? (whole * min(look.size, 1)).rounded() : whole
        let height = look.material.hasShape && look.shape == .capsule ? (side / WidgetPlacement.capsuleRatio).rounded() : side
        return CGRect(x: (part.frame.width - side) / 2, y: (part.frame.height - height) / 2, width: side, height: height)
    }

    /// The dial, in its plate's points: all of the plate at the symbol's own size, and never larger than it — the
    /// plate fills the widget already.
    private func dial(on plate: CGSize) -> CGRect {
        let side = max(min(plate.width, plate.height) * (look.material.hasShape ? min(look.iconScale, 1) : look.iconScale), 4)
        return CGRect(x: plate.width * (0.5 + look.iconOffset.x) - side / 2, y: plate.height * (0.5 + look.iconOffset.y) - side / 2, width: side, height: side)
    }

    var body: some View {
        let hasShape = look.material.hasShape, plate = plate, dial = dial(on: plate.size)
        ClockDial(date: date, zone: zone, showsSeconds: showsSeconds, diameter: dial.width, hands: hands,
                  // The widget itself is the face where it is one cell.
                  drawsFace: !hasShape && part.button?.isWidget != true, hasSharpEnds: look.iconEdges == .sharp)
            .opacity(layerPass == .underlay ? 0 : 1)
            .position(x: dial.midX, y: dial.midY)
            .frame(width: plate.width, height: plate.height)
            .background {
                if hasShape, layerPass == .all || (layerPass == .underlay) == ButtonLook.isGlass(look) {
                    LookSurface(material: look.material, fill: look.fill, fillColor: look.fillColor, shape: WidgetButton.shape(of: look, size: plate.size))
                }
            }
            .frame(width: part.frame.width, height: part.frame.height)
            .shows(.button(symbol: "clock", part: part.inner(plate, part.button ?? ButtonSlot()), icon: dial), as: part.id, isEditing: isEditing)
    }

    /// The hands in the symbol's colour: white, a colour, the cover's, or a faint grey.
    private var hands: AnyShapeStyle {
        switch look.iconFill {
        case .automatic: AnyShapeStyle(.primary)
        case .colour: AnyShapeStyle((look.iconColor ?? model.preferences.theme.rgb).color)
        case .none: AnyShapeStyle(LookSurface.outline)
        case .artwork: AnyShapeStyle(model.media.artworkColor.map { Color($0) } ?? .islandAccent)
        }
    }
}

/// The dial at `date` in `zone`: the hands where they point then. Large enough to tell them apart, it has a
/// tick for every minute, and its hands stand on thin necks.
struct ClockDial: View {
    let date: Date
    let zone: TimeZone
    let showsSeconds: Bool
    let diameter: CGFloat
    /// The hands' colour (the ticks in it, fainter).
    var hands = AnyShapeStyle(.primary)
    /// Its own faint face behind the hands (none on a button's shape).
    var drawsFace = true
    var hasSharpEnds = false

    /// From here on the minutes have ticks and the hands necks.
    private static let detailed: CGFloat = 54

    var body: some View {
        var calendar = Calendar(identifier: .gregorian)
        let _ = calendar.timeZone = zone
        let parts = calendar.dateComponents([.hour, .minute, .second], from: date)
        let seconds = Double(parts.second ?? 0), minutes = Double(parts.minute ?? 0) + (showsSeconds ? seconds / 60 : 0)
        let hours = Double((parts.hour ?? 0) % 12) + minutes / 60
        let isDetailed = diameter >= Self.detailed
        let width = max(diameter * 0.05, 2), neck = isDetailed ? max(diameter * 0.018, 1) : nil
        let cap: CGLineCap = hasSharpEnds ? .butt : .round
        ZStack {
            if drawsFace { Circle().fill(.white.opacity(0.07)) }
            if isDetailed {
                ClockTicks(of: .minutes)
                    .stroke(hands.opacity(0.28), style: StrokeStyle(lineWidth: max(diameter * 0.009, 0.6), lineCap: .butt))
            }
            ClockTicks(of: .hours)
                .stroke(hands.opacity(isDetailed ? 0.62 : 0.5), style: StrokeStyle(lineWidth: max(diameter * 0.022, 1), lineCap: cap))
            // Both and their hub in one shape: drawn over each other they showed through.
            ClockHands(hours: .degrees(hours * 30), minutes: .degrees(minutes * 6), width: width, neck: neck, hasSharpEnds: hasSharpEnds)
                .fill(hands)
            if showsSeconds {
                SecondsHand(width: max(diameter * 0.013, 0.8), hub: width)
                    .fill(Color.orange)
                    .rotationEffect(.degrees(seconds * 6))
            }
        }
        .frame(width: diameter, height: diameter)
    }
}

/// The hour and the minute hand and the hub they turn on. On a `neck` a hand is thin from the hub to a
/// little way out, as the iPhone's clock has them.
private nonisolated struct ClockHands: Shape {
    let hours: Angle
    let minutes: Angle
    let width: CGFloat
    let neck: CGFloat?
    let hasSharpEnds: Bool

    func path(in rect: CGRect) -> Path {
        var path = hand(0.56, at: hours, in: rect)
        path.addPath(hand(0.86, at: minutes, in: rect))
        path.addEllipse(in: CGRect(x: rect.midX, y: rect.midY, width: 0, height: 0).insetBy(dx: -width * 0.75, dy: -width * 0.75))
        return path
    }

    /// `length` of the radius long.
    private func hand(_ length: CGFloat, at angle: Angle, in rect: CGRect) -> Path {
        let radius = min(rect.width, rect.height) / 2
        // Towards twelve from the centre, then turned.
        let foot = neck == nil ? width / 2 : -radius * 0.17
        let body = CGRect(x: -width / 2, y: -radius * length, width: width, height: foot + radius * length)
        var path = hasSharpEnds ? Path(body) : Path(roundedRect: body, cornerRadius: width / 2, style: .circular)
        if let neck { path.addRect(CGRect(x: -neck / 2, y: foot - width / 2, width: neck, height: width / 2 - foot)) }
        return path.applying(CGAffineTransform(translationX: rect.midX, y: rect.midY).rotated(by: angle.radians))
    }
}

/// The seconds hand at twelve, a little of it past its hub.
private nonisolated struct SecondsHand: Shape {
    let width: CGFloat
    let hub: CGFloat

    func path(in rect: CGRect) -> Path {
        let radius = min(rect.width, rect.height) / 2
        var path = Path(CGRect(x: rect.midX - width / 2, y: rect.midY - radius * 0.9, width: width, height: radius * 1.1))
        path.addEllipse(in: CGRect(x: rect.midX - hub / 2, y: rect.midY - hub / 2, width: hub, height: hub))
        return path
    }
}

/// The twelve hours' ticks, the quarters longer, or the minutes' between them.
private nonisolated struct ClockTicks: Shape {
    enum Kind { case hours, minutes }

    let kind: Kind

    init(of kind: Kind) { self.kind = kind }

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let radius = min(rect.width, rect.height) / 2, outer = radius * 0.94
        for minute in 0..<60 where (minute % 5 == 0) == (kind == .hours) {
            let angle = Double(minute) * .pi / 30
            let inner = radius * (kind == .minutes ? 0.89 : minute % 15 == 0 ? 0.8 : 0.85)
            path.move(to: CGPoint(x: rect.midX + sin(angle) * inner, y: rect.midY - cos(angle) * inner))
            path.addLine(to: CGPoint(x: rect.midX + sin(angle) * outer, y: rect.midY - cos(angle) * outer))
        }
        return path
    }
}
