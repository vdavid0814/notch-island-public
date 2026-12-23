import Foundation

/// A song's title in fewer words, where there is no room to read all of it: without what a store or a video adds after
/// it — the version, who else sings, the film it is from — and without its performer before it, who is named beside it.
/// What the song is called is never shortened.
nonisolated enum SongTitle {
    /// `title` and shorter wordings of it, from the longest. `artist`: whose it is said to be, to tell the performer a
    /// video names first ("Queen - Radio Ga Ga") from a song with its version after it ("Halo - Live").
    static func wordings(_ title: String, by artist: String = "") -> [String] {
        var wordings = [title], last = title
        while let shorter = shorter(last, by: artist) {
            wordings.append(shorter)
            last = shorter
        }
        return wordings
    }

    /// What a video is called, without the show or the channel it names after it ("Interview | The Late Show"); nil: it names none.
    static func name(_ title: String) -> String? { title.range(of: #"\s\|\s"#, options: .regularExpression).flatMap { before($0.lowerBound, in: title) } }

    /// The performers without the last of them ("Queen & David Bowie"); nil: there is one.
    static func withoutLast(_ artist: String) -> String? {
        artist.range(of: #"\s*(,|&|\s(x|ft\.?|feat\.?|and|with)\s)\s*(?!.*(,|&|\s(x|ft\.?|feat\.?|and|with)\s))"#, options: [.regularExpression, .caseInsensitive])
            .flatMap { before($0.lowerBound, in: artist) }
    }

    private static func shorter(_ title: String, by artist: String) -> String? {
        withoutBrackets(title) ?? withoutGuest(title) ?? withoutLabel(title) ?? withoutVersion(title, by: artist) ?? withoutPerformer(title, by: artist)
    }

    // MARK: What is added after a title

    /// Words only an addition has: one of them in brackets, and they are no part of the title.
    private static let kinds: Set<String> = [
        "acoustic", "deluxe", "demo", "edit", "edition", "explicit", "extended", "feat", "featuring", "ft", "instrumental", "lyric", "lyrics", "mix",
        "mv", "official", "remaster", "remastered", "remix", "soundtrack", "version", "visualizer",
    ]
    /// Words that go with those, but as well in a song's own name ("Live Forever", "Radio Ga Ga"): an addition where
    /// there are no others.
    private static let companions: Set<String> = [
        "4k", "8k", "album", "anniversary", "audio", "bonus", "clean", "hd", "hq", "live", "mono", "motion", "music", "original", "picture", "radio",
        "single", "stereo", "track", "video",
    ]
    /// Those a store sets after a dash all by themselves.
    private static let alone: Set<String> = ["bonus", "clean", "live", "mono"]
    /// What a version named after someone ends in ("Orchestral Version", "2011 Remaster").
    private static let versions: Set<String> = ["edit", "edition", "mix", "remaster", "remastered", "remix", "version"]

    private static func words(_ text: some StringProtocol) -> [String] {
        text.lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init)
    }

    /// Whether all it says is what kind of recording this is ("Mono / Remastered 2011", "Official Music Video").
    private static func isLabel(_ words: [String]) -> Bool {
        let named = words.filter { $0.first?.isNumber != true || companions.contains($0) }
        return !named.isEmpty && named.allSatisfy { kinds.contains($0) || companions.contains($0) }
    }

    /// Whether it says where this was recorded: "Live at Wembley", not "Live and Let Die".
    private static func isConcert(_ words: [String]) -> Bool {
        words.first == "live" && words.count > 1 && ["at", "from", "in", "on"].contains(words[1])
    }

    /// Without the brackets at its end, but where they are the title's own ("Don't You (Forget About Me)").
    private static func withoutBrackets(_ title: String) -> String? {
        guard let last = title.last, let open = [")": "(", "]": "[", "）": "（", "】": "【"][String(last)],
              let start = title.lastIndex(where: { String($0) == open }) else { return nil }
        let words = words(title[start...])
        let isAddition = isLabel(words) || !kinds.isDisjoint(with: words) || isConcert(words) || ["from", "with"].contains(words.first)
        return isAddition ? before(start, in: title) : nil
    }

    /// Without who else sings: "… ft. Rihanna".
    private static func withoutGuest(_ title: String) -> String? {
        title.range(of: #"\s(ft|feat|featuring)\b\.?\s"#, options: [.regularExpression, .caseInsensitive, .backwards])
            .flatMap { before($0.lowerBound, in: title) }
    }

    /// Without what a video says it is, after its song's name: "… Official Music Video".
    private static func withoutLabel(_ title: String) -> String? {
        title.range(of: " official ", options: [.caseInsensitive, .backwards])
            .flatMap { isLabel(words(title[$0.lowerBound...])) ? before($0.lowerBound, in: title) : nil }
    }

    // MARK: Two names, a dash between them

    /// Without the version after its last dash: "… - Remastered 2011", "… - Live at Wembley". After the performer's
    /// name stands the song's ("R. Kelly - Ignition Remix"): nothing goes there that may be a name.
    private static func withoutVersion(_ title: String, by artist: String) -> String? {
        guard let dash = dash(in: title, options: .backwards) else { return nil }
        let words = words(title[dash.upperBound...]), hasKind = !kinds.isDisjoint(with: words)
        let isVersion = isLabel(words) && (hasKind || !alone.isDisjoint(with: words))
        let isNamed = words.last.map(versions.contains) == true || words.first?.hasPrefix("remaster") == true || isConcert(words)
            || title[dash.upperBound...].range(of: #"^from ["“„«]"#, options: [.regularExpression, .caseInsensitive]) != nil
        return (isPerformer(title[..<dash.lowerBound], artist) ? isVersion && hasKind : isVersion || isNamed) ? before(dash.lowerBound, in: title) : nil
    }

    /// The song's name alone, without its performer's before it.
    private static func withoutPerformer(_ title: String, by artist: String) -> String? {
        guard let dash = dash(in: title), isPerformer(title[..<dash.lowerBound], artist) else { return nil }
        let song = title[dash.upperBound...].trimmingCharacters(in: .whitespaces)
        return song.isEmpty || isLabel(words(song)) ? nil : song
    }

    private static func dash(in title: String, options: String.CompareOptions = []) -> Range<String.Index>? {
        title.range(of: #"\s[-–—|]\s"#, options: options.union(.regularExpression))
    }

    /// Whether `name` is the artist's or one of theirs, whose channel may be called a little otherwise (LuisFonsiVEVO,
    /// Queen Official).
    private static func isPerformer(_ name: some StringProtocol, _ artist: String) -> Bool {
        let channel = ["vevo", "official", "music", "tv"], artists = names(in: artist)
        return names(in: name).contains { name in artists.contains { $0 == name || channel.contains($0.dropFirst(name.count).description) && $0.hasPrefix(name) } }
    }

    /// Everyone named in `text`, all of them as one too ("Simon & Garfunkel"), in plain letters.
    private static func names(in text: some StringProtocol) -> [String] {
        let one = text.replacingOccurrences(of: #",|&|\s(x|ft\.?|feat\.?|-)\s"#, with: "\n", options: [.regularExpression, .caseInsensitive])
        return ([String(text)] + one.split(separator: "\n").map(String.init)).map { name in
            let plain = words(name.folding(options: .diacriticInsensitive, locale: nil)).joined()
            return plain.hasPrefix("the") ? String(plain.dropFirst(3)) : plain
        }.filter { !$0.isEmpty }
    }

    /// Up to `end`, without the sign that led to what followed ("Levitating | Official Video").
    private static func before(_ end: String.Index, in title: String) -> String? {
        let left = title[..<end].replacing(/[\s\u{00A0}|–—\-:\/,&]+$/, with: "").trimmingCharacters(in: .whitespaces)
        return left.isEmpty ? nil : left
    }
}
