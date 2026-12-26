import AppKit
import SwiftUI

/// All the words of a song, the line being sung bright and in its place, the others faint: as it goes on, they move up. Scrolled
/// by hand they stay where they are for a while (`LyricsScrollView.browseTime`); a click on a line plays from there.
///
/// It is `LyricsScrollView.margin` wider on each side than its words, which shine around themselves.
struct LyricsList: NSViewRepresentable {
    let lines: [String]
    /// Timed lines: when their words are sung, where that is known, and the song's clock.
    var timed: [Lyrics.Line] = []
    var clock: PlaybackClock?
    /// Timed: where the song is. nil: words without times, all alike.
    let moment: LyricsMoment?
    let points: CGFloat
    var isInteractive = true
    /// A click on a line; nil: lines are not clicked.
    var onPick: ((Int) -> Void)?

    @Environment(\.panelHiding) private var panelHiding
    @Environment(\.panelPageShown) private var pageShown

    func makeNSView(context: Context) -> LyricsScrollView { LyricsScrollView() }

    func updateNSView(_ view: LyricsScrollView, context: Context) {
        view.isInteractive = isInteractive
        view.onPick = onPick
        view.reduceMotion = context.environment.accessibilityReduceMotion
        view.timed = timed
        view.clock = clock
        view.follow(hidden: panelHiding?.isHidden == true || pageShown?.isShown == false)
        view.show(LyricsScrollView.Content(lines: lines, isTimed: moment != nil, points: points, color: Color.primary.resolve(in: context.environment)),
                  at: moment)
    }
}

/// The same as a picture, where a widget is drawn as one (Customize, the gallery): no AppKit view is drawn there.
struct LyricsStill: View {
    let lines: [String]
    let moment: LyricsMoment?
    let points: CGFloat
    let size: CGSize

    @Environment(\.self) private var environment

    var body: some View {
        let content = LyricsScrollView.Content(lines: lines, isTimed: moment != nil, points: points, color: Color.primary.resolve(in: environment))
        let all = LyricsScrollView.arranged(content, in: size), scale = environment.displayScale
        let top = moment.flatMap { all.frames.indices.contains($0.anchor) ? LyricsScrollView.place(of: all.frames[$0.anchor], in: size.height, of: all.height, content) : nil } ?? 0
        let shown = all.frames.indices.filter { all.frames[$0].maxY > top && all.frames[$0].minY < top + size.height && !lines[$0].isEmpty }
        let line = moment.flatMap { all.frames.indices.contains($0.anchor) ? all.frames[$0.anchor] : nil }
        let edge = LyricsScrollView.edges(around: line, from: top, in: size.height, content)
        ZStack(alignment: .topLeading) {
            ForEach(shown, id: \.self) { index in
                let frame = all.frames[index]
                let look = LyricsScrollView.look(index, at: moment)
                if let image = LyricsScrollView.image(lines[index], content, size: frame.size, scale: scale) {
                    Image(LyricsLineLayer.soften(image, look.blur, points: points, scale: scale), scale: scale, label: Text(verbatim: lines[index]))
                        .opacity(Double(look.brightness))
                        .offset(x: frame.minX - LyricsScrollView.margin, y: frame.minY - top - LyricsScrollView.margin)
                }
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .mask(LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: edge.top), .init(color: .black, location: 1 - edge.bottom), .init(color: .clear, location: 1)],
                             startPoint: .top, endPoint: .bottom))
    }
}

/// The lines as layers in an AppKit scroll view, made as they come near: a change of line is a few layers' brightness and one
/// move, both the render server's (SwiftUI's own scroll view would lay the island out again at every frame).
final class LyricsScrollView: NSScrollView {
    struct Content: Equatable {
        var lines: [String]
        var isTimed: Bool
        var points: CGFloat
        var color: Color.Resolved
    }

    var isInteractive = true
    var onPick: ((Int) -> Void)?
    var reduceMotion = false
    var timed: [Lyrics.Line] = []
    var clock: PlaybackClock?

