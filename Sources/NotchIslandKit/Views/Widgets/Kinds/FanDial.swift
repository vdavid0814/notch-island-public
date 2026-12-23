import SwiftUI

/// The dials' arc: open at the bottom, from 135° (bottom left) round through the top to 405°.
nonisolated enum FanDialGeometry {
    static let start: Double = 135
    static let sweep: Double = 270

    /// The dials' and graphs' own lines: white on the dark island, black where its content is drawn
    /// light (Light Mode on Liquid Glass, `IslandGlassStyle.appearsLight`).
    static func ink(_ scheme: ColorScheme) -> Color { scheme == .light ? .black : .white }

    /// The arc under the fill: faint, a little stronger on a light island.
    static func track(_ scheme: ColorScheme) -> Color { scheme == .light ? .black.opacity(0.12) : .white.opacity(0.08) }
}

/// A reading as a dial says it: the number and, smaller after it, its unit.
struct DialReading: Equatable {
    /// "2,450".
    var number: String
    /// "%", "°C", "rpm"; "": none.
    var unit = ""
    /// The widest number it comes to show: set for it, so its size stays.
    var widest: String?

    /// The unit as it stands after the number: "%" close to it, "°C" and a word a little off it.
    private var end: String {
        if unit.isEmpty { return unit }
        return (unit.first?.isLetter == true ? "\u{2009}" : unit.hasPrefix("°") ? "\u{202F}" : "\u{200A}") + unit
    }
    var text: String { number + end }

    /// The number alone, where its unit has no room: degrees keep their sign ("71°").
    var bare: DialReading {
        let sign = unit.hasPrefix("°") ? "°" : ""
        return DialReading(number: number + sign, widest: widest.map { $0 + sign })
    }

    /// Degrees as every reading of them says it: "71 °C", or, where only Fahrenheit is read, "160°".
    static func degrees(_ number: String, locale: Locale) -> DialReading {
        let reading = DialReading(number: number, unit: FanControlWidget.degreeUnit(locale: locale), widest: "100")
        return locale.measurementSystem == .us ? reading.bare : reading
    }

    /// The reading where it is set `points` large in `room`: without its unit where the two would be smaller.
    func fitted(_ points: CGFloat, in room: CGRect, style: TextStyle?) -> DialReading {
        guard !unit.isEmpty, style?.box == nil else { return self }
        let whole = PlacedPart.innerText(.value, room, slot(points, alignment: .leading), style: style?.typeOnly)
        return WidgetText.fitted(whole, text: (widest ?? number) + end).points < points - 0.5 ? bare : self
    }

    func slot(_ size: CGFloat, alignment: TextStyle.Alignment) -> TextSlot {
        var slot = TextSlot.value(size, alignment: alignment, widest: (widest ?? number) + end, unit: unit.isEmpty ? nil : end)
        slot.least = 6
        return slot
    }

    /// How large it is set in a dial's middle.
    func points(inDial diameter: CGFloat) -> CGFloat {
        let texts = DialTexts(diameter: diameter)
        return WidgetText.fitted(.innerText(.value, texts.value, slot(texts.valueSize, alignment: .center), style: nil), text: text).points
    }
}

/// A dial's texts, each in its room (`DialTexts`): the word over the value, the value with its unit
/// after it, a line under it, the name in the arc's opening. The value and the name are the dial's
/// texts in Customize; the word and the line are set in the name's type at their own size.
struct DialFace: View {
    let diameter: CGFloat
    let nameID: ElementID
    let valueID: ElementID
    let name: String
    /// nil: not shown.
    var reading: DialReading?
    /// "Auto", "Warm": over the value; nil: none.
    var word: DialWord?
    /// "rpm", "2.41 GB swap": under the value; nil: none.
    var detail: DialWord?
    /// The word alone in the middle, for the value (the fans standing still).
    var isWordAlone = false
    /// In the middle where neither is shown.
    var symbol: String?
    /// The value's size, where dials side by side share one; nil: this dial's own.
    var valueSize: CGFloat?
    var look: ProgressLook = .plain
    /// The styles Customize set (`PlacedPart.texts`).
    var styles: [ElementID: TextStyle] = [:]

