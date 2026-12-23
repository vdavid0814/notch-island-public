import SwiftUI

/// The inspector for a chart of bars, a graph of readings and a grid of days.
extension ElementInspector {
    // MARK: A chart

    @ViewBuilder func chart(_ id: ElementID) -> some View {
        let look = widget.chartLook(of: id)
        // A graph of readings (Fan Control's) or of loads (System's): the same look, in its own words.
        let isGraph = id == .tempGraph || id == .statsGraph
        InspectorHeader(widget.title(of: id), sort: isGraph ? "Lines over time" : "Bars", symbol: widget.kind.spec.element(id)?.symbol ?? "chart.bar",
                        reset: resetAction(id), help: "The chart as the widget draws it")
        StudioDivider()
        frame(id)
        StudioDivider()
        colours(of: id, look)
        StudioDivider()
        InspectorSection("Corners") {
            InspectorChoice("Corners", look.corners, of: ChartLook.Corners.allCases, name: \.title) { corners in updateChart(id) { $0.corners = corners } }
                .help(isGraph ? "The lines' joins and the dots at the newest readings" : "The bars' tops")
        }
        StudioDivider()
        if id == .tempGraph {
            range(id, look)
        } else {
            InspectorMenu(title: "Percentages", isSection: true, value: look.percentStep, values: ChartLook.percentSteps,
                          name: { ChartLook.title(ofStep: $0) }) { step in
                updateChart(id) { $0.percentStep = step }
            }
            .help("Written beside the chart, each with its line; ones too close to the next are left out")
        }
        if isGraph {
            StudioDivider()
            key(of: id, look)
            graphText(id == .tempGraph ? .tempGraphText : .statsGraphText, under: id)
        }
    }

    // MARK: Its colours

    /// One of a chart's colours, in the chart's words.
    private struct ChartColour {
        let key: Mixing
        let path: WritableKeyPath<ChartLook, TextStyle.TextColor>
        let title: String
        let caption: LocalizedStringKey
    }

    /// All of a chart's colours, one of them set at a time.
    @ViewBuilder private func colours(of id: ElementID, _ look: ChartLook) -> some View {
        let colours = Self.colours(of: id, in: widget)
        if let picked = colours.first(where: { $0.key == chartColour }) ?? colours.first {
            InspectorSection(colours.count > 1 ? "Colours" : "Colour", caption: picked.caption) {
                if colours.count > 1 {
                    InspectorChoice("Colour of", picked.key, of: colours.map(\.key),
                                    name: { key in colours.first { $0.key == key }?.title ?? "" }) { key in
                        (mixing, chartColour) = (nil, key)
                    }
                }
                colour(look[keyPath: picked.path], mixing: picked.key) { color in updateChart(id) { $0[keyPath: picked.path] = color } }
            }
        }
    }

    private static func colours(of id: ElementID, in widget: IslandWidget) -> [ChartColour] {
        let low = PowerState.lowLevel, medium = ChartLook.mediumLevel
        switch id {
        case .tempGraph:
            return [ChartColour(key: .chartHigh, path: \.highColor, title: String(localized: "Heat"),
                                caption: "The line. Automatic: by the temperature."),
                    ChartColour(key: .chartLow, path: \.lowColor, title: String(localized: "Fan"),
                                caption: "The strokes under it. Automatic: by the speed.")]
        case .statsGraph:
            return SystemStatsLayout.shown(widget).map { load in
                let title = SystemStatsWidget.title(load)
                return switch load {
                case .gpuLoad: ChartColour(key: .chartMedium, path: \.mediumColor, title: title,
                                           caption: "The graphics processor's line and load. Automatic: violet.")
                case .memoryLoad: ChartColour(key: .chartHigh, path: \.highColor, title: title, caption: "Memory's line and load. Automatic: orange.")
                default: ChartColour(key: .chartLow, path: \.lowColor, title: title, caption: "The processor's line and load. Automatic: blue.")
                }
            }
        default:
            let isUsage = widget.kind == .batteryUsage
            let grey: LocalizedStringKey = isUsage ? "Days that used this much. Automatic: grey." : "Bars at this level. Automatic: grey."
            return [ChartColour(key: .chartLow, path: \.lowColor, title: String(localized: "Under \(low) %"),
                                caption: isUsage ? grey : "Bars at this level. Automatic: red."),
                    ChartColour(key: .chartMedium, path: \.mediumColor, title: String(localized: "\(low)–\(medium) %"), caption: grey),
                    ChartColour(key: .chartHigh, path: \.highColor, title: String(localized: "Over \(medium) %"), caption: grey)]
        }
    }

