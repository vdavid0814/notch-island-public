import SwiftUI

/// The battery, the base of a ring: about square, a ring filled to the charge with the percentage
/// inside; wide, the battery with its percentage cut out of it and the time left (`BatteryLayout`).
/// Without the battery, the percentage alone, large. Each of the three is moved in Customize; the
/// percentage and the time left are texts there.
struct BatteryWidget: View {
    let widget: IslandWidget
    let room: WidgetRoom

    @Environment(AppModel.self) private var model
    @Environment(\.isWidgetPreview) private var isPreview

    /// A picture's battery: three quarters, on battery, a few hours left.
    static let sample = PowerState(hasBattery: true, level: 76, isCharging: false, isPluggedIn: false, isCharged: false,
                                   minutesRemaining: 192, isLowPowerMode: false)

    /// "Charging"; on power, "Charged" (or "On Hold" while charging waits, as Battery Time says);
    /// "3h 12m left", or "Calculating" while the system estimates (the first minutes off the
    /// charger), as macOS says it. Nil only without a battery.
    /// `short`: without "left" ("3h 12m"), where the whole does not fit.
    static func remaining(_ state: PowerState, short: Bool = false) -> String? {
        if state.isCharging { return String(localized: "Charging") }
        if state.isPluggedIn { return state.isCharged ? String(localized: "Charged") : String(localized: "On Hold") }
        guard state.hasBattery else { return nil }
        guard let minutes = state.minutesRemaining, minutes > 0 else {
            return String(localized: "Calculating")
        }
        let text = Duration.seconds(minutes * 60).formatted(.units(allowed: [.hours, .minutes], width: .narrow))
        return short ? text : String(localized: "\(text) left")
    }

    static func percentText(_ state: PowerState) -> String {
        state.hasBattery ? IslandFormat.percent(Double(state.level) / 100) : "—"
    }

    /// What it does, where there is no room for the word (`BatteryLayout.leastWord`): charging, or charged and on hold, as
    /// Charger has it, or still finding out how long it lasts. Nil where there is a time to read.
    static func wordSymbol(_ state: PowerState) -> String? {
        if state.isCharging { return "bolt.fill" }
        if state.isPluggedIn { return "powerplug.fill" }
        return (state.minutesRemaining ?? 0) > 0 ? nil : "hourglass"
    }

    static func ringSymbol(_ state: PowerState) -> String { state.isCharging ? "bolt.fill" : "laptopcomputer" }

    var body: some View {
        let state = isPreview ? Self.sample : model.power.state, arrangement = BatteryLayout.arrangement(widget, room)
        // One cell wide there is no room for a word ("Charging"): the bolt in the ring says it.
        let room = arrangement == .column && Self.wordSymbol(state) != nil ? room.hiding([.timeRemaining]) : room
        WidgetCanvas(widget: widget, room: room) { part in
            switch part.id {
            case .batteryGlyph:
                BatteryGlyph(level: state.level, isCharging: state.isCharging, isPluggedIn: state.isPluggedIn, tint: state.tint,
                             showsPercentage: widget.shows(.percentage), height: min(part.frame.height, part.frame.width / 2.42))
            case .batteryRing:
                BatteryRing(part: part, state: state, showsPercentage: widget.shows(.percentage), showsTime: arrangement == .inRing)
            case .percentage:
                // Without the battery, in the colour that says how it is; in its ring the ring says it (`BatteryLayout`).
                WidgetText(part: part, text: Self.percentText(state), tint: state.tint.color)
                    .contentTransition(.opacity)
                    .allowsHitTesting(false)
            default:
                if let text = Self.remaining(state), let short = Self.remaining(state, short: true) {
                    let symbol = room.width < BatteryLayout.leastWord && !part.style.isPlaced ? Self.wordSymbol(state) : nil
                    timeText(part, text, short: short)
                        .opacity(symbol == nil ? 1 : 0)
                        .overlay {
                            if let symbol { BatteryWordSymbol(name: symbol, part: part, tint: state.isCharging ? state.tint.color ?? .primary : .primary) }
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(Text(verbatim: text))
                }
            }
        }
    }

    /// The time left, or the word in its place. A figure at the widget's end says the time ("3h 12m"), its "left" small after
    /// it where there is room, and a word there whole, as small as it takes.
    @ViewBuilder private func timeText(_ part: PlacedPart, _ text: String, short: String) -> some View {
        if let slot = part.text, slot.hasSmallUnits {
            if short.contains(where: \.isNumber) {
                BatteryTimeFigure(part: part, slot: slot, time: short, rest: text.hasPrefix(short) ? String(text.dropFirst(short.count)) : "")
            } else {
                WidgetText(part: Self.asWord(part, slot), text: text)
            }
        } else {
            WidgetText(part: part, text: text, shorter: [short])
        }
    }

    private static func asWord(_ part: PlacedPart, _ slot: TextSlot) -> PlacedPart {
        var part = part
        part.slot.content = .text(BatteryLayout.word(slot))
        return part
    }
}

/// The time left as a figure, and after it, as small as its units, the word that says what it is: "3h 12m left". Without
/// that word where the longest time would have no room beside it.
private struct BatteryTimeFigure: View {
    let part: PlacedPart
    let slot: TextSlot
    let time: String
    /// " left": the rest of the wording, with the space before it.
    let rest: String

