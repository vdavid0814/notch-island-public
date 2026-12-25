import SwiftUI

/// The playback line over the track, with elapsed and remaining time under its two ends.
///
/// Progress is derived from `PlaybackClock` (an anchor, no ticker). While playing, the times are
/// `TickingValue`s (once a second, while on screen) and the line is moved by Core Animation
/// (`PlayedLine`), so nothing in SwiftUI changes between two seconds. While dragging, the slider
/// follows a local value and the seek is sent once, on release.
struct PlaybackScrubber: View {
    let clock: PlaybackClock?
    let duration: TimeInterval?
    let isPlaying: Bool
    /// Which song it is: a drag of one's line is never sent to the next.
    let track: String
    /// As Customize set it: the line's colours, ends and knob, and where its parts are moved to.
    var look: ProgressLook = .plain
    /// Each time in its own style (nil: as the line sets it).
    var elapsedStyle: TextStyle?
    var remainingStyle: TextStyle?

    @Environment(AppModel.self) private var model
    @Environment(\.controlSize) private var controlSize
    @State private var livePosition: TimeInterval = 0
    @State private var dragPosition: TimeInterval?
    /// Previews (Settings' widget gallery) show the position without ticking.
    @Environment(\.isWidgetPreview) private var isPreview

    /// The times' size, which keeps its proportion to the line's thickness.
    private var points: CGFloat { controlSize >= .large ? 11 : 10 }

    var body: some View {
        GeometryReader { proxy in content(proxy.size) }
            // The song ended under the pointer: what was dragged was a place in that one. Held still and let go of, it
            // was sent to the new one; moved on, it is a drag of the new one's line.
            .onChange(of: track) { dragPosition = nil }
    }

    @ViewBuilder private func content(_ size: CGSize) -> some View {
        if let duration, duration > 0 {
            let shown = min(max(dragPosition ?? livePosition, 0), duration)
            let running = runningAnchor(duration: duration)
            let places = ScrubberPlaces(height: size.height, line: ScrubTrack.thickness(controlSize), points: points)
            // The line across the whole width (thick, thicker under the pointer, like Music's),
            // the times under its two ends.
            ScrubTrack(position: shown, duration: duration,
                       startedAt: running?.start, look: look) { target in
                if dragPosition == nil { model.island.isInteracting = true }
                dragPosition = target
            } commit: {
                model.island.isInteracting = false
                guard let target = dragPosition else { return }
                livePosition = target
                dragPosition = nil
                model.media.send(.seek(target))
            }
            .offset(y: places.line - size.height / 2)
            .frame(height: size.height)
            .overlay(alignment: .topLeading) {
                time(.elapsed, elapsedStyle, width: size.width, top: places.times, of: duration, anchor: running?.start, still: shown)
                time(.remaining, remainingStyle, width: size.width, top: places.times, of: duration, anchor: running?.end, still: duration - shown)
            }
            .onChange(of: clock, initial: true) { livePosition = position(at: .now) }
            // Gone in the middle of a drag (a station came on), the line is never let go of: the next one would stand there.
            .onDisappear { dragPosition = nil }
        } else {
            // No length to go along (a station): set as the times are, where the line would start.
            Label("Live", systemImage: "dot.radiowaves.left.and.right")
                .labelIconToTitleSpacing(4)
                .font(.system(size: points, weight: .medium))
                .foregroundStyle(.secondary)
                .frame(width: size.width, height: size.height, alignment: .leading)
        }
    }

