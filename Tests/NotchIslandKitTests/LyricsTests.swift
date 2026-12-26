import AppKit
import SwiftUI
import Synchronization
import Testing
@testable import NotchIslandKit

// Every word sung here is made up: no real song's are in the tests (`LyricsDemo`).

@Suite struct LyricsReadingTests {
    @Test func linesWithTheirTimes() throws {
        let lines = try #require(Lyrics.timed(lrc: "[ti:Made Up]\n[00:01.50]One little line\n[00:05.00]Another little line\n[00:09.25]\n[00:20]Last of them", duration: 60))
        #expect(lines.map(\.text) == ["One little line", "Another little line", "Last of them"])
        #expect(lines.map(\.start) == [1.5, 5, 20])
        #expect(lines[0].end == 5)
        // Up to the mark without words; the last as long as it takes to sing.
        #expect(lines[1].end == 9.25)
        #expect(lines[2].end > 23 && lines[2].end < 30)
    }

    @Test func repeatedAndUnorderedTimes() throws {
        let lines = try #require(Lyrics.timed(lrc: "[00:30.00][00:10.00]Chorus made up\r\n[00:20.00]Verse made up", duration: nil))
        #expect(lines.map(\.text) == ["Chorus made up", "Verse made up", "Chorus made up"])
        #expect(lines.map(\.start) == [10, 20, 30])
    }

    @Test func offsetWordTimesAndNotes() throws {
        let lines = try #require(Lyrics.timed(lrc: "[offset:+500]\n[00:02.00]<00:02.00>Word <00:02.40>by <00:02.90>word\n[00:04.00]♪\n[00:12.00]After the notes", duration: nil))
        #expect(lines.map(\.text) == ["Word by word", "After the notes"])
        #expect(lines[0].start == 1.5 && lines[0].end == 3.5 && lines[1].start == 11.5)
    }

    @Test func twoVoicesAtOnceAreOneLine() throws {
        let lines = try #require(Lyrics.timed(lrc: "[00:02.00]First voice\n[00:02.00]Second voice\n[00:06.00]Both", duration: nil))
        #expect(lines.map(\.text) == ["First voice\nSecond voice", "Both"])
    }

    @Test func aShortRestIsNoneAndALongLineEnds() throws {
        let lines = try #require(Lyrics.timed(lrc: "[00:02.00]Short\n[00:04.00]\n[00:06.00]Then on\n[00:40.00]Much later", duration: nil))
        #expect(lines[0].end == 6)
        // No mark, half a minute to the next: over long before it.
        #expect(lines[1].end < 16)
    }

    @Test(arguments: ["", "no times at all\nnot one", "[00:01.00]only one", "[00:99.00]a\n[xx:01]b", "[ar:Someone]\n[al:Something]", "[[[[[", "[00:01.00]\n[00:02.00]"])
    func nothingToGoBy(_ text: String) { #expect(Lyrics.timed(lrc: text, duration: 100) == nil) }

    @Test func aServersAnswerIsLimited() throws {
        let many = (0..<5000).map { String(format: "[%02d:%02d.00]%@", $0 / 60, $0 % 60, String(repeating: "x", count: 900)) }.joined(separator: "\n")
        let lines = try #require(Lyrics.timed(lrc: many, duration: nil))
        #expect(lines.count <= Lyrics.mostLines && lines.allSatisfy { $0.text.count <= Lyrics.longestLine })
        #expect(Lyrics.plain(String(repeating: "a\n", count: 100_000)).count <= Lyrics.mostLines)
        // Beyond the song's end: another recording's.
        #expect(try #require(Lyrics.timed(lrc: "[00:01.00]a\n[00:02.00]b\n[09:00.00]c", duration: 60)).count == 2)
    }

    @Test func plainLinesKeepTheirVerses() {
        #expect(Lyrics.plain("\n\n One  line \n\n\n\nTwo\u{0000}\n♪\n\n") == ["One line", "", "Two"])
    }
}

@Suite struct LyricsMomentTests {
    private let lines = [Lyrics.Line(start: 10, end: 14, text: "a"), Lyrics.Line(start: 14, end: 18, text: "b"), Lyrics.Line(start: 40, end: 45, text: "c")]

    @Test(arguments: [(0.0, nil, 0), (9.7, nil, 0), (9.8, 0, 0), (13.7, 0, 0), (13.8, 1, 1), (17.8, 1, 1), (18.3, 1, 1), (18.5, nil, 2), (30, nil, 2), (39.8, 2, 2), (45.3, 2, 2), (50, nil, 2)] as [(TimeInterval, Int?, Int)])
    func whichLine(position: TimeInterval, current: Int?, anchor: Int) {
        #expect(LyricsMoment(lines, at: position) == LyricsMoment(current: current, anchor: anchor))
    }

    @Test func sleepsUntilSomethingChanges() throws {
        var position = 0.0, changes: [Int?] = []
        while let next = LyricsMoment.next(lines, after: position) {
            #expect(next > 0)
            position += next + 0.001
            changes.append(LyricsMoment(lines, at: position).current)
            try #require(changes.count < 20)
        }
        #expect(changes == [0, 1, nil, 2, nil])
    }

    /// Lines without a breath between them: one stays until its last word is through.
    @Test func aLastWordIsSungToItsEnd() {
        func line(_ start: Double, _ end: Double, sungTo: Double) -> Lyrics.Line {
            .init(start: start, end: end, text: "Made up", words: [.init(from: 0, to: 4, start: start, end: sungTo - 0.5), .init(from: 5, to: 7, start: sungTo - 0.5, end: sungTo)])
        }
        let close = [line(10, 14, sungTo: 13.97), line(14, 18, sungTo: 16), line(18, 20, sungTo: 19.5)]
        #expect(LyricsMoment(close, at: 13.88).current == 0 && LyricsMoment(close, at: 13.92).current == 1)
        // A breath: read ahead again.
        #expect(LyricsMoment(close, at: 17.74).current == 1 && LyricsMoment(close, at: 17.76).current == 2)
        // Never before the one before has begun.
        let quick = [line(10, 10.05, sungTo: 10.05), line(10.05, 12, sungTo: 11)]
        #expect(LyricsMoment.comes(quick, 1) >= 10)
    }
}

@Suite struct LyricsQueryTests {
    private func item(_ title: String, _ artist: String, _ duration: TimeInterval? = 200, _ app: String? = "com.apple.Music") -> NowPlayingItem {
        NowPlayingItem(title: title, artist: artist, album: "An Album Nobody Is Told Of", duration: duration, artworkData: nil, bundleIdentifier: app)
    }

