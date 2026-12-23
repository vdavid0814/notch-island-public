import SwiftUI

nonisolated enum WidgetMetrics {
    /// Inside a widget's plate.
    static let padding: CGFloat = 6
    /// Concentric with the round buttons and icons in a widget's corners (about 28 points, inside
    /// its 6-point padding: 6 + 14).
    static let cornerRadius: CGFloat = 20
    /// Below this inner height a widget draws a single row, with small controls.
    static let singleRowHeight: CGFloat = 44

    /// Inside the widget: tighter without a plate (nothing to keep off the edge), and for a control
    /// (Wi-Fi and its kin), whose button should fill a one-cell widget.
    static func padding(for widget: IslandWidget) -> CGFloat {
        if widget.background == .none { return 2 }
        return widget.kind.control != nil ? 4 : padding
    }

    /// One cell wide and tall: drawn as a circle.
    static func isRound(_ widget: IslandWidget) -> Bool { widget.frame.width == 1 && widget.frame.height == 1 }
}
