import SwiftUI

/// Processor, graphics and memory load (the graphics switched on by hand), as lines, as rings or — two
/// rows tall and wide enough (`SystemStatsLayout`) — with a graph of them made as Fan Control's (`LoadGraph`):
/// as far back as its ruler (or Settings) sets it, the percentages the look sets dotted across it. Each load is
/// drawn in its line's colour there. Switched on, Dials draws the loads as Fan Control's dials (`ReadingDial`): the
/// processor's and the graphics processor's in percent, memory's in gigabytes. Sampled only while the widget is shown
/// (`SystemStatsMonitor`). A picture in Settings shows sample values and reads nothing.
struct SystemStatsWidget: View {
    let widget: IslandWidget
    let room: WidgetRoom

    @Environment(AppModel.self) private var model
    @Environment(\.isWidgetPreview) private var isPreview
    @Environment(\.widgetRenderMode) private var renderMode

    /// What the monitor was asked for while shown: given back the same.
    @State private var observed: SystemStatsMonitor.Needs?

    /// The pictures' loads.
    static func sample(_ load: ElementID) -> Double {
        switch load {
        case .gpuLoad: 0.41
        case .memoryLoad: 0.61
        default: 0.23
        }
    }

    /// A load's name in a line, a ring, a dial and the graph's key.
    nonisolated static func title(_ load: ElementID) -> String {
        switch load {
        case .gpuLoad: "GPU"
        case .memoryLoad: "RAM"
        default: "CPU"
        }
    }

    /// Its symbol, in a dial with its texts beside it.
    static func symbol(_ load: ElementID) -> String {
        switch load {
        case .gpuLoad: "display"
        case .memoryLoad: "memorychip"
        default: "cpu"
        }
    }

    /// A load's name and value as texts styled on their own (`ProgressLook.Part`).
    static func titleID(_ load: ElementID) -> ElementID {
        switch load {
        case .gpuLoad: .gpuTitle
        case .memoryLoad: .memoryTitle
        default: .cpuTitle
        }
    }

    static func valueID(_ load: ElementID) -> ElementID {
        switch load {
        case .gpuLoad: .gpuValue
        case .memoryLoad: .memoryValue
        default: .cpuValue
        }
    }

    // MARK: Body

    var body: some View {
        let picture = isPreview || renderMode == .canvas
        let parts = SystemStatsLayout.layout(widget, room)
        let needs: SystemStatsMonitor.Needs = [widget.shows(.gpuLoad) ? .gpu : [], parts[.statsGraph] != nil ? .graph : []]
        // No animation on the readings: an ease to every two-second sample kept the open panel
        // redrawing ~50 frames out of every 100 (measured, ~5% CPU). A step is one frame.
        WidgetCanvas(widget: widget, room: room) { part in
            if part.id == .statsGraph {
                LoadGraphPart(widget: widget, room: room, part: part, picture: picture)
            } else {
                LoadPart(widget: widget, room: room, part: part, picture: picture)
            }
        }
        .whileShown { if !picture { withoutAnimation { observe(needs) } } } stop: { if !picture { unobserve() } }
        .onChange(of: needs) { _, needs in
            guard observed != nil else { return }
            unobserve()
            withoutAnimation { observe(needs) }
        }
    }

    private func observe(_ needs: SystemStatsMonitor.Needs) {
        observed = needs
        model.stats.startObserving(needs)
        if needs.contains(.graph) { model.stats.keepHistory(gpu: needs.contains(.gpu)) }
    }

    private func unobserve() {
        guard let observed else { return }
        model.stats.stopObserving(observed)
        self.observed = nil
    }

    // MARK: Pictures