    var body: some View {
        let texts = DialTexts(diameter: diameter), type = styles[nameID]
        ZStack(alignment: .topLeading) {
            Color.clear
            if let word, isWordAlone || reading == nil {
                DialWordText(word: word, id: nameID, room: texts.alone, size: texts.aloneSize, type: type)
            } else if let reading {
                InnerText(part: .innerText(valueID, texts.value, reading.slot(valueSize ?? texts.valueSize, alignment: .center), style: styles[valueID],
                                           offset: look.remainingOffset, widest: texts.widest), text: reading.text)
                if let word { DialWordText(word: word, id: nameID, room: texts.word, size: texts.captionSize, type: type) }
                if let detail, let room = texts.detail { DialWordText(word: detail, id: nameID, room: room, size: texts.captionSize, type: type) }
            } else if let symbol {
                DialSymbol(symbol: symbol, diameter: diameter).frame(width: diameter, height: diameter)
            }
            InnerText(part: .innerText(nameID, texts.name, .caption(texts.captionSize, alignment: .center), style: type, offset: look.elapsedOffset,
                                       widest: texts.widest), text: name)
        }
        .frame(width: diameter, height: diameter)
        // A new reading each second: it just changes (a cross-fade a second smeared).
        .transaction { $0.animation = nil }
    }
}

/// A word on a dial that is none of its two texts: the fans' (Auto, Manual), the chip's, a load's.
struct DialWord {
    var text: String
    /// Said shorter where the whole does not fit.
    var shorter: [String] = []
    /// nil: dim, as the name.
    var tint: Color?
    /// The word is a button (Manual: back to Automatic).
    var action: (() -> Void)?

    init?(_ text: String?, shorter: [String] = [], tint: Color? = nil, action: (() -> Void)? = nil) {
        guard let text else { return nil }
        self.text = text
        self.shorter = shorter
        self.tint = tint
        self.action = action
    }

    /// The fans' (`FanControlWidget.modeText`): orange where something is missing to set them; a button back
    /// to Automatic while they are held.
    static func fans(_ mode: String?, isAlert: Bool, isManual: Bool, automatic: @escaping () -> Void) -> DialWord? {
        DialWord(mode, shorter: mode.map(FanControlWidget.shorterMode) ?? [], tint: isAlert ? .orange : nil, action: isManual ? automatic : nil)
    }

    /// What can be pressed is as bright as a button's name; nil: as the text it stands in is.
    var tone: TextSlot.Tone? { tint != nil ? .accent : action != nil ? .primary : nil }

    /// A dial's name with its word after it: "Fan · Auto".
    nonisolated static func after(_ name: String, _ word: String) -> String { "\(name) · \(word)" }
}

/// Over a dial's word that can be pressed (`DialWord.action`): a little taller than its letters, to be hit easily.
struct DialWordButton: View {
    let action: () -> Void
    let room: CGRect

    var body: some View {
        Button(action: action) { Color.clear.contentShape(.rect) }
            .buttonStyle(.plain)
            .frame(width: room.width, height: room.height + 8)
            .offset(x: room.minX, y: room.minY - 4)
            .help("Back to Automatic")
            .accessibilityLabel(Text("Back to Automatic"))
    }
}

/// A dial's word in its room, in the name's type: at its own size, in its own colour.
struct DialWordText: View {
    let word: DialWord
    let id: ElementID
    let room: CGRect
    let size: CGFloat
    let type: TextStyle?

    var body: some View {
        InnerText(part: .innerText(id, room, slot, style: type?.typeOnly), text: word.text, shorter: word.shorter, tint: word.tint, isPart: false)
            // The dial tells VoiceOver what it reads.
            .accessibilityHidden(true)
        if let action = word.action { DialWordButton(action: action, room: room) }
    }

    private var slot: TextSlot {
        var slot = TextSlot.caption(size, alignment: .center)
        slot.least = 6.5
        slot.tone = word.tone ?? .secondary
        return slot
    }
}

/// A dial with its name over its reading beside it. Its word is after the name, or, where the two have no room
/// (`DialBesideTexts.showsWords`), in the name's place; without a reading it is the reading.
struct DialBeside<Dial: View>: View {
    let size: CGSize
    let texts: DialBesideTexts
    let nameID: ElementID
    let valueID: ElementID
    let name: String
    /// "Auto", "Warm"; nil: none.
    var word: DialWord?
    /// nil: the word, or, without one, the name alone.
    let reading: DialReading?
    var look: ProgressLook = .plain
    /// The styles Customize set (`PlacedPart.texts`).
    var styles: [ElementID: TextStyle] = [:]
    /// The dial, this wide.
    @ViewBuilder let dial: (CGFloat) -> Dial

