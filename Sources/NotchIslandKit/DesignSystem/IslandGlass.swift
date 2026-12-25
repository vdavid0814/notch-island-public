import SwiftUI

/// The user's choice of island surface (Settings ▸ General ▸ Surface).
///
/// The glass itself is not a choice: perfectly clear Liquid Glass (`material`) that follows the
/// system (with the panel's active-appearance override) is always the one used. The choice is how
/// much black the island wears over it.
nonisolated enum IslandGlassStyle: String, Sendable, CaseIterable, Identifiable, Codable {
    /// Clear Liquid Glass, nothing over it (the default). Raw value kept from the old "Smoked"
    /// choice, when this glass was smoked.
    case liquidGlass = "smoked"
    /// Solid black, like the hardware island: no glass under it at all.
    case black
    /// Black where the island hugs the notch, fading into the glass below it. A pill that only
    /// reaches the notch's height is therefore entirely black; a panel shows glass towards its bottom.
    case fade

    var id: String { rawValue }

    var title: String {
        switch self {
        case .liquidGlass: "Clear"
        case .black: "Black"
        case .fade: "Fade"
        }
    }

    /// Stored values from before the choice was narrowed map to the glass.
    init(storedValue: String?) {
        self = storedValue.flatMap(IslandGlassStyle.init(rawValue:)) ?? .liquidGlass
    }

    /// Whether the island's surface is glass at all.
    var hasGlassSurface: Bool { self != .black }

    /// How far beyond the island's outline its glass is drawn before being clipped to the outline.
    /// That puts the bright rim light the glass draws on its edge (over everything, so nothing can
    /// be laid over it) outside the island, where the clip removes it — without shrinking the
    /// island, which must stay exactly the notch's size. The rim reads as a white outline around a
    /// dark island.
    ///
    /// None now: clear glass shows its own edge light, like the iPhone's Siri (in Fade where the
    /// black has cleared; the black keeps it out of sight around the notch). The smoked glass
    /// Liquid Glass had until October 11 hid its rim this way (1.5 pt).
    var rimInset: CGFloat { 0 }

    /// The island's glass.
    ///
    /// - Liquid Glass: follows System Settings ▸ Appearance ▸ Liquid Glass as the system's own
    ///   glass does (`plainGlass`): perfectly clear at the slider's clear end, frosted further on.
    /// - Fade: under its black, clear glass with a trace of colour (`fadeTint`), as it has always
    ///   been — not to be changed with Liquid Glass's (asked for, October 11).
    func material(isDark: Bool, tint: Double) -> Glass {
        self == .fade ? .clear.tint(Self.fadeTint) : Self.plainGlass(isDark: isDark, tint: tint).material
    }

    /// A trace of colour in the fade style's otherwise clear glass: the dark warm brown in the
    /// folds of the macOS 27 light wallpaper (its darkest browns averaged), at 25 %.
    static let fadeTint = Color(red: 106 / 255, green: 89 / 255, blue: 75 / 255).opacity(0.25)

    /// Whether the glass is Liquid Glass's plain one, which follows the system's slider.
    var isPlainGlass: Bool { self == .liquidGlass }

    /// The white veil even the clearest Liquid Glass lays over what is behind it: every pixel
    /// comes out as 81 % of itself plus 19 % of white (measured over the test pattern and the
    /// dark wallpaper, the same in a light and a dark window). A whole island of it read as tinted
    /// white (asked to be perfectly clear); the island takes it back out over its clear glass.
    static let glassVeil = 0.187

    /// Liquid Glass's glass where the system's slider stands, the same in Light and Dark Mode, as
    /// Control Center is (asked for, Dec 1; until then Light Mode had white frosted glass with black
    /// content, October 13). Over most of the slider the island itself only what is behind it
    /// blurred (`bodyBlur(amount:)`) and a little darker, no glass; its widgets on Control Center's
    /// own glass (`WidgetSurface`, `widgetsOnCenterGlass`); darker along the slider. From
    /// `frostedFrom` on, the system's frosted glass. `under`: the colour between the glass and the
    /// content. (`isDark` no longer changes it.)
    static func plainGlass(isDark: Bool, tint: Double) -> (material: Glass, unveiled: Bool, under: Color) {
        if tint < frostedFrom {
            let ramp = tint / frostedFrom
            return (.identity, false, .black.opacity(bodyDim + (darkTint - bodyDim) * ramp))
        }
        return (.regular.tint(.black.opacity(darkTint)), false, .clear)
    }

    /// Where on the slider the clear glass gives way to the system's frosted glass: only at its very
    /// end, so the frost grows evenly along all of it (0.85 left a jump the user saw, October 13).
    static let frostedFrom = 1.0
    /// The black in Dark Mode's glass at the slider's tinted end.
    static let darkTint = 0.4

    /// Dark Mode's glass, asked for Dec 1 ("like Control Center"): Control Center's own, SwiftUI's
    /// glass in its `controlCenter` role, which the public API does not name (it has `regular`,
    /// `clear` and `identity`; the roles read from `SwiftUI._Glass.Variant.Role` on macOS 27).
    /// Compared over lettered backgrounds beside Control Center itself, it is the one that matches:
    /// what is behind shows through softly, in its own colours, lensed at the edge; the regular glass
    /// blurred letters into bands of colour, the clear glass left them sharp. Set
    /// on a copy of the regular glass and checked by its description: if a later macOS lays the value
    /// out differently, the regular glass instead.
    static let controlCenterGlass: Glass = {
        var glass = Glass.regular
        // The role's index (9) in the value's first byte, above three bits of its own.
        withUnsafeMutableBytes(of: &glass) { $0[0] = 9 << 3 }
        return String(describing: glass).contains("controlCenter") ? glass : .regular
    }()

    /// The black over the blurred island: Control Center's panel is what is behind it blurred and
    /// a little darker (over a 249 page 230, the user's picture, Dec 1).
    static let bodyDim = 0.08

    /// A colour picked for the blurred island (Settings' Background blur, asked for Dec 2): over the
    /// blur at this strength, in place of `bodyDim`'s black (a colour at 8 % hardly showed).
    static let blurColorOpacity = 0.3
    /// A dark colour lies stronger, up to this for black (asked for Dec 4: black picked hardly
    /// darkened the glass at 30 %): a light colour already shows at `blurColorOpacity`, a dark one
    /// over a bright desktop did not.
    static let blurBlackOpacity = 0.6

    /// The strength of `color` over the blur: `blurColorOpacity` for a light colour, rising with
    /// its darkness (the square of it, so mid tones gain little) to `blurBlackOpacity` for black.
    static func blurColorStrength(_ color: Color) -> Double {
        let srgb = NSColor(color).usingColorSpace(.sRGB)
        let luma = srgb.map { 0.2126 * $0.redComponent + 0.7152 * $0.greenComponent + 0.0722 * $0.blueComponent } ?? 0.5
        let darkness = 1 - min(max(Double(luma), 0), 1)
        return blurColorOpacity + (blurBlackOpacity - blurColorOpacity) * darkness * darkness
    }

    /// What lies over the blurred island: the tuned black, or the colour picked.
    static func blurUnder(_ color: Color?, tint: Double) -> Color? {
        guard let color, tint < frostedFrom else { return nil }
        return color.opacity(blurColorStrength(color))
    }

    /// The black on each widget's glass tile: without it the tiles came out lighter than Control
    /// Center's (over a white page 207 against about 190, Dec 1); 7 % left them darker over a page
    /// of text (186 against 196).
    static let tileDim = 0.05

    /// A plate widget's tile at its strength (Settings' background slider, asked for Dec 1: the plate,
    /// its colour and strength set without losing the glass): the glass's own tint, so its blur, lens
    /// and edge stay. At the plate's default strength (0.4) the glass as tuned (`tileDim`); down to
    /// `plateSmoke` black at 0, up to `plateFrost` white at 1. `dim`: the black on the tile.
    static func plateGlass(strength: Double) -> (glass: Glass, dim: Double) {
        let standard = WidgetBackground.plate.defaultOpacity
        let strength = min(max(strength, 0), 1)
        if strength <= standard {
            let toward = standard > 0 ? (standard - strength) / standard : 0
            return (controlCenterGlass, tileDim + (plateSmoke - tileDim) * toward)
        }
        let toward = (strength - standard) / (1 - standard)
        return (controlCenterGlass.tint(.white.opacity(plateFrost * toward)), tileDim * (1 - toward))
    }

    /// The plate's glass at no strength: smoked, a quarter black.
    static let plateSmoke = 0.25
    /// The plate's glass at full strength: frosted, the white in the glass.
    static let plateFrost = 0.35

    /// A tinted widget's tile: its colour in the glass, as strong as its strength asks (`tintReach` at
    /// full), the glass's blur, lens and edge kept.
    static func tintedGlass(_ color: Color, strength: Double) -> Glass {
        controlCenterGlass.tint(color.opacity(tintReach * min(max(strength, 0), 1)))
    }

    /// How much colour the glass takes at a tinted widget's full strength.
    static let tintReach = 0.9

    /// A Colour background's automatic colour and strength on Control Center's glass (asked for,
    /// Dec 1): black at 20 %, not the theme's or the artwork's colour at 50 %. A colour the user set
    /// stays theirs; a strength too, until Clear is picked again (`AppModel.pickClear`).
    static let centerAutomaticColour = Color.black
    static let centerAutomaticOpacity = 0.2

    /// A tinted widget's strength on Control Center's glass: its own, or `centerAutomaticOpacity`.
    static func centerTintedStrength(_ widget: IslandWidget) -> Double {
        widget.backgroundOpacity ?? centerAutomaticOpacity
    }

    /// The island's body in Dark Mode: what is behind it blurred, as Control Center's panel blurs it
    /// behind its tiles (asked for, Dec 1: "the notch itself the blur, the widgets on it Liquid
    /// Glass"). Points of Gaussian radius for Settings' Background blur (`Preferences.islandBlur`,
    /// 0…1): squared, so the weak end, where the look was tuned, is the finer one; its default 0.25
    /// is the 3.75 pt tuned beside Control Center, 1 is so blurred it is almost a solid colour.
    static func bodyBlur(amount: Double) -> CGFloat {
        let amount = min(max(amount, 0), 1)
        return bodyBlurReach * CGFloat(amount * amount)
    }

    /// The blur at the slider's strong end.
    static let bodyBlurReach: CGFloat = 60

    /// The blur under the island for the Mac's appearance, the system's slider and Settings' amount;
    /// none at the system slider's frosted end, which is glass again.
    static func backdropBlur(isDark: Bool, tint: Double, amount: Double) -> CGFloat {
        tint < frostedFrom ? bodyBlur(amount: amount) : 0
    }

    /// Whether the island's widgets lie on Control Center's glass (`controlCenterGlass`) rather
    /// than their plates: Liquid Glass, in Light and Dark Mode, short of the slider's frosted end.
    func widgetsOnCenterGlass(isDark: Bool, tint: Double) -> Bool {
        self == .liquidGlass && tint < Self.frostedFrom
    }

    /// The style the volume, brightness and AirPods cards are drawn in: Clear's are Fade's (asked for,
    /// Dec 1), black at the notch fading into glass; the other styles their own.
    var onLevelCards: IslandGlassStyle { self == .liquidGlass ? .fade : self }

    /// The style `presentation` is drawn in where the user's is `style`: Settings on solid black, a level card in
    /// its own (`onLevelCards`).
    static func drawn(for presentation: IslandPresentation, in style: IslandGlassStyle) -> IslandGlassStyle {
        presentation.isSettings ? .black : isLevelCard(presentation) ? style.onLevelCards : style
    }

    /// Whether `presentation` is one of those cards: a volume or brightness banner (either style, or
    /// over macOS's own card) or headphones that connected.
    static func isLevelCard(_ presentation: IslandPresentation) -> Bool {
        switch presentation {
        case .banner(.level), .banner(.levelPill), .banner(.levelCovering), .banner(.airPods): true
        default: false
        }
    }

    /// Whether a pill at the notch's height is solid black, its glass off: Fade (its shade is black
    /// there) and Liquid Glass, in Dark and Light Mode (asked for, October 13).
    func blacksNotchPill(isDark: Bool) -> Bool { self == .fade || self == .liquidGlass }

    /// Whether the island's glass and content are drawn in the light appearance: never since Dec 1,
    /// Liquid Glass is Control Center's look in Light Mode too, its content white. (Until then
    /// Liquid Glass in Light Mode was, with black content, a thin black edge and edged grey bars.)
    func appearsLight(isDark: Bool) -> Bool { false }

    /// Whether the island's outline gets its thin black edge (`edgeOpacity`), so the white island
    /// is seen against a light desktop: Liquid Glass in Light Mode, clear or frosted (asked for,
    /// October 13).
    func hasEdge(isDark: Bool, tint: Double) -> Bool { appearsLight(isDark: isDark) }

    /// The white under the page picker's bar there, and the frost of its own glass (asked for).
    static let barLift = 0.3
    static let barFrost = 0.05

    /// The edge's black, and its width inside the outline (half the stroke; the clip takes the rest).
    static let edgeOpacity = 0.35
    static let edgeWidth: CGFloat = 0.5

    /// Whether the widgets' grey bars get their faint black edge (`grayEdge`): Liquid Glass in
    /// Light Mode, where the greys fade into the light glass (asked for, October 13). Drawn on the
    /// bars' own shapes: an edge round a whole widget made page switches stutter and darkened its
    /// grey texts.
    func outlinesText(isDark: Bool) -> Bool { appearsLight(isDark: isDark) }

    /// The grey bars' edge, and its width.
    static let grayEdgeOpacity = 0.6
    static let grayEdgeWidth: CGFloat = 0.5

    /// The edge's colour where `outlinesIslandText` is on; clear where it is off.
    static func grayEdge(_ isOn: Bool) -> Color { .black.opacity(isOn ? grayEdgeOpacity : 0) }

    /// The shoulders beside the glass body, which no glass is drawn in: nothing beside plain
    /// glass, black beside the Fade's black band.
    var shoulderFill: Color {
        switch self {
        case .liquidGlass, .black: .clear
        case .fade: .black.opacity(Self.smokeOpacity)
        }
    }

    /// The black of the Fade's shoulders.
    static let smokeOpacity = 0.62
    /// How far the fade style's black reaches past the island's outline (clipped by it). The glass's
    /// edge light sits right on the outline (`rimInset` 0); a black ending on the same edge left its
    /// anti-aliased edge pixels half-covered, and the light showed through as a line around the
    /// compact pill.
    static let shadeBleed: CGFloat = 2
}

