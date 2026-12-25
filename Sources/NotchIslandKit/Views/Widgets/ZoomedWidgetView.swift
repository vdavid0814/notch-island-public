import SwiftUI

/// A widget on a board, `size` large on its cells. Down to the size its cells have at the design's
/// cells (`WidgetZoom`) it is laid out at its size; smaller, it is laid out at that design size and
/// drawn smaller as a whole — the same widget, zoomed out, never one laid out again for less room
/// (texts at their floor, parts left out). Larger, it takes the room as it is designed to.
struct ZoomedWidgetView: View {
    let widget: IslandWidget
    let size: CGSize

    var body: some View {
        let scale = WidgetZoom.scale(span: widget.frame.size, size: size)
        if scale >= 0.999 {
            IslandWidgetView(widget: widget, size: size)
        } else {
            let laid = WidgetZoom.laidSize(span: widget.frame.size, size: size)
            IslandWidgetView(widget: widget, size: laid)
                .frame(width: laid.width, height: laid.height)
                .scaleEffect(scale)
                .frame(width: max(size.width, 0), height: max(size.height, 0))
        }
    }
}

/// The design's cells: every widget is made for a board of 40-pt cells 8 pt apart. Smaller cells
/// show it zoomed out (`ZoomedWidgetView`).
nonisolated enum WidgetZoom {
    static let cell: CGFloat = 40
    static let gap: CGFloat = 8

    /// A widget on `span` cells, at the design's cells.
    static func designSize(span: GridSize) -> CGSize {
        CGSize(width: CGFloat(span.width) * (cell + gap) - gap, height: CGFloat(span.height) * (cell + gap) - gap)
    }

    /// No widget is drawn smaller than this, one with no room at all either (a board has none for a moment as what it is
    /// in comes and goes): AppKit ends the app over a scroll view, the Timer's ruler, scaled to nothing.
    static let leastScale: CGFloat = 0.01

    /// How much smaller than its design a widget of `size` on `span` cells is drawn: 1 from the
    /// design's size up, as much as it is smaller below it (the tighter of its two sides, so the
    /// design fits whole).
    static func scale(span: GridSize, size: CGSize) -> CGFloat {
        let design = designSize(span: span)
        guard design.width > 0, design.height > 0 else { return 1 }
        guard size.width > 0, size.height > 0 else { return leastScale }
        return max(min(1, size.width / design.width, size.height / design.height), leastScale)
    }

    /// The size a widget of `size` on `span` cells is laid out at, to be drawn at `scale`: its own from the design's size
    /// up; below it, larger by as much as it is drawn smaller; the design's where it has no room.
    static func laidSize(span: GridSize, size: CGSize) -> CGSize {
        let scale = scale(span: span, size: size)
        guard scale < 0.999 else { return size }
        guard scale > leastScale else { return designSize(span: span) }
        return CGSize(width: size.width / scale, height: size.height / scale)
    }
}
