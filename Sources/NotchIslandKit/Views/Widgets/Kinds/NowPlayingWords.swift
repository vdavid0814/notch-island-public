import SwiftUI

/// The song's words in Now Playing (its Lyrics element): there only for a song that has them, whatever is switched on — for a
/// video or a podcast the widget is as it is without them.
struct NowPlayingWordsState: Equatable {
    /// They have their room now.
    var isShown = false
    /// A double click on the title puts them away or brings them back. Never where they are off in the widget's settings:
    /// nothing says there that there could be any.
    var canSwitch = false

    /// `isOn`: the widget's own switch, in its settings. `isHidden`: put away for now. `canAsk`: what plays can be looked up
    /// (`LyricsQuery.answer`).
    init(isOn: Bool, isHidden: Bool, canAsk: Bool, _ state: LyricsCenter.State, hadWords: Bool) {
        guard isOn, canAsk else { return }
        switch state {
        case .found(.timed), .found(.plain): (isShown, canSwitch) = (!isHidden, true)
        // Not known yet: as it was with the last song.
        case .idle, .searching: (isShown, canSwitch) = (!isHidden && hadWords, true)
        // Turned on here and off in Settings: their room says so.
        case .off: (isShown, canSwitch) = (!isHidden, true)
        case .unreachable: canSwitch = true
        case .missing, .browser, .notASong, .found(.instrumental): break
        }
    }

    private init(isShown: Bool) { self.isShown = isShown }

    /// For `item` in `widget`; in a picture, and in the settings, they are there where they are switched on.
    @MainActor static func now(_ widget: IslandWidget, _ item: NowPlayingItem?, _ model: AppModel, isPicture: Bool) -> NowPlayingWordsState {
        // (Switched off, or too small for them, nothing of the song is looked at.)
        guard let item, widget.hasSongWords else { return NowPlayingWordsState(isShown: false) }
        if isPicture { return NowPlayingWordsState(isShown: true) }
        let lyrics = model.lyrics
        var canAsk = lyrics.isDemo
        if case .ask = LyricsQuery.answer(for: item, inBrowsers: model.preferences.lyrics.inBrowsers) { canAsk = true }
        return NowPlayingWordsState(isOn: true, isHidden: widget.hidesSongWords, canAsk: canAsk, lyrics.state, hadWords: lyrics.hadWords)
    }
}

/// The words themselves, in their room. The only one that goes by the line being sung: the widget round it is not drawn again
/// for that.
struct NowPlayingWords: View {
    let size: CGSize
    let isPicture: Bool

    @Environment(AppModel.self) private var model
    @Environment(\.isElementEditing) private var isEditing

    var body: some View {
        if isPicture {
            words(LyricsDemo.lines.map(\.text), timed: LyricsDemo.lines, at: LyricsDemo.picture)
        } else {
            let lyrics = model.lyrics
            switch lyrics.state {
            case .found(.timed(let lines)): words(lines.map(\.text), timed: lines, at: lyrics.moment) { lyrics.jump(to: $0) }
            case .found(.plain(let lines)): words(lines, at: nil)
            case .off: turnOn
            default:
                ListEmpty(room: WidgetRoom(size: size, padding: LayoutKit.textInset), symbol: "quote.bubble",
                          wordings: [String(localized: "Looking for the lyrics…"), String(localized: "Looking…")])
            }
        }
    }

    private func words(_ lines: [String], timed: [Lyrics.Line] = [], at moment: LyricsMoment?, pick: ((Int) -> Void)? = nil) -> some View {
        SongWords(size: size, lines: lines, timed: timed, moment: moment, isPicture: isPicture,
                  points: NowPlayingLayout.wordPoints(in: size, isTimed: moment != nil), pick: pick)
    }

    /// Lyrics are off in Settings, where it is said what is sent for them.
    private var turnOn: some View {
        let wordings = [String(localized: "Click to turn on lyrics"), String(localized: "Turn on lyrics")]
        return Button { if !isEditing { model.controller.openSettings(pane: .activities) } } label: {
            ListEmpty(room: WidgetRoom(size: size, padding: LayoutKit.textInset), symbol: "quote.bubble", wordings: wordings)
                .contentShape(.rect)
        }
        .buttonStyle(WidgetButtonPress())
        .help("Shows what is sent to find them")
    }
}

/// The title and the artist: a double click puts the words away and brings them back, where they are switched on in the
/// widget's settings (`NowPlayingWordsState.canSwitch`). That it does is told by a small mark after the last of
/// the letters, faint until the pointer is on them, and only where there is room for it: it moves nothing.
struct SongWordsSwitch: ViewModifier {
    let part: PlacedPart
    /// The text as it is shown; nil: the mark is not at this one.
    let marked: String?
    let state: NowPlayingWordsState
    /// The whole title, where not all of it is shown.
    let title: String?
    let action: () -> Void

    @State private var isPointedAt = false

    func body(content: Content) -> some View {
        if state.canSwitch {
            let says = state.isShown ? String(localized: "Double-click to hide the lyrics") : String(localized: "Double-click to show the lyrics")
            content
                .overlay(alignment: .topLeading) { mark }
                .contentShape(.rect)
                .onHover { isPointedAt = $0 }
                .onTapGesture(count: 2, perform: action)
                .help([title, says].compactMap { $0 }.joined(separator: "\n"))
                .accessibilityAction(named: Text(verbatim: state.isShown ? String(localized: "Hide Lyrics") : String(localized: "Show Lyrics")), action)
        } else {
            content.help(title ?? "")
        }
    }

    @ViewBuilder private var mark: some View {
        if let marked, let place = Self.place(part, marked) {
            // With the words there it has said what it has to: only under the pointer.
            Image(systemName: state.isShown ? "quote.bubble.fill" : "quote.bubble")
                .font(.system(size: place.width * 0.86, weight: .semibold))
                .foregroundStyle(.secondary)
                .opacity(isPointedAt ? 0.95 : state.isShown ? 0 : 0.4)
                .frame(width: place.width, height: place.height)
                .offset(x: place.minX, y: place.minY)
                .animation(.easeOut(duration: 0.16), value: isPointedAt)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    /// Where the mark is in `part`: after the last line's letters, on their middle; nil: no room.
    static func place(_ part: PlacedPart, _ text: String) -> CGRect? {
        let fitted = WidgetText.fitted(part, text: text)
        guard let line = fitted.lines.last, !line.isCut else { return nil }
        let side = min(max(fitted.points * 0.68, 7.5), 11).rounded(), x = line.x + line.width + max(fitted.points * 0.32, 3.5)
        guard x + side <= part.frame.width else { return nil }
        return CGRect(x: x, y: line.baseline - fitted.points * 0.35 - side / 2, width: side, height: side)
    }
}
