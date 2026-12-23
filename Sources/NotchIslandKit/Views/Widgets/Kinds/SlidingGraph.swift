import AppKit
import SwiftUI

/// A graph's drawing in Core Graphics that the live graph slides (`FanGraphLayers`): Fan Control's
/// heat and fans, System's loads. `size` is the room up to the newest reading's x (`right`), `lead`
/// of it left of the graph's edge.
nonisolated protocol SlidingGraphDrawing: Equatable, Sendable {
    var size: CGSize { get }
    var lead: CGFloat { get }
    /// The newest reading's x: where the dots are.
    var right: CGFloat { get }
    /// The lines' width (the dots are sized by it).
    var line: CGFloat { get }
    var corners: ChartLook.Corners { get }
    func draw(in cg: CGContext, fade: Bool, dot: Bool)
}

extension SlidingGraphDrawing {
    func isSame(as other: (any SlidingGraphDrawing)?) -> Bool { (other as? Self) == self }
}

/// A line across its rectangle's middle, to be dotted.
nonisolated struct FanDottedLine: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        return path
    }

    /// As every graph draws its levels: faint, on the island's own ink.
    static func view(_ scheme: ColorScheme) -> some View {
        FanDottedLine().stroke(FanDialGeometry.ink(scheme).opacity(0.22), style: StrokeStyle(lineWidth: 0.75, dash: [1.5, 3.5]))
    }
}

/// The live graph's drawing as layers: drawn once a reading, then slid left by Core Animation in a
/// short soft glide to where it now stands, the newest dots (one a line) gliding up or down at the
/// right edge with it, the lowest's dotted line gliding to a new lowest — on the render server, nothing done
/// on the main thread between readings (the lowest's glide as SwiftUI animation was 300 ms of the
/// main thread in 0.8 s, measured). A step under two points (a long graph) is not slid: it is too
/// small to be seen as a jump.
struct FanGraphLayers: NSViewRepresentable {
    struct Dot: Equatable {
        var y: CGFloat
        var tint: FanTint
    }

    let drawing: any SlidingGraphDrawing
    let newest: Date
    let window: TimeInterval
    let fadesIn: Bool
    let dots: [Dot]
    /// Where the plot starts, right of the column its levels are written in.
    var column: CGFloat = 0
    var lowest: Lowest?

    /// The lowest temperature's dotted line: its height, its value (nil: none written) in the column, in
    /// the graph's type and colour; `width`, the column's and the plot's.
    struct Lowest {
        var y: CGFloat
        var text: String?
        var font: NSFont
        var ink: FanTint
        /// The dotted line's colour (at its own faintness).
        var line = FanTint(red: 1, green: 1, blue: 1)
        var width: CGFloat
    }

    func makeNSView(context: Context) -> FanGraphLayerView { FanGraphLayerView() }

    func updateNSView(_ view: FanGraphLayerView, context: Context) {
        view.show(drawing, newest: newest, window: window, fadesIn: fadesIn, dots: dots, column: column)
        view.showLowest(lowest, column: column)
    }
}

final class FanGraphLayerView: NSView {
    private let clip = CALayer()
    private let content = CALayer()
    private let fade = CAGradientLayer()
    /// Each newest dot's dark ring and its fill, made as the lines need them.
    private var rings: [CAShapeLayer] = []
    private var fills: [CAShapeLayer] = []

    /// A reading's glide: how long, and its curve (soft at both ends).
    static let glide: TimeInterval = 0.35
    static let easing = CAMediaTimingFunction(controlPoints: 0.45, 0, 0.25, 1)

    private let lowest = CALayer()
    private let lowestLine = CAShapeLayer()
    private let lowestText = CATextLayer()
    private var lowestShown: (text: String?, width: CGFloat, column: CGFloat, font: NSFont, ink: FanTint)?

    private var drawing: (any SlidingGraphDrawing)?
    private var drawnScale: CGFloat = 0
    private var newest: Date?
    private var dotYs: [CGFloat] = []

