import AppKit
import QuartzCore

/// One line of the list: dimmer and out of focus the further it is from the one sung, that one lit word by word (`SungLayer`),
/// or whole where its words have no times. Its opacity is its brightness.
final class LyricsLineLayer {
    let layer = CALayer()
    /// The line, and over it the same out of focus.
    private let words = CALayer(), haze = CALayer()
    private var sung: SungLayer?
    /// As much of the line's picture as has letters in it: most lines are short, and this one is kept up to three times.
    private let sharp: LyricsInk?
    private let points: CGFloat, margin: CGFloat, scale: CGFloat
    /// The line with the room around it.
    private let whole: CGRect
    private var soft: [Int: CGImage] = [:]
    private var blur = 0

    static let turn: CFTimeInterval = 0.4

    /// `image`: the line with `margin` points of room around it.
    init(_ image: CGImage?, frame: CGRect, points: CGFloat, margin: CGFloat, scale: CGFloat) {
        (self.points, self.margin, self.scale) = (points, margin, scale)
        // (Its letters reach this far out of focus, `soften`.)
        sharp = image.flatMap { LyricsInk($0, around: Int((points * 0.09 * scale).rounded(.up)) + 2) }
        layer.frame = frame
        layer.contentsScale = scale
        whole = CGRect(origin: .zero, size: frame.size).insetBy(dx: -margin, dy: -margin)
        for part in [words, haze] {
            part.contentsScale = scale
            part.frame = sharp?.frame(in: whole) ?? whole
            layer.addSublayer(part)
        }
        words.contents = sharp?.image
        haze.opacity = 0
    }

    var isSung: Bool { sung != nil }

    /// This bright and `blur` steps out of focus; not the line sung.
    func rest(_ brightness: Float, blur: Int, animated: Bool) {
        // (Without a transaction's own actions: a layer taken out would fade as a picture of its own, beside the moving line.)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        if let old = sung {
            sung = nil
            old.layer.removeFromSuperlayer()
            (words.isHidden, haze.isHidden) = (false, false)
            // (It was sharp while it was sung.)
            fade(words, to: 1, animated: false, late: false)
            fade(haze, to: 0, animated: false, late: false)
            self.blur = 0
            // Its words have risen: down again as it goes.
            if animated {
                for part in [words, haze] {
                    let sink = CABasicAnimation(keyPath: "transform.translation.y")
                    (sink.fromValue, sink.toValue, sink.duration) = (-old.rise, 0, Self.turn)
                    sink.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
                    part.add(sink, forKey: nil)
                }
            }
        }
        if blur != self.blur {
            if blur > 0 { haze.contents = image(blur) }
            if (blur > 0) != (self.blur > 0) {
                // The haze comes before the line under it goes, and the line before the haze: together they are never dimmer.
                fade(words, to: blur > 0 ? 0 : 1, animated: animated, late: blur > 0)
                fade(haze, to: blur > 0 ? 1 : 0, animated: animated, late: blur == 0)
            }
            self.blur = blur
        }
        turn(brightness, from: layer.opacity, animated: animated)
    }

    private func fade(_ part: CALayer, to end: Float, animated: Bool, late: Bool) {
        let old = part.presentation()?.opacity ?? part.opacity
        part.opacity = end
        guard animated else { return part.removeAnimation(forKey: "opacity") }
        let fade = CABasicAnimation(keyPath: "opacity")
        (fade.fromValue, fade.toValue, fade.duration) = (old, end, Self.turn)
        fade.timingFunction = CAMediaTimingFunction(name: late ? .easeIn : .easeOut)
        part.add(fade, forKey: "opacity")
    }

    /// The line sung: with `layout` word by word by `clock`, without it whole.
    func sing(_ layout: @autoclosure () -> SungLayout?, by clock: PlaybackClock?, moves: Bool, animated: Bool) {
        if sung == nil, let clock, let sharp, let layout = layout() {
            let old = layer.opacity, next = SungLayer(layout, ink: sharp, points: points, margin: margin, scale: scale)
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            next.layer.frame = whole
            (words.isHidden, haze.isHidden) = (true, true)
            layer.addSublayer(next.layer)
            CATransaction.commit()
            sung = next
            self.blur = 0
            // Its words to come are as bright as the line was.
            turn(1, from: min(old / Float(SungLayer.waiting), 1), animated: animated)
        } else if sung == nil {
            rest(1, blur: 0, animated: animated)
        }
        if let clock { sung?.follow(clock, moves: moves) }
    }

    /// Unseen: the voice's way over it stops until `sing` is asked again.
    func restUnseen() { sung?.rest() }

    private func turn(_ brightness: Float, from old: Float, animated: Bool) {
        guard layer.opacity != brightness || old != brightness else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        let shown = layer.animation(forKey: "opacity") == nil ? old : (layer.presentation()?.opacity ?? old)
        layer.opacity = brightness
        CATransaction.commit()
        guard animated else { return layer.removeAnimation(forKey: "opacity") }
        let turn = CABasicAnimation(keyPath: "opacity")
        (turn.fromValue, turn.toValue, turn.duration) = (isSung ? old : shown, brightness, Self.turn)
        turn.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        layer.add(turn, forKey: "opacity")
    }

    private func image(_ blur: Int) -> CGImage? {
        guard blur > 0, let sharp else { return sharp?.image }
        if let made = soft[blur] { return made }
        let made = Self.soften(sharp.image, blur, points: points, scale: scale)
        // (The other step is not shown again before this one has gone.)
        soft = [blur: made]
        return made
    }

    /// `image`, a line, `blur` steps out of focus.
    static func soften(_ image: CGImage, _ blur: Int, points: CGFloat, scale: CGFloat) -> CGImage {
        guard blur > 0 else { return image }
        return SungLayer.blurred(image, radius: points * (blur == 1 ? 0.045 : 0.075) * scale, around: 0) ?? image
    }
}

