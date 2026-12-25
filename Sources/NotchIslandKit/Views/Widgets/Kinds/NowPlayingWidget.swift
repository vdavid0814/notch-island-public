import SwiftUI

/// Now Playing: the cover, the title and the artist, the playback line and the buttons, on one row or in
/// a column beside the cover (`NowPlayingLayout`), the title and the artist as large as the song lets them be (`SongTexts`).
/// Every part can be moved, sized and styled in Customize.
struct NowPlayingWidget: View {
    let widget: IslandWidget
    let room: WidgetRoom

    @Environment(AppModel.self) private var model
    @Environment(\.widgetRenderMode) private var renderMode
    @Environment(\.isElementEditing) private var isEditing
    @Environment(\.isWidgetSample) private var isSample
    @Environment(\.isWidgetPreview) private var isPreview
    @Environment(\.widgetSampleSong) private var sampleSong

    var body: some View {
        let media = model.media, isPicture = isPreview || isSample || isEditing || renderMode == .canvas
        // In the editor, a track even while none plays: every part is there to be moved.
        let item = isSample ? sampleSong ?? SampleSong.item : media.item ?? (isEditing ? Self.sample : nil)
        // Nothing plays: the song last played in Music, offered again (General ▸ Listen Again).
        let again = item == nil ? Self.listenAgain(model) : nil
        // Nothing to name, neither playing nor to hear again: the widget's own words, shorter where there is less room.
        let isEmpty = item == nil && again == nil
        let whole = Self.title(item, again: again), artist = Self.subtitle(item, again: again)
        // The song's words, where they are switched on and there are any: else it is laid out and arranged as without them.
        let words = NowPlayingWordsState.now(self.widget, item, model, isPicture: isPicture), now = self.widget.showingSongWords(words.isShown)
        let free = item == nil ? Self.idleRoom(room, again: again != nil) : room, widget = item == nil ? Self.idle(now, in: free) : now
        let told = SongTexts.fit(whole, artist: artist, of: widget, in: free, keepsParts: isEditing), title = told.song?.title ?? whole
        WidgetCanvas(widget: widget, room: told) { part in
            switch part.id {
            case .artwork: artwork(part)
            case .trackInfo:
                WidgetText(part: part, text: title, shorter: isEmpty ? [String(localized: "Not Playing")] : [])
                    .modifier(SongWordsSwitch(part: part, marked: title, state: words, title: title == whole ? nil : whole) { switchWords() })
            case .artist:
                let artist = told.song?.artist ?? artist
                WidgetText(part: part, text: artist, shorter: isEmpty ? [String(localized: "Play some music."), String(localized: "Play music")] : [])
                    .modifier(SongWordsSwitch(part: part, marked: marksArtist(words, title, widget, told) ? artist : nil, state: words, title: nil) { switchWords() })
            case .lyrics: NowPlayingWords(size: part.frame.size, isPicture: isPicture)
            case .progress:
                if let item {
                    PlaybackScrubber(clock: isSample ? SampleSong.clock : media.clock, duration: item.duration, isPlaying: media.isPlaying,
                                     track: item.title + "\n" + item.artist, look: part.line,
                                     elapsedStyle: part.texts[.elapsedTime], remainingStyle: part.texts[.remainingTime])
                }
            default:
                if item != nil {
                    button(part, media)
                } else if part.id == .playbackButtons {
                    idle(part, media, again)
                }
            }
        }
        .animation(Motion.content, value: words.isShown)
        .whileShown { if renderMode == .live { withoutAnimation { media.refreshPosition() } } }
        // Looked for only while they are switched on and seen.
        .background { if self.widget.hasSongWords, !self.widget.hidesSongWords, !isPicture { Color.clear.whileShown { model.lyrics.acquire() } stop: { model.lyrics.release() } } }
        .task(id: again?.title) { if again != nil { media.loadListenAgainCover() } }
    }

    /// A double click on the title: the words put away, or there again; asked for again where there was no answer. Only while they
    /// are switched on in the widget's settings, where it changes nothing.
    private func switchWords() {
        let isLost = model.lyrics.state == .unreachable
        if isLost { model.lyrics.tryAgain() }
        guard !isLost || widget.hidesSongWords else { return }
        let store = model.boards.store(containing: widget.id) ?? model.widgets
        withAnimation(Motion.content) { store.updateOutsideHistory(widget.id) { $0.hidesSongWords.toggle() } }
    }

    /// The mark for that is after the artist, where the title leaves it no room.
    private func marksArtist(_ words: NowPlayingWordsState, _ title: String, _ widget: IslandWidget, _ room: WidgetRoom) -> Bool {
        guard words.canSwitch else { return false }
        return WidgetPlacement.parts(of: widget, in: room).first { $0.id == .trackInfo }.map { SongWordsSwitch.place($0, title) == nil } ?? true
    }