extension EnvironmentValues {
    /// Set once at the island's root from `Preferences.glassStyle`.
    @Entry var islandGlassStyle: IslandGlassStyle = .liquidGlass
    /// The island's widgets on Control Center's glass (`IslandGlassStyle.widgetsOnCenterGlass`).
    /// Set by the island and Settings ▸ Widgets' stage; pictures keep the plates.
    @Entry var widgetsOnCenterGlass = false
    /// Settings' Background blur (`Preferences.islandBlur`), set at the island's root.
    @Entry var islandBlurAmount: Double = Preferences.defaultIslandBlur
    /// Settings' colour over the blur (`Preferences.islandBlurColor`); nil, the tuned black.
    @Entry var islandBlurColor: Color? = nil
}

extension View {
    /// Puts the view on the island's glass, in the style the user chose (`IslandGlassStyle.material(isDark:tint:)`):
    /// perfectly clear glass, which refracts what is behind it instead of frosting it. Like the CAD
    /// app's floating UI, the island's window is pinned to the dark appearance (`IslandPanel`):
    /// Liquid Glass samples the window's appearance, and the island's content is light. `isEnabled: false` keeps the view where it is but draws
    /// (and samples) no glass. `style`: the one to draw, where it is not the content's own
    /// (`\.islandGlassStyle`).
    func islandGlass(in shape: some Shape, style: IslandGlassStyle? = nil, isEnabled: Bool = true) -> some View {
        modifier(IslandGlassModifier(shape: shape, given: style, isEnabled: isEnabled))
    }
}

