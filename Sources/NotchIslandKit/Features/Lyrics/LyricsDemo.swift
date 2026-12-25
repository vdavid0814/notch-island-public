import Foundation

/// `demo/lyrics?state=timed|plain|instrumental|missing|searching|unreachable|notASong|browser&notch=0`: made-up words for the
/// made-up song, found or not. Real ones are never in the app, its tests or its pictures.
nonisolated struct LyricsDemo: Sendable, Equatable {
    enum Kind: String, Sendable, CaseIterable { case timed, plain, instrumental, missing, searching, unreachable, notASong, browser, off }

    var kind = Kind.timed
    var isUnderNotch = true
    /// Where in the song it starts; nil: where it is.
    var position: TimeInterval?

    init() {}

    init?(_ query: [String: String]) {
        if let state = query["state"] {
            guard let kind = Kind(rawValue: state) else { return nil }
            self.kind = kind
        }
        isUnderNotch = query["notch"] != "0"
        position = query["at"].flatMap(TimeInterval.init).map { min(max($0, 0), 214) }
    }

    var state: LyricsCenter.State {
        switch kind {
        case .timed: .found(.timed(Self.lines))
        case .plain: .found(.plain(Self.plain))
        case .instrumental: .found(.instrumental)
        case .missing: .missing
        case .searching: .searching
        case .unreachable: .unreachable
        case .notASong: .notASong
        case .browser: .browser
        case .off: .off
        }
    }

    static let query = LyricsQuery(title: "Island Lights", artist: "The Notches", duration: 214)

    /// Written for this app; no song has them.
    static let lrc = """
        [00:09.00]Lanterns on the pier are blinking slow
        [00:13.40]Counting every boat I used to know
        [00:18.00]Someone left the radio on low
        [00:22.60]
        [00:27.00]Island lights, keep a little glow
        [00:31.20]Right above the words I haven't wrote
        [00:35.60]Hold the evening steady while I row
        [00:40.20]
        [00:52.00]Maps are only paper with a plan
        [00:56.30]Mine is mostly coffee rings and sand
        [01:00.80]I was looking everywhere for land, and all along it was the lamp that you left burning in the window by the stand
        [01:09.60]Island lights, keep a little glow
        [01:13.90]Right above the words I haven't wrote
        [01:18.30]Hold the evening steady while I row
        [01:22.90]Row
        [01:26.00]
        [01:52.00]Tide comes in and tidies up the shore
        [01:56.40]Quiet as a hand upon a door
        [02:01.00]I don't need the compass any more
        [02:05.40]
        [02:09.00]Island lights, keep a little glow
        [02:13.30]Right above the words I haven't wrote
        [02:17.80]Hold the evening steady while I row
        [02:22.40]Island lights, let the engine go
        [02:26.80]Everything I need is in the bow
        [02:31.20]Morning finds us somewhere that we know
        [02:36.00]
        """
    /// Each word as long as its letters make it, the last of a line held.
    static let lines = (Lyrics.timed(lrc: lrc, duration: 214) ?? []).map { line in
        var line = line
        let text = line.text as NSString, words = line.text.split(separator: " ")
        let held = min((line.end - line.start) * 0.3, 1.4), pace = (line.end - line.start - held - 0.5) / Double(max(words.dropLast().reduce(0) { $0 + $1.count + 2 }, 1))
        var at = line.start, from = 0
        line.words = words.enumerated().map { index, word in
            let found = text.range(of: String(word), range: NSRange(location: from, length: text.length - from))
            let long = index == words.count - 1 ? held : pace * Double(word.count + 2)
            defer { (at, from) = (at + long, found.location + found.length) }
            return Lyrics.Word(from: found.location, to: found.location + found.length, start: at, end: at + long)
        }
        return line
    }
    static let plain = Lyrics.plain(lrc.replacing(/\[[\d:.]+\]/, with: ""))
    /// Where a picture of it stands: its fifth line.
    static let picture = LyricsMoment(current: 4, anchor: 4)
}