    /// Room around the words, for their shine.
    nonisolated static let margin: CGFloat = 6
    /// How long after the user's last scroll the words go on with the song.
    static let browseTime: TimeInterval = 5
    /// The line sung stands with its middle this far down.
    nonisolated static let focus: CGFloat = 0.42
    private static let faint: Float = 0.3, faintWhileBrowsed: Float = 0.62, pointed: Float = 0.85, untimed: Float = 0.9
    nonisolated static let moveKey = "lyrics"

    private let words = LyricsDocument()
    private let edges = CAGradientLayer()
    private let browse = DelayedAction()
    /// The next step of a line higher than the list (`shift`).
    private let turn = DelayedAction()
    private var content: Content?
    private var moment: LyricsMoment?
    private var builtSize = CGSize.zero
    private var frames: [CGRect] = []
    private var layers: [Int: LyricsLineLayer] = [:]
    private var isBrowsing = false
    private var hovered: Int?
    private var press: CGPoint?
    nonisolated(unsafe) private var observer: (any NSObjectProtocol)?

    init() {
        super.init(frame: .zero)
        drawsBackground = false
        borderType = .noBorder
        contentView = LyricsClipView()
        hasHorizontalScroller = false
        hasVerticalScroller = false
        horizontalScrollElasticity = .none
        // (Fingers never go straight up: what goes sideways in it is left out, the rest scrolls.)
        usesPredominantAxisScrolling = false
        automaticallyAdjustsContentInsets = false
        contentView.drawsBackground = false
        contentView.postsBoundsChangedNotifications = true
        documentView = words
        wantsLayer = true
        edges.startPoint = CGPoint(x: 0.5, y: 0)
        edges.endPoint = CGPoint(x: 0.5, y: 1)
        let clear = NSColor.clear.cgColor, opaque = NSColor.black.cgColor
        edges.colors = [clear, opaque, opaque, clear]
        layer?.mask = edges
        observer = NotificationCenter.default.addObserver(forName: NSView.boundsDidChangeNotification, object: contentView, queue: nil) { [weak self] _ in
            MainActor.assumeIsolated { self?.fill() }
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("LyricsScrollView is created in code only") }

    deinit { observer.map(NotificationCenter.default.removeObserver) }

    /// The panel never becomes key: the first click already counts.
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func hitTest(_ point: NSPoint) -> NSView? { isInteractive ? super.hitTest(point) : nil }

    // MARK: Hidden and shown

    private let unseen = UnseenRest()

    func follow(hidden: Bool) {
        let wasResting = unseen.isResting
        unseen.follow(hidden: hidden) { [weak self] in self?.layers.values.forEach { $0.restUnseen() } }
        if wasResting, !unseen.isResting { sing(animated: false) }
    }

    // MARK: What it shows

    func show(_ new: Content, at newMoment: LyricsMoment?) {
        let isNew = new != content, wasAnother = new.lines != content?.lines
        let old = moment
        moment = newMoment
        if wasAnother { endBrowsing() }
        if isNew {
            content = new
            build()
        } else if newMoment == old {
            // The clock alone: the player was somewhere else than thought, or paused.
            sing(animated: false)
            if !isBrowsing { stand(animated: true) }
        } else {
            light(animated: true)
            if !isBrowsing { stand(animated: true) }
            if newMoment?.current != old?.current, let current = newMoment?.current, NSWorkspace.shared.isVoiceOverEnabled {
                NSAccessibility.post(element: words, notification: .selectedChildrenChanged)
                words.current = current
            }
        }
    }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        if newSize != builtSize { build() }
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        build()
    }

    /// The lines set for this width, the one sung in its place.
    private func build() {
        guard let content, bounds.width > 1, bounds.height > 1 else { return }
        builtSize = bounds.size
        let lines = Self.arranged(content, in: bounds.size)
        frames = lines.frames
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        layers.values.forEach { $0.layer.removeFromSuperlayer() }
        layers = [:]
        hovered = nil
        words.frame = CGRect(x: 0, y: 0, width: bounds.width, height: lines.height)
        words.lines = zip(content.lines, frames).enumerated().filter { !$1.0.isEmpty }.map { ($0, $1.0, $1.1) }
        words.onPick = { [weak self] in self?.onPick?($0) }
        edges.frame = bounds
        CATransaction.commit()
        soften(animated: false)
        if content.isTimed, !isBrowsing { stand(animated: false) }
        fill()
    }