private struct IslandGlassModifier<S: Shape>: ViewModifier {
    let shape: S
    let given: IslandGlassStyle?
    var isEnabled = true

    @Environment(\.islandGlassStyle) private var ownStyle
    private var style: IslandGlassStyle { given ?? ownStyle }
    @Environment(\.islandBlurAmount) private var blurAmount
    @Environment(\.islandBlurColor) private var blurColor

    func body(content: Content) -> some View {
        // One structure for every style: switching the style must never change the content's
        // identity. A branch here rebuilt everything on the island — with Settings open, SwiftUI's
        // key-view loop over the rebuilt form never terminated and the app hung at 100% CPU.
        // Solid black draws no glass (`.identity`, nothing sampled) and a black fill instead.
        let isSolid = !style.hasGlassSurface
        let isDark = SystemAppearance.shared.glassIsDark
        let tint = SystemAppearance.shared.glassTint
        let veil = IslandGlassStyle.glassVeil
        let plain = IslandGlassStyle.plainGlass(isDark: isDark, tint: tint)
        let unveils = style.isPlainGlass && plain.unveiled
        content
            // Under the content, over the glass: black for the solid style, Liquid Glass's own
            // (`IslandGlassStyle.plainGlass`), nothing for Fade.
            .background(isSolid ? Color.black : style.isPlainGlass ? IslandGlassStyle.blurUnder(blurColor, tint: tint) ?? plain.under : .clear,
                        in: shape)
            // Liquid Glass's clear glass: its own white veil taken back out (`IslandGlassStyle.glassVeil`):
            // first the white it added is subtracted, then what is left is brought back to full
            // strength. Black and white come out as they went in (measured over the test pattern:
            // 130 for 128); the tones between come out a little darker than they went in, never
            // lighter and without a cast (the dark wallpaper's 33/33/58 as 13/13/50) — the look
            // that was asked to be kept, October 11: if it must lean any way, a touch darker.
            .background {
                ZStack {
                    shape.fill(Color(white: 1 - veil)).blendMode(.plusDarker)
                    shape.fill(Color(white: veil)).blendMode(.colorDodge)
                }
                // Kept in place for every style (the content's identity must not change with the
                // style): shown for Liquid Glass's clear glass alone.
                .opacity(isEnabled && unveils ? 1 : 0)
            }
            .glassEffect(isEnabled && !isSolid ? style.material(isDark: isDark, tint: tint) : .identity, in: shape)
            // Under the glass: what is behind blurred (`IslandGlassStyle.bodyBlur(amount:)`). Kept in
            // place for every style, blurring nothing where it is off.
            .background {
                // Cut to the glass's own outline frame by frame (`BackdropBlur.shape`): clipped by
                // SwiftUI instead, a blurred rectangle stayed under the notch while the island closed.
                BackdropBlur(radius: isEnabled && style.isPlainGlass ? IslandGlassStyle.backdropBlur(isDark: isDark, tint: tint, amount: blurAmount) : 0,
                             shape: AnyShape(shape))
                    .allowsHitTesting(false)
            }
    }
}

