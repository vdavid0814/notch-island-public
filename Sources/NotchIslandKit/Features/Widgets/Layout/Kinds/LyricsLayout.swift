import SwiftUI

/// Lyrics: the words alone, from the widget's top to its bottom, where they go under its edges; on one row of the board the
/// line being sung.
nonisolated enum LyricsLayout {
    static func layout(_ widget: IslandWidget, _ room: WidgetRoom) -> WidgetLayout {
        // (Two cells wide the letters go nearer the edge: a word more on a row.)
        let margin = room.width < 92 && !room.isRow ? min(8 - room.padding, room.textMargin) : room.textMargin, width = max(room.width - 2 * margin, 1)
        // (Letters go to the very edge, softly: the padding over them would cut a line in two.)
        let over = room.isRow ? 0 : room.padding * 0.6
        return WidgetLayout(slots: [.drawing(.lyrics, CGRect(x: margin, y: -over, width: width, height: max(room.height + 2 * over, 1)))])
    }

    /// How large the words are in `size`: in a low widget or a narrow one smaller.
    static func points(in size: CGSize, isTimed: Bool) -> CGFloat {
        let own = min(size.height * 0.125, size.width * 0.072)
        // (Two cells wide a little smaller still: a word more on each row.)
        let least = size.width < 92 ? 11.5 : isTimed ? 12.5 : 11.5
        return (min(max(isTimed ? own : own * 0.78, least), isTimed ? 24 : 17) * 2).rounded() / 2
    }
}
