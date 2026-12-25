import AppKit
import SwiftUI

/// The line being sung, alone on its row: the next one comes up from under it as it goes. Its words turn from grey to white as
/// they are sung (`SungLayer`). One too long for its room goes along with the voice, or, without times for its words, glides
/// through while it is sung (`MarqueeTitle`).
struct LyricLine: NSViewRepresentable {
    let line: Lyrics.Line?
    /// Shown where nobody sings.
    var rest = ""
    let clock: PlaybackClock?
    let points: CGFloat
    let color: NSColor
    var isLeading = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeNSView(context: Context) -> LyricLineView { LyricLineView() }

    func updateNSView(_ view: LyricLineView, context: Context) {
        view.show(line, or: rest, look: LyricLineView.Look(points: points, color: color, isLeading: isLeading), clock: clock, moves: !reduceMotion)
    }
}

final class LyricLineView: NSView {
    struct Look: Equatable {
        var points: CGFloat
        var color: NSColor
        var isLeading = false
    }

    private var shown: (line: Lyrics.Line?, look: Look)?
    private var view: NSView?

    override init(frame: CGRect) {
        super.init(frame: frame)
        wantsLayer = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override var isFlipped: Bool { true }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func layout() {
        super.layout()
        for view in subviews where view.frame.size != bounds.size { view.frame = bounds }
    }

    func show(_ line: Lyrics.Line?, or rest: String, look: Look, clock: PlaybackClock?, moves: Bool) {
        defer { (view as? SungLineView)?.follow(clock, moves: moves) }
        guard shown == nil || shown!.line != line || shown!.look != look else { return }
        // Only its colour or its size: the same line.
        let isSame = shown != nil && shown!.line == line
        shown = (line, look)
        let old = view, next: NSView
        // Two lines sung at once stand beside each other.
        let text = line?.text.replacing("\n", with: "  ·  ") ?? rest
        if let words = line?.words, !words.isEmpty, clock != nil {
            next = SungLineView(text, words: words, look: look)
        } else {
            let content = MarqueeTitleView.Content(text: text, fontSize: look.points, color: look.color, weight: .semibold, isLeading: look.isLeading)
            let timing = MarqueeTitleView.Timing(hold: 0.45, speed: 32, within: line.map { $0.end - $0.start })
            if isSame, let old = old as? MarqueeTitleView { return old.update(content, timing: timing) }
            let title = MarqueeTitleView(frame: bounds)
            title.update(content, timing: timing)
            next = title
        }
        next.frame = bounds
        addSubview(next)
        view = next
        guard let old else { return }
        guard !isSame, window != nil, !bounds.isEmpty else { return old.removeFromSuperview() }
        CATransaction.begin()
        CATransaction.setCompletionBlock { old.removeFromSuperview() }
        Self.fade(old, to: 0, by: moves ? -Self.travel : 0, over: 0.15)
        CATransaction.commit()
        // (All there a tenth of a second into its first word at the latest: `LyricsMoment.shortestLead`.)
        Self.fade(next, to: 1, by: moves ? Self.travel : 0, over: 0.22, after: 0.06)
    }

    private static let travel: CGFloat = 10

    /// `view` going to nothing `by` points on, or coming from nothing and as far off, `after` the other has all but gone (two
    /// lines on top of each other are neither read): by the render server alone.
    private static func fade(_ view: NSView, to end: Float, by distance: CGFloat, over duration: CFTimeInterval, after delay: CFTimeInterval = 0) {
        guard let layer = view.layer else { return }
        let isLeaving = end == 0
        let opacity = CABasicAnimation(keyPath: "opacity"), move = CABasicAnimation(keyPath: "transform.translation.y")
        (opacity.fromValue, opacity.toValue) = (1 - end, end)
        (move.fromValue, move.toValue) = isLeaving ? (0, distance) : (distance, 0)
        let both = CAAnimationGroup()
        both.animations = [opacity, move]
        both.duration = duration
        both.timingFunction = CAMediaTimingFunction(name: isLeaving ? .easeIn : .easeOut)
        both.beginTime = delay > 0 ? layer.convertTime(CACurrentMediaTime(), from: nil) + delay : 0
        both.isRemovedOnCompletion = !isLeaving
        both.fillMode = isLeaving ? .forwards : .backwards
        layer.add(both, forKey: "line")
    }
}

/// One line on one row, sung word by word. Too long for it, it goes on so the word being sung stays in sight.
final class SungLineView: NSView {
    private let string: NSAttributedString
    private let words: [Lyrics.Word]
    private let look: LyricLineView.Look
    /// What moves; the words are in it.
    private let ground = CALayer()
    private let fade = CAGradientLayer()
    private var sung: SungLayer?
    private var places: SungLayout?
    private var size = CGSize.zero, builtWidth: CGFloat?, builtScale: CGFloat = 0
    private var clock: PlaybackClock?, followed: PlaybackClock?, moves = true