    /// Ten minutes of a Mac given some work, for the pictures: a reading every five seconds up to
    /// `now`, ending at the sample loads.
    static func sampleHistory(now: Date) -> [ElementID: [SensorSample]] {
        func ease(_ a: Double, _ b: Double, _ t: Double) -> Double {
            let x = min(max((t - a) / (b - a), 0), 1)
            return x * x * (3 - 2 * x)
        }
        var history: [ElementID: [SensorSample]] = [:]
        for step in 0...120 {
            let t = Double(step) / 120
            let date = now.addingTimeInterval(-SystemStatsMonitor.window * (1 - t))
            let cpu = 0.12 + 0.5 * ease(0.38, 0.46, t) - 0.39 * ease(0.62, 0.9, t) + 0.04 * sin(t * 47)
            let gpu = 0.08 + 0.55 * ease(0.4, 0.5, t) - 0.22 * ease(0.66, 0.95, t) + 0.03 * sin(t * 31 + 1)
            let memory = 0.52 + 0.12 * ease(0.38, 0.55, t) - 0.03 * ease(0.8, 1, t)
            history[.cpuLoad, default: []].append(SensorSample(date: date, value: cpu))
            history[.gpuLoad, default: []].append(SensorSample(date: date, value: gpu))
            history[.memoryLoad, default: []].append(SensorSample(date: date, value: memory))
        }
        return history
    }

    // MARK: Texts

    /// "23": a load in whole percent.
    static func percentNumber(_ fraction: Double) -> String { "\(Int((min(max(fraction, 0), 1) * 100).rounded()))" }

    /// "16.12": gigabytes (as Activity Monitor counts them) to two decimals, in the locale's way.
    static func gigabytes(_ bytes: UInt64, digits: Int = 2, locale: Locale = .current) -> String {
        (Double(bytes) / 1_073_741_824).formatted(.number.precision(.fractionLength(digits)).locale(locale))
    }

    /// A load's word over its dial: idle, light, busy, heavy.
    static func word(_ fraction: Double) -> String {
        fraction < 0.1 ? String(localized: "Idle") : fraction < 0.6 ? String(localized: "Light")
            : fraction < 0.85 ? String(localized: "Busy") : String(localized: "Heavy")
    }

    /// Under memory's value: of how much there is ("of 16 GB"; `short`: without the unit).
    static func memoryWord(physical: UInt64, short: Bool = false) -> String {
        let gigabytes = Int((Double(physical) / 1_073_741_824).rounded())
        return short ? String(localized: "of \(gigabytes)") : String(localized: "of \(gigabytes) GB")
    }

    /// Over memory's value: the swap in use ("2.41 GB swap") whenever there is any, else — memory
    /// short with nothing swapped yet — that it is under pressure; nil while neither.
    static func memoryDetail(swap: UInt64?, pressure: MemoryPressure, locale: Locale = .current) -> String? {
        if let swap, swap > 0 { return String(localized: "\(gigabytes(swap, locale: locale)) GB swap") }
        return pressure == .normal ? nil : String(localized: "Memory pressure")
    }

    /// It said shorter, where the whole does not fit over the value: "2.4 GB swap", "Pressure".
    static func memoryDetailShort(swap: UInt64?, pressure: MemoryPressure, locale: Locale = .current) -> [String] {
        guard let swap, swap > 0 else { return pressure == .normal ? [] : [String(localized: "Pressure")] }
        let gigabytes = gigabytes(swap, digits: 1, locale: locale)
        return [String(localized: "\(gigabytes) GB swap"), String(localized: "\(gigabytes) GB")]
    }

    /// The swap line's colour: macOS's own for the pressure (Activity Monitor's graph) — yellow at
    /// its warning, red when memory has run out; nil (the dial's dim ink) while it is normal.
    static func memoryDetailColor(_ pressure: MemoryPressure) -> Color? {
        switch pressure {
        case .normal: nil
        case .warning: FanTint.middle.color
        case .critical: FanTint.high.color
        }
    }
}