    var body: some View {
        let fitted = WidgetText.fitted(part, text: time), word = rest.trimmingCharacters(in: .whitespaces)
        let font = TextFit.unitFont(part.style, slot: slot, points: fitted.points), wide = TextFit.width(of: word, font: font)
        let width = word.isEmpty ? 0 : TextFit.width(of: rest, font: font)
        let longest = WidgetText.fitted(part, text: "88h 88m").letters.width
        if width > 0, part.style.background == nil, longest + width <= part.frame.width, fitted.lines.count == 1, let line = fitted.lines.first {
            // The figure makes way for it: at the end by all of it; in the middle, the two stand there together.
            let shift: CGFloat = switch part.style.alignment ?? slot.alignment {
            case .trailing: -width
            case .center: (part.frame.width - line.width - width) / 2 - line.x
            case .leading, .justified: 0
            }
            let points = fitted.points * TextSlot.unitShare, band = LayoutKit.band(points)
            let small = TextSlot(size: points, weight: .medium, design: .rounded, vertical: .bottom)
            let room = CGRect(x: line.x + line.width + shift + width - wide, y: line.baseline - band, width: wide + 1, height: band)
            ZStack(alignment: .topLeading) {
                WidgetText(part: part, text: time).offset(x: shift)
                InnerText(part: .innerText(part.id, room, small, style: type), text: word, isPart: false)
                    .opacity(0.6)
            }
        } else {
            WidgetText(part: part, text: time)
        }
    }

    private var type: TextStyle {
        var type = part.style.typeOnly
        type.color = part.style.color
        return type
    }
}

/// What the battery does in the place of its word, where that would be cut (`BatteryWidget.wordSymbol`): in the colour the
/// word was given, or its own.
private struct BatteryWordSymbol: View {
    let name: String
    let part: PlacedPart
    let tint: Color

    var body: some View {
        Image(systemName: name)
            .font(.system(size: min(part.frame.width, part.frame.height) * 0.68, weight: .semibold))
            .foregroundStyle(color)
    }

    private var color: Color {
        if case .custom(let rgb) = part.style.color { rgb.color } else { tint }
    }
}

/// The battery as a ring filled to the charge with its symbol inside (the Mac, or the bolt while
/// charging). Restyled in Customize, the inside is the button its look makes — glass, a colour, a
/// shape, its symbol as large and as far from the middle as set — and the charge goes round its edge.
struct BatteryRing: View {
    let part: PlacedPart
    let state: PowerState
    var showsPercentage = true
    /// The time left is in it too (`BatteryLayout.inside`).
    var showsTime = false

    @Environment(\.widgetLayerPass) private var layerPass

    var body: some View {
        let level = min(max(state.level, 0), 100)
        let diameter = min(part.frame.width, part.frame.height)
        let line = BatteryLayout.ringLine(diameter)
        let ring = CGRect(x: 0, y: 0, width: diameter, height: diameter)
        let symbol = BatteryLayout.inside(ring, showsPercentage: showsPercentage, showsTime: showsTime).symbol
        ZStack {
            ProgressRing(fraction: Double(level) / 100, diameter: diameter, line: line, look: part.line, automaticFill: state.tint.style)
                // Zoomed in Customize the glass inside it is drawn apart (`SharpZoom`): the ring once, not twice.
                .opacity(layerPass == .underlay ? 0 : 1)
            let hasShape = part.look.material.hasShape
            // A shape is the ring's whole inside, its symbol where it is without one.
            let side = hasShape ? (diameter - 2 * line - 4) * min(part.look.size, 1) : symbol.width
            let middle = CGPoint(x: ring.midX, y: hasShape ? ring.midY : symbol.midY)
            WidgetButton(part: part.inner(CGRect(x: middle.x - side / 2, y: middle.y - side / 2, width: side, height: side),
                                          ButtonSlot(symbolShare: 0.72, shapedShare: symbol.width * 0.72 / max(side, 1))),
                         symbol: BatteryWidget.ringSymbol(state), role: .symbol, tint: state.isCharging ? state.tint.color : nil)
                .position(middle)
        }
        .frame(width: diameter, height: diameter)
        .animation(Motion.content, value: level)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Battery \(IslandFormat.percent(Double(level) / 100))"))
    }
}
