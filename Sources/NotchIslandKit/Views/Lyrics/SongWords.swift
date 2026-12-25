import SwiftUI

/// The words of a song in `size`: the list with the line being sung in its place, or, on one row, that line alone. Lyrics draws
/// them, and Now Playing with its words on (`NowPlayingWords`).
struct SongWords: View {
    let size: CGSize
    let lines: [String]
    /// The lines with their times; empty without them.
    var timed: [Lyrics.Line] = []
    /// Where the song is in them; nil without times, or without the player's place in the song.
    var moment: LyricsMoment?
    /// Drawn as a picture, no layers: where nothing plays, and in the pictures of the app.
    var isPicture = false
    /// The line being sung alone, for there is room for no more.
    var isOneLine = false
    /// How large the words are; what Lyrics has them at in this room without it.
    var points: CGFloat?
    var pick: ((Int) -> Void)?

    @Environment(AppModel.self) private var model

    /// Lyrics has one line where it is lower than this.
    static let leastList: CGFloat = 44

    var body: some View {
        if isOneLine {
            line
        } else {
            let wide = CGSize(width: size.width + 2 * LyricsScrollView.margin, height: size.height), points = points ?? LyricsLayout.points(in: size, isTimed: moment != nil)
            Group {
                if isPicture {
                    LyricsStill(lines: lines, moment: moment, points: points, size: wide)
                } else {
                    LyricsList(lines: lines, timed: timed, clock: model.lyrics.clock, moment: moment, points: points, onPick: pick)
                }
            }
            .frame(width: wide.width, height: wide.height)
            .padding(.horizontal, -LyricsScrollView.margin)
        }
    }

    @ViewBuilder private var line: some View {
        let points = min(max(size.height * 0.5, 11), 16), sung = moment?.current.flatMap { timed.indices.contains($0) ? timed[$0] : nil }
        if isPicture {
            let line = Text(verbatim: sung?.text ?? "♪").font(.system(size: points, weight: .semibold)).lineLimit(1)
            ViewThatFits(in: .horizontal) {
                line
                // One too long goes under the edge, as it does before it glides.
                line.fixedSize().frame(width: size.width, alignment: .leading)
                    .mask(LinearGradient(stops: [.init(color: .black, location: 0.86), .init(color: .clear, location: 1)], startPoint: .leading, endPoint: .trailing))
            }
            .frame(width: size.width, height: size.height, alignment: .leading)
        } else {
            LyricLine(line: sung, rest: "♪", clock: model.lyrics.clock, points: points, color: NSColor(.primary), isLeading: true)
                .frame(width: size.width, height: size.height)
                .accessibilityLabel(Text(verbatim: sung?.text ?? "♪"))
        }
    }
}