    @Test func onlySongsAreAskedFor() {
        #expect(LyricsQuery.answer(for: item("Made Up", "Nobody"), inBrowsers: false) == .ask(LyricsQuery(title: "Made Up", artist: "Nobody", duration: 200)))
        for other in [item("Made Up", ""), item("", "Nobody"), item("Made Up", "Nobody", nil), item("Made Up", "Nobody", 10), item("Made Up", "Nobody", 5000),
                      item("Home film", "Me", 200, "com.apple.QuickTimePlayerX"), item("An Episode", "A Show", 800, "com.apple.podcasts")] {
            #expect(LyricsQuery.answer(for: other, inBrowsers: true) == .notASong)
        }
    }

    @Test func browsersOnlyWhenAsked() {
        let video = item("The Notches - Island Lights (Official Video)", "NotchesVEVO", 200, "com.apple.Safari")
        #expect(LyricsQuery.answer(for: video, inBrowsers: false) == .browser)
        #expect(LyricsQuery.answer(for: video, inBrowsers: true) == .ask(LyricsQuery(title: "Island Lights", artist: "The Notches", duration: 200)))
        #expect(LyricsQuery.answer(for: item("Island Lights", "The Notches - Topic", 200, "com.google.Chrome"), inBrowsers: true)
            == .ask(LyricsQuery(title: "Island Lights", artist: "The Notches", duration: 200)))
    }

    @Test func theSameSong() {
        let song = LyricsQuery(title: "Island Lights (feat. Somebody) - Remastered 2011", artist: "The Notches, Somebody", duration: 200)
        #expect(song.isSame(title: "Ísland lights", artist: "Notches"))
        #expect(!song.isSame(title: "Island Nights", artist: "The Notches"))
        #expect(!song.isSame(title: "Island Lights", artist: "Another Band"))
        #expect(!song.isSame(title: "Island Lights", artist: ""))
    }

    @Test func offUntilTurnedOn() throws {
        #expect(!LyricsSettings().isOn && !LyricsSettings().inBrowsers)
        #expect(try !JSONDecoder().decode(LyricsSettings.self, from: Data("{}".utf8)).isOn)
        #expect(try JSONDecoder().decode(LyricsSettings.self, from: Data(#"{"isOn":true,"inBrowsers":"?"}"#.utf8)).inBrowsers == false)
    }
}

@Suite struct LRCLIBTests {
    /// Stands in for the server: what it was asked, and an answer to each.
    private final class Server: Sendable {
        let asked = Mutex<[URLRequest]>([])
        let answers: [String: (Int, String)]
        init(_ answers: [String: (Int, String)]) { self.answers = answers }