    var body: some View {
        let side = min(size.height, size.width)
        let x = side + DialBesideTexts.gap(side)
        let room = CGRect(x: x, y: 0, width: max(size.width - x, 1), height: size.height)
        let (first, second) = LayoutKit.pair(first: texts.name, second: texts.number, in: room)
        ZStack(alignment: .topLeading) {
            Color.clear
            // Open at the bottom, a dial's middle is a little over its arc's.
            dial(side).offset(y: side * (1 - DialRow.aspect) / 2)
            if room.width >= LayoutKit.leastTextWidth {
                if let reading = reading?.fitted(texts.number, in: second, style: styles[valueID]) {
                    nameText(in: first, size: texts.name, word: word)
                    text(valueID, second, reading.slot(texts.number, alignment: .leading), [reading.text], offset: look.remainingOffset)
                } else if let word {
                    nameText(in: first, size: texts.name, word: nil)
                    text(valueID, second, .value(texts.number), [word.text] + word.shorter, word: word, offset: look.remainingOffset)
                } else {
                    nameText(in: room, size: texts.number * 0.93, word: nil)
                }
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .transaction { $0.animation = nil }
    }

    private func nameText(in room: CGRect, size: CGFloat, word: DialWord?) -> some View {
        // What is missing may be said in more words than there is room for: the word alone then.
        let whole = word.map { texts.showsWords ? [DialWord.after(name, $0.text)] : [] } ?? [name]
        return text(nameID, room, .caption(size), whole + (word.map { [$0.text] + $0.shorter } ?? []), word: word, offset: look.elapsedOffset)
    }

    /// One of the two, in the first of `wordings` that fits; a button where its word is one.
    @ViewBuilder private func text(_ id: ElementID, _ room: CGRect, _ slot: TextSlot, _ wordings: [String], word: DialWord? = nil,
                                   offset: ElementOffset) -> some View {
        let slot = toned(slot, word), part = PlacedPart.innerText(id, room, slot, style: styles[id], offset: offset)
        InnerText(part: part, text: wordings.first ?? "", shorter: Array(wordings.dropFirst()), tint: word?.tint)
            // The dial tells VoiceOver what it reads.
            .accessibilityHidden(true)
        if let action = word?.action { DialWordButton(action: action, room: part.frame) }
    }

    private func toned(_ slot: TextSlot, _ word: DialWord?) -> TextSlot {
        guard let tone = word?.tone else { return slot }
        var slot = slot
        slot.tone = tone
        return slot
    }
}

/// The fan's dial, made as the chip's is: its arc, in the colour of the speed, with a bead at the
/// fill's end, the fans' word over their speed, "rpm" under it, and its name in the arc's opening; a
/// dot on the arc where they are held. Standing still, the word alone in the middle. Held by hand, the
/// word (Manual) is a button that gives them back to macOS. Beside its texts, a fan alone.
struct FanDial: View {
    let fans: [FanReading]
    /// Where the fans are held (0…1), while manual.
    let held: Double?
    let isManual: Bool
    let diameter: CGFloat
    var showsTexts = true
    /// "2,450"; nil: the speed is not shown.
    let number: String?
    /// "Auto", "Manual"… (or what is missing to set the fans), over the speed; nil: not shown.
    var mode: String?
    /// The word in orange (something is missing).
    var modeIsAlert = false
    /// "Fan": in the arc's opening, whatever the mode.
    var name = FanControlWidget.fan
    /// The speed's size, where dials side by side share one; nil: this dial's own.
    var valueSize: CGFloat?
    /// How the arc is drawn and where its name and speed are (`ProgressLook`, as a line's).
    var look: ProgressLook = .plain
    /// The styles Customize set for the two (`PlacedPart.texts`).
    var styles: [ElementID: TextStyle] = [:]
    /// On the island (not a picture): the arc's glides on the render server.
    var isLive = false
    let set: (Double) -> Void
    let automatic: () -> Void
    var onInteraction: (Bool) -> Void = { _ in }

    @State private var dragged: Double?
    @Environment(\.locale) private var locale

    static var start: Double { FanDialGeometry.start }
    static var sweep: Double { FanDialGeometry.sweep }

    /// The word's middle, from the dial's (y down): over the speed.
    static func modeCenter(diameter: CGFloat) -> CGFloat { DialTexts(diameter: diameter).word.midY - diameter / 2 }

    /// 0…1 at a point of the dial (its middle `center`): along the arc; in its opening, the nearer
    /// end — the one the drag came from (`previous`), so it never jumps across.
    static func fraction(at point: CGPoint, center: CGPoint, previous: Double?) -> Double {
        let degrees = atan2(point.y - center.y, point.x - center.x) * 180 / .pi
        var along = (degrees - start).truncatingRemainder(dividingBy: 360)
        if along < 0 { along += 360 }
        if along <= sweep { return along / sweep }
        if let previous { return previous >= 0.5 ? 1 : 0 }
        return along < (sweep + 360) / 2 ? 1 : 0
    }

    var body: some View {
        let fan = fans.first
        let running = fan.map { $0.fraction(of: $0.rpm) } ?? 0
        let knob = dragged ?? held ?? running
        let stopped = FanControlWidget.averageRPM(fans) < 1
        ZStack {
            // The arc, dragged anywhere on the dial. A dot where the fans are held; any other knob the
            // look picks, where they turn too; else a bead at the fill's end. Standing still: no fill at
            // all (a round end's dot read as turning).
            ZStack {
                Circle().fill(.white.opacity(0.001))
                DialArc(fraction: running, diameter: diameter, look: look, minimumFill: stopped ? 0 : 0.004, isLive: isLive,
                        knobAt: knob, forcesKnob: isManual || dragged != nil, animatesKnob: dragged == nil)
            }
            .contentShape(Circle())
            .gesture(drag)

            if showsTexts {
                DialFace(diameter: diameter, nameID: .fanName, valueID: .value, name: name,
                         reading: number.map { DialReading(number: $0, widest: FanControlWidget.rpm(fans.map(\.maximum).max() ?? 0, locale: locale)) },
                         word: .fans(mode, isAlert: modeIsAlert, isManual: isManual, automatic: automatic),
                         detail: DialWord("rpm"), isWordAlone: stopped, symbol: "fan.fill", valueSize: valueSize, look: look, styles: styles)
            } else {
                DialSymbol(symbol: "fan.fill", diameter: diameter)
            }
        }
        .frame(width: diameter, height: diameter)
        .accessibilityElement(children: .contain)
        .accessibilityRepresentation {
            Slider(value: Binding(get: { knob }, set: { set($0) }).sliderTicks(in: 0...1), in: 0...1) { Text("Fan speed") }
        }
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { drag in
                if dragged == nil {
                    SliderTicks.began()
                    onInteraction(true)
                }
                // The arc's own middle, where its look moved it.
                let center = CGPoint(x: diameter / 2 + look.barOffset.x, y: diameter / 2 + look.barOffset.y)
                let fraction = Self.fraction(at: drag.location, center: center, previous: dragged)
                // Every percent, settled and clicked as every slider's (`SliderTicks.settle`).
                let current = dragged ?? held ?? fans.first.map { $0.fraction(of: $0.rpm) } ?? 0
                guard let settled = SliderTicks.settle(from: current, to: fraction, in: 0...1) else {
                    if dragged == nil { dragged = current }
                    return
                }
                dragged = settled
                set(settled)
            }
            .onEnded { _ in
                dragged = nil
                onInteraction(false)
            }
    }
}

/// A dial's arc in the colour of its reading (`FanTint`) or one of its own: live, its glides on the render server
/// (`RingLayers`); in a picture, or with ends the layers do not draw, as shapes (`ProgressRing`).
struct DialArc: View {
    let fraction: Double
    let diameter: CGFloat
    /// nil: the reading's (`FanTint`).
    var tint: FanTint?
    var look: ProgressLook = .plain
    var minimumFill = 0.004
    var isLive = false
    /// Where the knob stands when not at the fill's end; drawn even where the look has none.
    var knobAt: Double?
    var forcesKnob = false
    var animatesKnob = true

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        // Beside its texts it is small: a line as fine as a large dial's would be a hair.
        let line = max(DialTexts.line(diameter), min(diameter * 0.1, 3))
        let tint = (tint ?? FanTint.at(fraction)).color
        if isLive, RingLayers.supports(look) {
            RingLayers(fraction: fraction, diameter: diameter, line: line, look: look, start: FanDialGeometry.start, sweep: FanDialGeometry.sweep,
                       automaticTrack: FanDialGeometry.track(scheme), minimumFill: minimumFill, automaticFill: tint, knobAt: knobAt,
                       forcesKnob: forcesKnob, animatesKnob: animatesKnob, bead: tint)
        } else {
            ProgressRing(fraction: fraction, diameter: diameter, line: line, look: look, start: FanDialGeometry.start, sweep: FanDialGeometry.sweep,
                         automaticTrack: FanDialGeometry.track(scheme), minimumFill: minimumFill, automaticFill: AnyShapeStyle(tint), knobAt: knobAt,
                         forcesKnob: forcesKnob, animatesKnob: animatesKnob, bead: tint, animation: isLive ? .easeOut(duration: 0.6) : nil)
        }
    }
}

/// What a dial without texts is of: its symbol in its middle.
private struct DialSymbol: View {
    let symbol: String
    let diameter: CGFloat

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: diameter * 0.38, weight: .semibold))
            .foregroundStyle(.secondary)
            .allowsHitTesting(false)
            .besideInnerParts()
            .accessibilityHidden(true)
    }
}