/// One load as a dial, made as Fan Control's chip dial is (`ReadingDial`): the processor's and the
/// graphics processor's in percent under their word, memory's in gigabytes over how much there
/// is ("of 16 GB") and under what is swapped; each in its own colour (`LoadGraph.tint`). A small one, and one beside its
/// texts (`DialBeside`), reads in percent like the others.
struct LoadDial: View {
    let load: ElementID
    /// 0…1; nil before the first reading.
    let fraction: Double?
    /// Memory's in bytes (nil: not read yet).
    var bytes: UInt64?
    var physical: UInt64 = ProcessInfo.processInfo.physicalMemory
    /// Memory's only: swap in use and macOS's memory pressure, for the line over its value.
    var swap: UInt64?
    var pressure: MemoryPressure = .normal
    let tint: FanTint
    let diameter: CGFloat
    /// Its texts are beside it: its symbol in their place.
    var showsTexts = true
    /// The value's size, shared with the dials beside it (`memorySize`); nil: its own.
    var valueSize: CGFloat?
    var look: ProgressLook = .plain
    /// The styles Customize set for its texts (`PlacedPart.texts`).
    var styles: [ElementID: TextStyle] = [:]
    var isLive = false

    @Environment(\.locale) private var locale

    /// Whether memory reads in gigabytes: where there is a line for how much there is of it.
    private static func saysGigabytes(_ diameter: CGFloat) -> Bool { diameter >= DialTexts.full }

    /// How large memory's value is set, the widest the dials have: the others beside it too, so all
    /// stand on one line in one size.
    static func memorySize(diameter: CGFloat, physical: UInt64, locale: Locale) -> CGFloat {
        guard saysGigabytes(diameter) else { return DialReading(number: "100", unit: "%").points(inDial: diameter) }
        return DialReading(number: SystemStatsWidget.gigabytes(physical, locale: locale)).points(inDial: diameter)
    }

    var body: some View {
        let memory = load == .memoryLoad, name = SystemStatsWidget.title(load), percent = fraction.map(SystemStatsWidget.percentNumber)
        let used = memory ? bytes.map { SystemStatsWidget.gigabytes($0, locale: locale) } : nil
        let swapped = memory ? SystemStatsWidget.memoryDetail(swap: swap, pressure: pressure, locale: locale) : nil
        let color = SystemStatsWidget.memoryDetailColor(pressure), isLarge = memory && Self.saysGigabytes(diameter)
        ReadingDial(fraction: fraction, diameter: diameter, ids: (SystemStatsWidget.titleID(load), SystemStatsWidget.valueID(load)),
                    reading: isLarge ? used.map { DialReading(number: $0, widest: SystemStatsWidget.gigabytes(physical, locale: locale)) }
                        : percent.map { DialReading(number: $0, unit: "%", widest: "100") },
                    word: !memory ? DialWord(fraction.map(SystemStatsWidget.word))
                        : isLarge ? DialWord(swapped, shorter: SystemStatsWidget.memoryDetailShort(swap: swap, pressure: pressure, locale: locale), tint: color)
                        : DialWord(bytes.map { String(localized: "\(SystemStatsWidget.gigabytes($0, digits: 1, locale: locale)) GB") }, tint: color),
                    name: name,
                    detail: !isLarge ? nil : DialWord(SystemStatsWidget.memoryWord(physical: physical),
                                                      shorter: [SystemStatsWidget.memoryWord(physical: physical, short: true)]),
                    valueSize: valueSize, symbol: showsTexts ? nil : SystemStatsWidget.symbol(load), tint: tint, look: look, styles: styles, isLive: isLive,
                    accessibilityLabel: memory ? "\(name) \(used ?? "—") GB" + (swapped.map { ", \($0)" } ?? "") : "\(name) \(percent ?? "—") %")
    }
}

/// One load as this size draws it: a dial, a ring, or a line with its name and value. In a view of its own: a
/// reading goes over the loads it changed, not the whole widget.
private struct LoadPart: View {
    let widget: IslandWidget
    let room: WidgetRoom
    let part: PlacedPart
    let picture: Bool

    @Environment(AppModel.self) private var model

