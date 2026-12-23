import SwiftUI

/// Draws a widget: each of its parts, and the shapes added to it, where `WidgetPlacement` puts them.
///
/// Every kind of widget draws itself through this, giving only what each part shows; where a part is,
/// how large, over or under what, and what Customize's editor needs of it is the same for all of them.
struct WidgetCanvas<Content: View>: View {
    let widget: IslandWidget
    let room: WidgetRoom
    @ViewBuilder let content: (PlacedPart) -> Content

    @Environment(\.isElementEditing) private var isEditing
    @Environment(\.widgetLayerPass) private var layerPass

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(parts) { part in
                Group {
                    if let figure = widget.figure(part.id) {
                        WidgetFigureView(figure: figure, size: part.frame.size)
                            .allowsHitTesting(false)
                    } else {
                        content(part)
                    }
                }
                .frame(width: max(part.frame.width, 0), height: max(part.frame.height, 0))
                .modifier(PlacedPartLook(id: part.id))
                .offset(x: part.frame.minX, y: part.frame.minY)
            }
        }
        .frame(width: room.width, height: room.height, alignment: .topLeading)
        .shows(room, isEditing: isEditing)
    }

    /// In the underlay (`SharpZoom`) only what is on Liquid Glass: the picture over it has every part.
    private var parts: [PlacedPart] {
        let parts = WidgetPlacement.parts(of: widget, in: room)
        return layerPass == .underlay ? parts.filter { widget.isGlass($0.id) } : parts
    }
}

/// What a drawing pass and Customize's editor make of a part: unseen where another is drawn alone,
/// lifted where it is over another, faded where it is under one.
private struct PlacedPartLook: ViewModifier {
    let id: ElementID

    @Environment(\.isElementEditing) private var isEditing
    @Environment(\.elementOverlaps) private var overlaps
    @Environment(\.onlyPart) private var onlyPart

    /// How far the editor's fading mask reaches past the part, in points.
    private static let maskReach: CGFloat = 1000

    func body(content: Content) -> some View {
        Group {
            // On the island nothing more than the part itself (no mask or shadow to draw).
            if isEditing {
                editing(content)
                    // Only the picked one (`PartPicture`) tells where its line and texts are: another's (the memory's
                    // under the processor's) were taken for them.
                    .transformEnvironment(\.innerPartFilter) { if onlyPart != id { $0 = nil } }
            } else {
                content
            }
        }
        .opacity(onlyPart == nil || onlyPart == id ? 1 : 0)
    }

    @ViewBuilder private func editing(_ content: Content) -> some View {
        let covered = overlaps.covered[id] ?? []
        let isLifted = overlaps.lifted.contains(id)
        if !covered.isEmpty {
            content
                // Far past its frame on every side: a text may be drawn past it.
                .mask(alignment: .topLeading) {
                    let reach = Self.maskReach
                    Canvas { context, size in
                        context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.white))
                        context.blendMode = .copy
                        for rect in covered {
                            context.fill(Path(rect.offsetBy(dx: reach, dy: reach)), with: .color(.white.opacity(0.3)))
                        }
                    }
                    .frame(width: 2 * reach, height: 2 * reach)
                    .offset(x: -reach, y: -reach)
                }
                .shadow(color: .black.opacity(isLifted ? 0.85 : 0), radius: isLifted ? 2.5 : 0)
        } else if isLifted {
            // A shadow draws the part in a layer of its own at the widget's size, which the editor
            // enlarges: only a part over another has one, the rest stay sharp.
            content.shadow(color: .black.opacity(0.85), radius: 2.5)
        } else {
            content
        }
    }
}