/// The chip's temperature as a dial like the fan's (`ReadingDial`): its arc, in the colour of the
/// warmth, filled from 25 to 100 °C with a bead at the end, its word (Cool, Warm, Hot) over the
/// degrees, and "Chip" in its opening.
struct TemperatureDial: View {
    let celsius: Double?
    let diameter: CGFloat
    /// "52 °C"; nil before the first reading.
    let reading: DialReading?
    var showsTexts = true
    /// The degrees' size, where dials side by side share one; nil: this dial's own.
    var valueSize: CGFloat?
    /// How the arc is drawn and where its name and degrees are (`ProgressLook`, as a line's).
    var look: ProgressLook = .plain
    /// The styles Customize set for the two (`PlacedPart.texts`).
    var styles: [ElementID: TextStyle] = [:]
    /// On the island (not a picture): the arc's glides on the render server.
    var isLive = false

    @Environment(\.locale) private var locale

    /// The dial's: fixed, so a reading is always as far along.
    static let range = 25.0...100.0

    static func fraction(_ celsius: Double) -> Double {
        min(max((celsius - range.lowerBound) / (range.upperBound - range.lowerBound), 0), 1)
    }

    var body: some View {
        let number = celsius.map { FanControlWidget.degreeNumber($0, locale: locale) } ?? "—"
        ReadingDial(fraction: celsius.map(Self.fraction), diameter: diameter, ids: (.tempName, .tempValue),
                    reading: reading,
                    word: DialWord(celsius.map(FanControlWidget.warmth)), name: FanControlWidget.chip, valueSize: valueSize,
                    symbol: showsTexts ? nil : "thermometer.medium", look: look, styles: styles, isLive: isLive,
                    accessibilityLabel: String(localized: "Chip temperature \(number) \(FanControlWidget.degreeUnit(locale: locale))"))
    }
}

