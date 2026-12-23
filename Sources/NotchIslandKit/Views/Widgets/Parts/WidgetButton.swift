import SwiftUI

/// A button of a widget, as its look sets it (`ButtonLook`): its symbol on a shape of its own — Liquid
/// Glass, or an opaque colour — or the symbol alone. It is exactly its part's frame large, whatever it is
/// made of, and the whole shape takes the click.
///
/// What the button is for (`role`) colours it where its look leaves that to the widget: a widget's
/// main button is tinted in the widget's colour, a switch is filled with it while it is on, any other
/// is clear glass. A switch shows whether it is on in every look.
struct WidgetButton: View {
    let part: PlacedPart
    /// The system symbol it shows (`play.fill`…), or one of `DrawnSymbol`'s.
    let symbol: String
    /// Its name, for the pointer's help and VoiceOver, with an `action`.
    var title = ""
    var role = Role.plain
    /// The widget's colour; nil: the environment's tint (a symbol's: none, it is quiet).
    var tint: Color?
    /// Its symbol in these colours, top-leading to bottom-trailing (Siri's), where its look sets none.
    var gradient: [Color]?
    /// A symbol changed for another draws itself into it, as at a click. Not where a reading changes it (a
    /// thermometer going up and down): at rest nothing moves by itself.
    var drawsChanges = true
    /// Pressed; nil: it is drawn only (a readout's symbol, a button in a button).
    var action: (() -> Void)?

    enum Role: Equatable {
        /// Any button: clear.
        case plain
        /// The one a widget is there for (Start, Play).
        case main
        /// On or off.
        case toggle(isOn: Bool)
        /// No button at all, but the widget's symbol: quiet beside its text.
        case symbol
    }

