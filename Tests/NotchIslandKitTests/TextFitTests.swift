import AppKit
import CoreGraphics
import Testing
@testable import NotchIslandKit

/// How texts are set in their rooms (`TextFit`): filled in a box, never past it, never smaller in a larger one.
@MainActor struct TextFitTests {
    nonisolated static let texts = ["5:00", "Title", "Screen Recording", "Bohemian Rhapsody", "The quick brown fox jumps over the lazy dog", "100%", "gjpqy", "ÁÉŐ"]
    nonisolated static let boxes = [CGSize(width: 24, height: 10), CGSize(width: 60, height: 14), CGSize(width: 60, height: 40), CGSize(width: 120, height: 20),
                        CGSize(width: 180, height: 22), CGSize(width: 200, height: 90), CGSize(width: 34, height: 80), CGSize(width: 320, height: 60)]
    static let slot = TextSlot.name(14)

    static func style(lines: Int? = nil, _ size: CGSize = CGSize(width: 50, height: 20)) -> TextStyle {
        var style = TextStyle.plain
        style.box = TextStyle.BoxSize(width: size.width, height: size.height)
        style.maxLines = lines
        return style
    }

    /// In a box of its own, the letters reach its sides or its top and bottom, whichever comes first — but no larger
    /// than still belongs to the widget: a short text in a large box is a large title, not a poster.
    @Test(arguments: texts, boxes) func fillsItsBox(_ text: String, _ box: CGSize) {
        let fitted = TextFit.fit(text, in: box, style: Self.style(box), slot: Self.slot, isBox: true)
        #expect(!fitted.lines.isEmpty && fitted.points <= Self.slot.most)
        guard !fitted.isCut, fitted.points < Self.slot.most else { return }
        let across = fitted.letters.width / box.width
        // With what may hang under the last line.
        let down = (fitted.points * 0.92 + CGFloat(fitted.lines.count - 1) * fitted.pitch) / box.height
        #expect(max(across, down) > 0.86, "\(text) in \(box): \(fitted.points) pt covers \(across) × \(down)")
    }