/// A reading as a dial, made as the fan's is — the chip's temperature, System's loads: its arc open
/// at the bottom, filled as far as the reading in its colour (`FanTint`: green, yellow, red) or its own, with a
/// bead at the fill's end, and its texts (`DialFace`).
struct ReadingDial: View {
    /// 0…1 along the arc; nil before the first reading (nothing filled).
    let fraction: Double?
    let diameter: CGFloat
    /// Its name's and value's texts in Customize.
    let ids: (name: ElementID, value: ElementID)
    /// nil before the first reading.
    let reading: DialReading?
    /// "Warm": over the value; nil: none.
    let word: DialWord?
    /// "Chip": in the arc's opening.
    let name: String
    /// "2.41 GB swap": a small line under the value; nil: none.
    var detail: DialWord?
    /// The value's size, where dials side by side share one; nil: this dial's own.
    var valueSize: CGFloat?
    /// In place of its texts, where they are beside it.
    var symbol: String?
    /// The arc's colour; nil: by the reading (`FanTint`).
    var tint: FanTint?
    /// How the arc is drawn and where its name and value are (`ProgressLook`, as a line's).
    var look: ProgressLook = .plain
    /// The styles Customize set for the two (`PlacedPart.texts`).
    var styles: [ElementID: TextStyle] = [:]
    /// On the island (not a picture): the arc's glides on the render server.
    var isLive = false
    let accessibilityLabel: String

    var body: some View {
        ZStack {
            DialArc(fraction: fraction ?? 0, diameter: diameter, tint: tint, look: look, minimumFill: fraction == nil ? 0 : 0.004, isLive: isLive)
            if let symbol {
                DialSymbol(symbol: symbol, diameter: diameter)
            } else {
                DialFace(diameter: diameter, nameID: ids.name, valueID: ids.value, name: name, reading: reading ?? DialReading(number: "—"),
                         word: word, detail: detail, valueSize: valueSize, look: look, styles: styles)
            }
        }
        .frame(width: diameter, height: diameter)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(accessibilityLabel))
    }
}
