import AppKit
import CoreText
import SwiftUI
import Testing

@testable import NotchIslandKit

/// Numbers that come out the same at every run.
struct FuzzRandom: RandomNumberGenerator {
    var state: UInt64
    init(_ seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
    mutating func bool(_ share: Double = 0.5) -> Bool { Double.random(in: 0..<1, using: &self) < share }
    mutating func pick<T>(_ values: [T]) -> T { values[Int.random(in: 0..<values.count, using: &self)] }
    mutating func value(_ range: ClosedRange<Double>) -> Double { Double.random(in: range, using: &self) }
}

/// Texts of every sort in rooms and styles of every sort (`TextFit`), and what `WidgetText` draws of them.
/// They take a minute of the main actor, where other suites wait: only with NI_DRIVE set, in a process of their own.
@Suite(.enabled(if: ProcessInfo.processInfo.environment["NI_DRIVE"] != nil)) @MainActor struct TextFuzzTests {
    nonisolated static let texts = [
        "", " ", "5", "1", "7%", "100%", "88:88", "-0:05", "1:23:45", "Title", "Amy", "jpg", "fiffy fjord", "Bohemian Rhapsody",
        "The quick brown fox jumps over the lazy dog",
        "Donaudampfschifffahrtsgesellschaftskapitän", "Don Omega & Donaudampfschifffahrtsgesellschaft", "ÁRVÍZTŰRŐ tükörfúrógép", "Ấy Ǻngström Ç",
        "O'Brien – “Live” (Remastered 2011)",
        "千本桜 feat. 初音ミク", "夜に駆ける", "너의 이름은", "Привет, мир", "مرحبا بالعالم", "שלום עולם 123", "สวัสดีชาวโลก", "नमस्ते दुनिया", "🎉", "Party 🎉🎊 time",
        "👨‍👩‍👧‍👦 family", "🇭🇺 Hungary",
        "one\ntwo", "December\n2026", "a\n\nb", "tab\tbed", "https://example.com/a/very/long/path?query=1", "non\u{00A0}breaking\u{00A0}space",
        "soft\u{00AD}hyphen\u{00AD}ation", "Rock-and-Roll Hoochie-Koo",
        "WWWWWWWW", "iiiiiiii", "夜に駆ける (Racing into the Night)", "Lemon – 米津玄師", "아이유 (IU) – Blueming", "YOASOBI「アイドル」", "周杰倫 Jay Chou",
        "Кино – Группа крови", "Ελλάδα 2024", "Ag", "QQ,", "x", "____", "2,450 rpm", "512 GB", "…", "Wait…", "  leading and trailing  ",
    ]

    static func slot(_ random: inout FuzzRandom) -> TextSlot {
        let size = CGFloat(random.value(8.5...60)).rounded()
        var slot: TextSlot =
            switch Int.random(in: 0..<3, using: &random) {
            case 0: .value(size)
            case 1: .name(min(size, 30), lines: random.pick([1, 2, 3]))
            default: .caption(min(size, 16), lines: random.pick([1, 2]))
            }
        slot.alignment = random.pick(TextStyle.Alignment.allCases.filter { $0 != .justified })
        slot.vertical = random.pick(TextStyle.VerticalAlignment.allCases)
        return slot
    }

    static func style(_ random: inout FuzzRandom, _ box: CGSize?) -> TextStyle {
        var style = TextStyle.plain
        if let box { style.box = .init(width: box.width, height: box.height) }
        style.isBold = random.bool(0.3)
        style.isItalic = random.bool(0.3)
        style.design = random.bool(0.4) ? random.pick(TextStyle.Design.allCases) : .standard
        style.maxLines = random.bool(0.5) ? Int.random(in: 1...6, using: &random) : nil
        style.alignment = random.bool(0.6) ? random.pick(TextStyle.Alignment.allCases) : nil
        style.verticalAlignment = random.bool(0.6) ? random.pick(TextStyle.VerticalAlignment.allCases) : nil
        style.overflow = random.bool(0.7) ? .shrink : .truncate
        if random.bool(0.4) { style.size = random.value(4...96).rounded() }
        return style
    }

    static func box(_ random: inout FuzzRandom) -> CGSize {
        let widths = [4.0, 5, 12, 24, 40, 60, 90, 136, 180, 280, 424, 600]
        let heights = [4.0, 5, 8, 11, 14, 20, 28, 40, 60, 88, 136, 200]
        return CGSize(
            width: random.bool() ? random.pick(widths) : random.value(4...500).rounded(),
            height: random.bool() ? random.pick(heights) : random.value(4...180).rounded())
    }

    struct Sample: CustomStringConvertible {
        var text: String, box: CGSize, style: TextStyle, slot: TextSlot, isBox: Bool
        var fitted: FittedText { TextFit.fit(text, in: box, style: style, slot: slot, isBox: isBox) }
        var description: String {
            var parts = [
                "\(text.debugDescription) \(box.width)×\(box.height) \(isBox ? "box" : "slot") slot \(slot.size)/\(slot.least)/\(slot.lines)l \(slot.alignment) \(slot.vertical) w\(slot.weight.rawValue)"
            ]
            if style.isBold { parts.append("bold") }
            if style.isItalic { parts.append("italic") }
            parts.append("\(style.design) \(slot.design)")
            parts.append("\(style.overflow)")
            if let lines = style.maxLines { parts.append("lines \(lines)") }
            if let size = style.size { parts.append("size \(size)") }
            if let alignment = style.alignment { parts.append("\(alignment)") }
            if let alignment = style.verticalAlignment { parts.append("v\(alignment)") }
            return parts.joined(separator: " ")
        }
    }

    static func sample(_ random: inout FuzzRandom) -> Sample {
        let isBox = random.bool(0.7)
        let box = box(&random)
        return Sample(text: random.pick(texts), box: box, style: style(&random, isBox ? box : nil), slot: slot(&random), isBox: isBox)
    }

    /// Says each sort of fault with its first few cases.
    final class Faults {
        private var seen: [String: [String]] = [:]
        private var counts: [String: Int] = [:]
        func add(_ sort: String, _ what: @autoclosure () -> String) {
            counts[sort, default: 0] += 1
            if seen[sort, default: []].count < Self.shown { seen[sort, default: []].append(what()) }
        }
        static let shown = Int(ProcessInfo.processInfo.environment["NI_SHOWN"] ?? "6") ?? 6
        func report(of total: Int, _ name: String) {
            for (sort, count) in counts.sorted(by: { $0.key < $1.key }) {
                print("FAULT \(name): \(sort): \(count) of \(total)")
                for text in seen[sort] ?? [] { print("   \(text)") }
            }
            #expect(counts.isEmpty, "\(name): \(counts)")
        }
    }

    /// Whether a text shrunk to be whole may be cut: it is whole at no size that can be read, on two lines or on more.
    static func mayBeCut(_ sample: Sample) -> Bool {
        let lines = sample.style.maxLines ?? (sample.isBox ? 99 : sample.slot.lines), lowest = min(TextFit.lowest, sample.slot.least)
        if sample.style.maxLines != nil { return most(sample, lines: lines) < lowest + 0.26 }
        return (lines > 2 ? most(sample, lines: lines) : 0) < TextFit.lowestInLines + 0.26 && most(sample, lines: min(lines, 2)) < lowest + 0.26
    }

    private static func most(_ sample: Sample, lines: Int) -> CGFloat {
        var style = sample.style
        style.maxLines = lines
        return TextFit.most(sample.text, in: sample.box, style: style, slot: sample.slot, isBox: sample.isBox)
    }

    /// Names of two words and more on two and three lines, in boxes of every width: whole wherever they can be read whole, and
    /// never too small to read.
    @Test func neverCutsALineThatCouldBeSmaller() {
        let faults = Faults()
        let names = [
            "Take On Me", "AVA Tower", "Don’t Stop Believin’", "千本桜 feat. 初音ミク", "To. You", "P. T. Barnum", "Livin’ On A Prayer", "Mr. Brightside",
            "LA Woman", "Y. M. C. A.",
            "The Way You Look Tonight", "L’Amour Toujours", "“Heroes” (Live)", "Screen Recording", "7, 8, 9", "Tuesday 13. January",
        ]
        var total = 0
        for name in names {
            for width in stride(from: 30, through: 220, by: 3) {
                for (height, lines) in [(40.0, 2), (60, 3), (88, 4)] {
                    for design in TextStyle.Design.allCases {
                        var style = TextStyle.plain
                        style.box = .init(width: Double(width), height: height)
                        style.maxLines = lines
                        style.design = design
                        total += 1
                        let sample = Sample(text: name, box: CGSize(width: Double(width), height: height), style: style, slot: .name(14), isBox: true)
                        let fitted = sample.fitted
                        if fitted.points < TextFit.lowest - 0.01 || fitted.lines.contains(where: \.isCut) && !Self.mayBeCut(sample) {
                            faults.add("cut \(name)", "\(width)×\(height) \(lines) lines \(design): \(fitted.points) \(fitted.lines.map(\.text))")
                        }
                    }
                }
            }
        }
        faults.report(of: total, "names")
    }

    /// Texts written without spaces, and words with hyphens, go on more lines where that makes them larger; a line cut only where it is too wide.
    @Test func goesOnMoreLines() {
        func fitted(_ text: String, _ width: CGFloat, _ height: CGFloat, lines: Int) -> FittedText {
            var style = TextStyle.plain
            style.box = .init(width: width, height: height)
            style.maxLines = lines
            return TextFit.fit(text, in: CGSize(width: width, height: height), style: style, slot: .name(14), isBox: true)
        }
        for (text, width) in [("夜に駆けるよるにかける", 90.0), ("สวัสดีชาวโลก", 60), ("Rock-and-Roll", 60)] {
            let one = fitted(text, width, 44, lines: 1)
            let two = fitted(text, width, 44, lines: 2)
            #expect(two.lines.count == 2 && two.points > one.points * 1.3, "\(text): \(one.points) on one, \(two.points) on \(two.lines.map(\.text))")
        }
        // Written on two lines, set on one: whole.
        let whole = fitted("one\ntwo", 90, 20, lines: 1)
        #expect(!whole.isCut && whole.lines.map(\.text) == ["one two"])
        // A word longer than the text's own room is not broken.
        let long = TextFit.fit(
            "Donaudampfschifffahrtsgesellschaft", in: CGSize(width: 60, height: 40), style: .plain, slot: .name(14, lines: 2), isBox: false)
        #expect(long.isCut && long.lines.count == 1)
    }

    /// A unit is as small and dim on a line of its own.
    @Test func theUnitIsSmallOnItsOwnLine() {
        var style = TextStyle.plain
        style.box = .init(width: 40, height: 60)
        style.maxLines = 2
        let slot = TextSlot.value(30, unit: "\u{2009}GB")
        let part = PlacedPart(
            id: .value, slot: .text(.value, CGRect(x: 0, y: 0, width: 40, height: 60), slot), frame: CGRect(x: 0, y: 0, width: 40, height: 60),
            style: style)
        let fitted = WidgetText.fitted(part, text: "512\u{2009}GB")
        #expect(fitted.lines.map(\.text) == ["512", "GB"])
        #expect(fitted.lines[1].width < TextFit.width(of: "GB", font: TextFit.font(style, slot: slot, points: fitted.points)) * 0.7, "\(fitted)")
        // Drawn as wide as that, by the ink.
        let ink = Self.ink(WidgetText(part: part, text: "512\u{2009}GB"), part.frame.size)
        #expect(ink != nil)
    }

    @Test func fitsAnything() {
        var random = FuzzRandom(1)
        var faults = Faults()
        let total = 6000
        for _ in 0..<total {
            let sample = Self.sample(&random)
            let fitted = sample.fitted
            let numbers =
                [fitted.points, fitted.pitch, fitted.letters.minX, fitted.letters.minY, fitted.letters.width, fitted.letters.height]
                + fitted.lines.flatMap { [$0.x, $0.width, $0.baseline] }
            if !numbers.allSatisfy(\.isFinite) { faults.add("not finite", "\(sample): \(fitted)") }
            if fitted.lines.isEmpty { faults.add("no lines", "\(sample)") }
            // A single letter wider than its box, and a text of spaces, say nothing.
            let isLetter = fitted.lines.contains { $0.isCut && $0.text.count == 1 }
            let isBlank = sample.text.allSatisfy(\.isWhitespace)
            if sample.isBox, !isBlank, fitted.points > 1 {
                let room = CGRect(origin: .zero, size: sample.box).insetBy(dx: -0.3, dy: -0.3)
                if !room.contains(fitted.letters) { faults.add("letters past the box", "\(sample): \(fitted.points) \(fitted.letters)") }
            }
            let own = CGFloat(sample.style.size ?? Double(sample.slot.size)), isAutomatic = sample.style.size == nil
            // A figure is never cut, whatever its style says; in a box without a size, letters grow to fill it.
            let shrinks = sample.style.overflow != .truncate || sample.slot.hasEvenDigits, top = isAutomatic && sample.isBox ? sample.slot.most : own
            // No larger than set, or than still belongs to its widget; no smaller than can be read, in a box that tall.
            if fitted.points > top + 0.01 { faults.add("too large", "\(sample): \(fitted.points)") }
            let tallest = TextFit.tallest(sample.text, style: sample.style, slot: sample.slot, height: sample.box.height, isBox: sample.isBox)
            let least = min(sample.slot.hasEvenDigits ? TextFit.lowestFigure : TextFit.lowest, sample.slot.least, own, tallest)
            if fitted.points < least - 0.26 { faults.add("too small", "\(sample): \(fitted.points) under \(least)") }
            // As much smaller as it takes to be whole: cut only where it could not be read.
            if shrinks, fitted.isCut, !sample.slot.hasEvenDigits, !Self.mayBeCut(sample) {
                faults.add("cut, though it fits smaller", "\(sample): \(fitted.points) \(fitted.lines.map(\.text))")
            }
            // At one size, whatever it reads: as large as the lines set, or one, fill the box.
            let onLines = !isAutomatic || !sample.isBox || sample.slot.hasEvenDigits ? tallest
                : TextFit.tallest(sample.text, lines: sample.style.maxLines ?? 1, style: sample.style, slot: sample.slot, height: sample.box.height, isBox: true)
            if !shrinks, fitted.points < min(top, max(onLines, min(own, tallest))) - 0.01 { faults.add("cut, yet smaller", "\(sample): \(fitted.points)") }
            if !fitted.isCut, !isLetter, let cut = fitted.lines.first(where: \.isCut) {
                let own = TextFit.width(of: cut.text, font: TextFit.font(sample.style, slot: sample.slot, points: fitted.points))
                faults.add("cut in the middle", "\(sample): \(fitted.points) \(fitted.lines.map(\.text)) “\(cut.text)” is \(own)")
            }
            if let most = sample.style.maxLines, fitted.lines.count > most { faults.add("more lines than set", "\(sample): \(fitted.lines.count)") }
            // Never broken inside a word (in a script that has spaces).
            if !fitted.isCut, sample.text.allSatisfy({ $0.isLetter && $0.isASCII || $0 == " " }),
                fitted.lines.flatMap({ $0.text.split(separator: " ") }) != sample.text.split(separator: " ") {
                faults.add("broken in a word", "\(sample): \(fitted.lines.map(\.text))")
            }
            // The words are all there where nothing is cut.
            if !fitted.isCut {
                let all = sample.text.filter { !$0.isWhitespace && $0 != "\u{00AD}" }
                let shown = fitted.lines.map(\.text).joined().filter { !$0.isWhitespace && $0 != "\u{00AD}" }
                if all != shown { faults.add("words lost", "\(sample): \(fitted.lines.map(\.text))") }
            }
            // Across, by its alignment.
            let alignment = sample.style.alignment ?? sample.slot.alignment
            for line in fitted.lines where line.width <= sample.box.width {
                let off: CGFloat =
                    switch alignment {
                    case .leading, .justified: line.x
                    case .center: line.x + line.width / 2 - sample.box.width / 2
                    case .trailing: line.x + line.width - sample.box.width
                    }
                if abs(off) > 0.5 { faults.add("off its alignment", "\(sample): \(line)") }
            }
        }
        faults.report(of: total, "fit")
    }

    /// A box dragged larger, a point at a time: letters never smaller, and never a leap.
    @Test func growsAsItIsDragged() {
        var random = FuzzRandom(2)
        var faults = Faults()
        let total = 200
        for _ in 0..<total {
            var sample = Self.sample(&random)
            sample.text = sample.text.replacingOccurrences(of: "\t", with: " ")
            sample.style.overflow = .shrink
            sample.style.size = nil
            sample.isBox = true
            let axis = Int.random(in: 0..<3, using: &random)
            var last: FittedText?
            var lastBox = CGSize.zero
            for step in 0..<90 {
                let box = CGSize(
                    width: axis == 1 ? sample.box.width : 4 + 3 * CGFloat(step), height: axis == 0 ? sample.box.height : 4 + CGFloat(step))
                sample.box = box
                sample.style.box = .init(width: box.width, height: box.height)
                let fitted = sample.fitted
                if let last {
                    // (On fewer lines a little smaller: calmer. And a word whole at last, that was cut.)
                    let isCalmer = fitted.lines.count < last.lines.count && fitted.points > last.points / TextFit.gain - 0.3
                    if fitted.points < last.points - 0.26, !isCalmer, !last.isCut {
                        faults.add("smaller in a larger box", "\(sample): \(last.points) at \(lastBox), then \(fitted.points)")
                    }
                    // On the same lines, as much larger as the box at most (the system sets small letters wider apart).
                    let most = max(box.width / lastBox.width, box.height / lastBox.height)
                    if last.lines.map(\.text) == fitted.lines.map(\.text), !last.isCut, sample.text.count > 1,
                        fitted.points > last.points * most * 1.06 + 0.8
                    {
                        faults.add(
                            "a leap",
                            "\(sample): \(last.points) at \(lastBox), then \(fitted.points) (\(last.lines.map(\.text)) \(fitted.lines.map(\.text)))")
                    }
                }
                (last, lastBox) = (fitted, box)
            }
        }
        faults.report(of: total, "grow")
    }

    // MARK: As drawn

    static let zoom: CGFloat = 3, margin: CGFloat = 40

    /// The ink of `view`, `size` large with `margin` round it, from the view's corner in its points; nil: none.
    static func ink(_ view: some View, _ size: CGSize) -> CGRect? {
        let renderer = ImageRenderer(
            content: view.frame(width: size.width, height: size.height, alignment: .topLeading).padding(margin).foregroundStyle(.white).environment(
                \.colorScheme, .dark))
        renderer.scale = zoom
        guard let image = renderer.cgImage else { return nil }
        return bounds(image)
    }

    static func bounds(_ image: CGImage) -> CGRect? {
        let width = image.width
        let height = image.height
        var data = [UInt8](repeating: 0, count: width * height)
        let found: CGRect? = data.withUnsafeMutableBytes { buffer in
            guard
                let context = CGContext(
                    data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width,
                    space: CGColorSpaceCreateDeviceGray(),
                    bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue)
            else { return nil }
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            var minX = width
            var maxX = -1
            var minY = height
            var maxY = -1
            for y in 0..<height {
                for x in 0..<width where buffer[y * width + x] > 90 {
                    minX = min(minX, x)
                    maxX = max(maxX, x)
                    minY = min(minY, y)
                    maxY = max(maxY, y)
                }
            }
            guard maxX >= 0 else { return nil }
            return CGRect(
                x: CGFloat(minX) / zoom - margin, y: CGFloat(minY) / zoom - margin, width: CGFloat(maxX - minX + 1) / zoom,
                height: CGFloat(maxY - minY + 1) / zoom)
        }
        return found
    }

    static func part(_ sample: Sample) -> PlacedPart {
        let frame = CGRect(origin: .zero, size: sample.box)
        return PlacedPart(id: .readout, slot: .text(.readout, frame, sample.slot), frame: frame, style: sample.style)
    }

    /// Where the letters `TextFit` placed are inked: each line's glyphs, set by CoreText where it says.
    static func expected(_ fitted: FittedText, _ sample: Sample) -> CGRect? {
        let font = TextFit.font(sample.style, slot: sample.slot, points: fitted.points)
        var whole: CGRect?
        for line in fitted.lines where !line.isSpread {
            let drawn = CTLineCreateWithAttributedString(NSAttributedString(string: line.text, attributes: [.font: font]))
            let ink = CTLineGetBoundsWithOptions(drawn, .useGlyphPathBounds)
            guard !ink.isNull, ink.width > 0 else { continue }
            let rect = CGRect(x: line.x + ink.minX, y: line.baseline - ink.maxY, width: ink.width, height: ink.height)
            whole = whole?.union(rect) ?? rect
        }
        return whole
    }

    /// The letters drawn are where `TextFit` says, whole, and in their box.
    @Test func drawsWhatItFitted() {
        var random = FuzzRandom(3)
        var faults = Faults()
        var total = 0
        for _ in 0..<Int(ProcessInfo.processInfo.environment["NI_COUNT"] ?? "400")! {
            var sample = Self.sample(&random)
            sample.box = CGSize(width: min(sample.box.width, 260), height: min(sample.box.height, 120))
            if sample.isBox { sample.style.box = .init(width: sample.box.width, height: sample.box.height) }
            let fitted = sample.fitted
            guard !sample.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, fitted.points < 120, fitted.lines.count < 8 else { continue }
            total += 1
            let hasEmoji = sample.text.unicodeScalars.contains { $0.properties.isEmojiPresentation }
            guard let ink = Self.ink(WidgetText(part: Self.part(sample), text: sample.text), sample.box) else {
                // No room even for the "…".
                if fitted.isCut, fitted.points > sample.box.width || fitted.points > sample.box.height { continue }
                faults.add("nothing drawn", "\(sample): \(fitted)")
                continue
            }
            if fitted.isCut {
                // Cut: no wider than its room, give or take a slanted end.
                if ink.maxX > sample.box.width + 1.5 + fitted.points * 0.2 || ink.minX < -1.5 - fitted.points * 0.2 {
                    faults.add("cut, yet past its room", "\(sample): \(ink)")
                }
                continue
            }
            // A slanted face's own bounds are not CoreText's to say; what is past the picture's margin is not seen.
            let isSlanted = TextFit.font(sample.style, slot: sample.slot, points: 20).textTransform.m21 != 0
            if !isSlanted, !fitted.lines.contains(where: \.isSpread), !hasEmoji, fitted.letters.height < sample.box.height + 20,
                fitted.letters.width < sample.box.width + 20,
                let expected = Self.expected(fitted, sample)
            {
                let off = max(
                    abs(ink.minX - expected.minX), abs(ink.maxX - expected.maxX), abs(ink.minY - expected.minY), abs(ink.maxY - expected.maxY))
                if off > 0.75 {
                    faults.add(
                        ink.maxX < expected.maxX - 1 ? "narrower than fitted (cut?)" : "not where it was fitted",
                        "\(sample) \(fitted.points): drawn \(ink), fitted \(expected) \(fitted.lines.map(\.text))")
                }
            }
            if sample.isBox, sample.style.overflow == .shrink, fitted.letters.height <= sample.box.height + 0.3,
                fitted.letters.width <= sample.box.width + 0.3
            {
                // An O reaches a hair past the capitals, a slanted letter leans over its box's side, and the system draws small emoji a quarter larger.
                let hair = 0.8 + fitted.points * 0.02
                let lean = sample.style.isItalic ? fitted.points * 0.2 : hair
                let past = max(-ink.minX - lean, ink.maxX - sample.box.width - lean, -ink.minY - hair, ink.maxY - sample.box.height - hair)
                if past > 0, !hasEmoji { faults.add("ink past its box", "\(sample) \(fitted.points) pt: \(ink), past \(past)") }
            }
        }
        faults.report(of: total, "drawn")
    }

    /// Aligned by what is seen: the ink stands at the edge or the middle its alignment says.
    @Test func inkFollowsTheAlignment() {
        var random = FuzzRandom(4)
        var faults = Faults()
        for text in ["HEH", "NMN", "HHHH HHH"] {
            for alignment in TextStyle.Alignment.allCases {
                for vertical in TextStyle.VerticalAlignment.allCases {
                    for _ in 0..<6 {
                        let box = CGSize(width: random.value(100...240).rounded(), height: random.value(30...110).rounded())
                        var style = TextStyle.plain
                        style.box = .init(width: box.width, height: box.height)
                        style.size = random.value(8...18).rounded()
                        style.alignment = alignment
                        style.verticalAlignment = vertical
                        style.design = random.pick(TextStyle.Design.allCases)
                        let sample = Sample(text: text, box: box, style: style, slot: .name(12), isBox: true)
                        guard let ink = Self.ink(WidgetText(part: Self.part(sample), text: text), box) else { continue }
                        // A letter's own bearing.
                        let points = sample.fitted.points
                        let bearing = points * 0.12
                        let across: CGFloat =
                            switch alignment {
                            case .leading, .justified: ink.minX
                            case .center: ink.midX - box.width / 2
                            case .trailing: box.width - ink.maxX
                            }
                        let down: CGFloat =
                            switch vertical {
                            case .top: ink.minY
                            case .center: ink.midY - box.height / 2
                            // What may hang under a line has its room.
                            case .bottom: box.height - ink.maxY - points * TextFit.hang
                            }
                        if across < -0.5 || across > bearing + 0.5, alignment != .center || abs(across) > 0.5 {
                            faults.add("across \(alignment)", "\(sample): \(across)")
                        }
                        if abs(down) > 0.7 { faults.add("down \(vertical)", "\(sample) \(points): \(down)") }
                    }
                }
            }
        }
        faults.report(of: 216, "aligned")
    }
}
