import SwiftUI

/// The battery the way the Mac's menu bar draws it with the percentage on: a white body filled to
/// the charge, the number cut out of it, and the terminal nub. On power (charging, or held at its
/// limit: the menu bar draws the same), a thin bolt is cut out right after the number. The body
/// stays white while charging (it turns yellow in Low Power Mode and red when low).
///
/// Sized by `height` (the body's height); everything else follows from it, in one of two looks:
/// `.menuBar` is the Mac's menu-bar battery measured from a 2× screenshot of it (Dec 14: body
/// 23 × 12 pt, radius 3.6 (rounder than measured, asked for), nub 1.5 × 4 a point away, digits 7.5 pt high in expanded regular, bolt 5 × 8
/// pt), for the top bar, which is to look exactly like it; `.standard` the widgets' own.
struct BatteryGlyph: View {
    let level: Int
    let isCharging: Bool
    /// On power: the bolt, charging or not (as the menu bar).
    var isPluggedIn = false
    let tint: StatusTint
    var showsPercentage = true
    var height: CGFloat = 13
    var look = Look.standard
    /// Drawn in this instead of white (the colour set for it in the top bar); low and in Low Power
    /// Mode it is red and yellow all the same.
    var color: Color?

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let level = min(max(level, 0), 100)
        // On the light island (Liquid Glass in Light Mode, clear or frosted): a black edge round the
        // body, a black nub and the number in black instead of cut out, so the white battery is seen
        // on the light glass (asked for, October 13).
        let inked = colorScheme == .light
        let p = look.proportions
        let width = (height * p.width).rounded()
        let radius = height * p.radius
        let own: AnyShapeStyle = tint == .charging ? AnyShapeStyle(.white) : tint.style
        let fill: AnyShapeStyle = tint == .charging || tint == .none ? color.map { AnyShapeStyle($0) } ?? own : own
        // The menu bar's empty part is a lighter grey than the widgets'.
        let empty = AnyShapeStyle((color ?? .white).opacity(look == .menuBar ? 0.48 : 0.35))
        HStack(spacing: height * p.nubGap) {
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(empty)
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(fill)
                    .frame(width: max(level == 0 ? 0 : height * 0.35, width * CGFloat(level) / 100))
                // Cut out of the body, so it reads dark on the fill and on the empty part alike.
                // One type size at every level; "100" narrows its digits if it has to rather than
                // shrink or truncate.
                if showsPercentage {
                    ViewThatFits(in: .horizontal) {
                        if let wider = p.digitsWidth { label(level, width: wider) }
                        label(level, width: .standard)
                        label(level, width: .condensed)
                        label(level, width: .compressed)
                        label(level, width: .compressed).minimumScaleFactor(0.5)
                    }
                    .frame(width: width - height * p.sideInsets)
                    .frame(maxWidth: .infinity)
                    .offset(x: height * (isCharging || isPluggedIn ? p.contentShift : p.aloneShift))
                    .foregroundStyle(inked ? Color.black : .white)
                    .blendMode(inked ? .normal : .destinationOut)
                }
            }
            .frame(width: width, height: height)
            .clipShape(.rect(cornerRadius: radius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(.black.opacity(inked ? 1 : 0), lineWidth: Self.edge(height))
            }
            .compositingGroup()
            UnevenRoundedRectangle(bottomTrailingRadius: height * p.nubWidth, topTrailingRadius: height * p.nubWidth)
                .fill(inked ? AnyShapeStyle(.black) : level >= 99 ? fill : empty)
                .frame(width: max(1.5, height * p.nubWidth), height: height * p.nubHeight)
        }
        .animation(Motion.content, value: level)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Battery \(IslandFormat.percent(Double(level) / 100))"))
        .accessibilityValue(isCharging ? Text("Charging") : isPluggedIn ? Text("On power") : Text(""))
    }

    /// The black edge's width on the light island.
    static func edge(_ height: CGFloat) -> CGFloat { max(0.75, height * 0.09) }

    /// The number, and the bolt after it on power. Off power the menu bar's look takes the room of
    /// both all the same, so the number has the very letters it has on power (without the bolt the
    /// wide ones would fit, and looked wrong), alone in the middle.
    @ViewBuilder private func label(_ level: Int, width: Font.Width) -> some View {
        if isCharging || isPluggedIn {
            numberAndBolt(level, width: width)
        } else if look == .menuBar {
            numberAndBolt(level, width: width)
                .hidden()
                .overlay { number(level, width: width).fixedSize() }
        } else {
            number(level, width: width)
        }
    }

    private func numberAndBolt(_ level: Int, width: Font.Width) -> some View {
        let p = look.proportions
        return HStack(spacing: height * p.boltGap) {
            number(level, width: width)
            Image(systemName: "bolt.fill")
                .font(.system(size: height * p.boltSize, weight: p.boltWeight))
                .transition(.opacity)
        }
    }

    /// The percentage at its natural size (never truncated).
    private func number(_ level: Int, width: Font.Width) -> some View {
        let p = look.proportions
        return Text("\(level)")
            .font(.system(size: height * p.digits, weight: p.digitsWeight).monospacedDigit())
            .tracking(-height * p.tracking)
            .fontWidth(width)
            .lineLimit(1)
            .contentTransition(.opacity)
    }

    enum Look {
        case standard, menuBar

        struct Proportions {
            /// All in parts of the body's height.
            var width, radius, nubWidth, nubHeight, nubGap, sideInsets, digits, tracking, boltSize, boltGap: CGFloat
            var digitsWeight, boltWeight: Font.Weight
            /// Tried before the standard width (the menu bar's digits are wider than they are high).
            var digitsWidth: Font.Width?
            /// The number and bolt a little to the right of the middle (the number alone is centred).
            var contentShift: CGFloat = 0
            /// The number alone: half the tracking back, which is taken off after the last digit too.
            var aloneShift: CGFloat = 0
        }

        var proportions: Proportions {
            switch self {
            case .standard:
                Proportions(width: 2.2, radius: 0.3, nubWidth: 0.12, nubHeight: 0.36, nubGap: 0.1, sideInsets: 0.24,
                            digits: 0.9, tracking: 0.02, boltSize: 0.9, boltGap: 0, digitsWeight: .semibold, boltWeight: .bold,
                            digitsWidth: nil)
            case .menuBar:
                Proportions(width: 23.0 / 12, radius: 3.6 / 12, nubWidth: 1.5 / 12, nubHeight: 4.0 / 12, nubGap: 1.0 / 12,
                            // Measured against the menu bar at 2× (in pixels: "9" 11, gap 1, "0" 11, gap 2, bolt
                            // 10; digits 15 high, bolt 16): the bolt's own side bearing takes the gap.
                            sideInsets: 0.25, digits: 0.84, tracking: 0.042, boltSize: 0.62, boltGap: -0.01,
                            digitsWeight: .regular, boltWeight: .light, digitsWidth: .expanded,
                            contentShift: 0.5 / 12, aloneShift: -0.021)
            }
        }
    }
}