    // MARK: A graph's key, range and texts

    /// How far back a graph may be set to reach here; its own ruler, under its time, sets any other time too.
    private static let reaches = [10, 30, 60, 120, 300, 600]

    /// How far back a graph reaches, what its key says, and where that is.
    private func key(of id: ElementID, _ look: ChartLook) -> some View {
        let isLow = edited.frames[id].map { $0.height < FanHeatGraph.textHeight } ?? false
        let caption: LocalizedStringKey = id == .tempGraph || SystemStatsLayout.namesLines(widget, edited.room) ? "Shown on a taller graph." : "A graph this low shows the names alone."
        let seconds = FanControlWidget.seconds(widget)
        return InspectorSection("Key", caption: isLow ? caption : nil) {
            InspectorRows {
                InspectorMenu(title: "Shows", value: seconds, values: Set(Self.reaches + [seconds]).sorted(),
                              name: { String(localized: "Last \(FanControlWidget.span($0))") }) { seconds in
                    model.editedWidgets.update(widget.id) { $0.config.seconds = FanControlWidget.stored(seconds) }
                }
                .help("How far back the graph reaches. A click on its time in the island sets any other time")
                InspectorSwitch(id == .tempGraph ? "Slow–fast" : "Names", isOn: look.showsNames,
                                help: id == .tempGraph ? "What the fans' strokes say, where it fits"
                                    : "The lines' names, each after a dot in its colour; beside the loads, only where there is room for them") { on in
                    updateChart(id) { $0.showsNames = on }
                }
                InspectorChoice("Time", look.time, of: ChartLook.Time.allCases, name: \.title) { time in updateChart(id) { $0.time = time } }
                    .help("How far back it reaches, said in its corner: a button on Liquid Glass, or its letters alone")
                if look.hasKey {
                    InspectorChoice("Place", look.keyPlace, of: ChartLook.KeyPlace.allCases, name: \.title) { place in
                        updateChart(id) { $0.keyPlace = place }
                    }
                    .help("Under the graph or over it")
                }
            }
        }
    }

    /// A graph's range: its line's floor and its dotted limit, each the graph's own until set.
    private func range(_ id: ElementID, _ look: ChartLook) -> some View {
        let own = FanHeatGraph.temperatureRange, step: Double = 5, limits: ClosedRange<Double> = 0...130
        return InspectorSection("Range") {
            InspectorRows {
                degrees("Highest", look.rangeMaximum ?? own.upperBound, in: (limits.lowerBound + step)...limits.upperBound, step: step) { high in
                    updateChart(id) { look in
                        look.rangeMaximum = high
                        if (look.rangeMinimum ?? own.lowerBound) > high - step { look.rangeMinimum = high - step }
                    }
                }
                .help("The graph's dotted limit")
                degrees("Lowest", look.rangeMinimum ?? own.lowerBound, in: limits.lowerBound...(limits.upperBound - step), step: step) { low in
                    updateChart(id) { look in
                        look.rangeMinimum = low
                        // The highest stays above it.
                        if (look.rangeMaximum ?? own.upperBound) < low + step { look.rangeMaximum = low + step }
                    }
                }
                .help("The floor the line starts from")
            }
        } actions: {
            if look.rangeMinimum != nil || look.rangeMaximum != nil {
                InspectorAction("Put Back", "arrow.uturn.backward", help: "The graph's own range") {
                    updateChart(id) { $0.rangeMinimum = nil; $0.rangeMaximum = nil }
                }
            }
        }
    }