    @Environment(\.widgetLayerPass) private var layerPass
    @Environment(\.widgetShape) private var widgetShape
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.isElementEditing) private var isEditing
    @Environment(AppModel.self) private var model

    var body: some View {
        if let action {
            Button(action: action) { button }
                .buttonStyle(WidgetButtonPress())
                .help(title)
                .accessibilityLabel(title)
        } else {
            button
        }
    }

    private var look: ButtonLook { part.look }

    private var button: some View {
        let size = part.frame.size
        let shape = shape(size)
        let isGlass = ButtonLook.isGlass(look)
        return icon
            .offset(x: look.iconOffset.x * size.width, y: look.iconOffset.y * size.height)
            .opacity((layerPass == .underlay ? 0 : 1) * (isEnabled ? 1 : 0.4))
            .frame(width: size.width, height: size.height)
            .background {
                // Zoomed in Customize: the glass under the picture, the symbol (and any other surface)
                // in it (`SharpZoom`).
                if look.material.hasShape, hasSurface, layerPass == .all || (layerPass == .underlay) == isGlass {
                    LookSurface(material: look.material, fill: look.fill, fillColor: look.fillColor, shape: shape, corners: unevenCorners, automatic: automaticFill)
                }
            }
            .contentShape(shape)
            .shows(.button(symbol: symbol, part: part.told, icon: Self.symbolFrame(symbol, in: part)), as: part.id, isEditing: isEditing)
    }

    /// The widget itself is the button: in the widget's corners, not half as round as it is tall where its cells
    /// are larger than those (a line of its plate showed at each corner).
    private func shape(_ size: CGSize) -> RoundedRectangle {
        guard part.button?.isWidget == true, let radius = widgetShape?.corners.uniformRadius else { return Self.shape(of: look, size: size) }
        return RoundedRectangle(cornerRadius: radius, style: .continuous)
    }

    /// Those corners where they are not all alike: in a corner of the board, which is rounder.
    private var unevenCorners: RectangleCornerRadii? {
        guard part.button?.isWidget == true, let corners = widgetShape?.corners, corners.uniformRadius == nil else { return nil }
        return corners
    }

    static func shape(of look: ButtonLook, size: CGSize) -> RoundedRectangle {
        RoundedRectangle(cornerRadius: look.material.hasShape ? look.corners.radius(height: min(size.width, size.height)) : min(size.width, size.height) / 2,
                         style: .continuous)
    }

    /// The widget itself is the button (one cell): its background is the shape, and only what tints it
    /// is drawn over it.
    private var hasSurface: Bool {
        !(part.button?.isWidget == true && look.fill == .automatic && automaticFill == nil)
    }

    private var color: Color { tint ?? .islandAccent }

    private var automaticFill: LookSurface.AutomaticFill? {
        switch role {
        case .main: LookSurface.AutomaticFill(color: color, strength: LookSurface.glassTint)
        case .toggle(isOn: true): LookSurface.AutomaticFill(color: color, strength: LookSurface.onTint)
        default: nil
        }
    }

    // MARK: The symbol

    /// A symbol on a shape, as a share of the button's size: small enough to sit inside it. Back and
    /// forward, a circle with its seconds inside, fill it more: smaller, the seconds cannot be read.
    static let shapedShare: CGFloat = 0.48
    static let shapedSeekShare: CGFloat = 0.6

    /// The symbol's size as drawn in `part`.
    static func symbolPoints(_ symbol: String, in part: PlacedPart) -> CGFloat {
        let own: CGFloat = if part.look.material.hasShape {
            DrawnSymbol(symbol: symbol)?.isSeek == true ? shapedSeekShare : part.button?.shapedShare ?? shapedShare
        } else {
            part.button?.symbolShare ?? 0.62
        }
        // Wide symbols (a speaker with its waves, a laptop) no wider than the others are tall.
        let widest: CGFloat = part.look.material.hasShape ? max(0.6, own * 1.1) : 1.04
        let share = min(own, widest / max(SymbolExtent.reach(symbol), 0.1))
        return part.unit * share * CGFloat(part.look.iconScale)
    }

    /// Where its symbol is, in its own frame's points.
    static func symbolFrame(_ symbol: String, in part: PlacedPart) -> CGRect {
        let size = part.frame.size, look = part.look
        return WidgetSymbol.ink(symbol, points: symbolPoints(symbol, in: part), edges: look.iconEdges, isOutlined: look.iconFill == .none)
            .offsetBy(dx: size.width * (0.5 + look.iconOffset.x), dy: size.height * (0.5 + look.iconOffset.y))
    }

    @ViewBuilder private var icon: some View {
        let points = Self.symbolPoints(symbol, in: part)
        if let gradient, look.iconFill == .automatic {
            // The gradient masked by the symbol: as the symbol's own colour it was drawn at the screen's
            // pixels, blocky where the editor zooms it.
            WidgetSymbol(symbol: symbol, points: points, edges: look.iconEdges, style: AnyShapeStyle(.primary))
                .hidden()
                .overlay {
                    LinearGradient(colors: gradient, startPoint: .topLeading, endPoint: .bottomTrailing)
                        .mask { WidgetSymbol(symbol: symbol, points: points, edges: look.iconEdges, style: AnyShapeStyle(.primary)) }
                }
        } else {
            WidgetSymbol(symbol: symbol, points: points, edges: look.iconEdges, style: style, isOutlined: look.iconFill == .none,
                         drawsChanges: drawsChanges)
        }
    }

    private var style: AnyShapeStyle {
        switch look.iconFill {
        case .none: AnyShapeStyle(LookSurface.outline)
        case .colour: AnyShapeStyle((look.iconColor ?? model.preferences.theme.rgb).color.opacity(isOff ? 0.55 : 1))
        case .artwork: AnyShapeStyle((model.media.artworkColor.map { Color($0) } ?? .islandAccent).opacity(isOff ? 0.55 : 1))
        case .automatic: automaticStyle
        }
    }

    private var isOff: Bool { role == .toggle(isOn: false) }

    /// Told apart in every look: on, in its colour where nothing behind it is; off, dimmer where its
    /// shape cannot say it.
    private var automaticStyle: AnyShapeStyle {
        let isColoured = look.fill == .colour || look.fill == .artwork
        switch role {
        case .plain, .main: return AnyShapeStyle(.primary)
        case .symbol: return look.material.hasShape ? AnyShapeStyle(.primary) : tint.map { AnyShapeStyle($0) } ?? AnyShapeStyle(.secondary)
        case .toggle(isOn: true):
            guard look.material.hasShape, look.fill == .automatic || isColoured else { return AnyShapeStyle(color) }
            // On its own colour: white, or black where that is light (the White theme).
            return AnyShapeStyle(look.fill == .automatic && IslandTheme.RGB(color).isLight ? Color.black : .white)
        case .toggle(isOn: false):
            return look.material.hasShape && !isColoured ? AnyShapeStyle(.primary) : AnyShapeStyle(.secondary)
        }
    }
}