        var source: LRCLIB {
            LRCLIB { request in
                self.asked.withLock { $0.append(request) }
                let (status, body) = self.answers[request.url!.path] ?? (404, "{}")
                return (Data(body.utf8), HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: status == 429 ? ["Retry-After": "120"] : nil)!)
            }
        }
    }

    private let song = LyricsQuery(title: "Island + Lights & More", artist: "The Notches", duration: 214)
    private static let timed = #""syncedLyrics":"[00:01.00]Made up one\n[00:05.00]Made up two","plainLyrics":"Made up one\nMade up two""#

    private func record(_ words: String, duration: Double = 214, title: String = "Island + Lights & More") -> String {
        #"{"trackName":"\#(title)","artistName":"The Notches","duration":\#(duration),"instrumental":false,\#(words)}"#
    }

    @Test func asksForTheSongAndNothingElse() async throws {
        let server = Server(["/api/get": (200, record(Self.timed))])
        guard case .timed(let lines) = try await server.source.lyrics(for: song) else { Issue.record("no timed lines"); return }
        #expect(lines.count == 2)
        let requests = server.asked.withLock { $0 }
        #expect(requests.count == 1)
        let url = try #require(requests.first?.url), parts = try #require(URLComponents(url: url, resolvingAgainstBaseURL: false))
        #expect(parts.scheme == "https" && parts.host == "lrclib.net")
        #expect(Dictionary(uniqueKeysWithValues: (parts.queryItems ?? []).map { ($0.name, $0.value) })
            == ["track_name": "Island + Lights & More", "artist_name": "The Notches", "duration": "214"])
        #expect(url.absoluteString.contains("%2B"))
        #expect(requests.allSatisfy { $0.httpBody == nil && $0.httpMethod == "GET" && $0.value(forHTTPHeaderField: "Cookie") == nil })
    }

    @Test func searchesOnceMoreWithoutTimes() async throws {
        let server = Server(["/api/get": (200, record(#""syncedLyrics":null,"plainLyrics":"Made up one""#)),
                             "/api/search": (200, "[\(record(Self.timed, duration: 260)),\(record(Self.timed, duration: 215)),\(record(Self.timed, title: "Another"))]")])
        guard case .timed = try await server.source.lyrics(for: song) else { Issue.record("no timed lines"); return }
        #expect(server.asked.withLock { $0.count } == 2)
        // Only another recording has times: the words alone.
        let far = Server(["/api/get": (200, record(#""syncedLyrics":null,"plainLyrics":"Made up one""#)), "/api/search": (200, "[\(record(Self.timed, duration: 260))]")])
        #expect(try await far.source.lyrics(for: song) == .plain(["Made up one"]))
    }

    /// The words timed one by one are believed before the LRC text, whose times run past the end of the song.
    @Test func believesTheTimedWords() async throws {
        let file = """
        version: '1.0'
        metadata:
          title: Island Lights
          duration_ms: 214000
        lines:
        - text: 'Made up: it''s the first,
            and a long one'
          start_ms: 16840
          end_ms: 20184
          words:
          - text: 'Made '
            start_ms: 16840
          - text: up
            start_ms: 17166
        - text: Made up two that is so long that it
            goes on below
          start_ms: 21000
          end_ms: 23000
          words:
          - text: "Made "
            start_ms: 21000
        - text: "Made \\"up\\" \\u0151 three"
          start_ms: 200211
          end_ms: 203000
          words:
          - text: 'Made '
            start_ms: 200211
            end_ms: 200500
          - text: "\\""
            start_ms: 200700
          - text: "up\\" "
            start_ms: 201000
            end_ms: 201400
          - text: "\\u0151 "
            start_ms: 201400
          - text: three
            start_ms: 202000
        plain: |-
          Made up
          - text: none of this
        """
        let even = (0...49).map { "[\(String(format: "%02d:%05.2f", $0 * 5 / 60, Double($0 * 5 % 60)))]Made up \($0)" }.joined(separator: "\n") + "\n[04:20.00]Made up last"
        func words(_ file: String?) throws -> String {
            let values = ["trackName": "Island + Lights & More", "artistName": "The Notches", "syncedLyrics": even, "plainLyrics": "Made up one\nMade up two", "lyricsfile": file]
            var object = values.compactMapValues { $0 as Any? }
            object["duration"] = 214
            return String(decoding: try JSONSerialization.data(withJSONObject: object), as: UTF8.self)
        }
        guard case .timed(let lines) = try await Server(["/api/get": (200, words(file))]).source.lyrics(for: song) else { Issue.record("no timed lines"); return }
        #expect(lines == [
            // (Words that are not the line's own words light it whole.)
            .init(start: 16.84, end: 21, text: "Made up: it's the first, and a long one"),
            .init(start: 21, end: 23, text: "Made up two that is so long that it goes on below"),
            .init(start: 200.211, end: 203, text: "Made \"up\" ő three", words: [
                .init(from: 0, to: 4, start: 200.211, end: 200.5), .init(from: 5, to: 6, start: 200.7, end: 201), .init(from: 6, to: 9, start: 201, end: 201.4),
                .init(from: 10, to: 11, start: 201.4, end: 202), .init(from: 12, to: 17, start: 202, end: 203)])])
        // A file that ends a line as its last word begins: the word is sung at the pace of the others, and the line stays for it.
        let cut = """
        lines:
        - text: Made up line
          start_ms: 10000
          end_ms: 11010
          words:
          - text: Made
            start_ms: 10000
          - text: up
            start_ms: 10500
          - text: line
            start_ms: 11000
        - text: Made up next
          start_ms: 20000
          end_ms: 21000
          words:
          - text: Made
            start_ms: 20000
          - text: up next
            start_ms: 20500
        """
        let short = try #require(LyricsFile.wordTimed(cut, duration: 214))
        #expect(short[0].end == short[0].words?.last?.end && (11.35...12.4).contains(short[0].end))
        // Without them the wrong times are not used: the words alone.
        #expect(try await Server(["/api/get": (200, words(nil))]).source.lyrics(for: song) == .plain(["Made up one", "Made up two"]))
        // A file without words' times, or cut off anywhere, says nothing wrong and ends.
        #expect(LyricsFile.wordTimed("lines:\n- text: Made up\n  start_ms: 1000\n- text: Made up\n  start_ms: 2000", duration: 214) == nil)
        for length in 0...file.count { _ = LyricsFile.wordTimed(String(file.prefix(length)), duration: 214) }
    }

    @Test func isNotSentElsewhere() {
        #expect(LRCLIB.isHome(URL(string: "https://lrclib.net/api/get?x=1")))
        for other in ["http://lrclib.net/api/get", "https://lrclib.net.example.com/", "https://www.example.com/lrclib.net", "https://user@example.com/"] {
            #expect(!LRCLIB.isHome(URL(string: other)))
        }
        #expect(!LRCLIB.isHome(nil))
    }

    @Test func noneInstrumentalAndNoSense() async throws {
        #expect(try await Server([:]).source.lyrics(for: song) == nil)
        #expect(try await Server(["/api/get": (200, #"{"trackName":"x","artistName":"y","duration":214,"instrumental":true}"#)]).source.lyrics(for: song) == .instrumental)
        await #expect(throws: LyricsFailure.unreachable) { try await Server(["/api/get": (200, "<html>")]).source.lyrics(for: song) }
        await #expect(throws: LyricsFailure.unreachable) { try await Server(["/api/get": (500, "")]).source.lyrics(for: song) }
        await #expect(throws: LyricsFailure.busy(120)) { try await Server(["/api/get": (429, "")]).source.lyrics(for: song) }
        await #expect(throws: LyricsFailure.unreachable) { try await LRCLIB { _ in throw URLError(.notConnectedToInternet) }.lyrics(for: song) }
    }

    @Test func keepsWhatItFound() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("ni-lyrics-\(UUID().uuidString)")
        let store = LyricsStore(folder: folder), now = Date(timeIntervalSince1970: 1_000_000)
        defer { store.removeAll() }
        #expect(store.entry(for: song, now: now) == nil)
        store.save(.plain(["Made up"]), for: song, now: now)
        #expect(store.entry(for: song, now: now + 86_400)?.lyrics == .plain(["Made up"]))
        #expect(store.entry(for: song, now: now + 100 * 86_400) == nil)
        store.save(nil, for: song, now: now)
        #expect(store.entry(for: song, now: now + 86_400) != nil && store.entry(for: song, now: now + 4 * 86_400) == nil)
        // One kept by an older reading of the answers is asked for again.
        let kept = try #require(FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil).first)
        try JSONEncoder().encode(LyricsStore.Entry(lyrics: .plain(["Made up"]), date: now, version: nil)).write(to: kept)
        #expect(store.entry(for: song, now: now) == nil)
        // The file's name does not say which song it is.
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path).allSatisfy { !$0.localizedCaseInsensitiveContains("island") })
        store.removeAll()
        #expect(!FileManager.default.fileExists(atPath: folder.path))
    }
}

/// The controller, with a source of its own.
@MainActor @Suite struct LyricsCenterTests {
    private final class Source: LyricsSource {
        let asked = Mutex<[LyricsQuery]>([]), answer: Result<Lyrics?, LyricsFailure>
        init(_ answer: Result<Lyrics?, LyricsFailure>) { self.answer = answer }
        func lyrics(for query: LyricsQuery) async throws(LyricsFailure) -> Lyrics? {
            asked.withLock { $0.append(query) }
            return try answer.get()
        }
        var count: Int { asked.withLock { $0.count } }
    }

    private static let lines = LyricsDemo.lines
    private func center(_ source: Source, delay: Duration = .zero) -> LyricsCenter { LyricsCenter(source: source, store: nil, askDelay: delay) }

    private func inputs(_ title: String = "Island Lights", at position: TimeInterval = 28, playing: Bool = true, notch: Bool = true) -> LyricsCenter.Inputs {
        LyricsCenter.Inputs(isOn: true, answer: .ask(LyricsQuery(title: title, artist: "The Notches", duration: 214)), isPlaying: playing,
                            clock: PlaybackClock(elapsed: position, at: .now, rate: playing ? 1 : 0), wantsNotch: notch && playing)
    }

    private func until(_ done: () -> Bool) async { for _ in 0..<400 where !done() { try? await Task.sleep(for: .milliseconds(5)) } }

