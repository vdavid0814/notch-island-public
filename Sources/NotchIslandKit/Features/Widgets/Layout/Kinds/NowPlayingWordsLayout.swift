import SwiftUI

/// Now Playing with the song's words in it (`IslandWidget.hasSongWords`): the player as it is without them, in the widget's first
/// cells, and the words at its right, a column from top to bottom as the Lyrics widget has them.
///
/// The words cost the player nothing: it is never narrower than `playerCells` cells, the size it is laid out for with its cover,
/// names, line and buttons. A widget with no room for two cells more, or one row high, has no words, and its settings do not
/// let them be switched on (`hasRoomForWords`).
nonisolated extension NowPlayingLayout {
    /// The least the player is wide, and the words beside it, in cells.
    static let playerCells = 6, wordCells = 2
    /// One row has room for the player alone.
    static let wordRows = 2

    static func hasRoomForWords(_ size: GridSize) -> Bool { size.width >= playerCells + wordCells && size.height >= wordRows }

    /// How many cells of `width` the words have: a third, and the player never less than it needs.
    static func cellsOfWords(in width: Int) -> Int { max(min(width / 3, width - playerCells), wordCells) }

    static func withSongWords(_ widget: IslandWidget, _ room: WidgetRoom) -> WidgetLayout {
        let size = room.outer, cells = widget.frame.width
        let wide = (CGFloat(cells - cellsOfWords(in: cells)) * (size.width + room.gap) / CGFloat(cells) - room.gap).rounded()
        var own = room
        own.size.width = max(wide - 2 * room.padding, 1)
        // (The widget's corners at the right are the words' own: rounder ones move nothing of the player.)
        own.corners.topTrailing = min(own.corners.topTrailing, WidgetMetrics.cornerRadius)
        own.corners.bottomTrailing = min(own.corners.bottomTrailing, WidgetMetrics.cornerRadius)
        var layout = player(widget, own)
        // Two sizes are laid out the same way where the player is (`WidgetLayout.arrangement`), and never as without the words.
        layout.arrangement += 100
        let end = size.width - (room.padding <= 2 ? 2 : 8), top = room.padding * 0.4
        // The player ends five points before `wide`. Nothing to read or to press, the words go on from the cover, or have it all.
        var start = wide + 3
        if !layout.slots.contains(where: { $0.id != .artwork }) {
            start = layout.slots.first.map { ($0.edges ?? $0.frame).maxX + room.padding + 2 * gap } ?? (room.padding <= 2 ? 2 : 10)
        }
        layout.slots.append(.drawing(.lyrics, CGRect(x: start - room.padding, y: top - room.padding, width: max(end - start, 1), height: max(size.height - 2 * top, 1))))
        return layout
    }

    /// How large the words are in `size`: as in the Lyrics widget, and no larger than the names beside them.
    static func wordPoints(in size: CGSize, isTimed: Bool) -> CGFloat { min(LyricsLayout.points(in: size, isTimed: isTimed), 14) }
}

// MARK: The widget with the words and without them

nonisolated extension IslandWidget {
    /// Now Playing with the song's words in it: as its settings have it, put away for now or not (`hidesSongWords`), and at a size
    /// with room for them. At one too small it is as without them, and has them again once it is larger.
    var hasSongWords: Bool { wantsSongWords && NowPlayingLayout.hasRoomForWords(frame.size) }

    /// They are switched on in its settings, whatever its size.
    var wantsSongWords: Bool { kind == .nowPlaying && options.contains(.lyrics) }

    /// It with the song's words, or without them. The two are laid out in two ways, and each is arranged as Customize left it
    /// (`otherArrangements`): with the words on and off again a widget arranged by hand is exactly as it was.
    func showingSongWords(_ shows: Bool) -> IslandWidget {
        guard kind == .nowPlaying, hasSongWords != shows else { return self }
        if shows, wantsSongWords || !NowPlayingLayout.hasRoomForWords(frame.size) {
            // Too small for them: switched on, and as it is without them.
            var widget = self
            widget.options.insert(.lyrics)
            return widget
        }
        // (Placed in the layouts of version 5, which knew no words: written down in today's first.)
        var widget = isLegacy ? WidgetPlacement.rebased(self, in: WidgetRoom(outer: WidgetZoom.designSize(span: frame.size), padding: WidgetMetrics.padding(for: self))) : self
        // What was left out at this size is on again before another way of arranging it says what is.
        if widget.arrangedSize == frame.size { widget.options.formUnion(widget.leftOut) }
        let figures = Set(widget.figures.map(\.id)), before = widget
        var kept = widget
        kept.keepArrangement()
        let others = widget.otherArrangements
        widget.otherArrangements = kept.arrangements
        let now = others.first { $0.size == frame.size } ?? others.first
        widget.arrangement = now ?? WidgetArrangement(size: frame.size, parts: [])
        widget.arrangements = others.filter { $0.size != now?.size }
        if now == nil {
            (widget.designSize, widget.designPoints) = (nil, nil)
            // The shapes added to it are where they are.
            for id in figures {
                (widget.offsets[id], widget.scales[id]) = (before.offsets[id], before.scales[id])
            }
            if widget.hasPlacedParts { (widget.designSize, widget.designPoints) = (before.designSize, before.designPoints) }
        }
        if shows { widget.options.insert(.lyrics) } else { widget.options.remove(.lyrics) }
        if widget.arrangedSize == frame.size { widget.options.subtract(widget.leftOut) }
        return widget
    }

    /// On `frame`, large enough for the song's words where it was too small for them, or the other way round (`landed`): arranged
    /// there as it was left at that size, with them or without.
    func landedWithOrWithoutSongWords(on frame: GridRect) -> IslandWidget {
        if hasSongWords {
            var widget = showingSongWords(false).landed(on: frame)
            widget.options.insert(.lyrics)
            if widget.arrangedLook != nil { widget.arrangedLook = widget.look }
            return widget
        }
        var widget = self
        widget.options.remove(.lyrics)
        if widget.arrangedLook != nil { widget.arrangedLook = widget.look }
        return widget.landed(on: frame).showingSongWords(true)
    }
}
