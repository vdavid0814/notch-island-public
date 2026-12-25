import Foundation
import Observation

/// The words of the song that plays, and the line being sung (Live Activities ▸ Lyrics).
///
/// Off, it reads nothing but its own switch. On, a song is looked up only while its words are to be seen — by a Lyrics widget
/// on screen or under the notch — and only once it has played for a moment, so songs skipped through are not asked for.
///
/// Energy: it sleeps from one line to the next (`LyricsMoment.next`), wakes for nothing while paused or in a rest, and asks the
/// player where it is at a line's change, not oftener than `pullEvery` (Music does not say when it was wound on).
@Observable final class LyricsCenter {
    enum State: Equatable {
        case off
        /// Nothing plays, or nobody looks.
        case idle
        /// It plays in a browser, which is left alone (`LyricsSettings.inBrowsers`).
        case browser
        case notASong
        case searching
        case found(Lyrics)
        case missing
        case unreachable
    }

    private(set) var state = State.off
    /// Where a timed song is; nil: not known.
    private(set) var moment: LyricsMoment?
    /// The player's clock while there are timed lines: the words of the line sung go by it.
    private(set) var clock: PlaybackClock?
    /// The last song looked up had words. While the next one's are looked for, Now Playing keeps their room, or does without:
    /// it changes once a song at most.
    private(set) var hadWords = true
    /// The line sung is to be under the notch.
    private(set) var isUnderNotch = false
    /// That line; the last one while it goes.
    private(set) var underNotch: Lyrics.Line?

    @ObservationIgnored private weak var model: AppModel?
    @ObservationIgnored private var generation = 0
    @ObservationIgnored private var viewers = 0
    @ObservationIgnored private var inputs = Inputs()
    @ObservationIgnored private var query: LyricsQuery?
    @ObservationIgnored private var kept: [LyricsQuery: Lyrics?] = [:]
    @ObservationIgnored private var lookup: Task<Void, Never>?
    @ObservationIgnored private let timer = DelayedAction()
    @ObservationIgnored private let retry = DelayedAction()
    @ObservationIgnored private var hasRetried = false
    @ObservationIgnored private var busyUntil = Date.distantPast
    @ObservationIgnored private var pulled = Date.distantPast
    /// Made-up words are shown (`demo/lyrics`).
    private(set) var isDemo = false
    @ObservationIgnored private var demo: LyricsDemo? { didSet { if isDemo != (demo != nil) { isDemo = demo != nil } } }
    @ObservationIgnored private let source: any LyricsSource
    @ObservationIgnored private let store: LyricsStore?
    @ObservationIgnored private let askDelay: Duration

    /// A song has played this long before it is asked for.
    static let askDelay: Duration = .milliseconds(1500)
    static let retryAfter: TimeInterval = 30
    static let pullEvery: TimeInterval = 10
    static let wordTolerance: TimeInterval = 0.03

    init(source: any LyricsSource = LRCLIB(), store: LyricsStore? = .standard, askDelay: Duration = LyricsCenter.askDelay) {
        (self.source, self.store, self.askDelay) = (source, store, askDelay)
    }

    /// What it goes by.
    struct Inputs: Equatable {
        var isOn = false
        var answer: LyricsQuery.Answer?
        var isPlaying = false
        var clock: PlaybackClock?
        /// The line is wanted under the notch.
        var wantsNotch = false
    }

    private var isWanted: Bool { viewers > 0 || inputs.wantsNotch }

    // MARK: Following the player

    func start(_ model: AppModel) {
        guard self.model == nil else { return }
        self.model = model
        observe()
    }

    func stop() {
        generation += 1
        demo = nil
        model?.media.clockTolerance = 0.25
        model = nil
        apply(Inputs())
    }

    /// A widget shows the words.
    func acquire() {
        viewers += 1
        if viewers == 1 { apply(inputs) }
    }

    func release() {
        viewers = max(viewers - 1, 0)
        if viewers == 0 { apply(inputs) }
    }

    /// `demo/lyrics`: made-up words, found or not, whatever the switch says; nothing is asked for. nil: the player's again.
    func demo(_ demo: LyricsDemo?) {
        guard demo != nil || self.demo != nil else { return }
        self.demo = demo
        query = nil
        observe()
    }

    private func observe() {
        generation += 1
        let current = generation
        let new = withObservationTracking { read() } onChange: { [weak self] in
            Task { @MainActor [weak self] in
                guard let self, self.generation == current else { return }
                self.observe()
            }
        }
        apply(new)
    }

    private func read() -> Inputs {
        guard let model else { return Inputs() }
        let settings = model.preferences.lyrics
        var inputs = Inputs()
        inputs.isOn = settings.isOn || demo != nil
        // Off, nothing else is looked at: no change of the player's wakes this.
        guard inputs.isOn, !model.activity.isSuspended else { return inputs }
        let media = model.media
        inputs.answer = media.item.map { demo == nil ? LyricsQuery.answer(for: $0, inBrowsers: settings.inBrowsers) : .ask(LyricsDemo.query) }
        inputs.isPlaying = media.isPlaying
        inputs.clock = media.clock
        inputs.wantsNotch = (demo?.isUnderNotch ?? settings.underNotch) && media.isPlaying && media.isActive && model.preferences.showNowPlaying
            && !model.demoQuietsMedia && !model.hidesForFullscreenVideo
        return inputs
    }

