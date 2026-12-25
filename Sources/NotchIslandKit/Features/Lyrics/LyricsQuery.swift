import Foundation

/// Live Activities ▸ Lyrics. Off until turned on: finding a song's words means telling a server which song it is.
nonisolated struct LyricsSettings: Codable, Sendable, Equatable {
    var isOn = false
    /// The line being sung, under the notch while the island is closed.
    var underNotch = true
    /// Also for what plays in a browser. Apart, for there the name of every video would be looked up.
    var inBrowsers = false

    init() {}

    init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        isOn = (try? values.decode(Bool.self, forKey: .isOn)) ?? false
        underNotch = (try? values.decode(Bool.self, forKey: .underNotch)) ?? true
        inBrowsers = (try? values.decode(Bool.self, forKey: .inBrowsers)) ?? false
    }
}

/// A song as it is asked for: its title, its artist and its length, and nothing else that is known of it.
nonisolated struct LyricsQuery: Sendable, Hashable, Codable {
    var title: String
    var artist: String
    /// In whole seconds.
    var duration: Int

    /// What there is to ask for `item`.
    enum Answer: Sendable, Equatable {
        case ask(LyricsQuery)
        /// It plays in a browser, and those are left alone.
        case browser
        /// A station, a podcast, a film, a video file: nothing of it is asked.
        case notASong
    }

    /// Shorter than this it is no song, longer it is a set or an audiobook.
    static let lengths: ClosedRange<TimeInterval> = 30...(15 * 60)

    static func answer(for item: NowPlayingItem, inBrowsers: Bool) -> Answer {
        let isBrowser = SystemPlayers.isBrowser(item.bundleIdentifier)
        if isBrowser, !inBrowsers { return .browser }
        guard isBrowser || !SystemPlayers.contains(item.bundleIdentifier), let duration = item.duration, lengths.contains(duration) else { return .notASong }
        var title = plain(item.title), artist = plain(item.artist)
        if isBrowser { (title, artist) = video(title, channel: artist) }
        guard !title.isEmpty, !artist.isEmpty else { return .notASong }
        return .ask(LyricsQuery(title: title, artist: artist, duration: Int(duration.rounded())))
    }

    /// The same song in fewer words, for a search: without a version, a guest or the other performers.
    var simplified: LyricsQuery {
        var query = self
        query.title = SongTitle.wordings(title, by: artist).last ?? title
        while let fewer = SongTitle.withoutLast(query.artist) { query.artist = fewer }
        return query
    }

    /// A music video's own title and the performer it names; without one, whose channel it is on. (A "Topic" channel's titles
    /// are the songs' own: a dash in them is part of the name.)
    private static func video(_ title: String, channel: String) -> (String, String) {
        let artist = channel.replacing(/(\s-\sTopic|VEVO)$/, with: "").trimmingCharacters(in: .whitespaces)
        var name = title, performer = artist
        if !channel.hasSuffix(" - Topic"), let dash = title.range(of: #"\s[-–—]\s"#, options: .regularExpression), !title[..<dash.lowerBound].isEmpty, !title[dash.upperBound...].isEmpty {
            (performer, name) = (String(title[..<dash.lowerBound]), String(title[dash.upperBound...]))
        }
        return (SongTitle.wordings(name, by: performer).last ?? name, performer)
    }

    private static func plain(_ text: String) -> String { String(text.split(whereSeparator: \.isWhitespace).joined(separator: " ").prefix(200)) }

    // MARK: Which of the songs found it is

    /// Whether a song called `title` by `artist` is this one: the same names but for case, accents and what is added to them.
    func isSame(title: String, artist: String) -> Bool {
        let mine = simplified, its = LyricsQuery(title: title, artist: artist, duration: 0).simplified
        let (a, b) = (Self.letters(mine.title), Self.letters(its.title)), (c, d) = (Self.letters(mine.artist), Self.letters(its.artist))
        guard !a.isEmpty, !c.isEmpty, !d.isEmpty else { return false }
        return a == b && (c == d || c.contains(d) || d.contains(c))
    }

    private static func letters(_ text: String) -> String {
        let plain = text.folding(options: [.diacriticInsensitive, .caseInsensitive, .widthInsensitive], locale: nil).filter { $0.isLetter || $0.isNumber }
        return plain.hasPrefix("the") && plain.count > 3 ? String(plain.dropFirst(3)) : plain
    }
}