    /// Degrees, as the Mac writes them.
    private func degrees(_ title: LocalizedStringKey, _ value: Double, in range: ClosedRange<Double>, step: Double,
                         set: @escaping (Double) -> Void) -> InspectorSlider {
        InspectorSlider(title: title, value: value, range: range, step: step, text: FanControlWidget.degrees(value, locale: .current), widest: "266°",
                        set: set)
    }

    @ViewBuilder private func graphText(_ text: ElementID, under graph: ElementID) -> some View {
        let style = widget.textStyle(of: text)
        // From the size they are drawn at now (the graph's own follows its height, and its key's room): the first
        // touch does not jump.
        let own = Double(GraphCaptions.ownPoints(of: graph, in: widget, size: edited.frames[graph]?.size ?? CGSize(width: 240, height: 80), room: edited.room))
        StudioDivider()
        InspectorInnerHeader(title: String(localized: "Texts"), help: "The texts as the widget sets them",
                             reset: style == .plain ? nil : { updateText(text) { $0 = .plain } })
        font(text, style) {
            InspectorSize(size: style.size.map { min($0, FanHeatGraph.textSizes.upperBound) }, now: own, in: FanHeatGraph.textSizes,
                    auto: "Auto: the graph's own, larger in a taller one") { size in
                updateText(text) { $0.size = size }
            }
        }
        letters(text, style)
    }

    private func updateChart(_ id: ElementID, _ change: (inout ChartLook) -> Void) {
        model.editedWidgets.update(widget.id) { widget in
            var look = widget.chartLook(of: id)
            change(&look)
            look.sanitize()
            widget.setChartLook(look, of: id)
        }
    }

    // MARK: A grid of days

    /// A grid of days (the calendar's): the numbers' type, size and colour, a background behind
    /// each day and one behind the whole grid.
    @ViewBuilder func dayGrid(_ id: ElementID) -> some View {
        let look = widget.dayGridLook(of: id)
        let style = widget.textStyle(of: .monthDays)
        InspectorHeader(widget.title(of: id), sort: "Grid of days", symbol: widget.kind.spec.element(id)?.symbol ?? "calendar",
                        reset: resetAction(id), help: "The days as the widget draws them")
        StudioDivider()
        frame(id)
        StudioDivider()
        font(.monthDays, style) {
            let edited = edited, least = Double(TextFit.leastSet), most = max(edited.shown[.monthDays]?.most ?? 0, least + 1)
            InspectorSize(size: style.size.map { min($0, most) }, now: Double(edited.points(.monthDays) ?? 12), in: least...most, auto: "Auto: as the widget sizes them for its room") { size in
                updateText(.monthDays) { $0.size = size }
            }
            .help("The days' numbers, up to as large as their cells hold")
        }
        StudioDivider()
        letters(.monthDays, style, caption: "The days' numbers. Automatic is white; the weekend a little dimmer; today stays white on its red disc.")
        StudioDivider()
        surface("Day Background", caption: "Behind each day of the month, today's under its disc.", look.day, mixing: .dayFill) { change in
            updateDayGrid(id) { change(&$0.day) }
        }
        StudioDivider()
        surface("Grid Background", caption: "Behind the whole grid, the weekdays included.", look.grid, mixing: .gridFill) { change in
            updateDayGrid(id) { change(&$0.grid) }
        }
    }

    private func updateDayGrid(_ id: ElementID, _ change: (inout DayGridLook) -> Void) {
        model.editedWidgets.update(widget.id) { widget in
            var look = widget.dayGridLook(of: id)
            change(&look)
            look.sanitize()
            widget.setDayGridLook(look, of: id)
        }
    }
}