    private static let still: [String: any CAAction] = [
        "position": NSNull(), "bounds": NSNull(), "frame": NSNull(), "contents": NSNull(), "path": NSNull(), "fillColor": NSNull(),
        "transform": NSNull(), "hidden": NSNull(), "mask": NSNull(),
    ]

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layerContentsRedrawPolicy = .never
        clip.masksToBounds = true
        clip.addSublayer(content)
        fade.colors = [CGColor(gray: 0, alpha: 0), CGColor(gray: 0, alpha: 1)]
        fade.startPoint = CGPoint(x: 0, y: 0.5)
        fade.endPoint = CGPoint(x: 0.12, y: 0.5)
        lowestLine.strokeColor = CGColor(gray: 1, alpha: 0.22)
        lowestLine.fillColor = nil
        lowestLine.lineWidth = 0.75
        lowestLine.lineDashPattern = [1.5, 3.5]
        lowest.addSublayer(lowestLine)
        lowest.addSublayer(lowestText)
        lowest.isHidden = true
        for sublayer in [clip, content, fade, lowest, lowestLine, lowestText] as [CALayer] {
            sublayer.actions = Self.still
        }
        layer?.addSublayer(lowest)
        layer?.addSublayer(clip)
    }

    /// At least `count` dots' layers, over the drawing, each line's over the one before.
    private func makeDots(_ count: Int) {
        while rings.count < count {
            let ring = CAShapeLayer(), fill = CAShapeLayer()
            ring.fillColor = CGColor(gray: 0, alpha: 0.85)
            for dot in [ring, fill] {
                dot.actions = Self.still
                dot.isHidden = true
                layer?.addSublayer(dot)
            }
            rings.append(ring)
            fills.append(fill)
        }
    }

    required init?(coder: NSCoder) { nil }

    override var isFlipped: Bool { true }

    /// Clicks go to what is under it.
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        // Drawn again at the new screen's pixels.
        drawnScale = 0
        lowestText.contentsScale = window?.backingScaleFactor ?? 2
        if let drawing { render(drawing) }
    }

    /// The lowest's dotted line, its value at its left: moved to a new lowest in a short glide on the
    /// render server (from wherever a glide under way has it).
    func showLowest(_ new: FanGraphLayers.Lowest?, column: CGFloat) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        guard let new else {
            lowest.isHidden = true
            return
        }
        let height = ceil(new.font.ascender - new.font.descender + new.font.leading)
        lowestLine.strokeColor = new.line.cgColor(0.22)
        if lowestShown.map({ $0.text != new.text || $0.width != new.width || $0.column != column || $0.font != new.font || $0.ink != new.ink }) ?? true {
            lowestShown = (new.text, new.width, column, new.font, new.ink)
            if let text = new.text {
                let ink = NSColor(cgColor: new.ink.cgColor(0.55)) ?? .white
                let string = NSAttributedString(string: text, attributes: [.font: new.font, .foregroundColor: ink])
                let width = ceil(string.size().width)
                lowestText.string = string
                lowestText.contentsScale = window?.backingScaleFactor ?? 2
                lowestText.frame = CGRect(x: column - FanHeatGraph.columnGap - width, y: 0, width: width, height: height)
                lowestText.isHidden = false
            } else {
                lowestText.isHidden = true
            }
            let path = CGMutablePath()
            path.move(to: CGPoint(x: column, y: height / 2))
            path.addLine(to: CGPoint(x: new.width, y: height / 2))
            lowestLine.path = path
        }
        lowest.bounds = CGRect(x: 0, y: 0, width: new.width, height: height)
        lowest.anchorPoint = .zero
        let top = new.y - height / 2
        // The same lowest again: a glide under way goes on.
        guard lowest.isHidden || lowest.position.y != top else { return }
        let was = lowest.presentation()?.position.y ?? lowest.position.y
        let moved = !lowest.isHidden && abs(was - top) > 0.25
        lowest.isHidden = false
        lowest.position = CGPoint(x: 0, y: top)
        lowest.removeAnimation(forKey: "glide")
        if moved {
            let glide = CABasicAnimation(keyPath: "position.y")
            glide.fromValue = was
            glide.toValue = top
            glide.duration = 0.4
            glide.timingFunction = CAMediaTimingFunction(name: .easeOut)
            lowest.add(glide, forKey: "glide")
        }
    }

    func show(_ drawing: any SlidingGraphDrawing, newest: Date, window: TimeInterval, fadesIn: Bool, dots: [FanGraphLayers.Dot],
              column: CGFloat) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        let frame = CGRect(x: column, y: 0, width: drawing.size.width - drawing.lead, height: drawing.size.height)
        let resized = clip.frame != frame
        clip.frame = frame
        // Its lead under the clip's left edge.
        content.frame = CGRect(x: -drawing.lead, y: 0, width: drawing.size.width, height: drawing.size.height)
        fade.frame = clip.bounds
        clip.mask = fadesIn ? fade : nil
        if !drawing.isSame(as: self.drawing) { render(drawing) }

        // Slid from where the last drawing stood (a slide under way, too) to rest, in a short glide
        // that starts and settles softly, then still until the next reading: the window server
        // draws a third of the time it did for a slide as long as the readings are apart (that one
        // was ~160 mW of it for a short graph, measured).
        let step = self.newest.map { newest.timeIntervalSince($0) } ?? 0
        let shift = drawing.right * CGFloat(step / max(window, 1))
        let slides = !resized && step > 0 && step <= 3 && shift >= 2
        let under = (content.presentation()?.value(forKeyPath: "transform.translation.x") as? CGFloat) ?? 0
        // The same reading again (another part of the widget changed): the slide under way goes on.
        let isNew = step > 0 || resized || self.newest == nil
        if isNew { content.removeAnimation(forKey: "slide") }
        if slides {
            let slide = CABasicAnimation(keyPath: "transform.translation.x")
            slide.fromValue = under + shift
            slide.toValue = 0
            slide.duration = min(Self.glide, step)
            slide.timingFunction = Self.easing
            content.add(slide, forKey: "slide")
        }
        if step > 0 || self.newest == nil { self.newest = newest }

        // The newest dots at the right edge, each on its line there.
        makeDots(dots.count)
        for (index, dot) in dots.enumerated() {
            let ring = rings[index], fill = fills[index]
            let center = CGPoint(x: column + drawing.right, y: dot.y)
            ring.path = FanGraphDrawing.dotPath(center, radius: drawing.line * 3, corners: drawing.corners)
            fill.path = FanGraphDrawing.dotPath(center, radius: drawing.line * 2, corners: drawing.corners)
            fill.fillColor = dot.tint.cgColor()
            ring.isHidden = false
            fill.isHidden = false
            let was = (fill.presentation()?.value(forKeyPath: "transform.translation.y") as? CGFloat) ?? 0
            if isNew { for layer in [ring, fill] { layer.removeAnimation(forKey: "glide") } }
            if slides, index < dotYs.count {
                let glide = CABasicAnimation(keyPath: "transform.translation.y")
                glide.fromValue = dotYs[index] + was - dot.y
                glide.toValue = 0
                glide.duration = min(Self.glide, step)
                glide.timingFunction = Self.easing
                for layer in [ring, fill] { layer.add(glide, forKey: "glide") }
            }
        }
        for index in dots.count..<rings.count {
            rings[index].isHidden = true
            fills[index].isHidden = true
        }
        dotYs = dots.map(\.y)
    }

    /// The drawing as the content layer's picture, at the screen's pixels.
    private func render(_ drawing: any SlidingGraphDrawing) {
        self.drawing = drawing
        let scale = window?.backingScaleFactor ?? 2
        let width = Int((drawing.size.width * scale).rounded(.up)), height = Int((drawing.size.height * scale).rounded(.up))
        guard width > 0, height > 0,
              let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                      space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
            content.contents = nil
            return
        }
        // Top-left, in points, as SwiftUI draws.
        context.translateBy(x: 0, y: CGFloat(height))
        context.scaleBy(x: scale, y: -scale)
        drawing.draw(in: context, fade: false, dot: false)
        drawnScale = scale
        content.contentsScale = scale
        content.contents = context.makeImage()
    }
}