    /// A time under its end of the line, `width` long: in half of it, from the figures' top, in its style,
    /// moved as the look says. It counts from (or to) `anchor`, or stands at `still`; both are sized for the
    /// longest either comes to read (all of `duration` remaining), so they are alike and stay as they are.
    private func time(_ part: ProgressLook.Part, _ style: TextStyle?, width: CGFloat, top: CGFloat, of duration: TimeInterval, anchor: Date?,
                      still: TimeInterval) -> some View {
        let isElapsed = part == .elapsed
        let half = max((width - LayoutKit.gap) / 2, 1), band = LayoutKit.band(points)
        var slot = TextSlot.caption(points, alignment: isElapsed ? .leading : .trailing, vertical: .top)
        slot.least = 6
        slot.hasEvenDigits = true
        slot.widest = "-" + IslandFormat.clock(duration)
        let placed = PlacedPart.innerText(isElapsed ? .elapsedTime : .remainingTime,
                                          CGRect(x: isElapsed ? 0 : width - half, y: top, width: half, height: band), slot,
                                          style: style, offset: look.offset(of: part))
        return TickingValue(anchor: anchor, countsDown: !isElapsed, still: still) { seconds in
            InnerText(part: placed, text: (isElapsed ? "" : "-") + IslandFormat.clock(seconds))
        }
    }

    /// Start and end of the track on the wall clock while it plays at normal speed and is not being
    /// dragged: what the running times count from and to. nil otherwise (static text).
    private func runningAnchor(duration: TimeInterval) -> (start: Date, end: Date)? {
        guard isPlaying, dragPosition == nil, !isPreview, let clock, abs(clock.rate - 1) < 0.001 else { return nil }
        let start = clock.at.addingTimeInterval(-clock.elapsed)
        let end = start.addingTimeInterval(duration)
        guard end > .now else { return nil }
        return (start, end)
    }

    private func position(at date: Date) -> TimeInterval {
        clock?.position(at: date) ?? 0
    }
}

/// Where the playback line and the times under it are, in a room `height` tall: as far apart as leaves a little room
/// round the two, within limits.
nonisolated struct ScrubberPlaces {
    /// The line's middle, and the top of the times' figures.
    let line: CGFloat
    let times: CGFloat

    init(height: CGFloat, line thickness: CGFloat = 6, points: CGFloat = 10) {
        let band = LayoutKit.band(points), round: CGFloat = 7
        let gap = min(max(height - thickness - band - round, 4), 11)
        let top = (height - thickness - gap - band) * 4 / round
        line = top + thickness / 2
        times = top + thickness + gap
    }
}

/// The playback line: a thick capsule filled to the position, thicker while the pointer is on it
/// or dragging; a click or drag anywhere on it seeks (sent once, on release).
struct ScrubTrack: View {
    let position: TimeInterval
    let duration: TimeInterval
    /// While it plays on its own, when the track began by the wall clock: the line and its times count from this one moment
    /// (nil: the line stands at `position`).
    var startedAt: Date?
    var look: ProgressLook = .plain
    /// How thick it is before its look's; nil: as Now Playing's.
    var thickness: CGFloat?
    /// What it is to VoiceOver, its value read out, and one step of it (a level's: the volume).
    var accessibilityName: LocalizedStringKey = "Playback Position"
    var spokenValue: (TimeInterval) -> String = { IslandFormat.clock($0) }
    var step: TimeInterval?
    /// The part played on a layer of its own, stepped by the render server while it plays; a line
    /// that only moves when it is set (the volume) is drawn as shapes.
    var drawsOnLayer = true
    /// The part played where its look leaves it automatic (white; a load's own colour).
    var automaticFill: Color = .white
    /// Set by dragging (a reading, the system's load, is not).
    var isAdjustable = true
    let scrub: (TimeInterval) -> Void
    let commit: () -> Void
    /// A drag begins (true) or ends (false).
    var onDrag: (Bool) -> Void = { _ in }

    @State private var isHovering = false
    @State private var isDragging = false
    @Environment(\.controlSize) private var controlSize
    @Environment(\.widgetRenderMode) private var renderMode
    @Environment(AppModel.self) private var model

    /// Now Playing's thickness, before its look's.
    static func thickness(_ size: ControlSize) -> CGFloat { size >= .large ? 7 : 6 }

    /// From here the line is a slider like Control Center's: what is played fills it from its very start, cut by its
    /// round end (a thin one keeps a dot there), and its knob is inside it.
    private static let thick: CGFloat = 16