    @Test func offAsksNothing() async {
        let source = Source(.success(.timed(Self.lines))), center = center(source)
        center.acquire()
        var off = inputs()
        off.isOn = false
        center.apply(off)
        try? await Task.sleep(for: .milliseconds(60))
        #expect(source.count == 0 && center.state == .off && !center.isUnderNotch)
    }

    @Test func asksOnlyWhileSomebodyLooks() async {
        let source = Source(.success(.timed(Self.lines))), center = center(source)
        center.apply(inputs(notch: false))
        try? await Task.sleep(for: .milliseconds(60))
        #expect(source.count == 0 && center.state == .idle)
        center.acquire()
        await until { center.lines != nil }
        #expect(source.count == 1 && center.moment != nil && !center.isUnderNotch)
        center.release()
        center.acquire()
        center.apply(inputs())
        try? await Task.sleep(for: .milliseconds(30))
        #expect(source.count == 1)
        #expect(center.isUnderNotch && center.underNotch?.text == Self.lines[3].text)
    }

    @Test func songsSkippedThroughAreNotAskedFor() async {
        let source = Source(.success(nil)), center = center(source, delay: .milliseconds(80))
        for title in ["One", "Two", "Three", "Four"] {
            center.apply(inputs(title))
            try? await Task.sleep(for: .milliseconds(10))
        }
        await until { center.state == .missing }
        #expect(source.asked.withLock { $0.map(\.title) } == ["Four"])
    }

    @Test func pausedAndInARestThePillIsPlain() async {
        let center = center(Source(.success(.timed(Self.lines))))
        center.apply(inputs())
        await until { center.lines != nil }
        #expect(center.isUnderNotch)
        center.apply(inputs(playing: false))
        #expect(!center.isUnderNotch && center.moment?.current == 3 && center.underNotch != nil)
        center.apply(inputs(at: 46))
        #expect(!center.isUnderNotch && center.moment?.current == nil)
        // Wound on: at once where it is.
        center.apply(inputs(at: 57))
        #expect(center.underNotch?.text == Self.lines[7].text)
    }

    @Test func goesOnByItself() async throws {
        let center = center(Source(.success(.timed(Self.lines))))
        center.apply(inputs())
        await until { center.lines != nil }
        center.apply(inputs(at: Self.lines[4].start - LyricsMoment.lead - 0.15))
        #expect(center.moment?.current == 3)
        await until { center.moment?.current == 4 }
        #expect(center.underNotch?.text == Self.lines[4].text)
    }

    @Test func wordsWithoutTimesAreNeverUnderTheNotch() async {
        for words in [Lyrics.plain(["Made up"]), .instrumental] {
            let center = center(Source(.success(words)))
            center.apply(inputs())
            await until { center.state == .found(words) }
            #expect(center.state == .found(words) && !center.isUnderNotch && center.moment == nil)
        }
    }

    @Test func noAnswerIsSaidAndAskedAgain() async {
        let source = Source(.failure(.unreachable)), center = center(source)
        center.apply(inputs())
        await until { center.state == .unreachable }
        #expect(source.count == 1)
        center.tryAgain()
        await until { source.count == 2 }
        #expect(source.count == 2)
        // Asked too often: not again for a while.
        let busy = Source(.failure(.busy(120))), other = self.center(busy)
        other.apply(inputs())
        await until { other.state == .unreachable }
        other.tryAgain()
        await until { other.state == .unreachable }
        #expect(busy.count == 1)
    }

    @Test func aSongWithoutItsPlaceShowsItsWords() async {
        let center = center(Source(.success(.timed(Self.lines))))
        var unknown = inputs()
        unknown.clock = nil
        center.apply(unknown)
        await until { center.lines != nil }
        #expect(center.lines != nil && center.moment == nil && !center.isUnderNotch)
    }
}

@Suite struct LyricsIslandTests {
    @Test func comesLastOfAll() {
        var inputs = IslandInputs(nowPlayingActive: true, lyricsActive: true)
        #expect(IslandResolver.resolve(inputs) == .compact(.lyrics))
        inputs.banner = .level(.volume)
        #expect(IslandResolver.resolve(inputs) == .banner(.level(.volume)))
        inputs.banner = nil
        for (change, shown) in [({ $0.countdownActive = true }, .compact(.timer)), ({ $0.stopwatchActive = true }, .compact(.stopwatch)), ({ $0.recordingActive = true }, .compact(.recording)),
                                ({ $0.meetingActive = true }, .compact(.meeting)), ({ $0.updateNoticeActive = true }, .compact(.update)), ({ $0.isHidden = true }, .idle),
                                ({ $0.nowPlayingActive = false }, .idle), ({ $0.wantsExpanded = true }, .expanded(.home))] as [((inout IslandInputs) -> Void, IslandPresentation)] {
            var other = inputs
            change(&other)
            #expect(IslandResolver.resolve(other) == shown)
        }
    }

    @Test func asLowAsANewTracksTitle() {
        for size in [0.8, 1, 1.3] {
            var layout = IslandLayout(notch: CGSize(width: 185, height: 32), scale: .standard, screen: CGSize(width: 1512, height: 982))
            layout.trackTitleSize = size
            #expect(layout.size(for: .compact(.lyrics)) == layout.size(for: .banner(.trackTitle)))
            #expect(layout.bottomRadius(for: .compact(.lyrics)) == layout.bottomRadius(for: .banner(.trackTitle)))
            #expect(layout.shoulderRadius(for: .compact(.lyrics)) == layout.shoulderRadius(for: .banner(.trackTitle)))
            // With its larger look the title's notice is larger; a line of the song is not.
            layout.trackTitleDetailed = true
            #expect(layout.size(for: .compact(.lyrics)).height < layout.size(for: .banner(.trackTitle)).height)
        }
        #expect(!IslandPresentation.compact(.lyrics).isPillShaped && IslandPresentation.compact(.nowPlaying).isPillShaped)
    }

    @Test func demos() {
        #expect(AppCommand.parse(URL(string: "notchisland://demo/lyrics")!) == .demo(.lyrics(LyricsDemo())))
        #expect(AppCommand.parse(URL(string: "notchisland://demo/lyrics?on=0")!) == .demo(.lyrics(nil)))
        #expect(AppCommand.parse(URL(string: "notchisland://demo/lyrics?state=nonsense")!) == nil)
        #expect(LyricsDemo(["state": "plain", "notch": "0", "at": "900"]).map { [$0.kind == .plain, !$0.isUnderNotch, $0.position == 214] } == [true, true, true])
        #expect(LyricsDemo.lines.count == 22 && LyricsDemo.plain.filter { !$0.isEmpty }.count == 22)
    }

