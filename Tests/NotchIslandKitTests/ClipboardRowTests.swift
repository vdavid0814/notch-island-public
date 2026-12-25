import CoreGraphics
import Testing
@testable import NotchIslandKit

/// Clipboard on one row of the board: a line of its columns, however many copies were set for it (Settings' stepper goes
/// to fifteen). Two lines' places were asked of the one there is, and the app ended (found Dec 24 2026).
@Suite struct ClipboardRowTests {
    private static func widget(_ width: Int, _ height: Int, count: Int?, background: WidgetBackground) -> IslandWidget {
        var widget = IslandWidget(kind: .clipboard, frame: GridRect(column: 0, row: 0, width: width, height: height),
                                  options: IslandWidgetKind.clipboard.defaultOptions)
        widget.background = background
        widget.config.count = count
        return widget
    }

    /// The rooms a widget of these cells is laid out in: on the design's cells, and on larger ones.
    private static func rooms(_ widget: IslandWidget) -> [WidgetRoom] {
        let design = WidgetZoom.designSize(span: widget.frame.size)
        return [0, 6, 12, 20].map { taller in
            WidgetRoom(outer: CGSize(width: design.width, height: design.height + taller), padding: WidgetMetrics.padding(for: widget))
        }
    }

    @Test(arguments: 1...3, [WidgetBackground.plate, .none]) func everyCountHasItsPlaces(height: Int, background: WidgetBackground) {
        for width in 3...12 {
            for count in [nil] + ClipboardLayout.rows.map(Optional.some) {
                let widget = Self.widget(width, height, count: count, background: background)
                #expect(ClipboardLayout.count(widget) >= 1)
                for whole in Self.rooms(widget) {
                    for copies in [nil, 1, 2, 5, 14] as [Int?] {
                        // Fewer were copied than it may show: the others are hidden.
                        let room = copies.map { copies in
                            whole.hiding(Set(ClipboardLayout.rows.filter { $0 > copies }.map(ElementID.clipText)))
                        } ?? whole
                        let texts = ClipboardLayout.layout(widget, room).slots.filter { $0.id.clipRow != nil && $0.id != .clipSymbol($0.id.clipRow ?? 0) }
                        let clicks = ClipboardLayout.clicks(widget, room)
                        #expect(texts.count == clicks.count, "\(width)×\(height), \(count ?? 0) set, \(copies ?? 0) copied")
                        #expect(clicks.allSatisfy { $0.width > 0 && $0.height > 0 })
                    }
                }
            }
        }
    }

    /// On one row, no more copies than its columns hold, side by side on its one line.
    @Test func oneRowIsOneLine() {
        for width in 3...12 {
            let most = ClipboardLayout.count(Self.widget(width, 1, count: nil, background: .plate))
            for count in ClipboardLayout.rows {
                let widget = Self.widget(width, 1, count: count, background: .plate)
                #expect(ClipboardLayout.count(widget) == min(count, most))
                let clicks = ClipboardLayout.clicks(widget, WidgetRoom(outer: WidgetZoom.designSize(span: widget.frame.size), padding: WidgetMetrics.padding))
                #expect(Set(clicks.map(\.minY)) == [0])
            }
        }
    }
}