/// What is behind the window, blurred: a backdrop layer with a Gaussian blur and no tint (the layer
/// `NSVisualEffectView` blurs with, which also tints). AppKit/QuartzCore SPI: if the classes are
/// not there, nothing is drawn and the glass is as it was without it.
private struct BackdropBlur: NSViewRepresentable {
    var radius: CGFloat
    /// The outline it is cut to, the glass's own, given again at every frame the outline moves.
    var shape: AnyShape

    func makeNSView(context: Context) -> BlurHost { BlurHost() }

    func updateNSView(_ view: BlurHost, context: Context) {
        view.radius = radius
        view.shape = shape
    }

    final class BlurHost: NSView {
        private let backdrop: CALayer? = (NSClassFromString("CABackdropLayer") as? CALayer.Type)?.init()
        private let mask = CAShapeLayer()

        var shape: AnyShape? {
            didSet { if radius > 0 { applyMask() } }
        }

        // SwiftUI's coordinates: the outline's path goes on the layer as it is.
        override var isFlipped: Bool { true }

        var radius: CGFloat = 0 {
            didSet { if radius != oldValue { applyRadius() } }
        }

        override init(frame: NSRect) {
            super.init(frame: frame)
            wantsLayer = true
            if let backdrop {
                backdrop.setValue(true, forKey: "windowServerAware")
                backdrop.isHidden = true
                backdrop.mask = mask
                layer?.addSublayer(backdrop)
            }
        }

        required init?(coder: NSCoder) { nil }

        override func layout() {
            super.layout()
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            backdrop?.frame = bounds
            mask.frame = bounds
            CATransaction.commit()
            if radius > 0 { applyMask() }
        }

        private func applyMask() {
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            mask.path = shape?.path(in: bounds).cgPath
            CATransaction.commit()
        }

        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        private func applyRadius() {
            guard let backdrop else { return }
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            // None at all where it is off: a hidden backdrop layer with no filter costs the window
            // server nothing.
            if radius > 0, let filter = Self.blur(radius: radius) {
                backdrop.setValue([filter], forKey: "filters")
                backdrop.isHidden = false
                mask.path = shape?.path(in: bounds).cgPath
            } else {
                backdrop.setValue(nil, forKey: "filters")
                backdrop.isHidden = true
            }
            CATransaction.commit()
        }

