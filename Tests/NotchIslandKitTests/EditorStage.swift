import AppKit
import SwiftUI
import Testing
@testable import NotchIslandKit

/// Tests that drive an `EditorStage`: one after another, a gesture in one window is lost to one in another. They run only
/// with NI_DRIVE set, in a process of their own: other suites that click in a window lose clicks beside them.
@Suite(.serialized, .enabled(if: ProcessInfo.processInfo.environment["NI_DRIVE"] != nil)) @MainActor enum Driven {}

/// Customize's editor and the panel under it in a window that is never shown, driven by mouse events and keys of its
/// own: what a drag of so many points writes, and what is drawn then.
@MainActor final class EditorStage {
    let model = AppModel()
    let editing = ElementEditing()
    let id: WidgetID
    let window: NSWindow
    let host: NSView
    static let size = CGSize(width: 720, height: 700)
    static let editorHeight: CGFloat = 440

    /// Where the panel under the editor shows what is inside a line, from its picture's corner.
    final class Inner { var frames: [InnerPart: CGRect] = [:] }
    let inner = Inner()
    static let innerCorner = CGPoint(x: 16, y: editorHeight + 10 + 16)

    struct Host: View {
        let id: WidgetID
        let editing: ElementEditing
        let inner: Inner
        @Environment(AppModel.self) var model

        var body: some View {
            if let widget = model.editedWidgets.board.widget(id) {
                VStack(spacing: 10) {
                    GeometryReader { proxy in
                        let natural = model.editedSize(of: widget)
                        let scale = min((proxy.size.width - 80) / natural.width, (proxy.size.height - 80) / natural.height, 4)
                        WidgetElementEditor(widget: widget, natural: natural, scale: scale, isIn: true, editing: editing)
                    }
                    .frame(height: EditorStage.editorHeight)
                    .background(Color.black)
                    CustomizeBand(widget: widget, editing: editing)
                        .onPreferenceChange(InnerPartFramesKey.self) { inner.frames = $0 }
                    .frame(height: 250)
                    .background(Color.black)
                }
                .onChange(of: model.editedWidgets.board.widget(id)) { old, new in
                    if let old, let new, old.id == new.id { editing.record(old, new) }
                }
                .onChange(of: editing.selected) { editing.innerPart = nil }
            }
        }
    }

    init(_ widget: IslandWidget) {
        id = widget.id
        model.editedWidgets.replace(with: WidgetBoard(widgets: [widget]))
        host = NSHostingView(rootView: Host(id: widget.id, editing: editing, inner: inner).environment(model)
            .environment(\.locale, Locale(identifier: "en_US@hours=h23")).environment(\.colorScheme, .dark)
            .frame(width: Self.size.width, height: Self.size.height))
        window = NSWindow(contentRect: CGRect(origin: CGPoint(x: -5000, y: -5000), size: Self.size), styleMask: .borderless, backing: .buffered, defer: false)
        window.appearance = NSAppearance(named: .darkAqua)
        window.contentView = host
        window.alphaValue = 0
        window.ignoresMouseEvents = true
        window.orderFrontRegardless()
    }

    convenience init(_ kind: IslandWidgetKind, _ width: Int, _ height: Int, plus: Set<ElementID> = [], change: (inout IslandWidget) -> Void = { _ in }) {
        var widget = IslandWidget(kind: kind, frame: GridRect(column: 0, row: 0, width: width, height: height), options: kind.defaultOptions.union(plus))
        change(&widget)
        widget.sanitize()
        self.init(widget)
    }

    var widget: IslandWidget { model.editedWidgets.board.widget(id)! }
    var edited: EditedParts { editing.edited(widget, in: model) }
    var natural: CGSize { model.editedSize(of: widget) }
    var scale: CGFloat { min((Self.size.width - 80) / natural.width, (Self.editorHeight - 80) / natural.height, 4) }
    var origin: CGPoint { CGPoint(x: (Self.size.width - natural.width * scale) / 2, y: (Self.editorHeight - natural.height * scale) / 2) }

    func settle(_ milliseconds: Int = 40) async {
        host.layoutSubtreeIfNeeded()
        try? await Task.sleep(for: .milliseconds(milliseconds))
        host.layoutSubtreeIfNeeded()
    }

    /// `point` in the widget's own points, in the editor's.
    func onStage(_ point: CGPoint) -> CGPoint { CGPoint(x: origin.x + point.x * scale, y: origin.y + point.y * scale) }

    func send(_ type: NSEvent.EventType, _ point: CGPoint) {
        let event = NSEvent.mouseEvent(with: type, location: CGPoint(x: point.x, y: Self.size.height - point.y), modifierFlags: [],
                                       timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil,
                                       eventNumber: 0, clickCount: 1, pressure: 1)!
        window.sendEvent(event)
    }

    func key(_ characters: String, _ code: UInt16, _ modifiers: NSEvent.ModifierFlags) {
        for type in [NSEvent.EventType.keyDown, .keyUp] {
            window.sendEvent(NSEvent.keyEvent(with: type, location: .zero, modifierFlags: modifiers, timestamp: ProcessInfo.processInfo.systemUptime,
                                              windowNumber: window.windowNumber, context: nil, characters: characters, charactersIgnoringModifiers: characters,
                                              isARepeat: false, keyCode: code)!)
        }
    }

    /// Pressed at `from` (the editor's points), taken to each of `to` in turn, let go.
    func drag(from: CGPoint, to: [CGPoint], step: () -> Void = {}) async {
        send(.leftMouseDown, from)
        await settle(20)
        step()
        for point in to {
            send(.leftMouseDragged, point)
            await settle(30)
            step()
        }
        send(.leftMouseUp, to.last ?? from)
        await settle()
    }

    func click(_ point: CGPoint) async { await drag(from: point, to: []) }

    /// A part's middle, or a handle's place, in the editor.
    func middle(_ id: ElementID) -> CGPoint { let frame = editing.parts[id]!; return onStage(CGPoint(x: frame.midX, y: frame.midY)) }
    func place(_ handle: ResizeHandle, of id: ElementID) -> CGPoint { onStage(handle.position(on: editing.parts[id]!)) }

    /// Moved by `by` of the widget's points in `steps` steps.
    func path(_ from: CGPoint, by: CGSize, steps: Int = 6) -> [CGPoint] {
        (1...steps).map { CGPoint(x: from.x + by.width * scale * CGFloat($0) / CGFloat(steps), y: from.y + by.height * scale * CGFloat($0) / CGFloat(steps)) }
    }

    func picture(_ name: String) throws {
        let rep = try #require(host.bitmapImageRepForCachingDisplay(in: host.bounds))
        host.cacheDisplay(in: host.bounds, to: rep)
        try #require(rep.representation(using: .png, properties: [:])).write(to: URL(fileURLWithPath: name))
    }
}
