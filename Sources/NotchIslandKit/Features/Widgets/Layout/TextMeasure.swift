import AppKit
import Synchronization

/// How wide a fixed text of a kind is (a control's name, a header's title), for a layout to choose its
/// arrangement by. Never of what a text reads now: a layout does not change with a value.
nonisolated enum TextMeasure {
    private static let known = Mutex<[String: CGFloat]>([:])
    /// How many are remembered, some tens of kilobytes. Every kind at its own size, as the gallery has them, asks for 208
    /// and every kind at every size for 749 (counted): with 200 kept, each pass forgot them and measured them anew.
    private static let most = 1000

    /// `text`'s width at `size`: measured at that size, as San Francisco is spaced wider the smaller it is.
    /// `isFigure`: as a value is set (`TextSlot.value`), in rounded figures all as wide.
    static func width(_ text: String, size: CGFloat, weight: NSFont.Weight, isFigure: Bool = false) -> CGFloat {
        let key = "\(size)|\(weight.rawValue)|\(isFigure)|\(text)"
        if let width = known.withLock({ $0[key] }) { return width }
        var font = NSFont.systemFont(ofSize: size, weight: weight)
        if isFigure {
            let figures = NSFont.monospacedDigitSystemFont(ofSize: size, weight: weight)
            font = figures.fontDescriptor.withDesign(.rounded).flatMap { NSFont(descriptor: $0, size: size) } ?? figures
        }
        let width = (text as NSString).size(withAttributes: [.font: font]).width
        known.withLock { if $0.count > most { $0.removeAll() }; $0[key] = width }
        return width
    }
}