    var body: some View {
        let style = SystemStatsLayout.style(widget, room), size = part.frame.size
        let tint = LoadGraph.tint(of: part.id, look: widget.chartLook(of: .statsGraph), model: model)
        switch style {
        case .dial, .dialBeside:
            LoadDialPart(widget: widget, part: part, tint: tint, isBeside: style == .dialBeside, picture: picture)
        case .ring, .namedRing:
            StatRing(load: part.id, value: value, size: size, tint: tint, isNamedUnder: style == .namedRing, look: part.line, styles: part.texts)
        case .line, .meter, .block:
            let texts = SystemStatsLayout.texts(widget, room), scale = min(part.scale.x, part.scale.y)
            StatBar(line: part.id, value: value, size: size, tint: tint, style: style,
                    textSize: texts.name * scale, valueSize: texts.value * scale, barHeight: texts.bar * scale,
                    gap: widget.drawsAsBefore ? max(texts.name * scale * 0.65, 5) : nil,
                    titleWidth: titleWidth(texts.name * scale), look: part.line, styles: part.texts)
        }
    }

    /// As wide as the widest of the names, so the lines start under one another.
    private func titleWidth(_ size: CGFloat) -> CGFloat {
        SystemStatsLayout.shown(widget).map { load in
            StatBar.titleWidth(SystemStatsWidget.title(load), size: size, style: widget.textStyles[SystemStatsWidget.titleID(load)])
        }.max() ?? 0
    }

    private var value: Double {
        if picture { return SystemStatsWidget.sample(part.id) }
        return switch part.id {
        case .gpuLoad: model.stats.gpu ?? 0
        case .memoryLoad: model.stats.memory
        default: model.stats.cpu
        }
    }
}

/// A load's dial with the load as it is now (or a picture's).
private struct LoadDialPart: View {
    let widget: IslandWidget
    let part: PlacedPart
    let tint: FanTint
    /// Its texts are beside it, not in it.
    let isBeside: Bool
    let picture: Bool

    @Environment(AppModel.self) private var model
    @Environment(\.locale) private var locale

    var body: some View {
        let stats = model.stats, load = part.id
        let live: Double? = switch load {
        case .gpuLoad: stats.gpu
        case .memoryLoad: stats.memoryBytes == nil ? nil : stats.memory
        default: stats.cpu
        }
        let fraction = picture ? SystemStatsWidget.sample(load) : live
        let bytes = picture ? UInt64(Double(stats.physicalMemory) * SystemStatsWidget.sample(.memoryLoad)) : stats.memoryBytes
        let size = part.frame.size
        let dial = { (diameter: CGFloat) in
            LoadDial(load: load, fraction: fraction, bytes: bytes, physical: stats.physicalMemory,
                     swap: picture ? nil : stats.swapBytes, pressure: picture ? .normal : stats.memoryPressure, tint: tint, diameter: diameter,
                     showsTexts: !isBeside,
                     valueSize: widget.shows(.memoryLoad) ? LoadDial.memorySize(diameter: diameter, physical: stats.physicalMemory, locale: locale) : nil,
                     look: part.line, styles: part.texts, isLive: !picture)
        }
        if isBeside {
            DialBeside(size: size, texts: besideTexts,
                       nameID: SystemStatsWidget.titleID(load), valueID: SystemStatsWidget.valueID(load), name: SystemStatsWidget.title(load),
                       reading: DialReading(number: fraction.map(SystemStatsWidget.percentNumber) ?? "—", unit: "%", widest: "100"),
                       look: part.line, styles: part.texts, dial: dial)
        } else {
            dial(DialRow.diameter(in: size)).frame(width: size.width, height: size.height, alignment: .top)
        }
    }

    /// Its name and its percent as large as Fan Control's are beside their dials.
    private var besideTexts: DialBesideTexts {
        let size = part.slot.frame.size, side = min(size.width, size.height), scale = min(part.scale.x, part.scale.y)
        var texts = DialBesideTexts(in: size, whole: DialBesideTexts.percent, bare: DialBesideTexts.percent)
        texts.name = FanControlLayout.name(side) * scale
        texts.number = min(FanControlLayout.number(side), max(size.width - side - DialBesideTexts.gap(side), 1) / DialBesideTexts.percent) * scale
        return texts
    }
}