        private static func blur(radius: CGFloat) -> NSObject? {
            guard let filterClass = NSClassFromString("CAFilter") as? NSObject.Type,
                  let made = filterClass.perform(NSSelectorFromString("filterWithType:"), with: "gaussianBlur")?
                      .takeUnretainedValue() as? NSObject else { return nil }
            made.setValue(radius, forKey: "inputRadius")
            made.setValue(true, forKey: "inputNormalizeEdges")
            return made
        }
    }
}

extension View {
    /// The black the island's surface wears over its glass in the `fade` style: opaque down to about
    /// two thirds of the island, then easing slowly out, and clearing towards the sides in a mild V
    /// and along the bottom (`FadeShadeMask`). Sized from the
    /// surface itself, so it follows the island while it grows.
    func islandSurfaceShade(_ style: IslandGlassStyle, solidDepth: CGFloat, in shape: some Shape) -> some View {
        background {
            if style == .fade {
                GeometryReader { proxy in
                    shape.fill(Color.black).mask {
                        FadeShadeMask(solidDepth: solidDepth, size: proxy.size)
                    }
                }
            }
        }
    }

    /// The same shade over the top `size.height` points of a larger canvas (the island's window),
    /// centred on it: the island's surface is `size` this frame, the canvas keeps its size (see
    /// `IslandRootView`).
    ///
    /// `isSettled`: the surface is at its own size, not being sized frame by frame by a SwiftUI
    /// animation. The black is then drawn once into a picture of its own: as layers, its soft sides
    /// are a live blur filter the window server runs again in every frame the island moves or
    /// anything on it changes (~0.08 J per open and close, measured; the same pixels within 4/255).
    /// A surface SwiftUI sizes frame by frame keeps the layers: as a picture it would be drawn again
    /// on the CPU in every frame.
    /// `isHidden`: drawn clear, kept in place (the panel kept at rest): taken out and put back, the
    /// shade was built again at every opening.
    func islandSurfaceShade(_ style: IslandGlassStyle, solidDepth: CGFloat, size: CGSize, fadeStretch: CGFloat = 1,
                            isSettled: Bool = false, isHidden: Bool = false, in shape: some Shape) -> some View {
        background {
            if style == .fade {
                shape.fill(Color.black.opacity(isHidden ? 0 : 1)).mask(alignment: .top) {
                    if isSettled {
                        FadeShadePicture(solidDepth: solidDepth, size: size, stretch: fadeStretch)
                    } else {
                        FadeShadeMask(solidDepth: solidDepth, size: size, stretch: fadeStretch)
                    }
                }
            }
        }
    }
}

/// The fade's black drawn once into a picture (the settled shade): as a `drawingGroup` it was drawn
/// again on the CPU each time the surface was drawn anew at a size it had been before — every
/// opening and closing of the panel, and Siri's closing at its gallery's size (the shade alone was
/// over half of that closing: 253 → 110 mJ without it, measured). The pictures of the last few
/// sizes are kept; the pixels are the `drawingGroup`'s (the same renderer, the same frame).
private struct FadeShadePicture: View {
    let solidDepth: CGFloat
    let size: CGSize
    let stretch: CGFloat

    @Environment(\.displayScale) private var displayScale

    var body: some View {
        if let picture = FadeShadeCache.picture(solidDepth: solidDepth, size: size, stretch: stretch, scale: displayScale) {
            Image(decorative: picture, scale: displayScale)
                .frame(width: max(size.width, 1), height: max(size.height, 1))
        } else {
            FadeShadeMask(solidDepth: solidDepth, size: size, stretch: stretch)
                .drawingGroup()
        }
    }
}

@MainActor private enum FadeShadeCache {
    private struct Key: Hashable {
        let width: CGFloat, height: CGFloat, solidDepth: CGFloat, stretch: CGFloat, scale: CGFloat
    }

    /// The panel, the pill, the cards, Siri's field and gallery, Settings: a few sizes come back again
    /// and again. Each picture is the island's size in pixels, a byte a pixel (`alphaOnly`): a card's
    /// ~0.1 MB, a panel's ~0.3 MB, Siri's gallery's and Settings' ~3.5 MB. Kept by their bytes, room for
    /// the two large ones and all the small: four of any size, Siri or Settings pushed the volume card's
    /// out, and drawn again it held the main thread for ~17 ms as the card came (sampled, Dec 24).
    private static let limit = 8 << 20
    private static var pictures: [Key: CGImage] = [:]
    private static var order: [Key] = []

    static func picture(solidDepth: CGFloat, size: CGSize, stretch: CGFloat, scale: CGFloat) -> CGImage? {
        // Sizes on the pixel grid only: a surface handed over mid-spring is held at an in-between
        // size once, and its picture would only push out one that comes back.
        guard size.width >= 1, size.height >= 1, scale > 0,
              (size.width * scale).rounded() == size.width * scale,
              (size.height * scale).rounded() == size.height * scale else { return nil }
        let key = Key(width: size.width, height: size.height, solidDepth: solidDepth, stretch: stretch, scale: scale)
        if let picture = pictures[key] {
            order.removeAll { $0 == key }
            order.append(key)
            return picture
        }
        let renderer = ImageRenderer(content: FadeShadeMask(solidDepth: solidDepth, size: size, stretch: stretch))
        renderer.scale = scale
        guard let drawn = renderer.cgImage else { return nil }
        let picture = alphaOnly(drawn)
        pictures[key] = picture
        order.append(key)
        while order.count > 1, pictures.values.reduce(0, { $0 + $1.bytesPerRow * $1.height }) > limit { pictures[order.removeFirst()] = nil }
        return picture
    }

