import AppKit
import QuartzCore

/// One line of the list: dimmer and out of focus the further it is from the one sung, that one lit word by word (`SungLayer`),
/// or whole where its words have no times. Its opacity is its brightness.
final class LyricsLineLayer {
    let layer = CALayer()
    /// The line, and over it the same out of focus.
    private let words = CALayer(), haze = CALayer()
    private var sung: SungLayer?
    private let sharp: CGImage?
    private let points: CGFloat, margin: CGFloat, scale: CGFloat
    private var soft: [Int: CGImage] = [:]
    private var blur = 0

    static let turn: CFTimeInterval = 0.4

    /// `image`: the line with `margin` points of room around it.
    init(_ image: CGImage?, frame: CGRect, points: CGFloat, margin: CGFloat, scale: CGFloat) {
        (sharp, self.points, self.margin, self.scale) = (image, points, margin, scale)
        layer.frame = frame
        layer.contentsScale = scale
        for part in [words, haze] {
            part.contentsScale = scale
            part.frame = CGRect(origin: .zero, size: frame.size).insetBy(dx: -margin, dy: -margin)
            layer.addSublayer(part)
        }
        words.contents = image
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
            let old = layer.opacity, next = SungLayer(layout, image: sharp, points: points, margin: margin, scale: scale)
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            next.layer.frame = words.frame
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
        guard blur > 0, let sharp else { return sharp }
        if let made = soft[blur] { return made }
        let made = Self.soften(sharp, blur, points: points, scale: scale)
        soft[blur] = made
        return made
    }

    /// `image`, a line, `blur` steps out of focus.
    static func soften(_ image: CGImage, _ blur: Int, points: CGFloat, scale: CGFloat) -> CGImage {
        guard blur > 0 else { return image }
        return SungLayer.blurred(image, radius: points * (blur == 1 ? 0.045 : 0.075) * scale, around: 0) ?? image
    }
}
