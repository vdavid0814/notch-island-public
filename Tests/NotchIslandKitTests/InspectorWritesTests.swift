import AppKit
import SwiftUI
import Testing
@testable import NotchIslandKit

extension Driven {
    /// What the inspector writes goes on top of the widget as it stands: it is not drawn again for where a line's parts are
    /// (`ElementInspector.==`), and wrote the widget it was last drawn for back over them.
    @Suite(.serialized) @MainActor struct InspectorWritesTests {
        private final class Host<Content: View>: NSHostingView<Content> {
            override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
        }

        private struct Panel: View {
            let id: WidgetID
            let editing: ElementEditing
            @Environment(AppModel.self) private var model

            var body: some View {
                if let widget = model.editedWidgets.board.widget(id) {
                    ElementInspector(widget: widget, editing: editing).equatable()
                        .buttonStyle(.glass)
                        .frame(width: WidgetCustomizeView.panelWidth, height: 760)
                        .coordinateSpace(.named(ElementEditing.space))
                }
            }
        }

        private func settle(_ host: NSView) async {
            for _ in 0..<20 {
                host.layoutSubtreeIfNeeded()
                try? await Task.sleep(for: .milliseconds(15))
            }
        }

        @Test func liningUpKeepsWhereALinesPartsWerePlaced() async throws {
            let model = AppModel(), editing = ElementEditing()
            var widget = IslandWidget(kind: .nowPlaying, frame: GridRect(column: 0, row: 0, width: 6, height: 3), options: IslandWidgetKind.nowPlaying.defaultOptions)
            widget = WidgetPlacement.rebased(widget, in: model.editedRoom(of: widget))
            model.editedWidgets.replace(with: WidgetBoard(widgets: [widget]))
            editing.selected = .progress
            let host = Host(rootView: Panel(id: widget.id, editing: editing).environment(model).environment(\.colorScheme, .dark))
            let window = NSWindow(contentRect: CGRect(x: -5000, y: -5000, width: WidgetCustomizeView.panelWidth, height: 760), styleMask: .borderless, backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            window.contentView = host
            window.orderFrontRegardless()
            defer { window.close() }
            await settle(host)

            func place(_ offset: ElementOffset) {
                model.editInPoints(widget) { widget in
                    var look = widget.progressLook(of: .progress)
                    look.barOffset = offset
                    widget.setProgressLook(look, of: .progress)
                }
            }
            // As the panel under the editor does, a step at a time.
            place(ElementOffset(x: 4, y: 0))
            await settle(host)
            place(ElementOffset(x: 12, y: 3))
            await settle(host)

            // "To the left", the first of the buttons that line a part up.
            let before = try #require(model.editedWidgets.board.widget(widget.id))
            for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
                let event = try #require(NSEvent.mouseEvent(with: type, location: CGPoint(x: 31, y: 760 - 150), modifierFlags: [],
                                                            timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil,
                                                            eventNumber: 0, clickCount: 1, pressure: 1))
                window.sendEvent(event)
                await settle(host)
            }
            let after = try #require(model.editedWidgets.board.widget(widget.id))
            #expect(before != after, "the button was not hit")
            #expect(after.progressLook(of: .progress).barOffset == ElementOffset(x: 12, y: 3))
        }
    }
}
