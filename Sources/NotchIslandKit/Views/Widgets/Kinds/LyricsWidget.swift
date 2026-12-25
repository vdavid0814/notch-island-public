import SwiftUI

/// Lyrics: the words of the song that plays, the line being sung in its place (`LyricsCenter`). A click on a line plays from
/// there. Until Lyrics is turned on it is a button that opens its settings, where it says what is sent for them.
struct LyricsWidget: View {
    let widget: IslandWidget
    let room: WidgetRoom

    @Environment(AppModel.self) private var model
    @Environment(\.isWidgetPreview) private var isPreview
    @Environment(\.isWidgetSample) private var isSample
    @Environment(\.isElementEditing) private var isEditing
    @Environment(\.widgetRenderMode) private var renderMode

    var body: some View {
        let isPicture = isPicture
        WidgetCanvas(widget: widget, room: room) { part in
            if isPicture {
                words(part, LyricsDemo.lines.map(\.text), timed: LyricsDemo.lines, at: LyricsDemo.picture)
            } else {
                live(part)
            }
        }
        .whileShown {
            if !isPicture { model.lyrics.acquire() }
        } stop: {
            if !isPicture { model.lyrics.release() }
        }
    }

    /// Drawn as a picture, with the made-up words.
    private var isPicture: Bool { isPreview || isSample || isEditing || renderMode == .canvas }

    @ViewBuilder private func live(_ part: PlacedPart) -> some View {
        let lyrics = model.lyrics
        switch lyrics.state {
        case .found(.timed(let lines)):
            // (Without the player's place in the song, the words alone.)
            words(part, lines.map(\.text), timed: lines, at: lyrics.moment) { line in
                lyrics.jump(to: line)
            }
        case .found(.plain(let lines)):
            words(part, lines, at: nil)
        case .off:
            note(part, "quote.bubble", [String(localized: "Click to turn on lyrics"), String(localized: "Turn on lyrics")], help: "Shows what is sent to find them") { openSettings() }
        case .browser:
            note(part, "quote.bubble", [String(localized: "Off for what plays in a browser"), String(localized: "Off for browsers")], help: "Lyrics settings") { openSettings() }
        case .unreachable:
            note(part, "wifi.exclamationmark", [String(localized: "No answer. Click to try again"), String(localized: "No answer. Try again"), String(localized: "Try again")], help: "Asks for the lyrics again") { lyrics.tryAgain() }
        case .searching:
            note(part, "quote.bubble", [String(localized: "Looking for the lyrics…"), String(localized: "Looking…")])
        case .found(.instrumental):
            note(part, "music.note", [String(localized: "Instrumental")])
        case .missing:
            note(part, "quote.bubble", [String(localized: "No lyrics for this song"), String(localized: "No lyrics")])
        case .notASong:
            note(part, "quote.bubble", [String(localized: "Only songs have lyrics"), String(localized: "No lyrics")])
        case .idle:
            note(part, "quote.bubble", model.media.item == nil ? [String(localized: "Lyrics appear as a song plays"), String(localized: "Nothing playing")]
                : [String(localized: "Looking for the lyrics…"), String(localized: "Looking…")])
        }
    }

    @ViewBuilder private func words(_ part: PlacedPart, _ lines: [String], timed: [Lyrics.Line] = [], at moment: LyricsMoment?, pick: ((Int) -> Void)? = nil) -> some View {
        let isOneLine = part.frame.height < SongWords.leastList
        if isOneLine, !isPicture, moment == nil {
            // Without times, that there are words is all there is to say on one row.
            note(part, "quote.bubble", [String(localized: "Make this larger to read the lyrics"), String(localized: "Make this larger")])
        } else {
            SongWords(size: part.frame.size, lines: lines, timed: timed, moment: moment, isPicture: isPicture, isOneLine: isOneLine, pick: pick)
        }
    }

    @ViewBuilder private func note(_ part: PlacedPart, _ symbol: String, _ wordings: [String], help: LocalizedStringKey = "", action: (() -> Void)? = nil) -> some View {
        let empty = ListEmpty(room: WidgetRoom(size: part.frame.size, padding: LayoutKit.textInset), symbol: symbol, wordings: wordings)
        if let action {
            Button { if !isEditing { action() } } label: { empty.contentShape(.rect) }
                .buttonStyle(WidgetButtonPress())
                .help(help)
        } else {
            empty
        }
    }

    private func openSettings() { model.controller.openSettings(pane: .activities) }
}