    /// Where the list stands now, and when it goes on within the line being sung; nil: not before the next.
    private var place: (y: CGFloat, until: TimeInterval?) {
        guard let content, let moment, frames.indices.contains(moment.anchor) else { return (0, nil) }
        let frame = frames[moment.anchor], y = Self.place(of: frame, in: bounds.height, of: words.frame.height, content)
        guard let clock, moment.current == moment.anchor, timed.indices.contains(moment.anchor) else { return (y, nil) }
        let shift = Self.shift(timed[moment.anchor], high: frame.height, in: bounds.height, content, at: clock.position(at: .now))
        return (y + shift.by, shift.until)
    }

    /// Lines go under the edges softly.
    private func soften(animated: Bool) {
        guard let content, bounds.height > 1 else { return }
        let line = isBrowsing ? nil : moment.flatMap { frames.indices.contains($0.anchor) ? frames[$0.anchor] : nil }
        let edge = Self.edges(around: line, from: contentView.bounds.minY, in: bounds.height, content)
        let locations = [0, edge.top, 1 - edge.bottom, 1].map { NSNumber(value: $0) }
        guard locations != edges.locations else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(!animated || window == nil)
        CATransaction.setAnimationDuration(0.35)
        edges.locations = locations
        CATransaction.commit()
    }

    /// The line sung in its place: there at once, drawn on its way there.
    private func stand(animated: Bool) {
        guard content?.isTimed == true else { return }
        let old = contentView.bounds.origin.y, place = place, new = place.y
        turn.cancel()
        if let until = place.until, let clock, clock.rate > 0, window != nil {
            turn.schedule(after: (until - clock.position(at: .now)) / clock.rate + 0.02) { [weak self] in
                if let self, !self.isBrowsing { self.stand(animated: true) }
            }
        }
        guard abs(new - old) > 0.5 else { return soften(animated: animated) }
        contentView.setBoundsOrigin(CGPoint(x: 0, y: new))
        reflectScrolledClipView(contentView)
        soften(animated: animated)
        guard animated, !reduceMotion, window != nil else { return fill() }
        // (What it leaves is seen on the way too.)
        fill(around: old)
        // The lines to come follow the one sung, each a little after the one before.
        let first = moment?.anchor ?? 0
        for (index, line) in layers {
            let layer = line.layer
            let move = CASpringAnimation(perceptualDuration: 0.55, bounce: 0)
            move.keyPath = "position.y"
            move.isAdditive = true
            move.fromValue = new - old
            move.toValue = 0
            move.duration = move.settlingDuration
            move.beginTime = layer.convertTime(CACurrentMediaTime(), from: nil) + Double(min(max(index - first, 0), 5)) * Self.stagger
            move.fillMode = .backwards
            layer.add(move, forKey: abs(new - old) > bounds.height ? Self.moveKey : nil)
        }
    }

    private static let stagger = 0.035

    /// Layers for the lines in sight and a little further; none for the others. (`tile` is a scroll view's own.)
    private func fill(around other: CGFloat? = nil) {
        guard let content, !frames.isEmpty else { return }
        let here = contentView.bounds, from = min(here.minY, other ?? here.minY), to = max(here.maxY, (other ?? here.minY) + here.height)
        let near = here.height * 0.5
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        for (index, layer) in layers where frames[index].maxY < from - 2 * near || frames[index].minY > to + 2 * near {
            layer.layer.removeFromSuperlayer()
            layers[index] = nil
        }
        let scale = window?.backingScaleFactor ?? NSScreen.main?.backingScaleFactor ?? 2
        for (index, frame) in frames.enumerated() where frame.maxY > from - near && frame.minY < to + near && layers[index] == nil && !content.lines[index].isEmpty {
            let layer = LyricsLineLayer(Self.image(content.lines[index], content, size: frame.size, scale: scale), frame: frame, points: content.points,
                                        margin: Self.margin, scale: scale)
            words.content.addSublayer(layer.layer)
            layers[index] = layer
            light(index, layer, animated: false)
        }
    }