/// The loads' graph, as far back as the widget is set to (`HistoryGraph`).
private struct LoadGraphPart: View {
    let widget: IslandWidget
    let room: WidgetRoom
    let part: PlacedPart
    let picture: Bool

    @Environment(AppModel.self) private var model
    @Environment(\.widgetDate) private var fixedDate

    var body: some View {
        HistoryGraph(widget: widget, picture: picture, size: part.frame.size) { setHistory in
            let look = widget.chartLook(of: .statsGraph)
            ReadWhileShown {
                let now = fixedDate ?? .now
                return (now: now, series: series(look, now: now))
            } content: { read in
                LoadGraph(series: read.series, now: read.now, window: TimeInterval(FanControlWidget.seconds(widget)),
                          look: look, isNamed: SystemStatsLayout.namesLines(widget, room), size: part.frame.size,
                          textStyle: part.texts[.statsGraphText], setHistory: setHistory)
            }
        }
    }

    private func series(_ look: ChartLook, now: Date) -> [LoadGraph.Series] {
        let stats = model.stats
        let history = picture ? SystemStatsWidget.sampleHistory(now: now)
            : [.cpuLoad: stats.cpuHistory, .gpuLoad: stats.gpuHistory, .memoryLoad: stats.memoryHistory]
        return SystemStatsLayout.shown(widget).map { load in
            LoadGraph.Series(id: load, name: SystemStatsWidget.title(load), samples: history[load] ?? [],
                             tint: LoadGraph.tint(of: load, look: look, model: model))
        }
    }
}

/// One load as a ring with its value inside, its name under the value or — several side by side —
/// under the ring: the ring drawn as the load's line is (`ProgressLook`, in the load's colour unless
/// set), the two texts moved and set as its look and their styles say, the same as beside the line
/// (`StatBar`).
struct StatRing: View {
    let load: ElementID
    let value: Double
    let size: CGSize
    let tint: FanTint
    var isNamedUnder = false
    var look: ProgressLook = .plain
    /// The styles Customize set for its texts (`PlacedPart.texts`).
    var styles: [ElementID: TextStyle] = [:]

    @Environment(\.colorScheme) private var scheme

    /// The ring and the rooms of its two texts in `size`, with their own sizes.
    struct Places: Equatable {
        var ring: CGRect
        var value: CGRect
        var title: CGRect
        var valueSize: CGFloat
        var titleSize: CGFloat
    }

    static func line(_ diameter: CGFloat) -> CGFloat { max(3, diameter * 0.09) }

    static func places(_ size: CGSize, isNamedUnder: Bool) -> Places {
        if isNamedUnder {
            // As laid out: the ring as wide as its frame, the name's letters at its bottom.
            let side = min(size.width, size.height - SystemStatsLayout.nameHeight(size.width))
            let titleSize = SystemStatsLayout.ringNameSize(side), band = LayoutKit.band(titleSize)
            let inside = side - 2 * line(side), valueSize = LayoutKit.points(inside, 0.36, 10...30)
            let ring = CGRect(x: (size.width - side) / 2, y: 0, width: side, height: side)
            return Places(ring: ring, value: middle(of: ring, line: line(side), band: LayoutKit.band(valueSize), at: 0),
                          title: CGRect(x: 0, y: size.height - band, width: size.width, height: band), valueSize: valueSize, titleSize: titleSize)
        }
        let side = min(size.width, size.height)
        let ring = CGRect(x: (size.width - side) / 2, y: (size.height - side) / 2, width: side, height: side)
        let inside = side - 2 * line(side)
        let valueSize = LayoutKit.points(inside, 0.34, 9...44), titleSize = LayoutKit.points(inside, 0.17, 7.5...16)
        let valueBand = LayoutKit.band(valueSize), titleBand = LayoutKit.band(titleSize), gap = inside * 0.1
        // The two together in the ring's middle.
        let top = -(valueBand + gap + titleBand) / 2
        return Places(ring: ring, value: middle(of: ring, line: line(side), band: valueBand, at: top + valueBand / 2),
                      title: middle(of: ring, line: line(side), band: titleBand, at: top + valueBand + gap + titleBand / 2),
                      valueSize: valueSize, titleSize: titleSize)
    }

