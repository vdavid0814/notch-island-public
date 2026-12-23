import SwiftUI

/// A level as a widget — the output volume, the display's brightness or the keyboard's: a slider
/// with its symbol and value beside it when the widget is wide, a thick one under them when it is
/// taller too, a ring with them inside when it is about square (`LevelLayout`). Each is set by dragging,
/// and drawn as Customize sets its parts (the symbol a button, the name and the value texts, the slider or
/// the ring a line).
struct LevelWidget: View {
    let level: WidgetLevel
    let widget: IslandWidget
    let room: WidgetRoom

    @Environment(\.isWidgetPreview) private var isPreview
    @Environment(\.isWidgetSample) private var isSample
    @Environment(\.widgetRenderMode) private var renderMode
    @Environment(AppModel.self) private var model

    /// "62%", or "Muted".
    static func valueText(_ reading: LevelReading) -> String {
        reading.isMuted ? String(localized: "Muted") : IslandFormat.percent(reading.value)
    }

    /// The level now; a picture's as Settings last showed it (`PictureReadings`), the keyboard's at
    /// half when nothing has read it. Nil: a Mac without a keyboard backlight.
    static func reading(_ level: WidgetLevel, model: AppModel, picture: Bool) -> LevelReading? {
        if let kind = level.levelKind {
            return picture ? PictureReadings.level(kind, model: model) : model.levels.reading(kind)
        }
        guard let value = picture ? model.controls.keyboardBrightness ?? 0.5 : model.controls.keyboardBrightness else { return nil }
        return LevelReading(value: value, isMuted: false, isAvailable: true, kind: .brightness)
    }

    /// Well up, in the gallery's pictures.
    private static func sample(_ level: WidgetLevel) -> LevelReading {
        LevelReading(value: level == .volume ? 0.6 : 0.75, isMuted: false, isAvailable: true, kind: level.levelKind ?? .brightness)
    }

    private func set(_ value: Double) {
        if let kind = level.levelKind {
            model.levels.set(kind, to: value)
        } else {
            model.controls.setKeyboardBrightness(value)
        }
    }

    var body: some View {
        let picture = isPreview || renderMode == .canvas
        Group {
            if let reading = isSample ? Self.sample(level) : Self.reading(level, model: model, picture: picture) {
                let arrangement = LevelLayout.arrangement(room), isRing = arrangement == .ring
                WidgetCanvas(widget: widget, room: room) { part in
                    switch part.id {
                    case .levelIcon:
                        WidgetButton(part: part, symbol: level.symbol(reading), role: reading.isMuted ? .symbol : .plain)
                            .animation(Motion.content, value: level.symbol(reading))
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    case .levelName:
                        WidgetText(part: part, text: level.title, shorter: level.shorterTitles)
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    case .levelValue:
                        WidgetText(part: part, text: isRing ? IslandFormat.percent(reading.value) : Self.valueText(reading))
                            .allowsHitTesting(false)
                            // The ring moves; the number just changes (a cross-fade per step smeared).
                            .transaction { $0.animation = nil }
                    default:
                        if isRing {
                            LevelRing(value: reading.value, diameter: min(part.frame.width, part.frame.height), look: part.line, set: set) { model.island.isInteracting = $0 }
                                .disabled(!reading.isAvailable)
                        } else {
                            slider(reading, part: part, isThick: LevelLayout.isThick(widget, room))
                        }
                    }
                }
            } else {
                Label("No keyboard backlight", systemImage: "light.max")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        }
        .frame(width: room.width, height: room.height)
        // The keyboard's backlight is read as the widget comes on screen (nothing tells of a change).
        .whileShown { if !picture, level == .keyboard { withoutAnimation { model.controls.refresh() } } } stop: {}
    }

    /// Drawn as Now Playing's line is, and set by dragging it (`ProgressLook`): on one row as thin, taller as thick as
    /// its frame.
    private func slider(_ reading: LevelReading, part: PlacedPart, isThick: Bool) -> some View {
        let thickness = isThick ? part.frame.height : LevelLayout.lineHeight
        return ScrubTrack(position: reading.value, duration: 1, look: isThick ? LevelLayout.tallLook(part.line, thickness: thickness, in: room) : part.line,
                   thickness: thickness,
                   accessibilityName: LocalizedStringKey(level.title), spokenValue: { IslandFormat.percent($0) },
                   // (At nothing a thin line's dot would say there is something left.)
                   step: 0.05, drawsOnLayer: false, automaticFill: reading.value > 0 ? .white : .clear) { value in
            set(value)
        } commit: {
        } onDrag: { dragging in
            model.island.isInteracting = dragging
            model.banners.isHeld = dragging || model.island.isHovering
        }
        .disabled(!reading.isAvailable)
    }
}

private extension WidgetLevel {
    /// Its name where there is less room, from the longest; the symbol before it says the rest.
    var shorterTitles: [String] {
        switch self {
        case .volume: []
        case .brightness: [String(localized: "Display")]
        case .keyboard: [String(localized: "Keyboard")]
        }
    }
}

/// A level as a ring: drag up or down on it to change the level.
struct LevelRing: View {
    let value: Double
    let diameter: CGFloat
    /// The ring as its line's look draws it.
    var look: ProgressLook = .plain
    let set: (Double) -> Void
    var onInteraction: (Bool) -> Void = { _ in }

    @State private var dragStart: Double?

    var body: some View {
        // White on a faint track, as the slider is (`ScrubTrack`).
        ProgressRing(fraction: value, diameter: diameter, line: LevelLayout.ringLine(diameter), look: look,
                     automaticTrack: .white.opacity(0.22), automaticFill: AnyShapeStyle(.white.opacity(0.9)))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(.rect)
            .gesture(
                DragGesture(minimumDistance: 1)
                    .onChanged { drag in
                        if dragStart == nil {
                            dragStart = value
                            SliderTicks.began()
                            onInteraction(true)
                        }
                        let new = ((dragStart ?? value) - drag.translation.height / max(diameter * 2, 80)).clamped(to: 0...1)
                        // Every percent, settled and clicked as every slider's (`SliderTicks.settle`).
                        if let settled = SliderTicks.settle(from: value, to: new, in: 0...1) { set(settled) }
                    }
                    .onEnded { _ in
                        dragStart = nil
                        onInteraction(false)
                    }
            )
            .accessibilityRepresentation {
                Slider(value: Binding(get: { value }, set: { set($0) }).sliderTicks(in: 0...1), in: 0...1)
            }
    }
}
