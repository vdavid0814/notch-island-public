import Foundation

/// The words of a song, as they came: timed line by line, plain, or none because nobody sings.
nonisolated enum Lyrics: Sendable, Equatable, Codable {
    case timed([Line])
    case plain([String])
    case instrumental

    /// One line and when it is sung. Between the end of one and the start of the next nobody sings.
    struct Line: Sendable, Equatable, Codable {
        var start: TimeInterval
        var end: TimeInterval
        /// On more than one line where two are sung at once.
        var text: String
        /// When each word of it is sung, where somebody timed them.
        var words: [Word]?
    }

    /// One word of a line, or a syllable: where it stands in the line's text (in UTF-16) and when it is sung.
    struct Word: Sendable, Equatable, Codable {
        var from: Int
        var to: Int
        var start: TimeInterval
        var end: TimeInterval
    }

    /// The lines, timed or not.
    var texts: [String] {
        switch self {
        case .timed(let lines): lines.map(\.text)
        case .plain(let lines): lines
        case .instrumental: []
        }
    }

    // MARK: Reading

    /// What a server sends is never taken as it comes: this much of it at most, in lines this long.
    static let mostCharacters = 100_000, mostLines = 600, longestLine = 300
    /// A rest shorter than this is no rest: the line before it stays until the next.
    static let shortestRest: TimeInterval = 3
    /// Without a mark where a line ends, one with this long to the next is over sooner (`sungFor`).
    static let longestLineTime: TimeInterval = 12

    /// Lines in the LRC format (`[01:23.45]words`), each until the next or until a mark without words; nil where fewer than
    /// two of them are timed.
    static func timed(lrc: String, duration: TimeInterval?) -> [Line]? {
        var marks: [Mark] = [], offset: TimeInterval = 0
        for raw in lrc.prefix(mostCharacters).split(whereSeparator: \.isNewline).prefix(2 * mostLines) {
            var rest = raw.drop(while: \.isWhitespace), times: [TimeInterval] = []
            while rest.first == "[", let close = rest.firstIndex(of: "]") {
                let tag = rest[rest.index(after: rest.startIndex)..<close]
                if let time = time(tag) {
                    times.append(time)
                } else if tag.lowercased().hasPrefix("offset:"), let shift = Double(tag.dropFirst(7).trimmingCharacters(in: .whitespaces)), abs(shift) < 60_000 {
                    // Milliseconds; more of it, sooner.
                    offset = shift / 1000
                } else if times.isEmpty, !tag.contains(":") {
                    // Words in brackets ("[Chorus]"), no tag.
                    break
                }
                rest = rest[rest.index(after: close)...].drop(while: \.isWhitespace)
            }
            let text = line(rest)
            marks += times.map { Mark(at: $0, text: text) }
        }
        return lines(marks.map { Mark(at: max($0.at - offset, 0), text: $0.text) }, duration: duration)
    }

    /// A time in a song and what is sung from it on; nothing where a line ends. `end`: when it is over, where that is known.
    struct Mark: Sendable, Equatable {
        var at: TimeInterval
        var end: TimeInterval?
        var text: String
        var words: [Word]?
    }

    /// Lines (more than a stray one: a credit) this long after the song has ended: the times were not taken from it.
    static let overrun: TimeInterval = 3

    /// The lines of `marks`, one after the other; nil where fewer than two are left or they do not belong to a song this long.
    static func lines(_ marks: [Mark], duration: TimeInterval?) -> [Line]? {
        if let duration, marks.count(where: { !$0.text.isEmpty && $0.at > duration + overrun }) > 1 { return nil }
        let limit = duration.map { $0 + 1 } ?? .infinity
        let sorted = marks.enumerated().filter { $0.element.at <= limit }
            .sorted { ($0.element.at, $0.offset) < ($1.element.at, $1.offset) }.map(\.element)
        // Two at the same moment are sung together: one line of two.
        var starts: [Mark] = []
        for mark in sorted {
            if let last = starts.last, mark.at - last.at < 0.02 {
                if !mark.text.isEmpty, mark.text != last.text {
                    starts[starts.count - 1].text = last.text.isEmpty ? mark.text : last.text + "\n" + mark.text
                    starts[starts.count - 1].words = last.text.isEmpty ? mark.words : nil
                    starts[starts.count - 1].end = last.text.isEmpty ? mark.end : last.end.flatMap { first in mark.end.map { max(first, $0) } }
                }
            } else {
                starts.append(mark)
            }
        }
        var lines: [Line] = []
        for (index, mark) in starts.enumerated() where !mark.text.isEmpty {
            let next = starts.dropFirst(index + 1).first, sung = starts.dropFirst(index + 1).first { !$0.text.isEmpty }
            var end = next?.at ?? min(mark.at + sungFor(mark.text), max(duration ?? .infinity, mark.at + 1))
            if let known = mark.end, known > mark.at {
                end = min(known, next?.at ?? .infinity)
            } else if next?.text.isEmpty == false, end - mark.at > longestLineTime {
                end = mark.at + sungFor(mark.text)
            }
            if let sung, sung.at - end < shortestRest { end = sung.at }
            var words = mark.words
            if let last = words?.last, sung?.at == end {
                // The last word is through as the next line begins.
                words![words!.count - 1].end = min(last.end, max(end - 0.03, last.start + 0.12))
            }
            lines.append(Line(start: mark.at, end: end, text: mark.text, words: words))
        }
        return lines.count >= 2 ? Array(lines.prefix(mostLines)) : nil
    }

    /// The lines of words that are not timed; an empty one between two verses, none at the ends.
    static func plain(_ text: String) -> [String] {
        var lines: [String] = []
        for raw in text.prefix(mostCharacters).split(omittingEmptySubsequences: false, whereSeparator: \.isNewline).prefix(2 * mostLines) {
            let line = line(raw)
            if line.isEmpty, lines.last?.isEmpty != false { continue }
            lines.append(line)
        }
        while lines.last?.isEmpty == true { lines.removeLast() }
        return Array(lines.prefix(mostLines))
    }

    /// About how long it takes to sing `text`.
    private static func sungFor(_ text: String) -> TimeInterval { min(max(Double(text.count) * 0.16, 4), 9) }

    /// "1:02", "01:02.5", "01:02:50"; nil: no time.
    private static func time(_ tag: some StringProtocol) -> TimeInterval? {
        guard let found = String(tag).wholeMatch(of: /\s*(\d{1,3}):(\d{1,2})(?:[.:](\d{1,3}))?\s*/), let minutes = Double(found.1), let seconds = Double(found.2),
              seconds < 60 else { return nil }
        return minutes * 60 + seconds + (found.3.flatMap { Double("0." + $0) } ?? 0)
    }

    /// A word of one, by the same rules.
    static func word(_ raw: String) -> String {
        String(String.UnicodeScalarView(raw.unicodeScalars.filter { $0.properties.generalCategory != .control })).split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    /// One line as it is shown: without each word's own time (`<01:02.50>`), notes alone and control characters.
    static func line(_ raw: some StringProtocol) -> String {
        let words = String(raw).replacing(/<\d{1,3}:\d{1,2}(?:[.:]\d{1,3})?>/, with: " ")
        let plain = String(String.UnicodeScalarView(words.unicodeScalars.filter { $0.properties.generalCategory != .control || $0 == "\t" }))
        let line = plain.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        return line.contains { $0.isLetter || $0.isNumber } ? String(line.prefix(longestLine)) : ""
    }
}

/// Which line is sung at a place in the song.
nonisolated struct LyricsMoment: Sendable, Equatable {
    /// The line being sung; nil in a rest, before the first and after the last.
    var current: Int?
    /// The line a list stands at: the one sung, in a rest the one to come.
    var anchor: Int

    /// Each line comes this much before it is sung, to be read in time. Where the line before is still being sung then, only
    /// as it ends, `shortestLead` before: its last word was gone before it was sung (Dec 24 2026, the user).
    static let lead: TimeInterval = 0.25, shortestLead: TimeInterval = 0.1
    /// Before a rest a line stays this much longer than it is sung.
    static let linger: TimeInterval = 0.4

    /// When line `index` takes the place of the one before.
    static func comes(_ lines: [Lyrics.Line], _ index: Int) -> TimeInterval {
        let start = lines[index].start
        guard index > 0 else { return start - lead }
        let last = lines[index - 1], free = last.words?.last.map { start - $0.end } ?? lead
        return start - min(max(free, shortestLead), lead, start - last.start)
    }

    /// When line `index` goes, if no other has come.
    private static func goes(_ lines: [Lyrics.Line], _ index: Int) -> TimeInterval { lines[index].end + linger }

    init(current: Int?, anchor: Int) { (self.current, self.anchor) = (current, anchor) }

    init(_ lines: [Lyrics.Line], at position: TimeInterval) {
        let begun = Self.begun(lines, at: position)
        guard begun > 0 else { self.init(current: nil, anchor: 0); return }
        let last = begun - 1, isSung = position < Self.goes(lines, last)
        self.init(current: isSung ? last : nil, anchor: isSung ? last : min(begun, lines.count - 1))
    }

    /// How far on in the song from `position` something changes; nil: no more.
    static func next(_ lines: [Lyrics.Line], after position: TimeInterval) -> TimeInterval? {
        let begun = begun(lines, at: position), next = begun < lines.count ? comes(lines, begun) : nil
        if begun > 0, goes(lines, begun - 1) > position { return min(goes(lines, begun - 1), next ?? .infinity) - position }
        return next.map { $0 - position }
    }

    /// How many lines have come.
    private static func begun(_ lines: [Lyrics.Line], at time: TimeInterval) -> Int {
        var (low, high) = (0, lines.count)
        while low < high {
            let middle = (low + high) / 2
            if comes(lines, middle) <= time { low = middle + 1 } else { high = middle }
        }
        return low
    }
}
