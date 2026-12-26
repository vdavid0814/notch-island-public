import Accelerate
import AppKit
import QuartzCore

/// Where the words of one line stand and when each is sung: its rows, cut into words.
struct SungLayout {
    struct Slice {
        /// The word with half the space on each side of it, in whole pixels; together they cover the row.
        var rect: CGRect
        var start: TimeInterval
        var end: TimeInterval
        /// The word is sung this long, whatever syllables it was timed in.
        var isHeld: Bool { end - start >= 0.9 }
    }

    struct Row {
        var rect: CGRect
        var slices: [Slice]
        /// How far the row is sung at which time: from 0 at its beginning to its width.
        var course: [(time: TimeInterval, sung: CGFloat)]
        /// It is read from right to left.
        var isReversed: Bool
    }

    var rows: [Row]

    /// nil where the words do not stand one after the other (two directions in one row): the line is lit whole.
    static func make(_ string: NSAttributedString, words: [Lyrics.Word], size: CGSize, scale: CGFloat) -> SungLayout? {
        guard !words.isEmpty, words.last!.to <= string.length, size.width > 0 else { return nil }
        let storage = NSTextStorage(attributedString: string), manager = NSLayoutManager()
        let container = NSTextContainer(size: CGSize(width: size.width, height: .greatestFiniteMagnitude))
        container.lineFragmentPadding = 0
        manager.usesFontLeading = true
        manager.addTextContainer(container)
        storage.addLayoutManager(manager)
        let text = string.string as NSString, glyphs = manager.glyphRange(for: container)
        var places: [(rect: CGRect, characters: NSRange)] = []
        manager.enumerateLineFragments(forGlyphRange: glyphs) { rect, _, _, range, _ in
            places.append((rect, manager.characterRange(forGlyphRange: range, actualGlyphRange: nil)))
        }
        func pixel(_ x: CGFloat) -> CGFloat { (x * scale).rounded() / scale }
        var rows: [Row] = []
        for (index, place) in places.enumerated() {
            // What of each word is on this row, and its share of the word's time.
            var parts: [(minX: CGFloat, maxX: CGFloat, start: TimeInterval, end: TimeInterval, opens: Bool)] = []
            for word in words {
                let range = NSIntersectionRange(NSRange(location: word.from, length: word.to - word.from), place.characters)
                guard range.length > 0 else { continue }
                let rect = Self.place(of: manager.glyphRange(forCharacterRange: range, actualCharacterRange: nil), manager, container)
                let long = (word.end - word.start) / Double(word.to - word.from)
                parts.append((rect.minX, rect.maxX, word.start + long * Double(range.location - word.from), word.start + long * Double(range.location + range.length - word.from),
                              range.location == place.characters.location || Unicode.Scalar(text.character(at: range.location - 1)).map(CharacterSet.whitespacesAndNewlines.contains) == true))
            }
            guard let first = parts.first, let last = parts.last else { continue }
            let isReversed = first.minX > last.minX
            func along(_ x: CGFloat) -> CGFloat { isReversed ? size.width - x : x }
            // (None past the row's ends: the light over it reaches no further, `SungLayer`.)
            func inside(_ x: CGFloat) -> CGFloat { min(max(x, 0), size.width) }
            var spans = parts.map { part -> (from: CGFloat, to: CGFloat, start: TimeInterval, end: TimeInterval, opens: Bool) in
                (inside(min(along(part.minX), along(part.maxX))), inside(max(along(part.minX), along(part.maxX))), part.start, part.end, part.opens)
            }
            guard zip(spans, spans.dropFirst()).allSatisfy({ $0.from + $0.to < $1.from + $1.to }) else { return nil }
            // (A place may have the space beside it with it, on either side.)
            for n in spans.indices.dropFirst() where spans[n].from < spans[n - 1].to {
                let between = max((spans[n].from + spans[n - 1].to) / 2, spans[n - 1].from)
                (spans[n - 1].to, spans[n].from) = (between, between)
            }
            // The last row has the room under it, for the tails of its letters.
            let top = pixel(place.rect.minY), bottom = index == places.count - 1 ? size.height : pixel(place.rect.maxY)
            // Syllables of one word stay together.
            var whole: [(from: CGFloat, to: CGFloat, start: TimeInterval, end: TimeInterval)] = []
            for span in spans {
                if span.opens || whole.isEmpty { whole.append((span.from, span.to, span.start, span.end)) } else {
                    whole[whole.count - 1].to = span.to
                    whole[whole.count - 1].end = span.end
                }
            }
            let slices = whole.indices.map { n -> Slice in
                let from = n == 0 ? 0 : pixel((whole[n - 1].to + whole[n].from) / 2), to = n == whole.count - 1 ? size.width : pixel((whole[n].to + whole[n + 1].from) / 2)
                return Slice(rect: CGRect(x: isReversed ? size.width - to : from, y: top, width: max(to - from, 0), height: max(bottom - top, 0)),
                             start: whole[n].start, end: whole[n].end)
            }
            rows.append(Row(rect: CGRect(x: 0, y: top, width: size.width, height: max(bottom - top, 0)), slices: slices,
                            course: spans.flatMap { [($0.start, $0.from), ($0.end, $0.to)] }, isReversed: isReversed))
        }
        return rows.isEmpty ? nil : SungLayout(rows: rows)
    }