    /// The song's name goes to the source and nowhere else: not to the log, a report or the counts.
    @Test func whatIsKeptQuiet() throws {
        let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../Sources/NotchIslandKit/Features/Lyrics").standardized
        for file in try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil) {
            let text = try String(contentsOf: file, encoding: .utf8)
            for line in text.split(separator: "\n") where line.contains("Log.") {
                #expect(!line.contains("title") && !line.contains("artist") && !line.contains("query") && !line.contains("song"), "\(line)")
            }
            #expect(!text.contains("Telemetry") && !text.contains("Diagnostics"))
        }
    }
}

@MainActor @Suite struct LyricsScrollTests {
    private func view(_ lines: [String] = LyricsDemo.lines.map(\.text), at moment: LyricsMoment?) -> (LyricsScrollView, LyricsDocument) {
        let view = LyricsScrollView()
        view.frame = CGRect(x: 0, y: 0, width: 240, height: 130)
        view.show(content(lines, isTimed: moment != nil), at: moment)
        return (view, view.documentView as! LyricsDocument)
    }

    private func content(_ lines: [String], isTimed: Bool, points: CGFloat = 16) -> LyricsScrollView.Content {
        LyricsScrollView.Content(lines: lines, isTimed: isTimed, points: points, color: Color.Resolved(red: 1, green: 1, blue: 1))
    }

    private func layer(_ line: Int, _ document: LyricsDocument) -> CALayer? {
        let frame = document.lines.first { $0.index == line }?.frame
        return document.content.sublayers?.first { $0.frame == frame }
    }

    @Test func theLineSungStandsInItsPlace() throws {
        let (view, document) = view(at: LyricsMoment(current: 9, anchor: 9))
        let sung = try #require(layer(9, document))
        #expect(sung.opacity == 1 && sung.sublayers?.first?.contents != nil)
        #expect(abs(sung.frame.midY - view.contentView.bounds.minY - 130 * LyricsScrollView.focus) < 1.5)
        #expect(try #require(layer(10, document)).opacity < 0.5)
        // Only those near are drawn.
        #expect((document.content.sublayers?.count ?? 0) < 9 && layer(0, document) == nil)
        for (line, anchor) in [(10, 10), (0, 0), (21, 21)] {
            view.show(content(LyricsDemo.lines.map(\.text), isTimed: true), at: LyricsMoment(current: line, anchor: anchor))
            #expect(try #require(layer(line, document)).opacity == 1)
            #expect(abs(try #require(layer(line, document)).frame.midY - view.contentView.bounds.minY - 130 * LyricsScrollView.focus) < 1.5)
        }
        // In a rest none is bright, and the next one waits in the place.
        view.show(content(LyricsDemo.lines.map(\.text), isTimed: true), at: LyricsMoment(current: nil, anchor: 6))
        #expect(try #require(layer(6, document)).opacity < 0.5)
    }

    /// Counts the scrolling that comes through to the panel.
    private final class Panel: NSView {
        var scrolls = 0
        override func scrollWheel(with event: NSEvent) { scrolls += 1 }
    }

    /// In a window (off every screen a scroll view takes no scrolling), its place on no whole point, as on the board.
    private func shown(_ size: CGSize, _ moment: LyricsMoment?) -> (LyricsScrollView, Panel, NSWindow) {
        let window = NSWindow(contentRect: CGRect(x: 100, y: 100, width: 400, height: 300), styleMask: .borderless, backing: .buffered, defer: false)
        let panel = Panel(), view = LyricsScrollView()
        window.isReleasedWhenClosed = false
        window.alphaValue = 0
        window.ignoresMouseEvents = true
        window.contentView = panel
        panel.addSubview(view)
        view.frame = CGRect(origin: CGPoint(x: 10.3, y: 10), size: size)
        window.orderBack(nil)
        view.show(content(LyricsDemo.lines.map(\.text), isTimed: moment != nil), at: moment)
        return (view, panel, window)
    }

    /// How far the words are beside their place.
    private func aside(_ view: LyricsScrollView) -> CGFloat { abs(view.convert(CGPoint.zero, from: view.documentView).x) }