    /// The picture's coverage alone, one byte a pixel: it is only ever a mask, and as the
    /// renderer's four bytes a pixel Settings' shade (its whole surface) was 14 MB kept here and
    /// 14 MB more in Core Animation's copy of it, from Settings' first closing on (measured with
    /// `vmmap`).
    private static func alphaOnly(_ picture: CGImage) -> CGImage {
        guard let context = CGContext(data: nil, width: picture.width, height: picture.height, bitsPerComponent: 8,
                                      bytesPerRow: 0, space: CGColorSpaceCreateDeviceGray(),
                                      bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue) else { return picture }
        context.draw(picture, in: CGRect(x: 0, y: 0, width: picture.width, height: picture.height))
        return context.makeImage() ?? picture
    }
}

/// The fade's black as one shape: out past the sides through the notch band, then narrowing in a
/// mild V — straight sides leaning in from the band's corners to `bottomInset` from each side at
/// `inset` above the bottom — with its lower corners rounded like the island's.
nonisolated private struct FadeCore: Shape {
    let depth: CGFloat
    let inset: CGFloat
    let bottomInset: CGFloat
    let cornerRadius: CGFloat

    func path(in rect: CGRect) -> Path {
        let out = 2 * inset, top = rect.minY - 200, bend = rect.minY + depth
        let bottom = max(rect.maxY - inset, bend + 1)
        let left = rect.minX + bottomInset, right = rect.maxX - bottomInset
        let r = max(0, min(cornerRadius, (right - left) / 2, bottom - bend))
        // Where the leaning sides meet the rounded corners: `r` up each side.
        func side(_ fromX: CGFloat, _ toX: CGFloat) -> CGFloat { toX + (fromX - toX) * r / (bottom - bend) }
        var path = Path()
        path.move(to: CGPoint(x: rect.minX - out, y: top))
        path.addLine(to: CGPoint(x: rect.maxX + out, y: top))
        path.addLine(to: CGPoint(x: rect.maxX + out, y: bend))
        path.addLine(to: CGPoint(x: side(rect.maxX + out, right), y: bottom - r))
        path.addQuadCurve(to: CGPoint(x: right - r, y: bottom), control: CGPoint(x: right, y: bottom))
        path.addLine(to: CGPoint(x: left + r, y: bottom))
        path.addQuadCurve(to: CGPoint(x: side(rect.minX - out, left), y: bottom - r), control: CGPoint(x: left, y: bottom))
        path.addLine(to: CGPoint(x: rect.minX - out, y: bend))
        path.closeSubpath()
        return path
    }
}

/// Where the fade style's black starts to clear down the island's middle, and where it ends, in
/// points from the top of the shade (which starts `IslandLayout.overdraw` above the screen).
nonisolated enum IslandFade {
    static func span(solidDepth: CGFloat, height: CGFloat, stretch: CGFloat = 1) -> (start: CGFloat, end: CGFloat) {
        let height = max(height, 1)
        let below = max(height - solidDepth, 0)
        let ramp = below * (1 - FadeShadeMask.hold) * FadeShadeMask.reach
        let end = solidDepth + below * FadeShadeMask.hold + ramp
        let start = min(max(end - ramp * FadeShadeMask.rampStretch * stretch, solidDepth), height)
        return (start, end)
    }

    /// The covering volume banner's fade runs longer and starts earlier (asked for, v0.4.7): a fifth,
    /// then more again on the lower banner.
    static let coveringStretch: CGFloat = 1.45
}

/// Where the fade style's black lies over an island of `size`: solid down to `solidDepth` (the
/// notch band, plus the overdraw above the screen) across the whole width; below it solid down the
/// middle through about two thirds of the rest, easing slowly out towards the bottom (never quite
/// clear there, `floor`); and clearing along the island's sides, narrowing in a mild V, and along
/// its bottom (`FadeCore`, softened) — like the iPhone's Siri.
private struct FadeShadeMask: View {
    let solidDepth: CGFloat
    let size: CGSize
    /// The fade to clear runs this much longer, starting earlier and ending where it did.
    var stretch: CGFloat = 1

    /// Share of the island below the notch band that stays solid black down its middle. The fade
    /// starts there and runs the remaining 35.552% (a tenth and a hundredth longer than the earlier
    /// 32%), times `reach`.
    static let hold: CGFloat = 0.64448

    /// How far the fade runs past the island's bottom, as a share of its length: 1.02 starts it
    /// where it did but ends it 2% lower, so the bottom edge keeps a little more black and the
    /// ramp is 2% longer (the stops are cut at the edge, `verticalStops`).
    static let reach: CGFloat = 1.02

    /// How far in from the island's edge the black is whole.
    static let edge: CGFloat = 12

    /// The fade to clear down the middle runs this much longer than `hold` and `reach` alone make
    /// it, starting earlier and ending where it did.
    static let rampStretch: CGFloat = 1.05

    /// The same along the sides: the blur that softens them is this much wider, and their black
    /// sits in by the difference, so the fade starts further in and ends where it did.
    static let sideStretch: CGFloat = 1.02

    /// The sides' black (and with it their fade to clear) sits this share of the island's width
    /// further in on each side than `edge` alone would put it.
    static let sideShift: CGFloat = 0.01

