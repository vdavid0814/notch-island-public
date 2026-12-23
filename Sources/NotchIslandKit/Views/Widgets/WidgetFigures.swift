import SwiftUI

/// One shape added to a widget (`WidgetFigure`), `size` large, its lines as thick at any size.
struct WidgetFigureView: View {
    let figure: WidgetFigure
    let size: CGSize
    /// Its lines drawn this many times thicker (Customize's panel under the editor, larger as a whole).
    var zoom: CGFloat = 1

    @Environment(AppModel.self) private var model

    var body: some View {
        shape(size)
            .foregroundStyle(color)
            .frame(width: size.width, height: size.height)
            // About its middle: where it is and how large it is stay as they were.
            .rotationEffect(.degrees(figure.rotation))
    }

    @ViewBuilder private func shape(_ size: CGSize) -> some View {
        switch figure.kind {
        case .line:
            RoundedRectangle(cornerRadius: figure.effectiveCorners.radius(size, line: true), style: .continuous)
        case .ring: Ellipse().strokeBorder(lineWidth: 2.5 * zoom)
        case .disc: Ellipse()
        case .square:
            let square = RoundedRectangle(cornerRadius: figure.effectiveCorners.radius(size, line: false), style: .continuous)
            if figure.isFilled { square } else { square.strokeBorder(lineWidth: 2.5 * zoom) }
        case .arrow, .turnArrow, .circleArrow, .twoWayArrow:
            Image(systemName: figure.kind.symbol)
                .resizable()
                .fontWeight(.semibold)
        }
    }

    private var color: AnyShapeStyle {
        switch figure.color {
        case .automatic: AnyShapeStyle(.primary)
        case .custom(let rgb): AnyShapeStyle(rgb.color)
        case .artwork: AnyShapeStyle(model.media.artworkColor.map { Color($0) } ?? .islandAccent)
        }
    }
}