/// The part of a line's picture its letters are in.
struct LyricsInk {
    let image: CGImage
    /// Where it stands in the whole picture and how large that is, in pixels.
    let place: CGRect
    let whole: CGSize

    /// All of it.
    init(whole picture: CGImage) {
        (image, whole) = (picture, CGSize(width: picture.width, height: picture.height))
        place = CGRect(origin: .zero, size: whole)
    }

    /// `picture` (`LyricsScrollView.image`) cut to its letters and `around` pixels more; nil where it has none.
    init?(_ picture: CGImage, around: Int) {
        let width = picture.width, height = picture.height, row = picture.bytesPerRow
        guard picture.bitsPerPixel == 32, let data = picture.dataProvider?.data, let bytes = CFDataGetBytePtr(data), CFDataGetLength(data) >= row * (height - 1) + width * 4 else { return nil }
        var (left, right, top, bottom) = (width, -1, height, -1)
        for y in 0..<height {
            // (Four bytes at a time: clear is all zero.)
            let line = UnsafeRawPointer(bytes + y * row)
            guard let first = (0..<width).first(where: { line.loadUnaligned(fromByteOffset: $0 * 4, as: UInt32.self) != 0 }) else { continue }
            var last = width - 1
            while line.loadUnaligned(fromByteOffset: last * 4, as: UInt32.self) == 0 { last -= 1 }
            (left, right, top, bottom) = (min(left, first), max(right, last), min(top, y), y)
        }
        guard right >= left else { return nil }
        let (x, y) = (max(left - around, 0), max(top - around, 0))
        let size = CGSize(width: min(right + around + 1, width) - x, height: min(bottom + around + 1, height) - y)
        // A picture of its own: one cut out of another keeps all of that.
        guard let space = picture.colorSpace,
              let context = CGContext(data: nil, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8, bytesPerRow: 0, space: space,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue) else { return nil }
        let place = CGRect(origin: CGPoint(x: x, y: y), size: size)
        guard let part = picture.cropping(to: place) else { return nil }
        context.setBlendMode(.copy)
        context.interpolationQuality = .none
        context.draw(part, in: CGRect(origin: .zero, size: size))
        guard let image = context.makeImage() else { return nil }
        (self.image, self.place, whole) = (image, place, CGSize(width: width, height: height))
    }

    /// Where it stands with the whole picture in `frame`.
    func frame(in frame: CGRect) -> CGRect {
        let (x, y) = (frame.width / whole.width, frame.height / whole.height)
        return CGRect(x: frame.minX + place.minX * x, y: frame.minY + place.minY * y, width: place.width * x, height: place.height * y)
    }
}
