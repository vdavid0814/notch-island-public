import SwiftUI

/// What is behind a part as its look sets it — a button's shape (`ButtonLook`), a ruler's or a grid
/// of days' background: Liquid Glass tinted by its fill, or the fill opaque (Solid), or with no fill
/// a faint edge alone.
struct LookSurface: View {
    let material: ButtonLook.Material
    let fill: ButtonLook.Fill
    let fillColor: IslandTheme.RGB?
    let shape: RoundedRectangle
    /// In place of `shape`, a widget's own corners where they are not all alike: a button that is its whole
    /// widget, in a corner of the board.
    var corners: RectangleCornerRadii?
    /// What `Fill.automatic` is coloured now; nil: clear.
    var automatic: AutomaticFill?

    /// A button's own colour as it stands (`WidgetButton.Role`).
    struct AutomaticFill: Equatable {
        var color: Color
        /// How strongly it tints glass.
        var strength: Double
    }

    @Environment(\.isWidgetPreview) private var isPreview
    @Environment(\.widgetRenderMode) private var renderMode
    @Environment(\.drawsWidgetSurface) private var drawsSurface
    @Environment(AppModel.self) private var model

    /// How strongly a colour tints glass: enough to show the colour, little enough to stay clear.
    static let glassTint = 0.22
    /// The glass of a switch that is on: its colour plain to see.
    static let onTint = 0.72
    /// The faint grey of an outline (a symbol with no fill, a button with none).
    static let outline = Color.white.opacity(0.42)

    var body: some View {
        if let corners { surface(UnevenRoundedRectangle(cornerRadii: corners, style: .continuous)) } else { surface(shape) }
    }

    @ViewBuilder private func surface(_ shape: some InsettableShape) -> some View {
        if fill == .none {
            shape.strokeBorder(Self.outline.opacity(0.7), lineWidth: 1)
        } else if material == .glass {
            glass(shape)
        } else {
            shape.fill(solid)
        }
    }

    /// The system's Liquid Glass in its clear variant, tinted by the fill — on the island and in
    /// Customize's editor alike. A drawing of it only in the gallery's pictures, where glass keeps
    /// backdrop buffers for nothing, and in a picture of the parts alone (glass draws nothing there).
    @ViewBuilder private func glass(_ shape: some InsettableShape) -> some View {
        if (isPreview && renderMode != .canvas) || !drawsSurface {
            shape.fill(.white.opacity(0.10))
                .overlay { if let tint { shape.fill(tint) } }
                .overlay {
                    shape.strokeBorder(LinearGradient(colors: [.white.opacity(0.42), .white.opacity(0.08), .white.opacity(0.18)],
                                                      startPoint: .top, endPoint: .bottom), lineWidth: 0.75)
                }
        } else {
            Color.clear.glassEffect(Glass.clear.tint(tint).interactive(), in: shape)
        }
    }

    private var tint: Color? {
        switch fill {
        case .automatic: automatic.map { $0.color.opacity($0.strength) }
        case .plate, .none: nil
        case .colour: chosen.opacity(Self.glassTint)
        case .artwork: artwork.opacity(Self.glassTint)
        }
    }

    private var solid: Color {
        switch fill {
        case .automatic: automatic?.color ?? Color(white: 0.26)
        case .plate: Color(white: 0.26)
        case .colour: chosen
        case .artwork: artwork
        case .none: .clear
        }
    }

    private var chosen: Color { (fillColor ?? model.preferences.theme.rgb).color }
    private var artwork: Color { model.media.artworkColor.map { Color($0) } ?? .islandAccent }
}
