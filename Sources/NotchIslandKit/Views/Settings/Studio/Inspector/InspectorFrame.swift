import SwiftUI

/// Where parts are and how large: the inspector's first section for every sort of part, and all of it for
/// several picked together.
extension ElementInspector {
    /// Its size and place, lined up with the widget; its size copied from and to another part, and put back.
    @ViewBuilder func frame(_ id: ElementID) -> some View {
        if widget.isFixed(id) {
            InspectorSection("Frame", caption: "At this size the part is the whole widget. Make the widget larger to move or size it.") {}
        } else {
            InspectorSection("Frame") {
                InspectorLive {
                    // As the editor's handles have it, a drag's steps included.
                    let drawn = editing.parts[id]
                    FrameNumbers(part: id, values: [("W", drawn?.width, { width in place { $0.sizing(id, width: width) } }),
                                                    ("H", drawn?.height, { height in place { $0.sizing(id, height: height) } }),
                                                    ("X", drawn?.minX, { x in place { $0.placing(id, x: x) } }), ("Y", drawn?.minY, { y in place { $0.placing(id, y: y) } })])
                        .disabled(drawn == nil)
                }
                AlignBar { edge in place { $0.aligning([id], to: edge) } }
            } actions: {
                InspectorLive { frameActions(id) }
            }
        }
    }

    @ViewBuilder private func frameActions(_ id: ElementID) -> some View {
        let size = editing.parts[id]?.size
        if widget.isMoved(id) {
            InspectorAction("Put Back", "arrow.uturn.backward", help: "Put it back where the widget has it, at its own size; its look stays") {
                model.editedWidgets.update(widget.id) { $0.putBack(id) }
            }
        }
        InspectorAction("Copy Size", "doc.on.doc", help: "Copy this part's size, to give another part") { editing.copiedSize = size }
            .disabled(size == nil)
        InspectorAction("Paste Size", "doc.on.clipboard",
                        help: editing.copiedSize.map { "Make this part \(Self.points($0.width)) × \(Self.points($0.height))" } ?? "Copy a part's size first") {
            guard let copied = editing.copiedSize else { return }
            place { $0.sizing(id, width: copied.width, height: copied.height) }
        }
        .disabled(editing.copiedSize == nil || size == nil || editing.copiedSize == size)
    }

    /// A length to a tenth, without a trailing ".0".
    static func points(_ value: CGFloat) -> String {
        Double(value).formatted(.number.precision(.fractionLength(0...1)))
    }

    // MARK: Parts picked together

    /// Two or more parts picked with ⌘-click: lined up with each other, one size for all of them, Delete.
    @ViewBuilder func groupSettings(_ group: Set<ElementID>) -> some View {
        let ids = widget.movableElements.filter(group.contains)
        let frames = ids.compactMap { editing.parts[$0] }
        InspectorHeader(title: String(localized: "\(group.count) Parts"), sort: "Picked together") {
            Image(systemName: "square.on.square.dashed")
        } action: {
            Button("Delete", role: .destructive) {
                withAnimation(.spring(duration: 0.35, bounce: 0.12)) {
                    model.editedWidgets.update(widget.id) { $0.delete(group) }
                }
                editing.selected = nil
                editing.group = []
            }
            .help("Shapes go; the other parts are switched off (their switches bring them back)")
        }
        StudioDivider()
        InspectorSection("Line Up", caption: "With each other. ⌘-click a part to pick it or let it go.") {
            AlignBar { edge in place { $0.aligning(group, to: edge) } }
        }
        StudioDivider()
        InspectorSection("Size", caption: "One size for all of them, each from its own top-left corner.") {
            FrameNumbers(part: ids, values: [("W", Self.shared(frames.map(\.width)), { new in place { edited in ids.reduce(edited) { $0.sizing($1, width: new) } } }),
                                             ("H", Self.shared(frames.map(\.height)), { new in place { edited in ids.reduce(edited) { $0.sizing($1, height: new) } } })])
                .disabled(frames.isEmpty)
        }
    }

    /// The number all of them have, or none.
    private static func shared(_ values: [CGFloat]) -> CGFloat? {
        Set(values.map { $0.rounded() }).count == 1 ? values.first : nil
    }
}

/// Six buttons in a capsule that line parts up: left, middle and right, then top, middle and bottom.
struct AlignBar: View {
    let align: (EditedParts.Edge) -> Void
    @State private var latest = LatestAction<EditedParts.Edge>()

    var body: some View { AlignButtons(align: latest.following(align)).equatable() }
}

private struct AlignButtons: View, Equatable {
    let align: LatestAction<EditedParts.Edge>

    nonisolated static func == (old: AlignButtons, new: AlignButtons) -> Bool { true }

    var body: some View {
        HStack(spacing: 0) {
            ForEach(EditedParts.Edge.allCases, id: \.self) { edge in
                if edge == .top {
                    Rectangle().fill(Color.white.opacity(0.14)).frame(width: 1, height: 14)
                }
                AlignButton(edge: edge) { withAnimation(.spring(duration: 0.35, bounce: 0.12)) { align(edge) } }
            }
        }
        .frame(height: 26)
        .background(Color.white.opacity(0.06), in: .capsule)
        .overlay { Capsule().strokeBorder(SettingsPalette.cardStroke) }
    }
}

private struct AlignButton: View {
    let edge: EditedParts.Edge
    let action: () -> Void
    @State private var isHovering = false

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 12))
                .foregroundStyle(isHovering ? AnyShapeStyle(.primary) : AnyShapeStyle(SettingsPalette.secondary))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { isHovering = $0 }
        .help(title)
        .accessibilityLabel(Text(title))
    }

    private var symbol: String {
        switch edge {
        case .left: "align.horizontal.left"
        case .centre: "align.horizontal.center"
        case .right: "align.horizontal.right"
        case .top: "align.vertical.top"
        case .middle: "align.vertical.center"
        case .bottom: "align.vertical.bottom"
        }
    }

    private var title: LocalizedStringKey {
        switch edge {
        case .left: "To the left"
        case .centre: "To the middle, across"
        case .right: "To the right"
        case .top: "To the top"
        case .middle: "To the middle, up and down"
        case .bottom: "To the bottom"
        }
    }
}