    /// A line of letters `band` tall, its middle `y` under the ring's, as wide as the ring is there.
    private static func middle(of ring: CGRect, line: CGFloat, band: CGFloat, at y: CGFloat) -> CGRect {
        let inner = ring.width / 2 - line - max(ring.width * 0.03, 1.5), reach = abs(y) + band / 2
        let width = 2 * max(inner * inner - reach * reach, 1).squareRoot()
        return CGRect(x: ring.midX - width / 2, y: ring.midY + y - band / 2, width: width, height: band)
    }

    var body: some View {
        let places = Self.places(size, isNamedUnder: isNamedUnder)
        let title = SystemStatsWidget.title(load), side = places.ring.width, widest = side - 2 * Self.line(side) - 4
        ZStack(alignment: .topLeading) {
            Color.clear
            ProgressRing(fraction: value, diameter: side, line: Self.line(side), look: look,
                         automaticTrack: scheme == .light ? .black.opacity(0.14) : .white.opacity(0.14),
                         automaticFill: AnyShapeStyle(tint.color))
                .offset(x: places.ring.minX, y: places.ring.minY)
            InnerText(part: .innerText(SystemStatsWidget.valueID(load), places.value, .value(places.valueSize, alignment: .center, widest: "100%"),
                                       style: styles[SystemStatsWidget.valueID(load)], offset: look.remainingOffset, widest: widest),
                      text: IslandFormat.percent(value))
                .transaction { $0.animation = nil }
            InnerText(part: .innerText(SystemStatsWidget.titleID(load), places.title, .caption(places.titleSize, alignment: .center),
                                       style: styles[SystemStatsWidget.titleID(load)], offset: look.elapsedOffset, widest: isNamedUnder ? size.width : widest),
                      text: title)
        }
        .frame(width: size.width, height: size.height)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(title) \(IslandFormat.percent(value))"))
    }
}

/// One load as a line: between its name and its value, under them, or under the value under the name
/// (`SystemStatsLayout.Style`); the line drawn as Now Playing's is (`ProgressLook`, in the load's colour
/// unless set), the name and value moved and set as its look and their text styles say.
struct StatBar: View {
    let line: ElementID
    let value: Double
    let size: CGSize
    let tint: FanTint
    var style = SystemStatsLayout.Style.line
    /// The name's type, and the value's.
    let textSize: CGFloat
    let valueSize: CGFloat
    /// The bar's thickness.
    let barHeight: CGFloat
    /// Between the name and the line after it, where that is another than this size's own.
    var gap: CGFloat?
    /// The room the name has beside the line: as wide as the widest of the loads'.
    var titleWidth: CGFloat = 0
    let look: ProgressLook
    /// The styles Customize set for its texts (`PlacedPart.texts`).
    var styles: [ElementID: TextStyle] = [:]

    private var title: String { SystemStatsWidget.title(line) }
    private var titleStyle: TextStyle? { styles[SystemStatsWidget.titleID(line)] }
    private var valueStyle: TextStyle? { styles[SystemStatsWidget.valueID(line)] }

    /// The rooms of its texts and its line, and the value's own size.
    struct Places {
        var title: CGRect
        var value: CGRect
        var bar: CGRect
        var valueSlot: TextSlot
    }

    static func titleWidth(_ title: String, size: CGFloat, style: TextStyle?) -> CGFloat {
        width(title, .caption(size), style)
    }

    private static func width(_ text: String, _ slot: TextSlot, _ style: TextStyle?) -> CGFloat {
        let points = style?.size.map { CGFloat($0) } ?? slot.size
        return TextFit.width(of: text, font: TextFit.font(style ?? .plain, slot: slot, points: points)).rounded(.up) + 0.5
    }