    /// The parts there only with a track: without one, Listen Again and Open Music take their room.
    static let playingParts: Set<ElementID> = [.progress, .seekBackButton, .previousButton, .nextButton, .seekForwardButton]

    /// The room without a track; `again`, with Listen Again's words in it: as wide as its small button is.
    static func idleRoom(_ room: WidgetRoom, again: Bool) -> WidgetRoom {
        var room = room.hiding(playingParts)
        if again { room.words[.playbackButtons] = (TextMeasure.width(listenAgain, size: 11, weight: .semibold) + 20).rounded(.up) }
        return room
    }

    /// `widget` without a track: as it was arranged, where Listen Again has the room the buttons have there; as it comes, in the
    /// looks it has, where its words would come over something.
    static func idle(_ widget: IslandWidget, in room: WidgetRoom) -> IslandWidget {
        guard room.words[.playbackButtons] != nil, widget.hasPlacedParts || !widget.arrangements.isEmpty else { return widget }
        let parts = WidgetPlacement.parts(of: widget, in: room), whole = room.bounds.insetBy(dx: -room.padding, dy: -room.padding)
        guard let button = parts.first(where: { $0.id == .playbackButtons })?.frame else { return widget }
        let isOver = parts.contains { $0.id != .playbackButtons && widget.figure($0.id) == nil && $0.frame.intersects(button.insetBy(dx: 0.5, dy: 0.5)) }
        guard isOver || !whole.contains(button) else { return widget }
        var plain = widget.withoutPlacement
        plain.arrangements = []
        (plain.designSize, plain.designPoints) = (nil, nil)
        return plain
    }

    private static let listenAgain = String(localized: "Listen Again")

    /// The cover, as see-through as Customize set it; where it reaches the widget's edges or past them, cut
    /// to its outline.
    private func artwork(_ part: PlacedPart) -> some View {
        let whole = room.bounds.insetBy(dx: -room.padding, dy: -room.padding)
        let isOwn = part.frame == part.slot.frame
        let isCut = !isOwn && !whole.insetBy(dx: 0.5, dy: 0.5).contains(part.frame)
        // Concentric with the widget in its corner; away from it, as round as a cover its size is.
        let round = isOwn ? min(min(part.frame.width, part.frame.height) * 0.16, 13) : 5
        return NowPlayingArtwork(size: part.frame.size, radius: max(room.corners.topLeading - room.padding - max(part.frame.minX, 0), round, 5), isGrown: isCut)
            .opacity(widget.imageLook(of: .artwork).opacity)
            .clipShape(PartOutline(widget: isCut ? whole.offsetBy(dx: -part.frame.minX, dy: -part.frame.minY) : nil, corners: room.corners))
    }

    /// Back, previous, play or pause, next, forward.
    private func button(_ part: PlacedPart, _ media: MediaController) -> some View {
        let seconds = widget.effectiveSeekSeconds, isPlaying = isSample || media.isPlaying
        let (symbol, title, action): (String, String, () -> Void) = switch part.id {
        case .seekBackButton: (Self.seekSymbol(back: true, seconds: seconds), String(localized: "Back \(seconds) Seconds"), { media.skip(by: -Double(seconds)) })
        case .previousButton: ("backward.fill", String(localized: "Previous"), { media.send(.previous) })
        case .nextButton: ("forward.fill", String(localized: "Next"), { media.send(.next) })
        case .seekForwardButton: (Self.seekSymbol(back: false, seconds: seconds), String(localized: "Forward \(seconds) Seconds"), { media.skip(by: Double(seconds)) })
        default: (isPlaying ? "pause.fill" : "play.fill", isPlaying ? String(localized: "Pause") : String(localized: "Play"), { media.send(.togglePlayPause) })
        }
        return WidgetButton(part: part, symbol: symbol, title: title, action: action)
    }

    /// While nothing plays: a button that plays the last song again — the words, not a symbol (asked for) —
    /// or opens the player.
    @ViewBuilder private func idle(_ part: PlacedPart, _ media: MediaController, _ again: LastPlayedTrack?) -> some View {
        if again != nil {
            Button(Self.listenAgain) { media.listenAgain() }
                .lineLimit(1)
                .islandButton()
                .help("Show the last song in Music")
                .fixedSize()
        } else {
            WidgetButton(part: part, symbol: "arrow.up.forward.app", title: String(localized: "Open Music")) { media.openPlayerApp() }
        }
    }