/// How large the system draws a symbol, for its size: a symbol is sized by what it takes, not by its
/// font's points alone.
@MainActor enum SymbolExtent {
    private static var known: [String: CGFloat] = [:]

    /// Its longer side at one point of size.
    static func reach(_ symbol: String) -> CGFloat {
        if let reach = known[symbol] { return reach }
        let reference: CGFloat = 100
        let image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)?
            .withSymbolConfiguration(.init(pointSize: reference, weight: .semibold))
        let reach = (image?.size).map { max($0.width, $0.height) / reference } ?? 1
        known[symbol] = reach
        return reach
    }
}

/// Pressed: a little smaller and dimmer, at once. (The glass answers the pointer by itself.)
struct WidgetButtonPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.75 : 1)
            .scaleEffect(configuration.isPressed ? 0.95 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

/// A button's symbol, `points` large: the system's, or one drawn by hand where the system has none (the
/// logos of Bluetooth and AirDrop) or its edges are to be sharp (`DrawnSymbol`, `MediaGlyph`).
struct WidgetSymbol: View {
    let symbol: String
    let points: CGFloat
    var edges: ButtonLook.IconEdges = .rounded
    let style: AnyShapeStyle
    var isOutlined = false
    var drawsChanges = true

    var body: some View {
        if edges == .sharp || DrawnSymbol.isOwn(symbol), let drawn = DrawnSymbol(symbol: symbol) {
            drawn.view(points: points, edges: edges, style: style, outlined: isOutlined)
        } else if edges == .sharp, let glyph = MediaGlyph(symbol: symbol) {
            let size = glyph.size(points: points)
            Group {
                if isOutlined { glyph.stroke(style, lineWidth: max(1, points / 14)) } else { glyph.fill(style) }
            }
            .frame(width: size.width, height: size.height)
        } else {
            Image(systemName: isOutlined ? Self.outlined(symbol) : symbol)
                .font(.system(size: points, weight: .semibold))
                .foregroundStyle(style)
                .contentTransition(drawsChanges ? .symbolEffect(.replace) : .identity)
        }
    }

    /// Where its ink is, `points` large, from its middle: one drawn by hand fills its frame; the system's
    /// sit off their frame's middle (play's to the right).
    static func ink(_ symbol: String, points: CGFloat, edges: ButtonLook.IconEdges, isOutlined: Bool) -> CGRect {
        func centred(_ size: CGSize) -> CGRect { CGRect(x: -size.width / 2, y: -size.height / 2, width: size.width, height: size.height) }
        if edges == .sharp || DrawnSymbol.isOwn(symbol), let drawn = DrawnSymbol(symbol: symbol) { return centred(drawn.size(points: points)) }
        if edges == .sharp, let glyph = MediaGlyph(symbol: symbol) { return centred(glyph.size(points: points)) }
        let ink = SymbolInk.bounds(of: isOutlined ? outlined(symbol) : symbol)
        return CGRect(x: ink.minX * points, y: ink.minY * points, width: ink.width * points, height: ink.height * points)
    }

    /// Whether its edges can be rounded or sharp: drawn by hand too.
    static func hasEdges(_ symbol: String) -> Bool { MediaGlyph(symbol: symbol) != nil || DrawnSymbol(symbol: symbol) != nil }

    /// The symbol's outline variant: `play.fill` → `play`.
    static func outlined(_ symbol: String) -> String {
        symbol.hasSuffix(".fill") ? String(symbol.dropLast(".fill".count)) : symbol
    }
}