    /// Goes by `new`. (Inside for the tests.)
    func apply(_ new: Inputs) {
        let wasOn = inputs.isOn
        inputs = new
        guard new.isOn else {
            forget()
            set(.off)
            // Turned off: what it kept of the songs goes too. (Not as the app quits.)
            if wasOn, model != nil, let store { Task.detached(priority: .utility) { store.removeAll() } }
            return follow()
        }
        switch new.answer {
        case nil:
            forget(keepingWords: true)
            set(.idle)
        case .browser:
            forget(keepingWords: true)
            set(.browser)
        case .notASong:
            forget(keepingWords: true)
            set(.notASong)
        case .ask(let song):
            if song != query {
                forget(keepingWords: true)
                query = song
                set(.idle)
            }
            look(for: song)
        }
        follow()
    }

    private func forget(keepingWords: Bool = false) {
        lookup?.cancel()
        lookup = nil
        retry.cancel()
        hasRetried = false
        query = nil
        if !keepingWords { kept = [:] }
    }

    // MARK: Finding the words

    private func look(for song: LyricsQuery) {
        if let demo { return set(demo.state) }
        guard isWanted else {
            // Nobody looks any more: a song not asked for yet is not.
            if state == .searching { lookup?.cancel(); lookup = nil; set(.idle) }
            return
        }
        guard state == .idle, lookup == nil else { return }
        if let words = kept[song] { return found(words) }
        set(.searching)
        lookup = Task { [weak self, source, store, askDelay] in
            if let entry = await Task.detached(priority: .utility, operation: { store?.entry(for: song) }).value {
                self?.finish(song, .success(entry.lyrics))
                return
            }
            try? await Task.sleep(for: askDelay)
            guard !Task.isCancelled, let self else { return }
            guard self.busyUntil < .now else { return self.finish(song, .failure(.unreachable)) }
            do throws(LyricsFailure) {
                let words = try await source.lyrics(for: song)
                guard !Task.isCancelled else { return }
                self.finish(song, .success(words))
                await Task.detached(priority: .utility) { store?.save(words, for: song) }.value
            } catch {
                self.finish(song, .failure(error))
            }
        }
    }

    private func finish(_ song: LyricsQuery, _ result: Result<Lyrics?, LyricsFailure>) {
        guard !Task.isCancelled, song == query else { return }
        lookup = nil
        switch result {
        case .success(let words):
            if kept.count >= 30 { kept = [:] }
            kept[song] = .some(words)
            found(words)
            follow()
        case .failure(let failure):
            if case .busy(let seconds) = failure { busyUntil = .now + seconds }
            Log.media.notice("lyrics: no answer (\(String(describing: failure), privacy: .public))")
            set(.unreachable)
            // Once by itself: the Mac may just have woken, its network a moment behind.
            guard !hasRetried else { return }
            hasRetried = true
            retry.schedule(after: Self.retryAfter) { [weak self] in self?.tryAgain() }
        }
    }

    private func found(_ words: Lyrics?) {
        switch words {
        case .timed(let lines): Log.media.info("lyrics: \(lines.count) timed lines")
        case .plain(let lines): Log.media.info("lyrics: \(lines.count) lines without times")
        case .instrumental: Log.media.info("lyrics: instrumental")
        case nil: Log.media.info("lyrics: none")
        }
        let has = switch words {
        case .timed, .plain: true
        case .instrumental, nil: false
        }
        if hadWords != has { hadWords = has }
        set(words.map(State.found) ?? .missing)
        // Where the song is, from the player itself: the lines go by it.
        pull(at: .now)
    }

    /// Asks again after no answer.
    func tryAgain() {
        guard state == .unreachable, let query else { return }
        retry.cancel()
        set(.idle)
        look(for: query)
    }

    private func set(_ new: State) {
        if state != new { state = new }
    }

    // MARK: Line by line

    /// The timed lines there are.
    var lines: [Lyrics.Line]? {
        if case .found(.timed(let lines)) = state { lines } else { nil }
    }

    private func follow() {
        model?.media.clockTolerance = lines != nil && isWanted ? Self.wordTolerance : 0.25
        guard let lines, let clock = inputs.clock else {
            timer.cancel()
            if moment != nil { moment = nil }
            if self.clock != nil { self.clock = nil }
            return showUnderNotch(nil)
        }
        if clock != self.clock { self.clock = clock }
        let now = Date.now, position = clock.position(at: now)
        let new = LyricsMoment(lines, at: position)
        if new != moment { moment = new }
        showUnderNotch(inputs.wantsNotch ? new.current.map { lines[$0] } : nil)
        guard isWanted, inputs.isPlaying, clock.rate > 0, let next = LyricsMoment.next(lines, after: position) else { return timer.cancel() }
        timer.schedule(after: max(next / clock.rate, 0.02) + 0.005) { [weak self] in
            self?.follow()
            self?.pull(at: .now)
        }
    }

    private func pull(at now: Date) {
        guard demo == nil, inputs.isPlaying, lines != nil, now.timeIntervalSince(pulled) >= Self.pullEvery else { return }
        pulled = now
        model?.media.refreshPosition()
    }

    private func showUnderNotch(_ line: Lyrics.Line?) {
        // The last one stays while the pill draws in.
        if let line, line != underNotch { underNotch = line }
        if isUnderNotch != (line != nil) { isUnderNotch = line != nil }
    }

    /// To a line that was clicked, a hair before it is sung.
    func jump(to line: Int) {
        guard let lines, lines.indices.contains(line) else { return }
        model?.media.send(.seek(max(lines[line].start - 0.05, 0)))
        pulled = .now
    }
}
