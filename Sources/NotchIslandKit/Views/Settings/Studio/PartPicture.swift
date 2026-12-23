import SwiftUI

/// One part of a widget, enlarged: the widget itself drawn zoomed about `target` with its other parts
/// unseen, so a picked button, line or ruler is in the panel under the editor exactly what it is in the
/// widget — in its state, its colours, with whatever its kind draws in it.
struct PartPicture: View, Equatable {
    let widget: IslandWidget
    let id: ElementID
    /// What is in the panel's middle, in the widget's points.
    let target: CGRect
    let zoom: CGFloat
    /// The panel.
    let size: CGSize
    /// What of the part's inside is seen, and whether it tells where that is (`InnerPartsPanel`).
    var inner: InnerPartFilter?

    /// Its picture is made on the CPU: only when something it shows has changed.
    nonisolated static func == (old: PartPicture, new: PartPicture) -> Bool {
        old.widget == new.widget && old.id == new.id && old.target == new.target && old.zoom == new.zoom && old.size == new.size && old.inner == new.inner
    }

    @Environment(AppModel.self) private var model
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        let natural = model.editedSize(of: widget)
        // One cell that is its button: its background is the button's shape.
        let isWhole = widget.isFixed(id)
        SharpZoom(widget: widget, drawn: size) { _ in
            IslandWidgetView(widget: widget, size: natural)
                .environment(\.widgetBoard, model.editedBoard)
                .environment(\.widgetRenderMode, .canvas)
                .environment(\.isElementEditing, true)
                .environment(\.onlyPart, id)
                .environment(\.innerPartFilter, inner)
                .environment(\.drawsWidgetSurface, isWhole)
                // Its pictures made at the resolution they are shown at.
                .environment(\.displayScale, displayScale * max(zoom, 1))
                .frame(width: natural.width, height: natural.height)
                .scaleEffect(zoom)
                .offset(x: (natural.width / 2 - target.midX) * zoom, y: (natural.height / 2 - target.midY) * zoom)
                .frame(width: size.width, height: size.height)
        }
        .frame(width: size.width, height: size.height)
        .allowsHitTesting(false)
    }
}