    /// Shrunk, a long text is whole, on as many lines as it takes and as large as that allows — in the user's own box too,
    /// where it ended in "…" with room to spare.
    @Test(arguments: ["Sia", "The Neighbourhood", "Kendrick Lamar & SZA", "Dua Lipa, SZA & Kingston", "Florence + the Machine & Calvin Harris",
                      "Metro Boomin, The Weeknd, 21 Savage & Travis Scott featuring Future"])
    func aLongTextIsWhole(_ text: String) {
        for box in [CGSize(width: 166, height: 15), CGSize(width: 166, height: 27), CGSize(width: 120, height: 34), CGSize(width: 90, height: 60)] {
            for lines in [nil, 1, 2, 3] {
                let fitted = TextFit.fit(text, in: box, style: Self.style(lines: lines, box), slot: .caption(13), isBox: true)
                let whole = TextFit.most(text, in: box, style: Self.style(lines: lines, box), slot: .caption(13), isBox: true)
                if whole >= TextFit.lowestInLines + 0.25 { #expect(!fitted.isCut, "\(box) \(String(describing: lines)): \(fitted.points) of \(whole)") }
                #expect(fitted.points >= TextFit.lowest || !fitted.isCut)
                // Never a line more than it takes for letters clearly larger.
                if lines == nil, !fitted.isCut { #expect(fitted.points > min(whole, TextSlot.caption(13).most) / TextFit.gain - 0.5) }
            }
        }
    }

    /// Too long to be read whole, it is cut at a size that still reads.
    @Test(arguments: boxes.filter { $0.width >= 60 }) func aLongTextIsNeverTiny(_ box: CGSize) {
        let long = "Every Little Thing She Does Is Magic (Remastered 2003), and a good deal more of it than any widget holds"
        for lines in [nil, 1, 2, 3] {
            for size in [nil, 14.0, 24] {
                var style = Self.style(lines: lines, box)
                style.size = size
                let fitted = TextFit.fit(long, in: box, style: style, slot: Self.slot, isBox: true)
                let tallest = TextFit.tallest(long, style: style, slot: Self.slot, height: box.height, isBox: true)
                #expect(fitted.points >= min(tallest, TextFit.lowest) - 0.01, "\(box) \(String(describing: lines)) \(String(describing: size)): \(fitted.points)")
                if lines == nil, fitted.lines.count > 2 { #expect(fitted.points >= TextFit.lowestInLines - 0.01) }
            }
        }
    }

    /// On lines that were set, a short text is no larger than a long one: as large as so many lines fill the box.
    @Test func linesSetSizeTheLetters() {
        let box = CGSize(width: 166, height: 34), short = TextFit.fit("Sia", in: box, style: Self.style(lines: 2, box), slot: .caption(13), isBox: true)
        let long = TextFit.fit("Dua Lipa, SZA & Kingston", in: box, style: Self.style(lines: 2, box), slot: .caption(13), isBox: true)
        #expect(short.lines.count == 1 && long.lines.map(\.text) == ["Dua Lipa, SZA", "& Kingston"] && abs(short.points - long.points) < 0.5, "\(short.points) and \(long.points)")
    }

    /// On another line only where that is clearly larger; its words shared out over the lines it takes.
    @Test func linesAreFewAndEven() {
        let slot = TextSlot.name(14, lines: 2), room = CGSize(width: 128, height: LayoutKit.band(14, lines: 2))
        // A hair too long for one line at 14 points: on one, a little smaller.
        let calm = TextFit.fit("Screen Recorder On", in: room, style: .plain, slot: slot, isBox: false)
        #expect(calm.lines.count == 1 && calm.points > 12 && calm.points < 14, "\(calm)")
        let even = TextFit.fit("The Way You Look Tonight", in: CGSize(width: 150, height: 60), style: .plain, slot: slot, isBox: false)
        #expect(even.lines.map(\.text) == ["The Way You", "Look Tonight"], "\(even)")
        // At a size that was set, on two at once.
        var style = TextStyle()
        style.size = 14
        #expect(TextFit.fit("Screen Recorder On", in: room, style: style, slot: slot, isBox: false).points == 14)
    }

    /// Titles with and without a g, all as large in a box as tall: a list of them does not jump about.
    @Test func everyTitleIsAsLarge() {
        let box = CGSize(width: 300, height: 15)
        let sizes = Set(["Halo", "Magic", "Yesterday", "Sia", "gjpqy"].map { TextFit.fit($0, in: box, style: Self.style(box), slot: Self.slot, isBox: true).points })
        #expect(sizes.count == 1, "\(sizes)")
    }

    @Test(arguments: texts, boxes) func staysInItsBox(_ text: String, _ box: CGSize) {
        for lines in [nil, 1, 2, 3] {
            for size in [nil, 12.0, 40] {
                var style = Self.style(lines: lines, box)
                style.size = size
                let fitted = TextFit.fit(text, in: box, style: style, slot: Self.slot, isBox: true)
                let room = CGRect(origin: .zero, size: box).insetBy(dx: -1, dy: -1)
                #expect(room.contains(fitted.letters), "\(text) in \(box), lines \(String(describing: lines)): \(fitted.letters)")
                #expect(fitted.lines.count <= fitted.capacity)
                if let lines { #expect(fitted.lines.count <= lines) }
            }
        }
    }

    /// A box dragged larger never makes its letters smaller.
    @Test(arguments: texts) func growsWithItsBox(_ text: String) {
        for lines in [1, 2] {
            var last: CGFloat = 0
            for step in 0..<60 {
                let box = CGSize(width: 30 + 3 * CGFloat(step), height: 12 + CGFloat(step))
                let fitted = TextFit.fit(text, in: box, style: Self.style(lines: lines, box), slot: Self.slot, isBox: true)
                #expect(fitted.points >= last - 0.01, "\(text) at \(box): \(fitted.points) after \(last)")
                last = fitted.points
            }
        }
    }

    /// Without a box, the widget's own size where it fits, as much smaller as it takes where it does not, cut only where it could not be read.
    @Test func keepsTheWidgetsSize() {
        let room = CGSize(width: 200, height: LayoutKit.band(14))
        #expect(TextFit.fit("Title", in: room, style: .plain, slot: Self.slot, isBox: false).points == 14)
        let tight = TextFit.fit("Bohemian Rhapsody", in: CGSize(width: 110, height: 10), style: .plain, slot: Self.slot, isBox: false)
        #expect(tight.points < 14 && !tight.isCut)
        let small = TextFit.fit("Bohemian Rhapsody", in: CGSize(width: 74, height: 10), style: .plain, slot: Self.slot, isBox: false)
        #expect(small.points < Self.slot.least && small.points >= TextFit.lowest && !small.isCut, "\(small)")
        let cut = TextFit.fit("The quick brown fox jumps over the lazy dog", in: CGSize(width: 60, height: 10), style: .plain, slot: Self.slot, isBox: false)
        #expect(cut.isCut && cut.points >= Self.slot.least)
    }

    @Test func alignsAcrossAndDown() {
        let box = CGSize(width: 200, height: 100)
        for (alignment, edge) in [(TextStyle.Alignment.leading, 0.0), (.center, 0.5), (.trailing, 1.0)] {
            for (vertical, end) in [(TextStyle.VerticalAlignment.top, 0.0), (.center, 0.5), (.bottom, 1.0)] {
                var style = Self.style(box)
                style.size = 20
                style.alignment = alignment
                style.verticalAlignment = vertical
                let letters = TextFit.fit("5:00", in: box, style: style, slot: Self.slot, isBox: true).letters
                #expect(abs(letters.minX - (box.width - letters.width) * edge) < 1.5, "\(alignment): \(letters)")
                // (At the bottom, over the room for what may hang under a line.)
                let down = (box.height - letters.height) * end - (end == 1 ? 20 * TextFit.hang : 0)
                #expect(abs(letters.minY - down) < 1.5, "\(vertical): \(letters)")
            }
        }
    }

    /// A size set is the size, smaller only where the room is; `cut`, never smaller.
    @Test func keepsToItsSize() {
        let wide = CGSize(width: 300, height: 90), narrow = CGSize(width: 70, height: 20)
        var style = Self.style(wide)
        style.size = 18
        #expect(TextFit.fit("5:00", in: wide, style: style, slot: Self.slot, isBox: true).points == 18)
        style = Self.style(lines: 1, narrow)
        style.size = 14
        let smaller = TextFit.fit("Screen Recording", in: narrow, style: style, slot: Self.slot, isBox: true)
        #expect(smaller.points < Self.slot.least && !smaller.isCut, "\(smaller)")
        style.overflow = .truncate
        let cut = TextFit.fit("Screen Recording", in: narrow, style: style, slot: Self.slot, isBox: true)
        #expect(cut.points == 14 && cut.isCut)
    }

    /// A figure gets as small as it takes, and is never on two lines by itself: cut or broken, it is another one.
    @Test func aFigureIsNeverCut() {
        for width: CGFloat in [20, 26, 40] {
            let fitted = TextFit.fit("494 GB", in: CGSize(width: width, height: 60), style: Self.style(CGSize(width: width, height: 60)), slot: .value(28), isBox: true)
            #expect(!fitted.isCut && fitted.lines.count == 1, "\(width): \(fitted)")
        }
    }

    /// Sized for the widest it comes to read, a number keeps its size as it changes.
    @Test func keepsItsSizeAsANumberChanges() {
        var slot = TextSlot.value(28, widest: "88:88")
        slot.least = 6
        let room = CGSize(width: 40, height: 20)
        let part = PlacedPart(id: .readout, slot: .text(.readout, CGRect(origin: .zero, size: room), slot), frame: CGRect(origin: .zero, size: room))
        let sizes = Set(["1:11", "5:00", "12:47", "0:08"].map { WidgetText.fitted(part, text: $0).points })
        #expect(sizes.count == 1, "\(sizes)")
    }

    /// Lines share the box: two lines of a long name are set larger than one.
    @Test func setsOnMoreLinesWhereThatIsLarger() {
        let box = CGSize(width: 70, height: 40)
        let one = TextFit.fit("Screen Recording", in: box, style: Self.style(lines: 1, box), slot: Self.slot, isBox: true)
        let two = TextFit.fit("Screen Recording", in: box, style: Self.style(lines: 2, box), slot: Self.slot, isBox: true)
        #expect(two.lines.count == 2 && two.points > one.points)
        // Words are never broken for it.
        #expect(two.lines.map(\.text) == ["Screen", "Recording"])
    }

    /// Italic where the typeface has no italic of its own (SF Rounded): slanted, at the size asked for —
    /// in figures of one width too.
    @Test func roundedItalicIsSlanted() {
        var style = TextStyle()
        style.design = .rounded
        for isEven in [false, true] {
            var slot = Self.slot
            slot.hasEvenDigits = isEven
            style.isItalic = true
            let font = TextFit.font(style, slot: slot, points: 20)
            #expect(abs(font.pointSize - 20) < 0.5)
            #expect(font.textTransform.m21 > 0 || font.fontDescriptor.symbolicTraits.contains(.italic))
            style.isItalic = false
            let upright = TextFit.font(style, slot: slot, points: 20)
            #expect(upright.textTransform.m21 == 0)
            // As wide as the upright letters, give or take its slant.
            #expect(abs(TextFit.width(of: "2,450", font: font) - TextFit.width(of: "2,450", font: upright)) < 8)
        }
    }

    /// A unit after a figure is set smaller, so the figure is larger in the same room, and counts half in
    /// the middle, but moves a large one off it by no more than a hair.
    @Test func setsAUnitSmaller() throws {
        let box = CGSize(width: 60, height: 40)
        var slot = TextSlot.value(30, alignment: .center, unit: "%")
        let figure = TextFit.fit("52%", in: box, style: Self.style(box), slot: slot, isBox: true)
        slot.unit = nil
        let plain = TextFit.fit("52%", in: box, style: Self.style(box), slot: slot, isBox: true)
        #expect(figure.points > plain.points)
        let room = CGSize(width: 100, height: 40)
        slot.unit = "%"
        let fitted = TextFit.fit("52%", in: room, style: .plain, slot: slot, isBox: false)
        let line = try #require(fitted.lines.first), unit = TextFit.width(of: "%", font: TextFit.unitFont(.plain, slot: slot, points: fitted.points))
        #expect(abs(line.x + line.width / 2 - 50 - min(unit / 4, 1.5)) < 0.6, "\(line)")
    }

    /// A word too wide for its box at a paragraph's least size takes the whole text a little smaller, not to "…" beside
    /// empty lines; and a narrower box never has larger letters.
    @Test func aLongWordDoesNotCutTheText() {
        func fit(_ text: String, _ width: CGFloat, _ height: CGFloat) -> FittedText {
            let box = CGSize(width: width, height: height)
            return TextFit.fit(text, in: box, style: Self.style(box), slot: .caption(13), isBox: true)
        }
        #expect(!fit("The Neighbourhood, Sweater Weather and more", 62, 60).isCut)
        #expect(!fit("Tchaikovsky: Symphony No. 6 in B minor, Pathétique", 54, 60).isCut)
        for text in ["Bohemian Rhapsody", "The Neighbourhood", "The Neighbourhood, Sweater Weather and more"] {
            var last: CGFloat = 0
            for width in stride(from: CGFloat(24), through: 200, by: 1) {
                let now = fit(text, width, 27)
                #expect(now.isCut || now.points >= last / TextFit.gain - 0.3, "\(text), \(width) wide: \(now.points) after \(last)")
                last = now.isCut ? 0 : now.points
            }
        }
    }

    /// Lines end before a word, never before the sign that goes with it, and that costs no size.
    @Test(arguments: ["Shut Up and Drive / Umbrella", "Mr. Brightside (Live / Acoustic)", "Où es-tu maintenant ?", "Joyeux anniversaire mon amour !", "Symphony No. 5 : Allegro con brio"])
    func aSpacedSignCostsNothing(_ text: String) {
        for lines in [2, 3] {
            var wasWhole = false, last: CGFloat = 0
            for width in stride(from: CGFloat(30), through: 220, by: 1) {
                let box = CGSize(width: width, height: 15 * CGFloat(lines))
                let now = TextFit.fit(text, in: box, style: Self.style(lines: lines, box), slot: Self.slot, isBox: true)
                #expect(!now.isCut || !wasWhole, "\(text) on \(lines), \(width) wide: cut, whole one point narrower")
                if !now.isCut, wasWhole { #expect(now.points >= last - 0.3, "\(text) on \(lines), \(width) wide: \(now.points) after \(last)") }
                (wasWhole, last) = (!now.isCut, now.points)
            }
        }
    }

    /// A Japanese title is not taken apart where a line ends after it.
    @Test func wordsWithoutSpacesStayWhole() {
        var slot = TextSlot.name(11.5)
        slot.lines = 3
        let fitted = TextFit.fit("残酷な天使のテーゼ (Director's Edit Version)", in: CGSize(width: 111, height: 44), style: .plain, slot: slot, isBox: false)
        #expect(fitted.lines.first?.text.trimmingCharacters(in: .whitespaces) == "残酷な天使のテーゼ", "\(fitted.lines.map(\.text))")
    }
}