    /// How bright a line is and how far out of focus: the one sung not at all, in a rest the one to come waiting for its words.
    static func look(_ index: Int, at moment: LyricsMoment?) -> (brightness: Float, blur: Int) {
        guard let moment else { return (untimed, 0) }
        if index == moment.current { return (1, 0) }
        if index == moment.anchor { return (Float(SungLayer.waiting), 0) }
        return (faint, abs(index - moment.anchor) == 1 ? 1 : 2)
    }

    private func light(_ index: Int, _ layer: LyricsLineLayer, animated: Bool) {
        if let moment, index == moment.current { return sing(layer, index, animated: animated) }
        var look = Self.look(index, at: moment)
        if moment != nil {
            if index == hovered { look = (Self.pointed, 0) } else if isBrowsing { look = (Self.faintWhileBrowsed, 0) }
        }
        layer.rest(look.brightness, blur: look.blur, animated: animated)
    }

    private func light(animated: Bool) {
        for (index, layer) in layers { light(index, layer, animated: animated) }
    }

    private func sing(animated: Bool) {
        guard let current = moment?.current, let layer = layers[current] else { return }
        sing(layer, current, animated: animated)
    }

    private func sing(_ layer: LyricsLineLayer, _ index: Int, animated: Bool) {
        guard let content else { return }
        layer.sing(timed.indices.contains(index) ? timed[index].words.flatMap {
            SungLayout.make(Self.string(content.lines[index], content), words: $0, size: frames[index].size, scale: layer.layer.contentsScale)
        } : nil, by: clock, moves: !reduceMotion, animated: animated)
        if unseen.isResting { layer.restUnseen() }
    }

    // MARK: Where the lines are

    /// Each line's place, set for this width, and how high they are together: room for the first line and the last to stand
    /// where the sung one does; words without times start at the top.
    static func arranged(_ content: Content, in room: CGSize) -> (frames: [CGRect], height: CGFloat) {
        let size = CGSize(width: max(room.width - 2 * margin, 1), height: room.height)
        // (Less what `height` has under the last line for its descenders.)
        let gap = (content.points * (content.isTimed ? 0.62 : 0.34)).rounded() - descent(content)
        var top: CGFloat = 0
        let frames = content.lines.map { line in
            let height = line.isEmpty ? (content.points * 0.7).rounded() : height(line, content, width: size.width)
            defer { top += height + gap }
            return CGRect(x: margin, y: top, width: size.width, height: height)
        }
        let last = frames.last?.height ?? 0
        let lead = content.isTimed ? over(frames.first?.height ?? 0, in: size.height, content) : (size.height * 0.08).rounded()
        let tail = content.isTimed ? size.height - over(last, in: size.height, content) - last : (size.height * 0.16).rounded()
        let placed = frames.map { $0.offsetBy(dx: 0, dy: max(lead, 0)) }
        return (placed, max((placed.last?.maxY ?? 0) + max(tail, 0), size.height))
    }

    /// How far the words are scrolled for `line` to stand in its place.
    static func place(of line: CGRect, in height: CGFloat, of all: CGFloat, _ content: Content) -> CGFloat {
        min(max(line.minY - over(line.height, in: height, content), 0), max(all - height, 0))
    }

    /// From the top of the list to the line being sung, `line` high: about its middle, but in a low one off the edges it fades
    /// at, whole. One higher than all of it starts at its top.
    private static func over(_ line: CGFloat, in height: CGFloat, _ content: Content) -> CGFloat {
        let free = height - line, off = min(fade(content, height) * height * 0.8, max(free / 2, 0))
        return min(max(height * focus - line / 2, off), max(free - off, 0)).rounded()
    }

    /// A line with more rows than the list has room for goes up as it is sung, a row at a time, as the voice comes to the lowest
    /// in sight: how far it is at `time`, and until when.
    static func shift(_ line: Lyrics.Line, high: CGFloat, in height: CGFloat, _ content: Content, at time: TimeInterval) -> (by: CGFloat, until: TimeInterval?) {
        let over = high - height
        guard over > 0.5 else { return (0, nil) }
        let one = row(content), rows = max(((high - descent(content)) / one).rounded(), 2), seen = max((height / one).rounded(.down), 2)
        /// When the voice comes to this row.
        func comes(_ row: CGFloat) -> TimeInterval {
            let part = min(row / rows, 1), length = line.text.utf16.count
            if let word = line.words?.first(where: { CGFloat($0.to) > part * CGFloat(length) }) { return word.start }
            return line.start + (line.end - line.start) * Double(part)
        }
        var by: CGFloat = 0, steps: CGFloat = 1
        while by < over {
            let next = comes(steps + seen - 2)
            if time < next { return (by, next) }
            by = min(steps * one, over)
            steps += 1
        }
        return (by, nil)
    }