    /// Where `glyphs` stand on their row, by how far each moves the next one on. (Not `boundingRect(forGlyphRange:)`: since
    /// macOS 27 it is more than half a letter's height wider on each side, so a full row counted as sung past its end and the
    /// light, gone on that far, left its first letters dark, Dec 25 2026.)
    private static func place(of glyphs: NSRange, _ manager: NSLayoutManager, _ container: NSTextContainer) -> CGRect {
        var place = CGRect.null
        manager.enumerateEnclosingRects(forGlyphRange: glyphs, withinSelectedGlyphRange: NSRange(location: NSNotFound, length: 0), in: container) { rect, _ in
            place = place.union(rect)
        }
        return place.isNull ? manager.boundingRect(forGlyphRange: glyphs, in: container) : place
    }

    /// How far a row is sung at `time`.
    static func sung(_ course: [(time: TimeInterval, sung: CGFloat)], at time: TimeInterval) -> CGFloat {
        guard let first = course.first, let last = course.last else { return 0 }
        if time <= first.time { return first.sung }
        if time >= last.time { return last.sung }
        let next = course.firstIndex { $0.time > time } ?? course.count - 1, (a, b) = (course[next - 1], course[next])
        return a.sung + (b.sung - a.sung) * CGFloat((time - a.time) / max(b.time - a.time, 0.001))
    }
}

/// A line while it is sung, word by word: what is still to come grey, a soft edge going over it with the voice, each word rising
/// a little as it is sung and one that is held shining. All of it is told to the render server once and wakes nothing until the
/// line is over; the song wound on, paused or found to be elsewhere, `follow` sets it anew.
final class SungLayer {
    let layer = CALayer()

    /// How bright the words to come are, of the line's own colour.
    static let waiting: CGFloat = 0.42
    private static let key = "sung"

    private struct Drawn {
        var row: SungLayout.Row
        var edge: CAGradientLayer
        var words: [(slice: SungLayout.Slice, layer: CALayer, glow: CALayer?)]
    }

    private var rows: [Drawn] = []
    private var softness: CGFloat = 0, margin: CGFloat = 0
    private(set) var rise: CGFloat = 0
    private var clock: PlaybackClock?

    /// `image`: the line as it is drawn, `margin` points of room around it.
    convenience init(_ layout: SungLayout, image: CGImage, points: CGFloat, margin: CGFloat, scale: CGFloat) {
        self.init(layout, ink: LyricsInk(whole: image), points: points, margin: margin, scale: scale)
    }