    /// The song Listen Again offers while nothing plays: the one last played in Music, while General
    /// says so.
    static func listenAgain(_ model: AppModel) -> LastPlayedTrack? {
        guard model.media.item == nil, model.preferences.listenAgain else { return nil }
        return model.media.lastPlayed
    }

    /// The system symbol of a jump back or forward by `seconds` (one of `IslandWidget.seekChoices`).
    static func seekSymbol(back: Bool, seconds: Int) -> String {
        (back ? "gobackward." : "goforward.") + String(seconds)
    }

    /// What the editor shows while nothing plays.
    static let sample = NowPlayingItem(title: String(localized: "Title"), artist: String(localized: "Artist"), album: "",
                                       duration: 210, artworkData: nil, bundleIdentifier: nil)

    static func title(_ item: NowPlayingItem?, again: LastPlayedTrack? = nil) -> String {
        guard let item else { return again.map { line($0.title) } ?? String(localized: "Nothing Playing") }
        let title = line(item.title)
        return title.isEmpty ? String(localized: "Unknown Title") : title
    }

    /// As players write them, some with breaks and rows of spaces in them, on one line.
    private static func line(_ text: String) -> String { text.split(whereSeparator: \.isWhitespace).joined(separator: " ") }

    private static func named(_ artist: String, or album: String) -> String { line(artist).isEmpty ? line(album) : line(artist) }

    static func subtitle(_ item: NowPlayingItem?, again: LastPlayedTrack? = nil) -> String {
        guard let item else {
            guard let again else { return String(localized: "Music you play appears here.") }
            return named(again.artist, or: again.album)
        }
        return named(item.artist, or: item.album)
    }
}

/// The widget's outline from a part's corner; without one, the part is not cut.
nonisolated private struct PartOutline: Shape {
    /// The whole widget, in the part's own points; nil: nothing to cut to.
    let widget: CGRect?
    let corners: RectangleCornerRadii

    func path(in rect: CGRect) -> Path {
        guard let widget else { return Path(rect.insetBy(dx: -100_000, dy: -100_000)) }
        return UnevenRoundedRectangle(cornerRadii: corners, style: .continuous).path(in: widget)
    }
}

/// The cover (a click opens the player), or a note while nothing plays.
struct NowPlayingArtwork: View {
    let size: CGSize
    let radius: CGFloat
    /// Grown past the widget's edges and cut to its outline (`ArtworkView.drawsAsPicture`).
    var isGrown = false

    @Environment(AppModel.self) private var model
    @Environment(\.isWidgetSample) private var isSample

    var body: some View {
        let media = model.media
        Group {
            if isSample {
                ArtworkView(image: SampleSong.cover, bundleIdentifier: nil, minimumRadius: radius, drawsAsPicture: true)
            } else if let item = media.item {
                ArtworkView(image: media.artwork, bundleIdentifier: item.bundleIdentifier, minimumRadius: radius, drawsAsPicture: isGrown)
                    // The whole cover: its layer takes no clicks (`CoverLayerView`).
                    .contentShape(.rect)
                    .onTapGesture { media.openPlayerApp() }
                    .help("Open the player")
                    // The cover hides itself from VoiceOver: here it is a button.
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text("Open the player"))
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction { media.openPlayerApp() }
            } else if NowPlayingWidget.listenAgain(model) != nil {
                // The last song's own cover, no note: a click plays it again.
                ArtworkView(image: media.lastPlayedArtwork, bundleIdentifier: ScriptablePlayer.music.bundleID, minimumRadius: radius,
                            drawsAsPicture: isGrown)
                    .contentShape(.rect)
                    .onTapGesture { media.listenAgain() }
                    .help("Show the last song in Music")
                    // The cover hides itself from VoiceOver: here it is a button.
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text("Show the last song in Music"))
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction { media.listenAgain() }
            } else {
                Image(systemName: "music.note")
                    .font(.system(size: min(size.width, size.height) * 0.36))
                    .foregroundStyle(.tertiary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(.white.opacity(0.06), in: .rect(cornerRadius: radius))
            }
        }
        .frame(width: size.width, height: size.height)
    }
}

/// A made-up song, for the pictures of the app: nothing of what this Mac plays.
enum SampleSong {
    static let item = NowPlayingItem(title: "Island Lights", artist: "The Notches", album: "Liquid Glass", duration: 214, artworkData: nil, bundleIdentifier: nil)
    static let clock = PlaybackClock(elapsed: 83, at: .distantPast, rate: 0)
    static let cover = NSImage(size: NSSize(width: 256, height: 256), flipped: false) { rect in
        NSGradient(starting: .systemPink, ending: .systemOrange)?.draw(in: rect, angle: -45)
        return true
    }
}