    init(_ text: String, words: [Lyrics.Word], look: LyricLineView.Look) {
        string = NSAttributedString(string: text, attributes: [.font: NSFont.systemFont(ofSize: look.points, weight: .semibold), .foregroundColor: look.color])
        (self.words, self.look) = (words, look)
        super.init(frame: .zero)
        wantsLayer = true
        ground.anchorPoint = .zero
        layer?.addSublayer(ground)
        fade.startPoint = CGPoint(x: 0, y: 0.5)
        fade.endPoint = CGPoint(x: 1, y: 0.5)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override var isFlipped: Bool { true }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    func follow(_ clock: PlaybackClock?, moves: Bool) {
        (self.clock, self.moves) = (clock, moves)
        apply()
    }

    override func layout() {
        super.layout()
        apply()
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        apply()
    }

    private static let margin: CGFloat = 6

    private func build(_ scale: CGFloat) {
        (builtWidth, builtScale, followed) = (nil, scale, nil)
        sung = nil
        let measured = string.size(), margin = Self.margin
        size = CGSize(width: measured.width.rounded(.up) + 1, height: measured.height.rounded(.up))
        places = SungLayout.make(string, words: words, size: size, scale: scale)
        guard let image = MarqueeTitleView.image(of: string, size: CGSize(width: size.width + 2 * margin, height: size.height + 2 * margin), scale: scale, at: CGPoint(x: margin, y: margin)) else { return }
        ground.sublayers?.forEach { $0.removeFromSuperlayer() }
        let frame = CGRect(x: -margin, y: -margin, width: size.width + 2 * margin, height: size.height + 2 * margin)
        if let places {
            let line = SungLayer(places, image: image, points: look.points, margin: margin, scale: scale)
            line.layer.frame = frame
            ground.addSublayer(line.layer)
            sung = line
        } else {
            let layer = CALayer()
            layer.contentsScale = scale
            layer.contents = image
            layer.frame = frame
            ground.addSublayer(layer)
        }
    }

    private func apply() {
        guard bounds.width > 1 else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        let scale = window?.backingScaleFactor ?? NSScreen.main?.backingScaleFactor ?? 2
        if scale != builtScale { build(scale) }
        guard let clock else { return }
        sung?.follow(clock, moves: moves)
        let isMoved = builtWidth != bounds.width
        if !isMoved, let followed, followed.isEquivalent(to: clock, tolerance: 0.04) { return }
        (builtWidth, followed) = (bounds.width, clock)
        glide(by: clock)
    }

    /// The line's place: in the middle, or where the word sung now is in sight.
    private func glide(by clock: PlaybackClock) {
        let room = bounds.width, over = size.width - room, y = ((bounds.height - size.height) / 2).rounded()
        ground.removeAnimation(forKey: Self.key)
        fade.removeAnimation(forKey: Self.key)
        ground.bounds.size = size
        guard over > 0.5, let row = places?.rows.first, let start = row.course.first?.time, let end = row.course.last?.time, end > start else {
            layer?.mask = nil
            ground.position = CGPoint(x: look.isLeading ? 0 : ((room - size.width) / 2).rounded(), y: y)
            return
        }
        let edge = min(MarqueeTitleView.fadeWidth / room, 0.3), black = NSColor.black.cgColor, clear = NSColor.clear.cgColor
        fade.frame = bounds
        fade.locations = [0, NSNumber(value: Double(edge)), NSNumber(value: 1 - Double(edge)), 1]
        layer?.mask = fade
        // How far it has gone on at a moment: the voice a little before the middle, smoothed over a second.
        func gone(_ time: TimeInterval) -> CGFloat {
            let sung = stride(from: -0.5, through: 0.5, by: 0.125).map { SungLayout.sung(row.course, at: time + 0.3 + $0) }
            return min(max(sung.reduce(0, +) / CGFloat(sung.count) - room * 0.42, 0), over)
        }
        func colors(_ gone: CGFloat) -> [CGColor] { [gone > 1 ? clear : black, black, black, gone < over - 1 ? clear : black] }
        func place(_ gone: CGFloat) -> CGFloat { row.isReversed ? gone - over : -gone }
        func edges(_ gone: CGFloat) -> [CGColor] { row.isReversed ? colors(gone).reversed() : colors(gone) }
        let now = clock.position(at: .now), isGoing = clock.rate > 0, rests = gone(isGoing ? end + 1 : now)
        ground.position = CGPoint(x: place(rests), y: y)
        fade.colors = edges(rests)
        guard isGoing, end + 1 > now else { return }
        let times = Array(stride(from: start - 1, through: end + 1, by: 0.125)), long = times.last! - times[0]
        let keys = times.map { NSNumber(value: ($0 - times[0]) / long) }, ways = times.map(gone)
        let move = CAKeyframeAnimation(keyPath: "position.x"), softly = CAKeyframeAnimation(keyPath: "colors")
        (move.values, move.keyTimes) = (ways.map(place), keys)
        (softly.values, softly.keyTimes) = (ways.map(edges), keys)
        for (animation, layer) in [(move, ground), (softly, fade)] as [(CAKeyframeAnimation, CALayer)] {
            animation.duration = long / clock.rate
            animation.beginTime = layer.convertTime(CACurrentMediaTime(), from: nil) + (times[0] - now) / clock.rate
            animation.fillMode = .backwards
            layer.add(animation, forKey: Self.key)
        }
    }

    private static let key = "glide"
}