    /// How much of the height is soft at the top and at the bottom: less where the line being sung reaches into it, which is
    /// read whole; all of it where that goes on beyond.
    static func edges(around line: CGRect?, from top: CGFloat, in height: CGFloat, _ content: Content) -> (top: Double, bottom: Double) {
        let fade = fade(content, height)
        guard content.isTimed, let line else { return (fade, fade) }
        // (Its place is on a whole point, half a one nearer at most.)
        let enough = CGFloat(fade) * height * 0.8 - 0.51
        func edge(_ free: CGFloat) -> Double { free < -0.5 || free >= enough ? fade : Double(max(free, 0) / 0.8 / height) }
        let below = top + height - line.maxY
        return (edge(line.minY - top), edge(below))
    }

    /// How much of the height the lines fade over at each edge.
    static func fade(_ content: Content, _ height: CGFloat) -> Double { Double(min(content.points * 1.7 / height, 0.17)) }

    // MARK: Text

    static func string(_ line: String, _ content: Content) -> NSAttributedString {
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineBreakMode = .byWordWrapping
        paragraph.alignment = .natural
        paragraph.lineHeightMultiple = 0.96
        let color = content.color
        return NSAttributedString(string: line, attributes: [
            .font: NSFont.systemFont(ofSize: content.points, weight: content.isTimed ? .bold : .semibold), .paragraphStyle: paragraph,
            .foregroundColor: NSColor(srgbRed: CGFloat(color.red), green: CGFloat(color.green), blue: CGFloat(color.blue), alpha: CGFloat(color.opacity)),
        ])
    }

    private static func height(_ line: String, _ content: Content, width: CGFloat) -> CGFloat {
        string(line, content).boundingRect(with: CGSize(width: width, height: .greatestFiniteMagnitude), options: [.usesLineFragmentOrigin, .usesFontLeading])
            .height.rounded(.up) + descent(content)
    }

    /// One row of a line.
    private static func row(_ content: Content) -> CGFloat {
        string("X", content).boundingRect(with: CGSize(width: 1000, height: 1000), options: [.usesLineFragmentOrigin, .usesFontLeading]).height
    }

    /// Lines set this close cut the tails of the last one's letters: room for them.
    private static func descent(_ content: Content) -> CGFloat { (content.points * 0.2).rounded(.up) }