    /// The value's room is what its name leaves: no figure is made smaller for the rare "100%", which is, on the same line.
    var places: Places {
        let band = LayoutKit.band(textSize), bar = barHeight, tall = LayoutKit.band(valueSize)
        let under = CGRect(x: 0, y: size.height - bar, width: size.width, height: bar)
        if style == .block {
            // The value half way between the name and the bar; where that is far from both, by the bar.
            let y = size.height - bar - tall - min((size.height - band - bar - tall) / 2, valueSize * 0.45)
            return Places(title: CGRect(x: 0, y: 0, width: size.width, height: band), value: CGRect(x: 0, y: y, width: size.width, height: tall),
                          bar: under, valueSlot: valueSlot(.leading))
        }
        let slot = valueSlot(.trailing), start = max(titleWidth, Self.titleWidth(title, size: textSize, style: titleStyle))
        // Beside a line, room for 100 %: the few figures it nearly always has leave the gap there.
        let gap = gap ?? textSize * 0.45, percent = Self.width(IslandFormat.percent(1), slot, valueStyle), x = start + gap
        var line = style == .meter ? 0 : size.width - percent - gap * 0.3 - x, end = percent
        if line < Self.leastLine {
            line = style == .line && isLineStyled ? Self.leastLine : 0
            end = max(size.width - x - (line > 0 ? line + gap * 0.3 : 0), 1)
        }
        // The letters' middle: the line's own, or over it, both on the value's baseline.
        let top = style == .meter ? 0 : (size.height - tall) / 2
        return Places(title: CGRect(x: 0, y: top + tall - band, width: start, height: band), value: CGRect(x: size.width - end, y: top, width: end, height: tall),
                      bar: style == .meter ? under : CGRect(x: x, y: (size.height - bar) / 2, width: line, height: bar), valueSlot: slot)
    }

    private func titleSlot(_ places: Places) -> TextSlot {
        var slot = TextSlot.caption(textSize)
        if style == .meter { slot.vertical = .bottom }
        if places.bar.width < Self.leastLine { slot.tone = .accent }
        return slot
    }

    private func valueSlot(_ alignment: TextStyle.Alignment) -> TextSlot {
        var slot = TextSlot.value(valueSize, alignment: alignment)
        // In any size Customize sets, the name and the value are on one baseline over their bar; beside it, in its middle.
        if style != .line { slot.vertical = .bottom }
        return slot
    }

    /// Shorter than this a line says nothing: it is left out, and the name has its colour — but not one that Customize gave
    /// a look of its own.
    private static let leastLine: CGFloat = 10

    private var isLineStyled: Bool {
        var look = look
        (look.barOffset, look.elapsedOffset, look.remainingOffset) = (.zero, .zero, .zero)
        return look != .plain
    }

    var body: some View {
        let places = places
        ZStack(alignment: .topLeading) {
            Color.clear
            if places.bar.width >= Self.leastLine {
                ScrubTrack(position: value, duration: 1, look: drawn(places.bar.height), drawsOnLayer: false,
                           automaticFill: tint.color, isAdjustable: false) { _ in } commit: {}
                    .controlSize(.small)
                    .frame(width: places.bar.width, height: Self.trackRoom)
                    .offset(x: places.bar.minX, y: places.bar.midY - Self.trackRoom / 2)
            }
            InnerText(part: .innerText(SystemStatsWidget.titleID(line), places.title, titleSlot(places), style: titleStyle, offset: look.elapsedOffset),
                      text: title, tint: tint.color)
            InnerText(part: .innerText(SystemStatsWidget.valueID(line), places.value, places.valueSlot, style: valueStyle, offset: look.remainingOffset),
                      text: IslandFormat.percent(value))
                .transaction { $0.animation = nil }
        }
        // From its top: the line's room is taller than a small line's frame, and would push its texts up.
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(title) \(IslandFormat.percent(value))"))
    }

    /// What a line takes up and down, and how thick it is there of its own (`ScrubTrack`).
    private static let trackRoom: CGFloat = 14
    private static let trackHeight: CGFloat = 6

    /// The look, its line as thick as this size's.
    private func drawn(_ bar: CGFloat) -> ProgressLook {
        var look = look
        look.barThickness *= Double(bar / Self.trackHeight)
        return look
    }
}
