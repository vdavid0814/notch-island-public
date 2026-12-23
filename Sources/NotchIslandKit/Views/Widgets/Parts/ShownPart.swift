import SwiftUI

/// What a part shows as it is drawn now: the editor outlines a text by the letters it reads, its panels
/// name and enlarge a button as the widget draws it.
nonisolated enum ShownPart: Equatable, Sendable {
    /// `part`: the text as placed, with the widest it comes to read (its letters are sized for that);
    /// `points`: the size they are set at.
    case text(String, part: PlacedPart, points: CGFloat)
    /// `part`: the button as drawn — in a ring or a dial, the one inside it (`PlacedPart.isInner`).
    /// `icon`: its symbol's edges, in the button's own frame.
    case button(symbol: String, part: PlacedPart, icon: CGRect)

    /// The largest size a text drawn inside a part (a line's times, a dial's value, a grid's numbers) gets in the
    /// room it has there, in whole points: set larger, it is drawn at this.
    @MainActor var most: Double? {
        guard case .text(let text, let part, _) = self, let slot = part.text else { return nil }
        return [text, slot.widest].compactMap { $0 }
            .map { Double(TextFit.most($0, in: part.isBox ? part.frame.size : part.slot.frame.size, style: part.style, slot: slot, isBox: part.isBox)) }
            .min()?.rounded(.down)
    }
}

/// A widget as Customize's editor draws it, told by the widget itself (`ShownWidgetKey`): nothing has to
/// work out again what each kind would show, or which of its parts have nothing to show now.
nonisolated struct ShownWidget: Equatable, Sendable {
    /// The room its parts were laid out in.
    var room: WidgetRoom?
    var parts: [ElementID: ShownPart] = [:]
}

struct ShownWidgetKey: PreferenceKey {
    static var defaultValue: ShownWidget { ShownWidget() }

    static func reduce(value: inout ShownWidget, nextValue: () -> ShownWidget) {
        let next = nextValue()
        value.room = next.room ?? value.room
        value.parts.merge(next.parts) { $1 }
    }
}

extension View {
    /// Told only while Customize edits the widget (`isElementEditing`): on the island nothing listens.
    @ViewBuilder func shows(_ shown: @autoclosure () -> ShownPart, as id: ElementID, isEditing: Bool) -> some View {
        if isEditing { preference(key: ShownWidgetKey.self, value: ShownWidget(parts: [id: shown()])) } else { self }
    }

    @ViewBuilder func shows(_ room: WidgetRoom, isEditing: Bool) -> some View {
        if isEditing { transformPreference(ShownWidgetKey.self) { $0.room = room } } else { self }
    }
}