    var body: some View {
        let width = max(size.width, 1), height = max(size.height, 1)
        LinearGradient(stops: Self.verticalStops(solidDepth: solidDepth, height: height, stretch: stretch),
                       startPoint: .top, endPoint: .bottom)
            .mask {
                ZStack(alignment: .top) {
                    // One shape, blurred as one: no step anywhere along its sides.
                    let blur = Self.edge * 1.3 * Self.sideStretch
                    FadeCore(depth: solidDepth, inset: Self.edge,
                             bottomInset: Self.edge * 0.9 + width * Self.sideShift + (blur - Self.edge * 1.3),
                             cornerRadius: Self.edge * 1.5)
                    .blur(radius: blur)
                    // The notch band stays whole black, edge to edge and down to its bottom: the blur
                    // alone softened the band's lower edge and ends, so the compact pill — which is
                    // only the band — showed its glass and rim light while that glass was still
                    // held after a close (`IslandRootView.glassRetirement`). Below the band the
                    // core is black as well, so the open island looks the same.
                    Rectangle()
                        .frame(width: width + 2 * IslandGlassStyle.shadeBleed,
                               height: min(solidDepth, height) + IslandGlassStyle.shadeBleed)
                }
            }
        .frame(width: width, height: height, alignment: .top)
    }

    /// How much black stays at the bottom in the middle, under the content: enough for white text
    /// over a white page. Only the edges clear completely, where the glass shows its edge light.
    static let floor: Double = 0.5

    static func verticalStops(solidDepth: CGFloat, height: CGFloat, stretch: CGFloat = 1) -> [Gradient.Stop] {
        let (start, end) = IslandFade.span(solidDepth: solidDepth, height: height, stretch: stretch)
        return smoothFade(from: start / height, to: end / height, floor: floor)
    }

    /// Opaque black up to `start`, easing out (smoothstep, in twelve steps so none shows) to
    /// `floor` (clear by default) at `end`. An `end` past 1 is cut at the bottom edge: the last
    /// stop is the ramp's value there (a gradient's stops must lie within 0…1).
    private static func smoothFade(from start: CGFloat, to end: CGFloat, floor: Double = 0) -> [Gradient.Stop] {
        func opacity(_ t: CGFloat) -> Double {
            let t = min(max(t, 0), 1)
            return 1 - Double(t * t * (3 - 2 * t)) * (1 - floor)
        }
        let span = max(end - start, 0.0001)
        var stops = [Gradient.Stop(color: .black, location: 0)]
        for index in 0...12 {
            let t = CGFloat(index) / 12
            let location = start + span * t
            guard location < 1 else { break }
            stops.append(Gradient.Stop(color: .black.opacity(opacity(t)), location: location))
        }
        stops.append(Gradient.Stop(color: .black.opacity(opacity((1 - start) / span)), location: 1))
        return stops
    }
}

/// Clear glass's black beside the notch on the open panel: the notch's black carried out to both
/// sides through the header band. Its lower edge is one even circular arc — level beside the notch's
/// corner, a little below the notch's bottom, rising evenly to the island's side — and eases
/// into the clear glass around it, the middle of the ease on the arc (asked for, October 14, from
/// the user's drawings).
///
/// The ease is drawn as layers of falling opacity rather than a blur: plain shape layers, no filter
/// for the window server to run in every frame the island moves.
nonisolated struct IslandNotchBand: View {
    /// The island's width (the band is cut to its outline).
    let width: CGFloat
    let notchWidth: CGFloat
    /// From the top of the overdraw to the notch's bottom.
    let depth: CGFloat
    /// The notch's own height: the arc's levels are shares of it.
    let notchHeight: CGFloat

    /// Where the arc meets the island's side, as a share of the notch's height from the top.
    static let endLevel: CGFloat = 0.495
    /// The whole arc reaches this much further down than the notch's height (and `endLevel`) put
    /// it: past the notch's bottom.
    static let reach: CGFloat = 1.297
    /// The ease into the clear glass, in points, its middle on the arc: `fadeAtNotch` at the notch,
    /// growing to `fade` by `fadeGrown` of the way out to the side.
    static let fade: CGFloat = 33.26
    static let fadeAtNotch: CGFloat = 9.24
    static let fadeGrown: CGFloat = 0.5
    /// Steps the ease is drawn in: about one per pixel of its full length. With 16 over 30 points,
    /// each step was 2 points and the ease showed as stripes.
    static let steps = 64

    var body: some View {
        let profile = NotchBandProfile(notchWidth: notchWidth, depth: depth, notchHeight: notchHeight)
        ZStack(alignment: .top) {
            NotchBandStrip(profile: profile, at: 0)
                .fill(.black)
            // Each step covers everything above it too, so no step's edge lies against another's
            // (side by side, their antialiased edges left faint light seams along the arc).
            ForEach(0..<Self.steps, id: \.self) { step in
                NotchBandStrip(profile: profile, at: CGFloat(step + 1) / CGFloat(Self.steps))
                    .fill(.black.opacity(Self.layerOpacity(step)))
            }
        }
        .frame(width: max(width, 1), height: depth + notchHeight * (Self.reach - 1) + Self.fade, alignment: .top)
        .allowsHitTesting(false)
    }

    /// The black of the ease's `step`-th band (smoothstep at its middle).
    static func target(_ step: Int) -> Double {
        guard step < steps else { return 0 }
        let t = (CGFloat(step) + 0.5) / CGFloat(steps)
        return Double(1 - t * t * (3 - 2 * t))
    }

    /// The opacity of the layer down to the `step`-th band's lower edge: stacked over the deeper
    /// layers below it, the band comes out at `target(step)`.
    static func layerOpacity(_ step: Int) -> Double {
        1 - (1 - target(step)) / (1 - target(step + 1))
    }
}