    var body: some View {
        // Its room as the widget lays it out; drawn thicker or thinner, shorter, moved, over it.
        let room = thickness ?? Self.thickness(controlSize), isThick = room >= Self.thick && thickness != nil
        let rest = (room * look.barThickness).rounded()
        let height = isAdjustable && (isHovering || isDragging) ? rest + 4 : rest
        let radius = look.ends.radius(height: height)
        let fill = color(look.fillColor, automatic: automaticFill)
        GeometryReader { full in
            let lineWidth = (full.size.width * look.barLength).rounded()
            GeometryReader { proxy in
            let fraction = duration > 0 ? min(max(position / duration, 0), 1) : 0
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(color(look.trackColor, automatic: .white.opacity(0.22)))
                if renderMode == .canvas || !drawsOnLayer {
                    // A picture of the line where it stands, as its layer draws it.
                    let width = PlayedLineView.width(fraction, in: proxy.size.width, height: height)
                    let played = RoundedRectangle(cornerRadius: radius, style: .continuous).fill(fill)
                        .opacity(isDragging ? 1 : 0.9)
                        .frame(width: width)
                    if isThick {
                        played.offset(x: proxy.size.width * fraction - width)
                            .clipShape(.rect(cornerRadius: radius, style: .continuous))
                    } else {
                        played
                    }
                    if let knob = look.knob.size(height: isThick ? rest * 0.42 : rest) {
                        RoundedRectangle(cornerRadius: look.knob.radius(size: knob), style: .continuous)
                            .fill(.white)
                            .frame(width: knob.width, height: knob.height)
                            .shadow(color: .black.opacity(0.3), radius: 1.5, y: 0.5)
                            .position(x: isThick ? Self.knobInside(proxy.size.width * fraction, height: height, knob: knob)
                                      : PlayedLineView.knobCentre(width, height: height, knob: knob.width), y: height / 2)
                    }
                } else {
                    PlayedLine(fraction: fraction, startedAt: duration > 0 ? startedAt : nil, duration: duration, opacity: isDragging ? 1 : 0.9,
                               radius: radius, color: NSColor(fill).cgColor,
                               knob: look.knob.size(height: rest).map { ($0, look.knob.radius(size: $0)) })
                }
            }
            .frame(height: height)
            .innerPart(.line)
            .frame(maxHeight: .infinity)
            .contentShape(.rect)
            .allowsHitTesting(isAdjustable)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        if !isDragging {
                            SliderTicks.began()
                            onDrag(true)
                        }
                        isDragging = true
                        let x = min(max(value.location.x / max(proxy.size.width, 1), 0), 1)
                        // Every percent of the track, settled and clicked as every slider's
                        // (`SliderTicks.settle`), from where the line is now: `position` is where it was when the
                        // clock last changed, and a click there (a song's start, the last place sought) did nothing.
                        let now = duration > 0 ? min(max(current / duration, 0), 1) : 0
                        if let settled = SliderTicks.settle(from: now, to: x, in: 0...1) {
                            scrub(duration * settled)
                        }
                    }
                    .onEnded { _ in
                        isDragging = false
                        onDrag(false)
                        commit()
                    }
            )
            }
            .frame(width: lineWidth, height: max(rest + 8, room + 8))
            .offset(x: look.barOffset.x, y: look.barOffset.y)
            .frame(width: full.size.width, height: full.size.height, alignment: .leading)
        }
        .frame(height: room + 8)
        .onHover { isHovering = $0 }
        .animation(.spring(duration: 0.25, bounce: 0.2), value: isHovering || isDragging)
        .accessibilityElement()
        .accessibilityLabel(Text(accessibilityName))
        .accessibilityValue(Text(spokenValue(current)))
        .accessibilityAdjustableAction { direction in
            let step = self.step ?? max(5, duration / 50)
            switch direction {
            case .increment: scrub(min(current + step, duration)); commit()
            case .decrement: scrub(max(current - step, 0)); commit()
            @unknown default: break
            }
        }
    }

    /// Where it is at this moment.
    private var current: TimeInterval { startedAt.map { min(max(Date.now.timeIntervalSince($0), 0), duration) } ?? position }

    /// The middle of a thick line's knob: inside what is played up to `end`, as far from its end as from its edges.
    private static func knobInside(_ end: CGFloat, height: CGFloat, knob: CGSize) -> CGFloat {
        let inset = (height - knob.height) / 2
        return max(end - inset, inset + knob.width) - knob.width / 2
    }

    /// A colour the look picked, or `automatic` where it picked none.
    private func color(_ color: TextStyle.TextColor, automatic: Color) -> Color {
        switch color {
        case .automatic: automatic
        case .custom(let rgb): rgb.color
        case .artwork: model.media.coverColor.map { Color($0) } ?? automatic
        }
    }
}