    /// `ink`: the line as it is drawn, `margin` points of room around it.
    init(_ layout: SungLayout, ink: LyricsInk, points size: CGFloat, margin: CGFloat, scale: CGFloat) {
        self.margin = margin
        softness = (size * 1.1).rounded()
        rise = max((size * 0.05 * scale).rounded(), 1) / scale
        let black = NSColor.black.cgColor, grey = NSColor.black.withAlphaComponent(Self.waiting).cgColor
        for row in layout.rows {
            let ground = CALayer(), edge = CAGradientLayer()
            // (The mask reaches over the row: its words rise, and shine around themselves.)
            ground.frame = row.rect.offsetBy(dx: margin, dy: margin)
            let width = row.rect.width + 2 * margin
            edge.bounds = CGRect(x: 0, y: 0, width: 2 * width + softness, height: row.rect.height + 2 * margin)
            edge.anchorPoint = CGPoint(x: 0.5, y: 0)
            (edge.startPoint, edge.endPoint) = row.isReversed ? (CGPoint(x: 1, y: 0.5), CGPoint(x: 0, y: 0.5)) : (CGPoint(x: 0, y: 0.5), CGPoint(x: 1, y: 0.5))
            edge.colors = [black, black, grey, grey]
            edge.locations = [0, NSNumber(value: Double(width / edge.bounds.width)), NSNumber(value: Double((width + softness) / edge.bounds.width)), 1]
            ground.mask = edge
            var words: [(slice: SungLayout.Slice, layer: CALayer, glow: CALayer?)] = []
            for slice in row.slices {
                // The first and the last have the margin on their side, the rows above and below theirs.
                var cut = slice.rect.offsetBy(dx: margin, dy: margin)
                if slice.rect.minX <= 0 { cut.origin.x -= margin; cut.size.width += margin }
                if slice.rect.maxX >= row.rect.width { cut.size.width += margin }
                let pixels = CGRect(x: cut.minX * scale, y: cut.minY * scale, width: cut.width * scale, height: cut.height * scale).integral
                // What of it has letters in it; a layer of clear pixels would be drawn all the same.
                let seen = pixels.intersection(ink.place)
                guard !seen.isEmpty, let part = ink.image.cropping(to: seen.offsetBy(dx: -ink.place.minX, dy: -ink.place.minY)) else { continue }
                func points(_ pixels: CGRect) -> CGRect {
                    CGRect(x: pixels.minX / scale, y: pixels.minY / scale, width: pixels.width / scale, height: pixels.height / scale)
                        .offsetBy(dx: -ground.frame.minX, dy: -ground.frame.minY)
                }
                let place = points(pixels)
                var glow: CALayer?
                // (The shine is that of the whole word's room: it reaches further than its letters.)
                if slice.isHeld, let shine = Self.blurred(part, at: seen.offsetBy(dx: -pixels.minX, dy: -pixels.minY), of: pixels.size,
                                                          radius: size * 0.22 * scale, around: Int((margin * scale).rounded())) {
                    let light = CALayer()
                    light.contentsScale = scale
                    light.contents = shine
                    light.frame = place.insetBy(dx: -margin, dy: -margin)
                    light.opacity = 0
                    ground.addSublayer(light)
                    glow = light
                }
                let word = CALayer()
                word.contentsScale = scale
                word.contents = part
                word.frame = points(seen)
                ground.addSublayer(word)
                words.append((slice, word, glow))
            }
            layer.addSublayer(ground)
            rows.append(Drawn(row: row, edge: edge, words: words))
        }
    }

    /// Where the middle of a row's mask is with this much of the row sung: right where the voice is, but for its two ends, where
    /// the soft edge is all before the first letter at none and all past the last one at the whole.
    private func place(_ drawn: Drawn, sung: CGFloat) -> CGFloat {
        let from = drawn.row.course.first?.sung ?? 0, to = drawn.row.course.last?.sung ?? 0, ramp = ramp(drawn)
        let ahead = min((sung - from) / ramp, 1) - min((to - sung) / ramp, 1)
        let middle = sung + softness / 2 * ahead
        return drawn.row.isReversed ? drawn.row.rect.width - middle : middle
    }

    /// Over how much of the row's beginning and end that is.
    private func ramp(_ drawn: Drawn) -> CGFloat {
        max(min(softness, ((drawn.row.course.last?.sung ?? 0) - (drawn.row.course.first?.sung ?? 0)) / 2), 1)
    }

    /// The row's course with a stop where the edge has caught up with the voice, and where it begins to run ahead.
    private func stops(_ drawn: Drawn) -> [(time: TimeInterval, sung: CGFloat)] {
        let course = drawn.row.course
        guard let from = course.first?.sung, let to = course.last?.sung, to > from else { return course }
        var stops = course
        for wanted in [from + ramp(drawn), to - ramp(drawn)] {
            guard let next = stops.firstIndex(where: { $0.sung >= wanted }), next > 0, stops[next].sung > wanted else { continue }
            let (a, b) = (stops[next - 1], stops[next])
            stops.insert((a.time + (b.time - a.time) * Double((wanted - a.sung) / (b.sung - a.sung)), wanted), at: next)
        }
        return stops
    }

