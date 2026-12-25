import SwiftUI

/// Live Activities ▸ Lyrics ▸ Under the notch: the Now Playing pill with the line being sung on a row under it, as low and as
/// wide as with a new track's title (`TrackTitleBanner`); between the two the island does not move. In a rest it is the pill.
struct LyricsCompact: View {
    let split: NotchSplit
    let glyphSide: CGFloat

    @Environment(AppModel.self) private var model

    var body: some View {
        let layout = model.layout, line = model.lyrics.underNotch, row = layout.lyricsRow
        VStack(spacing: 0) {
            NowPlayingCompact(split: split, height: layout.notch.height, glyphSide: glyphSide)
                .frame(width: layout.size(for: .compact(.nowPlaying)).width)
            LyricLine(line: line, clock: model.lyrics.clock, points: layout.lyricsFont, color: .white)
                .padding(.horizontal, IslandLayout.trackTitleSideInset * layout.trackTitleSize)
                .frame(height: row - (row * 0.12).rounded())
                .frame(height: row, alignment: .top)
                .accessibilityLabel(Text(verbatim: line?.text ?? ""))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}

nonisolated extension IslandLayout {
    /// The line sung under the notch: its row and its letters, times New Track's size as the title is.
    var lyricsRow: CGFloat { (Self.trackTitleRowHeight * trackTitleSize).rounded() }
    var lyricsFont: CGFloat { (13 * trackTitleSize * 2).rounded() / 2 }

    var lyricsSize: CGSize {
        let pill = size(for: .compact(.nowPlaying))
        let widest = screen == .zero ? CGFloat.greatestFiniteMagnitude : screen.width - 2 * Self.settingsSideMargin
        return CGSize(width: min((pill.width + 2 * Self.trackTitleWidening * trackTitleSize).rounded(), widest), height: notch.height + lyricsRow)
    }
}
