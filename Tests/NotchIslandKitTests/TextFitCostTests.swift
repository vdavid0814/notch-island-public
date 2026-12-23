import AppKit
import Testing
@testable import NotchIslandKit

/// What keeps a text cheap changes nothing of how it is set.
@MainActor struct TextFitCostTests {
    static let styles: [TextStyle] = TextStyle.Design.allCases.flatMap { design in
        [(false, false), (true, false), (false, true), (true, true)].map { bold, italic in
            var style = TextStyle()
            style.design = design; style.isBold = bold; style.isItalic = italic
            return style
        }
    }

    /// Times are fitted as "00:00" (`TextFit.fit`): every figure is as wide, whatever its typeface.
    @Test func figuresAreAllAsWide() {
        let slot = TextSlot.value(20)
        for style in Self.styles {
            for points: CGFloat in [6, 11, 20.5, 48] {
                let font = TextFit.font(style, slot: slot, points: points)
                let widths = (0...9).map { TextFit.width(of: "\($0)\($0):\($0)\($0)", font: font) }
                #expect(widths.allSatisfy { abs($0 - widths[0]) < 0.01 }, "\(style.design) \(points): \(widths)")
            }
        }
    }

    /// A second later: the same size, the same place, the new time.
    @Test func aRunningClockKeepsItsPlace() {
        var slot = TextSlot.value(30, widest: "88:88")
        slot.alignment = .trailing
        for style in Self.styles {
            for isBox in [false, true] {
                let first = TextFit.fit("10:47", in: CGSize(width: 46, height: 30), style: style, slot: slot, isBox: isBox)
                let second = TextFit.fit("10:48", in: CGSize(width: 46, height: 30), style: style, slot: slot, isBox: isBox)
                #expect(first.lines.map(\.text) == ["10:47"])
                #expect(second.lines.map(\.text) == ["10:48"])
                #expect(first.points == second.points && first.letters == second.letters)
                #expect(first.lines[0].x == second.lines[0].x && first.lines[0].baseline == second.lines[0].baseline)
            }
        }
    }

    /// Fitted under the size its widest reading fits at, a text is as large as the smaller of the two fitted alone.
    @Test func theWidestSetsTheSize() {
        for (text, widest) in [("5 %", "100 %"), ("12:34", "8:88:88"), ("Hamburg", "9"), ("41°", "100°"), ("Cupertino", "Cupertino Hills")] {
            for isBox in [false, true] {
                for width in stride(from: CGFloat(12), to: 160, by: 9) {
                    let size = CGSize(width: width, height: 24)
                    func points(_ text: String, _ widest: String?) -> CGFloat {
                        TextFit.fit(text, in: size, style: .plain, slot: .value(22, widest: widest), isBox: isBox).points
                    }
                    #expect(points(text, widest) == min(points(text, nil), points(widest, nil)), "\(text) \(widest) \(width)")
                }
            }
        }
    }

    /// Times broken over lines are never shown as another time.
    @Test func timesOnTwoLinesAreTheirOwn() {
        var style = TextStyle()
        style.box = .init(width: 40, height: 60)
        style.maxLines = 2
        for text in ["10:41 11:42", "10:43 11:44", "10:41 11:42"] {
            let fitted = TextFit.fit(text, in: CGSize(width: 40, height: 60), style: style, slot: .value(20), isBox: true)
            #expect(fitted.lines.map(\.text).joined(separator: " ") == text)
        }
    }
}
