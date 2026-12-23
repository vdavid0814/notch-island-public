import Foundation

/// Two texts that share one room by how long each is (Now Playing's title and artist, `NowPlayingLayout`) — until one of
/// them is moved or sized in Customize. Both have a box of their own then, the same with every song.
///
/// Nothing leaps as they get those: the editor gives each the box it was seen in (`EditedParts.taking`). The one it gave the
/// other text is marked (`held`), so it is no one's setting: it is not shown as one, and goes with the last thing that was
/// placed by hand (`rejoin`).
nonisolated extension IslandWidget {
    /// The texts that share their room.
    var sharingTexts: [ElementID] { kind == .nowPlaying ? [.trackInfo, .artist] : [] }

    /// A text with a place of its own, not by how long it is.
    func isSetApart(_ text: ElementID) -> Bool {
        let style = textStyle(of: text)
        guard sharingTexts.contains(text) else { return offsets[text] != nil || style.isPlaced || style.overflow == .truncate }
        return offsets[text] != nil || style.box != nil
    }

    /// The box the editor gave `text` gone.
    mutating func letGo(_ text: ElementID) {
        guard held.remove(text) != nil else { return }
        offsets[text] = nil
        var style = textStyle(of: text)
        style.box = nil
        setTextStyle(style, of: text)
    }

    /// Neither text is placed by hand any more: they share their room again.
    mutating func rejoin() {
        guard !held.isEmpty, !sharingTexts.contains(where: { !held.contains($0) && isSetApart($0) }) else { return }
        held.forEach { letGo($0) }
    }
}