/// Where the band's arc lies across the island, and how long its ease is there (`IslandNotchBand`).
nonisolated private struct NotchBandProfile: Equatable {
    let notchWidth: CGFloat
    let depth: CGFloat
    let notchHeight: CGFloat

    /// How far out from the notch's edge `x` is, in points (0 under the notch), and the stretch from
    /// the notch to the island's side.
    private func distance(_ x: CGFloat, in rect: CGRect) -> (points: CGFloat, ear: CGFloat) {
        let half = min(notchWidth / 2, rect.width / 2)
        return (max(abs(x - rect.midX) - half, 0), max(rect.width / 2 - half, 1))
    }

    /// The arc's height at `x` in `rect`, from the rect's top: a circle level at the notch's corner,
    /// `reach` times the notch's height down, through the island's side at `endLevel` (times `reach`).
    func y(at x: CGFloat, in rect: CGRect) -> CGFloat {
        let (d, ear) = distance(x, in: rect)
        let low = notchHeight * IslandNotchBand.reach
        let rise = max(low * (1 - IslandNotchBand.endLevel), 0.01)
        let radius = (ear * ear + rise * rise) / (2 * rise)
        let d2 = min(d, ear)
        return depth - notchHeight + low - (radius - (radius * radius - d2 * d2).squareRoot())
    }

    /// The ease's length at `x`: short at the notch, growing evenly to its full length.
    func fade(at x: CGFloat, in rect: CGRect) -> CGFloat {
        let (d, ear) = distance(x, in: rect)
        let t = min(d / (ear * IslandNotchBand.fadeGrown), 1)
        return IslandNotchBand.fadeAtNotch + (IslandNotchBand.fade - IslandNotchBand.fadeAtNotch) * t * (2 - t)
    }
}

/// `IslandNotchBand` from the top down to `at` of the way through its ease (0: where the black is
/// whole, 1: where it is clear).
nonisolated private struct NotchBandStrip: Shape {
    let profile: NotchBandProfile
    let at: CGFloat

    /// Points along the arc, this far apart (it is a circle: straight pieces of this length don't show).
    private static let step: CGFloat = 3

    func path(in rect: CGRect) -> Path {
        let arc = NotchBandArc.shared.samples(profile, rect, step: Self.step)
        let shift = at - 0.5
        var points = [CGPoint]()
        points.reserveCapacity(arc.xs.count + 2)
        points.append(CGPoint(x: rect.minX, y: rect.minY))
        points.append(CGPoint(x: rect.maxX, y: rect.minY))
        var index = arc.xs.count - 1
        while index >= 0 {
            points.append(CGPoint(x: arc.xs[index], y: rect.minY + arc.ys[index] + arc.fades[index] * shift))
            index -= 1
        }
        var path = Path()
        path.addLines(points)
        path.closeSubpath()
        return path
    }
}

/// The band's arc and ease along its width, worked out once for all of `IslandNotchBand`'s 65 strips
/// (each only shifts it): worked out by each strip, every frame of an island SwiftUI grows (Spotlight
/// into its app gallery) spent ~25 ms in it, ~75 ms a growth (sampled, Dec 11).
nonisolated private final class NotchBandArc: @unchecked Sendable {
    static let shared = NotchBandArc()

    struct Samples {
        var xs: [CGFloat] = []
        var ys: [CGFloat] = []
        var fades: [CGFloat] = []
    }

    private let lock = NSLock()
    private var profile: NotchBandProfile?
    private var rect = CGRect.null
    private var cached = Samples()

    func samples(_ profile: NotchBandProfile, _ rect: CGRect, step: CGFloat) -> Samples {
        lock.lock()
        defer { lock.unlock() }
        if profile == self.profile, rect == self.rect { return cached }
        let count = max(Int((rect.width / step).rounded(.up)), 1)
        var samples = Samples()
        samples.xs.reserveCapacity(count + 1)
        samples.ys.reserveCapacity(count + 1)
        samples.fades.reserveCapacity(count + 1)
        for index in 0...count {
            let x = rect.minX + rect.width * CGFloat(index) / CGFloat(count)
            samples.xs.append(x)
            samples.ys.append(profile.y(at: x, in: rect))
            samples.fades.append(profile.fade(at: x, in: rect))
        }
        self.profile = profile
        self.rect = rect
        cached = samples
        return samples
    }
}

extension EnvironmentValues {
    /// Set where the island's content starts (`IslandGlassStyle.outlinesText`).
    @Entry var outlinesIslandText = false
    /// The header band lies on black (`IslandNotchBand`): its controls are drawn for a dark surface.
    @Entry var headerOnNotchBand = false
}

extension View {
    /// Spotlight's and the shelf's text black on Clear in Light Mode (asked for, Dec 1): drawn in the
    /// light scheme there, so the system's text roles (and the field's) come out dark.
    func lightClearText() -> some View {
        modifier(LightClearText())
    }
}

private struct LightClearText: ViewModifier {
    @Environment(\.islandGlassStyle) private var style

    func body(content: Content) -> some View {
        let isOn = style == .liquidGlass && !SystemAppearance.shared.glassIsDark
            && SystemAppearance.shared.glassTint < IslandGlassStyle.frostedFrom
        content.environment(\.colorScheme, isOn ? .light : .dark)
    }
}
