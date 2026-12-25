import Foundation

/// A song's words as LRCLIB keeps them beside the LRC text (its "lyricsfile", YAML): each line with its start and end, and with
/// each word's own start where somebody timed the words. Only its `lines` are read, and only these four keys of them:
///
///     lines:
///     - text: Made up one
///       start_ms: 4620
///       end_ms: 8266
///       words:
///       - text: 'Made '
///         start_ms: 4620
nonisolated enum LyricsFile {
    /// The lines of a file whose words are timed one by one; nil for any other: its times are the LRC text's.
    static func wordTimed(_ file: String, duration: TimeInterval?) -> [Lyrics.Line]? {
        guard let marks = marks(file), !marks.isEmpty else { return nil }
        return Lyrics.lines(marks, duration: duration)
    }

    private struct Entry {
        var text = "", start: Double?, end: Double?, words: [(text: String, start: Double?, end: Double?)] = []
    }

    private static func marks(_ file: String) -> [Lyrics.Mark]? {
        // (A word takes two or three rows of it.)
        let rows = file.prefix(largest).split(omittingEmptySubsequences: false, whereSeparator: \.isNewline).map(String.init)
        guard let begin = rows.firstIndex(where: { $0.hasPrefix("lines:") }) else { return nil }
        var entries: [Entry] = [], indent: Int?, isInWord = false, index = begin + 1
        while index < rows.count {
            let row = rows[index]
            index += 1
            let content = row.drop { $0 == " " }, depth = row.count - content.count
            if content.isEmpty { continue }
            // The next part of the file.
            if depth == 0, !content.hasPrefix("-") { break }
            var field = content
            if content.hasPrefix("- ") {
                if indent == nil { indent = depth }
                isInWord = depth > (indent ?? 0)
                if !isInWord { entries.append(Entry()) } else if !entries.isEmpty { entries[entries.count - 1].words.append(("", nil, nil)) }
                field = content.dropFirst(2).drop { $0 == " " }
            }
            guard !entries.isEmpty, let colon = field.firstIndex(of: ":") else { continue }
            let last = entries.count - 1, value = field[field.index(after: colon)...].trimmingCharacters(in: .whitespaces)
            switch field[..<colon] {
            case "text":
                let text = scalar(value, rows: rows, next: &index)
                if isInWord { entries[last].words[entries[last].words.count - 1].text = text } else { entries[last].text = text }
            case "start_ms":
                if isInWord { entries[last].words[entries[last].words.count - 1].start = seconds(value) } else { entries[last].start = seconds(value) }
            case "end_ms":
                if isInWord { entries[last].words[entries[last].words.count - 1].end = seconds(value) } else { entries[last].end = seconds(value) }
            default: break
            }
        }
        guard entries.contains(where: { $0.words.count > 1 }) else { return nil }
        return entries.prefix(2 * Lyrics.mostLines).compactMap { entry in
            guard let start = entry.start ?? entry.words.first?.start else { return nil }
            let text = Lyrics.line(entry.text)
            let words = words(entry, in: text)
            return Lyrics.Mark(at: start, end: words?.last.map { max(entry.end ?? 0, $0.end) } ?? entry.end, text: text, words: words)
        }
    }

    private static func seconds(_ value: String) -> Double? {
        Double(value).flatMap { $0.isFinite && $0 >= 0 ? $0 / 1000 : nil }
    }

    /// Its words where they stand in the line, each until the next or its own end; nil where one is not found, has no time or
    /// comes before the one it follows: the line is then lit whole.
    private static func words(_ entry: Entry, in text: String) -> [Lyrics.Word]? {
        let line = text as NSString
        var words: [Lyrics.Word] = [], at = 0
        for word in entry.words {
            let wanted = Lyrics.word(word.text)
            if wanted.isEmpty { continue }
            let found = line.range(of: wanted, options: .literal, range: NSRange(location: at, length: line.length - at))
            // (Only spaces may be between one and the next.)
            guard found.location != NSNotFound, line.substring(with: NSRange(location: at, length: found.location - at)).allSatisfy(\.isWhitespace),
                  let start = word.start, start >= words.last?.start ?? 0 else { return nil }
            at = found.location + found.length
            words.append(Lyrics.Word(from: found.location, to: at, start: start, end: word.end ?? .infinity))
        }
        guard !words.isEmpty, line.substring(from: at).allSatisfy(\.isWhitespace) else { return nil }
        let begun = words[words.count - 1].start, known = entry.end ?? 0
        let last = known - begun >= 0.5 ? known : max(known, begun + held(words))
        for index in words.indices {
            let limit = index + 1 < words.count ? words[index + 1].start : last
            words[index].end = max(min(words[index].end, limit), words[index].start)
        }
        return words
    }

    /// About how long the last word of a line is sung. The file ends the line as that word has hardly begun, at times 30 ms
    /// after its start: it goes by the pace of the words before, and a last one is held a little.
    private static func held(_ words: [Lyrics.Word]) -> TimeInterval {
        let paces = zip(words, words.dropFirst()).map { ($1.start - $0.start) / Double(max($0.to - $0.from, 1) + 1) }.sorted()
        let pace = paces.isEmpty ? 0.09 : paces[paces.count / 2], last = words[words.count - 1]
        return min(max(pace * Double(last.to - last.from + 1) * 1.4, 0.35), 1.4)
    }

    static let largest = 1_000_000

    /// A text in YAML: plain, in single or in double quotes, and gone on with in the rows below where it is long.
    private static func scalar(_ value: String, rows: [String], next index: inout Int) -> String {
        guard let quote = value.first, quote == "'" || quote == "\"" else {
            var text = value
            while index < rows.count {
                let row = rows[index].trimmingCharacters(in: .whitespaces)
                if row.isEmpty || row.hasPrefix("- ") || !rows[index].hasPrefix(" ") || row.contains(/^(text|start_ms|end_ms|words):/) { break }
                text += " " + row
                index += 1
            }
            return text
        }
        var text = "", rest = Substring(value.dropFirst())
        while true {
            var isJoined = false
            while let character = rest.popFirst() {
                if character == quote {
                    // Two of them are one that is part of the text.
                    guard quote == "'", rest.first == "'" else { return text }
                    rest.removeFirst()
                    text.append("'")
                } else if character == "\\", quote == "\"" {
                    guard let escaped = rest.popFirst() else { isJoined = true; break }
                    switch escaped {
                    case "n", "t", "r": text.append(" ")
                    case "x", "u", "U":
                        let digits = rest.prefix(escaped == "x" ? 2 : escaped == "u" ? 4 : 8)
                        rest = rest.dropFirst(digits.count)
                        if let scalar = UInt32(digits, radix: 16).flatMap(Unicode.Scalar.init) { text.unicodeScalars.append(scalar) }
                    default: text.append(escaped)
                    }
                } else {
                    text.append(character)
                }
            }
            guard index < rows.count, rows[index].isEmpty || rows[index].hasPrefix(" ") else { return text }
            rest = Substring(rows[index].trimmingCharacters(in: .whitespaces))
            index += 1
            if !isJoined { text.append(" ") }
        }
    }
}