    /// The line drawn, with `margin` around it.
    static func image(_ line: String, _ content: Content, size: CGSize, scale: CGFloat) -> CGImage? {
        let width = Int(((size.width + 2 * margin) * scale).rounded(.up)), height = Int(((size.height + 2 * margin) * scale).rounded(.up))
        guard width > 0, height > 0, let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue) else { return nil }
        context.scaleBy(x: scale, y: scale)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
        string(line, content).draw(with: CGRect(origin: CGPoint(x: margin, y: margin), size: size), options: [.usesLineFragmentOrigin, .usesFontLeading])
        NSGraphicsContext.restoreGraphicsState()
        return context.makeImage()
    }

    // MARK: Scrolling by hand

    /// All of it is the list's, what goes sideways too: given on, the panel would push its page along, and the words with it.
    override func scrollWheel(with event: NSEvent) {
        guard words.frame.height > bounds.height + 1 else {
            nextResponder?.scrollWheel(with: event)
            return
        }
        if event.scrollingDeltaY != 0 { beginBrowsing() }
        super.scrollWheel(with: event)
        if hovered != nil { point(at: line(at: event.locationInWindow)) }
    }

    private func beginBrowsing() {
        guard content?.isTimed == true else { return }
        if !isBrowsing {
            isBrowsing = true
            layers.values.forEach { $0.layer.removeAnimation(forKey: Self.moveKey) }
            turn.cancel()
            light(animated: true)
            soften(animated: true)
        }
        browse.schedule(after: Self.browseTime) { [weak self] in
            guard let self else { return }
            self.isBrowsing = false
            self.light(animated: true)
            self.stand(animated: true)
            // Another line is under the pointer now.
            if self.hovered != nil, let window = self.window { self.point(at: self.line(at: window.mouseLocationOutsideOfEventStream)) }
        }
    }

    private func endBrowsing() {
        browse.cancel()
        isBrowsing = false
    }

    // MARK: Pointing and clicking

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.filter { $0.owner === self }.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseMoved, .mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self))
    }

    override func mouseMoved(with event: NSEvent) { point(at: line(at: event.locationInWindow)) }
    override func mouseExited(with event: NSEvent) { point(at: nil) }

    private func point(at index: Int?) {
        let index = onPick == nil || !isInteractive ? nil : index
        guard index != hovered else { return }
        hovered = index
        light(animated: true)
    }

    private func line(at place: CGPoint) -> Int? {
        let point = words.convert(place, from: nil)
        return frames.firstIndex { $0.insetBy(dx: 0, dy: -4).contains(point) }.flatMap { content?.lines[$0].isEmpty == false ? $0 : nil }
    }

    override func mouseDown(with event: NSEvent) {
        guard onPick != nil else { return super.mouseDown(with: event) }
        press = event.locationInWindow
    }

    override func mouseUp(with event: NSEvent) {
        guard let press, let onPick else { return super.mouseUp(with: event) }
        self.press = nil
        guard hypot(event.locationInWindow.x - press.x, event.locationInWindow.y - press.y) < 4, let line = line(at: event.locationInWindow) else { return }
        endBrowsing()
        onPick(line)
    }
}

/// Goes up and down only, whatever scrolls it: the words begin where the list does. (That is not at 0 where the list is on no
/// whole pixel: the clip view is moved onto one, a hair beside it.)
private final class LyricsClipView: NSClipView {
    override func constrainBoundsRect(_ proposed: NSRect) -> NSRect {
        var rect = super.constrainBoundsRect(proposed)
        rect.origin.x = frame.minX
        return rect
    }

    override func setBoundsOrigin(_ origin: NSPoint) { super.setBoundsOrigin(NSPoint(x: frame.minX, y: origin.y)) }
    // (Fingers and wheels come this way, past the two above.)
    override func scroll(to place: NSPoint) { super.scroll(to: NSPoint(x: frame.minX, y: place.y)) }
}

/// The lines' ground, and what VoiceOver reads of them.
final class LyricsDocument: NSView {
    /// The lines' own layer, moved under the view's.
    let content = CALayer()
    var lines: [(index: Int, text: String, frame: CGRect)] = []
    var onPick: (Int) -> Void = { _ in }
    var current: Int?

    override var isFlipped: Bool { true }

    init() {
        super.init(frame: .zero)
        wantsLayer = true
        layerContentsRedrawPolicy = .never
        content.anchorPoint = .zero
        layer?.addSublayer(content)
        setAccessibilityRole(.list)
        setAccessibilityLabel(String(localized: "Lyrics"))
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("LyricsDocument is created in code only") }

    // (The scroll view's: clicks are told apart from scrolls there.)
    override func mouseDown(with event: NSEvent) { enclosingScrollView?.mouseDown(with: event) }
    override func mouseUp(with event: NSEvent) { enclosingScrollView?.mouseUp(with: event) }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func isAccessibilityElement() -> Bool { true }

    override func accessibilityChildren() -> [Any]? {
        lines.map { line in
            let element = LyricsLineElement()
            element.setAccessibilityRole(.button)
            element.setAccessibilityLabel(line.text)
            element.setAccessibilityParent(self)
            element.setAccessibilityFrameInParentSpace(line.frame)
            element.press = { [weak self] in self?.onPick(line.index) }
            return element
        }
    }
}

/// (AppKit asks for it on the main thread alone.)
nonisolated private final class LyricsLineElement: NSAccessibilityElement {
    var press: @MainActor () -> Void = {}

    override func accessibilityPerformPress() -> Bool {
        nonisolated(unsafe) let press = press
        MainActor.assumeIsolated { press() }
        return true
    }
}