    /// Two fingers over the words, each step `x` and `y` further; how far the words went sideways at most.
    private func scroll(_ view: LyricsScrollView, _ x: Int32, _ y: Int32, phased: Bool = true) async throws -> CGFloat {
        var most: CGFloat = 0
        for step in 0..<12 {
            let event = try #require(CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 2, wheel1: y, wheel2: x, wheel3: 0))
            // (Began, changed, ended.)
            if phased { event.setIntegerValueField(.scrollWheelEventScrollPhase, value: step == 0 ? 1 : step == 11 ? 4 : 2) }
            view.scrollWheel(with: try #require(NSEvent(cgEvent: event)))
            try await Task.sleep(for: .milliseconds(8))
            most = max(most, aside(view))
        }
        return most
    }

    /// Fingers that go sideways, or not quite straight up, push the words nowhere but up and down, nor the panel's page with them.
    @Test(arguments: [CGSize(width: 240, height: 130), CGSize(width: 244.33, height: 101.7)]) func theWordsGoUpAndDownOnly(size: CGSize) async throws {
        let (view, panel, window) = shown(size, LyricsMoment(current: 9, anchor: 9))
        defer { window.orderOut(nil); window.contentView = nil }
        for phased in [true, false] {
            for (x, y) in [(-14, 0), (14, 0), (-14, -3), (12, 9), (-3, -9)] as [(Int32, Int32)] {
                let before = view.contentView.bounds.minY
                #expect(try await scroll(view, x, y, phased: phased) < 0.01, "\(x) \(y)")
                let moved = view.contentView.bounds.minY - before
                #expect(y == 0 ? abs(moved) < 0.5 : moved * CGFloat(-y) > 0, "\(x) \(y): \(moved)")
            }
        }
        view.contentView.scroll(to: CGPoint(x: 40, y: 100))
        #expect(aside(view) < 0.01 && view.contentView.bounds.minY == 100)
        #expect(panel.scrolls == 0)
    }

    /// Left alone after a scroll, it goes back to the line being sung, the one it is by then.
    @Test func goesBackToTheLineSung() async throws {
        let (view, _, window) = shown(CGSize(width: 240, height: 130), LyricsMoment(current: 9, anchor: 9))
        defer { window.orderOut(nil); window.contentView = nil }
        let clock = ContinuousClock(), place = view.contentView.bounds.minY
        _ = try await scroll(view, 2, -14)
        let ended = clock.now, left = view.contentView.bounds.minY
        #expect(left > place + 60)
        view.show(content(LyricsDemo.lines.map(\.text), isTimed: true), at: LyricsMoment(current: 10, anchor: 10))
        try await Task.sleep(for: .seconds(LyricsScrollView.browseTime - 1))
        // (Not on a Mac so busy that the time is over already.)
        if clock.now - ended < .seconds(LyricsScrollView.browseTime - 0.3) { #expect(abs(view.contentView.bounds.minY - left) < 60) }
        for _ in 0..<100 where abs(view.contentView.bounds.minY - left) < 60 || view.contentView.bounds.minY >= left { try await Task.sleep(for: .milliseconds(50)) }
        let (still, _) = self.view(at: LyricsMoment(current: 10, anchor: 10))
        #expect(abs(view.contentView.bounds.minY - still.contentView.bounds.minY) < 1.5)
    }

    /// Whatever the room, the line being sung is not under a soft edge; where there is more than enough the edges are as soft as ever.
    @Test func theLineSungIsReadWhole() {
        for height in stride(from: CGFloat(34), through: 160, by: 3) {
            for width in [CGFloat(90), 120, 180, 260] {
                for points in [CGFloat(11.5), 12.5, 16] {
                    let content = content(LyricsDemo.lines.map(\.text), isTimed: true, points: points), all = LyricsScrollView.arranged(content, in: CGSize(width: width, height: height))
                    let fade = LyricsScrollView.fade(content, height)
                    for line in all.frames where line.height <= height {
                        let top = LyricsScrollView.place(of: line, in: height, of: all.height, content), edge = LyricsScrollView.edges(around: line, from: top, in: height, content)
                        // (A frame has some air over its letters.)
                        #expect(CGFloat(edge.top) * height * 0.8 <= line.minY - top + 0.51 && CGFloat(edge.bottom) * height * 0.8 <= top + height - line.maxY + 0.51)
                        if line.height < height * 0.6 { #expect(abs(edge.top - fade) < 0.02 && abs(edge.bottom - fade) < 0.02, "\(width)×\(height) \(points)") }
                    }
                }
            }
        }
    }

    /// One higher than the list is gone through as it is sung: from its first row to its last, each in sight as the voice is there.
    @Test(arguments: [true, false]) func aLineHigherThanTheListGoesOn(hasWords: Bool) {
        let long = LyricsDemo.lines.map(\.text).max { $0.count < $1.count } ?? "", content = content([long], isTimed: true, points: 12)
        let words: [Lyrics.Word]? = hasWords ? (0..<20).map { Lyrics.Word(from: $0 * long.count / 20, to: ($0 + 1) * long.count / 20, start: 10 + Double($0) * 0.4, end: 10.4 + Double($0) * 0.4) } : nil
        let line = Lyrics.Line(start: 10, end: 18, text: long, words: words)
        let high = LyricsScrollView.arranged(content, in: CGSize(width: 128, height: 44)).frames[0].height
        #expect(high > 80)
        var time: TimeInterval = 10, by: CGFloat = -1, steps = 0
        #expect(LyricsScrollView.shift(line, high: high, in: 44, content, at: 9).by == 0)
        while steps < 50 {
            let now = LyricsScrollView.shift(line, high: high, in: 44, content, at: time)
            #expect(now.by > by && now.by <= high - 44 + 0.01)
            // The voice, about where it is in the text, is in sight.
            let voice = CGFloat((time - 10) / 8) * high
            #expect(voice >= now.by - 4 && voice <= now.by + 44)
            (by, steps) = (now.by, steps + 1)
            guard let until = now.until else { break }
            #expect(until > time && until < 18)
            time = until
        }
        #expect(steps > 2 && abs(by - (high - 44)) < 0.01)
        #expect(LyricsScrollView.shift(line, high: 40, in: 44, content, at: 12).by == 0)
    }

    @Test func wordsWithoutTimesStartAtTheTop() throws {
        let (view, document) = view(LyricsDemo.plain, at: nil)
        #expect(view.contentView.bounds.minY == 0)
        #expect(Set((document.content.sublayers ?? []).map(\.opacity)).count == 1)
        #expect(document.frame.height > 130)
    }

    @Test func anotherSizeAndNoRoom() throws {
        let (view, document) = view(at: LyricsMoment(current: 9, anchor: 9))
        view.setFrameSize(CGSize(width: 90, height: 40))
        #expect(document.frame.width == 90 && layer(9, document) != nil)
        view.setFrameSize(.zero)
        view.setFrameSize(CGSize(width: 400, height: 300))
        #expect(layer(9, document)?.opacity == 1)
        view.show(content([], isTimed: true), at: LyricsMoment(current: nil, anchor: 0))
        #expect(document.content.sublayers?.isEmpty ?? true)
    }

    @Test func aClickOnALinePicksItAndADragDoesNot() throws {
        let (view, document) = view(at: LyricsMoment(current: 9, anchor: 9))
        let window = NSWindow(contentRect: CGRect(x: -6000, y: -6000, width: 240, height: 130), styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = view
        var picked: [Int] = []
        view.onPick = { picked.append($0) }
        let line = try #require(document.lines.first { $0.index == 10 }).frame
        let at = document.convert(CGPoint(x: line.minX + 20, y: line.midY), to: nil)
        func send(_ type: NSEvent.EventType, _ point: CGPoint) throws {
            let event = try #require(NSEvent.mouseEvent(with: type, location: point, modifierFlags: [], timestamp: 0, windowNumber: window.windowNumber, context: nil,
                                                        eventNumber: 0, clickCount: 1, pressure: 1))
            type == .leftMouseDown ? document.mouseDown(with: event) : document.mouseUp(with: event)
        }
        try send(.leftMouseDown, at)
        try send(.leftMouseUp, at)
        #expect(picked == [10])
        try send(.leftMouseDown, at)
        try send(.leftMouseUp, CGPoint(x: at.x, y: at.y + 30))
        #expect(picked == [10])
    }

    /// The song goes on from the line picked.
    @Test func aLinePickedIsPlayed() throws {
        let model = AppModel()
        model.media.injectDemo(NowPlayingItem(title: "Island Lights", artist: "The Notches", album: "", duration: 214, artworkData: nil, bundleIdentifier: nil), playing: true)
        model.lyrics.start(model)
        model.lyrics.demo(LyricsDemo())
        model.lyrics.jump(to: 16)
        let position = try #require(model.media.clock).position(at: .now)
        #expect(abs(position - LyricsDemo.lines[16].start) < 1)
        model.lyrics.jump(to: 99)
        #expect(try #require(model.media.clock).position(at: .now) < LyricsDemo.lines[17].start)
    }

    @Test func aPictureOfItTakesNoClicks() {
        let (view, _) = view(at: LyricsMoment(current: 2, anchor: 2))
        #expect(view.hitTest(CGPoint(x: 20, y: 20)) != nil)
        view.isInteractive = false
        #expect(view.hitTest(CGPoint(x: 20, y: 20)) == nil)
    }
}

/// The line sung, word by word.
@Suite struct SungLineTests {
    private func string(_ text: String, points: CGFloat = 16) -> NSAttributedString {
        NSAttributedString(string: text, attributes: [.font: NSFont.systemFont(ofSize: points, weight: .bold), .foregroundColor: NSColor.white])
    }

    /// Each word a second long.
    private func words(_ text: String) -> [Lyrics.Word] {
        var at = 0
        return text.split(separator: " ").enumerated().map { index, word in
            let found = (text as NSString).range(of: String(word), range: NSRange(location: at, length: text.utf16.count - at))
            at = found.location + found.length
            return Lyrics.Word(from: found.location, to: at, start: 10 + Double(index), end: 11 + Double(index))
        }
    }

    @Test func wordsCoverTheirRows() throws {
        let text = "Made up words that take three rows of a narrow widget", size = CGSize(width: 150, height: 70)
        let layout = try #require(SungLayout.make(string(text), words: words(text), size: size, scale: 2))
        #expect(layout.rows.count >= 3 && layout.rows.flatMap(\.slices).count == 11)
        for row in layout.rows {
            #expect(row.slices.first?.rect.minX == 0 && row.slices.last?.rect.maxX == size.width)
            #expect(zip(row.slices, row.slices.dropFirst()).allSatisfy { $0.rect.maxX == $1.rect.minX })
            #expect(zip(row.course, row.course.dropFirst()).allSatisfy { $0.time <= $1.time && $0.sung <= $1.sung })
        }
        #expect(zip(layout.rows, layout.rows.dropFirst()).allSatisfy { $0.rect.maxY == $1.rect.minY && $0.course.last!.time <= $1.course[0].time })
        #expect(layout.rows.last?.rect.maxY == size.height)
        // Halfway through the first word.
        let row = try #require(layout.rows.first)
        #expect(SungLayout.sung(row.course, at: 9) == row.course[0].sung && SungLayout.sung(row.course, at: 100) == row.course.last?.sung)
        #expect(abs(SungLayout.sung(row.course, at: 10.5) - (row.course[0].sung + row.course[1].sung) / 2) < 0.01)
    }

    /// A row that fills its width, sung: the light over it reaches from its first letter to its last. (It ran on past the end and
    /// left the first letters dark, Dec 25 2026.)
    @Test func aFullRowIsLitFromItsFirstLetter() throws {
        for (text, width) in [("Made up day we spend\nand more", 0.0), ("Mummum wommum", 0), ("Mummum wommum", 40), ("אבג דהו זחט", 0)] as [(String, CGFloat)] {
            let line = string(text), size = CGSize(width: line.size().width.rounded(.up) + width, height: line.size().height.rounded(.up))
            let layout = try #require(SungLayout.make(line, words: words(text), size: size, scale: 2)), row = try #require(layout.rows.first)
            // Each word where its letters are.
            let own = (text.split(separator: "\n")[0] as Substring).description
            #expect(abs(row.course[0].sung - (row.isReversed ? size.width - string(own).size().width : 0)) < 1 || row.isReversed, "\(text)")
            #expect(abs(row.course.last!.sung - row.course[0].sung - string(own).size().width) < 1, "\(text)")
            let image = try #require(MarqueeTitleView.image(of: line, size: CGSize(width: size.width + 12, height: size.height + 12), scale: 2, at: CGPoint(x: 6, y: 6)))
            let sung = SungLayer(layout, image: image, points: 16, margin: 6, scale: 2)
            for position in [0, 10, 11, 12.5, 100] as [Double] {
                sung.follow(PlaybackClock(elapsed: position, at: .now, rate: 0), moves: true)
                for ground in try #require(sung.layer.sublayers) {
                    let light = try #require(ground.mask).frame
                    #expect(light.minX <= -6 && light.maxX >= size.width + 6, "\(text) at \(position): \(light)")
                }
            }
        }
    }

    /// Cut to its letters, a line is drawn as it is whole: its words, and the shine of one that is held.
    @Test func aLineCutToItsLettersLooksTheSame() throws {
        for text in ["Made up day we spend\nand more", "gjpq", "אבג דהו"] {
            let line = string(text), size = CGSize(width: 320, height: line.size().height.rounded(.up)), scale: CGFloat = 2
            let held = words(text).map { Lyrics.Word(from: $0.from, to: $0.to, start: $0.start, end: $0.start + 0.95) }
            let layout = try #require(SungLayout.make(line, words: held, size: size, scale: scale))
            let image = try #require(MarqueeTitleView.image(of: line, size: CGSize(width: size.width + 12, height: size.height + 12), scale: scale, at: CGPoint(x: 6, y: 6)))
            let cut = try #require(LyricsInk(image, around: 5))
            #expect(cut.image.width * cut.image.height * 2 < image.width * image.height, "\(text)")
            func picture(_ ink: LyricsInk) throws -> Data {
                let sung = SungLayer(layout, ink: ink, points: 16, margin: 6, scale: scale)
                for ground in try #require(sung.layer.sublayers) {
                    ground.mask = nil
                    ground.sublayers?.forEach { $0.opacity = 1 }
                }
                // (From the top down, as in the list.)
                let page = CALayer()
                page.frame = CGRect(x: 0, y: 0, width: 340, height: 90)
                page.isGeometryFlipped = true
                sung.layer.frame = page.bounds
                page.addSublayer(sung.layer)
                let context = try #require(CGContext(data: nil, width: 700, height: 200, bitsPerComponent: 8, bytesPerRow: 2800, space: CGColorSpaceCreateDeviceRGB(),
                                                     bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
                context.translateBy(x: 10, y: 10)
                context.scaleBy(x: scale, y: scale)
                page.render(in: context)
                return Data(bytes: try #require(context.data), count: 2800 * 200)
            }
            let whole = try picture(LyricsInk(whole: image))
            #expect(whole.contains { $0 != 0 })
            // (Scaled as it is drawn here, a picture's edges round one step differently.)
            let furthest = zip(try picture(cut), whole).map { abs(Int($0) - Int($1)) }.max() ?? 255
            #expect(furthest <= 1, "\(text): \(furthest)")
        }
        let clear = try #require(MarqueeTitleView.image(of: string(" "), size: CGSize(width: 20, height: 20), scale: 2, at: .zero))
        #expect(LyricsInk(clear, around: 5) == nil)
    }

    @Test func syllablesRiseTogetherAndRightToLeftRunsBack() throws {
        let text = "Island lights"
        let parts = [Lyrics.Word(from: 0, to: 2, start: 1, end: 1.5), Lyrics.Word(from: 2, to: 6, start: 1.5, end: 2), Lyrics.Word(from: 7, to: 13, start: 2, end: 3)]
        let layout = try #require(SungLayout.make(string(text), words: parts, size: CGSize(width: 300, height: 20), scale: 2))
        #expect(layout.rows[0].slices.map(\.start) == [1, 2] && layout.rows[0].course.count == 6 && !layout.rows[0].isReversed)
        // Made-up words of letters read from the right.
        let back = "אבג דהו זחט", reversed = try #require(SungLayout.make(string(back), words: words(back), size: CGSize(width: 300, height: 20), scale: 2))
        #expect(reversed.rows[0].isReversed && reversed.rows[0].slices[0].rect.minX > reversed.rows[0].slices[2].rect.minX)
        #expect(SungLayout.make(string("a"), words: [.init(from: 0, to: 9, start: 0, end: 1)], size: CGSize(width: 90, height: 20), scale: 2) == nil)
    }

    /// Paused, it stands where the song does and nothing moves; going, all of it is on its way at once; elsewhere, anew.
    @Test func followsTheClock() throws {
        let text = "Made up words", size = CGSize(width: 200, height: 24)
        let image = try #require(MarqueeTitleView.image(of: string(text), size: CGSize(width: 212, height: 36), scale: 2, at: CGPoint(x: 6, y: 6)))
        let sung = SungLayer(try #require(SungLayout.make(string(text), words: words(text), size: size, scale: 2)), image: image, points: 16, margin: 6, scale: 2)
        let ground = try #require(sung.layer.sublayers?.first), edge = try #require(ground.mask)
        func follow(_ position: Double, _ rate: Double) -> CGFloat {
            sung.follow(PlaybackClock(elapsed: position, at: .now, rate: rate), moves: true)
            return edge.position.x
        }
        let before = follow(5, 0), half = follow(11.5, 0), after = follow(20, 0)
        #expect(before < half && half < after)
        // In the middle of the line the edge is where the voice is, at its end past the last letter, however wide the row.
        let course = try #require(SungLayout.make(string(text), words: words(text), size: size, scale: 2)).rows[0].course
        #expect(abs(half - SungLayout.sung(course, at: 11.5)) < 0.5)
        #expect(after - 8 >= course.last!.sung - 0.5 && before + 8 <= course[0].sung + 1.5)
        #expect(edge.animationKeys() == nil && ground.sublayers!.allSatisfy { $0.animationKeys() == nil })
        #expect(follow(9, 1) == after)
        let move = try #require(edge.animation(forKey: "sung") as? CAKeyframeAnimation)
        #expect(abs(move.duration - 3) < 0.01 && !(move.values?.isEmpty ?? true))
        // The same clock again changes nothing; the song twice as fast does.
        let begun = move.beginTime
        _ = follow(9, 1)
        #expect(edge.animation(forKey: "sung")?.beginTime == begun)
        _ = follow(9, 2)
        #expect(abs((edge.animation(forKey: "sung")?.duration ?? 0) - 1.5) < 0.01)
        // Unseen nothing moves; asked again, all of it goes on from where the song is.
        sung.rest()
        #expect(edge.animationKeys() == nil && ground.sublayers!.allSatisfy { $0.animationKeys() == nil })
        #expect(follow(10, 1) == after && edge.animation(forKey: "sung") != nil)
        // Over: nothing is left to move.
        _ = follow(30, 1)
        #expect(edge.animationKeys() == nil)
    }

    /// In the list: the line sung is lit word by word, the others are not.
    @Test func theListLitWordByWord() throws {
        let view = LyricsScrollView(), lines = LyricsDemo.lines
        view.frame = CGRect(x: 0, y: 0, width: 252, height: 130)
        (view.timed, view.clock) = (lines, PlaybackClock(elapsed: 28, at: .now, rate: 1))
        for points in [12.5, 16, 20] as [CGFloat] {
            let content = LyricsScrollView.Content(lines: lines.map(\.text), isTimed: true, points: points, color: Color.Resolved(red: 1, green: 1, blue: 1))
            for current in [3, 4, 10, 11] {
                view.show(content, at: LyricsMoment(current: current, anchor: current))
                let shown = try #require((view.documentView as? LyricsDocument)?.content.sublayers)
                #expect(shown.count { $0.sublayers?.count == 3 } == 1, "\(points) \(current)")
            }
        }
        // Its last word is through before the list goes on.
        for (line, next) in zip(lines, lines.dropFirst()) { #expect(try #require(line.words?.last).end <= max(next.start, line.start)) }
    }

    @Test func aLineTooLongGoesAlong() throws {
        let view = LyricLineView(frame: CGRect(x: 0, y: 0, width: 160, height: 24)), text = "Made up words that go on for longer than there is room"
        let line = Lyrics.Line(start: 10, end: 21, text: text, words: words(text)), look = LyricLineView.Look(points: 13, color: .white)
        func ground(_ position: Double) throws -> CALayer {
            view.show(line, or: "", look: look, clock: PlaybackClock(elapsed: position, at: .now, rate: 0), moves: true)
            view.layoutSubtreeIfNeeded()
            #expect(view.subviews.count == 1)
            return try #require(view.subviews.first?.layer?.sublayers?.first)
        }
        #expect(try ground(10).position.x == 0)
        let middle = try ground(15).position.x, end = try ground(22)
        #expect(middle < 0 && end.position.x < middle)
        #expect(abs(end.position.x + end.bounds.width - 160) < 1.5)
        // The next line takes its place, then none.
        view.show(Lyrics.Line(start: 21, end: 23, text: "Made up"), or: "", look: look, clock: nil, moves: true)
        #expect(view.subviews.count == 1 && view.subviews.first is MarqueeTitleView)
    }
}