/// The played part of the line, as a Core Animation layer: while the track plays, one animation
/// steps it to the end twice a second, drawn by the window server. A SwiftUI position ticking
/// once a second re-rendered the card, and every re-render set the island's interactive glass
/// springing for a third of a second (measured: ~40 frames a second while the panel was open).
struct PlayedLine: NSViewRepresentable {
    /// 0…1 while it stands.
    let fraction: Double
    /// While it plays: when the track began, and how long it is.
    let startedAt: Date?
    let duration: TimeInterval
    let opacity: Double

    var radius: CGFloat?
    var color: CGColor = NSColor.white.cgColor
    /// The knob on the position: its size and corner radius (nil: none).
    var knob: (size: CGSize, radius: CGFloat)?

    /// In the kept, hidden panel the line waits: its animation had the window server update it
    /// twice a second for as long as the panel was kept, unseen.
    @Environment(\.panelHiding) private var panelHiding
    private var isHidden: Bool { panelHiding?.isHidden == true }
    /// So does it on a page of the panel kept while another one is shown.
    @Environment(\.panelPageShown) private var pageShown

    func makeNSView(context: Context) -> PlayedLineView { PlayedLineView() }

    func updateNSView(_ view: PlayedLineView, context: Context) {
        view.style(radius: radius, color: color, knob: knob)
        view.update(fraction: fraction, startedAt: startedAt, duration: duration, opacity: opacity, isPaused: isHidden || pageShown?.isShown == false)
    }
}

final class PlayedLineView: NSView {
    private let fill = CALayer()
    /// On the position, over the line's end (none: hidden).
    private let knob = CALayer()
    private var radius: CGFloat?
    private var knobSize: CGSize?
    private var fraction = 0.0
    /// The moment the times count from too. A position taken when it was set and dated when it was drawn put the line behind
    /// them: by all that had played since the last seek, as soon as the player told the track's length more exactly.
    private var startedAt: Date?
    private var duration: TimeInterval = 0
    /// Hidden: the line stands where it is, and runs on from where the time puts it when shown.
    private var isPaused = false
    /// About one point of travel per step on a ~200-pt line for a three-minute track.
    nonisolated static let step: CFTimeInterval = 0.5
    /// Steps per animation at most (keyframes the render server holds).
    nonisolated static let maximumSteps = 2400
    nonisolated static let animationKey = "played"

    override init(frame: CGRect) {
        super.init(frame: frame)
        wantsLayer = true
        fill.anchorPoint = CGPoint(x: 0, y: 0.5)
        fill.backgroundColor = NSColor.white.cgColor
        layer?.addSublayer(fill)
        knob.backgroundColor = NSColor.white.cgColor
        knob.shadowColor = NSColor.black.cgColor
        knob.shadowOpacity = 0.3
        knob.shadowRadius = 1.5
        knob.shadowOffset = CGSize(width: 0, height: -0.5)
        knob.isHidden = true
        layer?.addSublayer(knob)
    }

