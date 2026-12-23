import AppKit
import Synchronization

/// The system's symbols as version 5 laid them out.
nonisolated enum LegacySymbol {
    private struct Key: Hashable {
        var symbol: String
        var points: CGFloat
        var weight: CGFloat
    }

    private static let known = Mutex<[Key: CGSize]>([:])

    /// The room a symbol takes at `points`.
    static func size(_ symbol: String, points: CGFloat, weight: NSFont.Weight = .regular) -> CGSize {
        let key = Key(symbol: symbol, points: points, weight: weight.rawValue)
        if let size = known.withLock({ $0[key] }) { return size }
        let image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)?.withSymbolConfiguration(.init(pointSize: points, weight: weight))
        let size = image?.size ?? DrawnSymbol(symbol: symbol)?.size(points: points) ?? CGSize(width: points, height: points)
        known.withLock { if $0.count > 200 { $0.removeAll() }; $0[key] = size }
        return size
    }

    /// Its longer side at one point of size, as `SymbolExtent` has it.
    static func reach(_ symbol: String) -> CGFloat {
        let size = size(symbol, points: 100, weight: .semibold)
        return max(size.width, size.height) / 100
    }

    /// How much larger the symbols on today's buttons are drawn: the system's, heavier than they were; with sharp
    /// edges by hand (`DrawnSymbol`), as they were.
    static func growth(_ symbol: String, edges: ButtonLook.IconEdges) -> CGFloat {
        if edges == .sharp, MediaGlyph(symbol: symbol) != nil || DrawnSymbol(symbol: symbol) != nil { return 1 }
        if let measured = drawnGrowth[symbol] { return measured }
        let old = size(symbol, points: 100), new = size(symbol, points: 100, weight: .semibold)
        return max(new.width, new.height) / max(old.width, old.height, 1)
    }

    /// The same for those version 5 drew by hand with round edges too, as measured.
    private static let drawnGrowth: [String: CGFloat] = ["wifi": 1.22, "speaker.wave.2.fill": 1.09, "arrow.counterclockwise": 1.04]

    static func isSeek(_ symbol: String) -> Bool { symbol.hasPrefix("gobackward.") || symbol.hasPrefix("goforward.") }
}

/// A button's shape and its symbol's size, however a version says them.
nonisolated struct DrawnButton: Equatable, Sendable {
    var frame: CGRect
    /// The symbol's size, in points.
    var icon: CGFloat
}

nonisolated extension LegacyButton {
    /// The button as version 5 drew it: laid out in `room`, stretched and moved from there. `look`: nil where
    /// none was set.
    ///
    /// A look's shape was a share of the symbol's size there: a circle 1.35 of it, a capsule 1.7 by 1.2; the
    /// symbol on it 0.6 of itself.
    func drawn(_ look: ButtonLook?, in room: CGRect, scale: ElementScale, offset: ElementOffset, widget: WidgetRoom) -> DrawnButton {
        var size = room.size, symbol = icon
        if let look, look.material.hasShape {
            let unit = look.shape == .capsule ? CGSize(width: points * 1.7, height: points * 1.2) : CGSize(width: points * 1.35, height: points * 1.35)
            size = CGSize(width: (unit.width * look.size).rounded(), height: (unit.height * look.size).rounded())
            symbol = points * (LegacySymbol.isSeek(self.symbol) ? 0.8 : 0.6) * look.iconScale
        } else if let look {
            let own = LegacySymbol.size(self.symbol, points: points)
            size = CGSize(width: own.width * look.iconScale, height: own.height * look.iconScale)
            symbol = points * look.iconScale
        } else if let circle {
            size = CGSize(width: circle, height: circle)
        }
        var frame = CGRect(x: room.midX - size.width / 2, y: room.midY - size.height / 2, width: size.width, height: size.height)
        if look != nil { frame = WidgetPlacement.inside(frame, room: widget) }
        frame = scale.stretched(frame, in: room).offsetBy(dx: offset.x, dy: offset.y)
        // Stretched, its symbol was too: as large as it was on the whole.
        let growth = look.map { LegacySymbol.growth(self.symbol, edges: $0.iconEdges) } ?? 1
        return DrawnButton(frame: frame, icon: symbol * (scale.x * scale.y).squareRoot() / growth)
    }
}

nonisolated extension ButtonSlot {
    /// `symbol`'s size on a button of this slot `unit` large, at its look's own scale (`WidgetButton.symbolPoints`).
    func icon(_ symbol: String, hasShape: Bool, unit: CGFloat) -> CGFloat {
        let own = hasShape ? LegacySymbol.isSeek(symbol) ? WidgetButton.shapedSeekShare : shapedShare ?? WidgetButton.shapedShare : symbolShare
        let widest = hasShape ? max(0.6, own * 1.1) : 1.04
        return unit * min(own, widest / max(LegacySymbol.reach(symbol), 0.1))
    }
}