    /// Goes by `clock` from now on. Nothing happens where that is what it does already.
    func follow(_ clock: PlaybackClock, moves: Bool) {
        if let old = self.clock, old.isEquivalent(to: clock, tolerance: 0.04) { return }
        self.clock = clock
        let now = clock.position(at: .now), isGoing = clock.rate > 0
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        for drawn in rows {
            let course = drawn.row.course, end = course.last?.time ?? 0
            drawn.edge.removeAnimation(forKey: Self.key)
            // Going, it stands at its end already and is drawn on its way there.
            drawn.edge.position = CGPoint(x: place(drawn, sung: SungLayout.sung(course, at: isGoing ? .infinity : now)), y: -margin)
            if isGoing, end > now, let first = course.first, end > first.time {
                let move = CAKeyframeAnimation(keyPath: "position.x"), stops = stops(drawn)
                move.values = stops.map { place(drawn, sung: $0.sung) }
                move.keyTimes = stops.map { NSNumber(value: ($0.time - first.time) / (end - first.time)) }
                add(move, to: drawn.edge, from: first.time, for: end - first.time, now: now, rate: clock.rate)
            }
            for (slice, layer, glow) in drawn.words {
                layer.removeAnimation(forKey: Self.key)
                glow?.removeAnimation(forKey: Self.key)
                let long = max(slice.end - slice.start, 0.3)
                let risen = isGoing ? 1 : min(max((now - slice.start) / long, 0), 1)
                layer.transform = moves ? CATransform3DMakeTranslation(0, -rise * risen, 0) : CATransform3DIdentity
                glow?.transform = layer.transform
                guard isGoing, slice.start + long + Self.fading > now else { continue }
                if moves {
                    let move = CABasicAnimation(keyPath: "transform.translation.y")
                    (move.fromValue, move.toValue) = (0, -rise)
                    move.timingFunction = CAMediaTimingFunction(name: .easeOut)
                    add(move, to: layer, from: slice.start, for: long, now: now, rate: clock.rate)
                }
                if let glow {
                    let shine = CAKeyframeAnimation(keyPath: "opacity")
                    let whole = long + Self.fading
                    shine.values = [0, Self.shine, Self.shine, 0]
                    shine.keyTimes = [0, NSNumber(value: long * 0.55 / whole), NSNumber(value: long / whole), 1]
                    add(shine, to: glow, from: slice.start, for: whole, now: now, rate: clock.rate)
                }
            }
        }
    }

    /// Unseen: nothing of it moves until `follow` is asked again.
    func rest() {
        clock = nil
        for drawn in rows {
            drawn.edge.removeAnimation(forKey: Self.key)
            for (_, layer, glow) in drawn.words {
                layer.removeAnimation(forKey: Self.key)
                glow?.removeAnimation(forKey: Self.key)
            }
        }
    }

    private static let shine = 0.6, fading = 0.5

    private func add(_ animation: CAAnimation, to layer: CALayer, from start: TimeInterval, for long: TimeInterval, now: TimeInterval, rate: Double) {
        animation.duration = long / rate
        animation.beginTime = layer.convertTime(CACurrentMediaTime(), from: nil) + (start - now) / rate
        animation.fillMode = .backwards
        layer.add(animation, forKey: Self.key)
    }

    /// `image` out of focus, with `around` pixels more on each side; `at`: it stands there (from the top left) in a room this
    /// large (`of`), which is clear otherwise.
    static func blurred(_ image: CGImage, at place: CGRect? = nil, of room: CGSize? = nil, radius: CGFloat, around: Int) -> CGImage? {
        let room = room ?? CGSize(width: image.width, height: image.height), place = place ?? CGRect(origin: .zero, size: room)
        let width = Int(room.width) + 2 * around, height = Int(room.height) + 2 * around
        guard width > 0, height > 0, let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        let info = CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        guard let from = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: space, bitmapInfo: info),
              let to = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: space, bitmapInfo: info),
              let source = from.data, let target = to.data else { return nil }
        from.draw(image, in: CGRect(x: CGFloat(around) + place.minX, y: CGFloat(around) + room.height - place.maxY, width: place.width, height: place.height))
        var input = vImage_Buffer(data: source, height: UInt(height), width: UInt(width), rowBytes: from.bytesPerRow)
        var output = vImage_Buffer(data: target, height: UInt(height), width: UInt(width), rowBytes: to.bytesPerRow)
        // (A tent is as wide as two boxes; its size is odd.)
        let size = UInt32(max(Int((radius * 2.4).rounded()), 1)) | 1
        guard vImageTentConvolve_ARGB8888(&input, &output, nil, 0, 0, size, size, [0, 0, 0, 0], vImage_Flags(kvImageBackgroundColorFill)) == kvImageNoError else { return nil }
        return to.makeImage()
    }
}