    /// The line's ends, colour and knob (`ProgressLook`).
    func style(radius: CGFloat?, color: CGColor, knob: (size: CGSize, radius: CGFloat)?) {
        let changed = radius != self.radius || knob?.size != knobSize
        fill.backgroundColor = color
        self.radius = radius
        knobSize = knob?.size
        self.knob.isHidden = knob == nil
        self.knob.cornerRadius = knob?.radius ?? 0
        if changed { restart() }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override var isFlipped: Bool { true }

    /// Clicks and drags belong to the SwiftUI track around it.
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    func update(fraction: Double, startedAt: Date?, duration: TimeInterval, opacity: Double, isPaused: Bool) {
        fill.opacity = Float(opacity)
        let moved = startedAt == nil ? fraction != self.fraction : duration != self.duration
        guard moved || startedAt != self.startedAt || isPaused != self.isPaused else { return }
        (self.fraction, self.startedAt, self.duration, self.isPaused) = (fraction, startedAt, duration, isPaused)
        restart()
    }

    override func layout() {
        super.layout()
        restart()
    }

    /// The part played at this moment.
    var playedNow: Double { startedAt.map { min(max(Date.now.timeIntervalSince($0) / duration, 0), 1) } ?? fraction }

    /// Where the line is now, and — while playing — one animation from there to the end.
    private func restart() {
        let width = bounds.width
        let height = bounds.height
        let now = playedNow, rate = startedAt == nil ? 0 : 1 / duration
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        fill.removeAnimation(forKey: Self.animationKey)
        knob.removeAnimation(forKey: Self.animationKey)
        fill.cornerRadius = radius ?? height / 2
        fill.position = CGPoint(x: 0, y: height / 2)
        fill.bounds = CGRect(x: 0, y: 0, width: Self.width(now, in: width, height: height), height: height)
        if let knobSize {
            knob.bounds = CGRect(origin: .zero, size: knobSize)
            knob.position = CGPoint(x: Self.knobCentre(fill.bounds.width, height: height, knob: knobSize.width), y: height / 2)
        }
        if rate > 0, now < 1, width > 0, !isPaused {
            // A step every half second (a longer one only on tracks over twenty minutes, where a
            // step is still a fraction of a point), as discrete keyframes: the render server draws a
            // frame only when the line steps. A linear animation with a 2 fps frame-rate hint was
            // drawn far more often (~200 window-server wake-ups a second, ~25–70 mW while the
            // panel was open on a playing track, measured), the hint notwithstanding.
            let duration = (1 - now) / rate
            let step = max(Self.step, duration / Double(Self.maximumSteps))
            let steps = max(1, Int((duration / step).rounded(.up)))
            let animation = CAKeyframeAnimation(keyPath: "bounds.size.width")
            animation.values = (0..<steps).map {
                NSNumber(value: Double(Self.width(min(now + rate * step * Double($0), 1), in: width, height: height)))
            }
            animation.keyTimes = (0...steps).map { NSNumber(value: min(step * Double($0) / duration, 1)) }
            animation.calculationMode = .discrete
            animation.duration = duration
            animation.fillMode = .forwards
            animation.isRemovedOnCompletion = false
            fill.bounds.size.width = Self.width(1, in: width, height: height)
            fill.add(animation, forKey: Self.animationKey)
            if let knobSize {
                // The knob steps with the line's end.
                let moves = CAKeyframeAnimation(keyPath: "position.x")
                moves.values = (animation.values ?? []).map {
                    NSNumber(value: Double(Self.knobCentre(CGFloat(($0 as? NSNumber)?.doubleValue ?? 0), height: height, knob: knobSize.width)))
                }
                moves.keyTimes = animation.keyTimes
                moves.calculationMode = .discrete
                moves.duration = duration
                moves.fillMode = .forwards
                moves.isRemovedOnCompletion = false
                knob.position.x = Self.knobCentre(fill.bounds.width, height: height, knob: knobSize.width)
                knob.add(moves, forKey: Self.animationKey)
            }
        }
        CATransaction.commit()
    }

    /// A capsule never narrower than it is tall.
    nonisolated static func width(_ fraction: Double, in width: CGFloat, height: CGFloat) -> CGFloat {
        max(height, width * CGFloat(fraction))
    }

    /// The knob's centre over a line `width` played: at its end, never past its start.
    nonisolated static func knobCentre(_ width: CGFloat, height: CGFloat, knob: CGFloat) -> CGFloat {
        max(width - height / 2, knob / 2)
    }
}
