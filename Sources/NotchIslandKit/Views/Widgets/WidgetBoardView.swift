import SwiftUI

/// A page of the panel: the user's widgets, each on its own cells of the board grid. A widget in a
/// bottom corner of the board is concentric with the panel's (`WidgetBoardShape`).
struct WidgetBoardView: View {
    let board: WidgetBoard
    /// Its page, at whose size it is drawn.
    let page: ExpandedPage

    @Environment(AppModel.self) private var model

    var body: some View {
        GeometryReader { proxy in
            let geometry = WidgetBoardGeometry(size: proxy.size, grid: board.grid)
            ZStack(alignment: .topLeading) {
                ForEach(board.widgets) { widget in
                    let frame = geometry.frame(for: widget.frame)
                    // The tour's step on the island: all but Usage by App a little blurred (`TourIslandPanel`).
                    let isAside = model.tour.focus == .usageEnergy && widget.kind != .appUsage
                    ZoomedWidgetView(widget: widget, size: frame.size)
                        .blur(radius: isAside ? TourIslandPanel.islandBlur : 0)
                        .opacity(isAside ? TourIslandPanel.islandFade : 1)
                        .offset(x: frame.minX, y: frame.minY)
                }
                // The tour's step on the island (`TourIslandPanel`): Usage by App, left clear, and its
                // title, ringed (the widget is a picture: no view inside to find).
                if model.tour.focus == .usageEnergy, let widget = board.first(of: .appUsage) {
                    let frame = geometry.frame(for: widget.frame)
                    let title = AppUsageWidget.titleRect(widget, size: frame.size)
                    Color.clear
                        .frame(width: frame.width, height: frame.height)
                        .tourAnchor(spot: .onBoard(.appUsage))
                        .offset(x: frame.minX, y: frame.minY)
                    Color.clear
                        .frame(width: title.width, height: title.height)
                        .tourAnchor(.usageEnergy)
                        .offset(x: frame.minX + title.minX, y: frame.minY + title.minY)
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
        }
        // The gap carves the widgets' room out of the cells (`IslandLayout.boardInset`).
        .padding(model.layout(for: page).boardInset)
        .environment(\.widgetBoard, WidgetBoardShape(grid: board.grid, cornerRadius: ConcentricGeometry.boardCornerRadius(model.layout(for: page))))
    }
}
