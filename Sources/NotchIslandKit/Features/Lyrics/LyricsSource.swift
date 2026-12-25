import CryptoKit
import Foundation

/// Where a song's words come from.
nonisolated protocol LyricsSource: Sendable {
    /// The words; nil: it has none for this song.
    func lyrics(for query: LyricsQuery) async throws(LyricsFailure) -> Lyrics?
}

nonisolated enum LyricsFailure: Error, Equatable {
    /// No connection, no answer or one that makes no sense.
    case unreachable
    /// Asked too often: not again for this many seconds.
    case busy(TimeInterval)
}

/// lrclib.net, an open library of lyrics people add to: no account, no key. It is asked for the song; where it has it without
/// times or not at all, once more in fewer words (`LyricsQuery.simplified`). No other request is made, and only a song's title,
/// artist and length are in one.
nonisolated struct LRCLIB: LyricsSource {
    typealias Load = @Sendable (URLRequest) async throws -> (Data, URLResponse)

    static let host = "lrclib.net"
    /// Its songs are this near in length: words timed for another recording run ahead or behind.
    static let timedTolerance = 3.0, plainTolerance = 12.0
    static let largestAnswer = 2_000_000

    var load: Load = { request in
        let session = URLSession(configuration: Self.configuration)
        defer { session.finishTasksAndInvalidate() }
        return try await session.data(for: request, delegate: SameHost())
    }

    /// Where the song is asked for is where it stays: no answer sends the request on to another server.
    final class SameHost: NSObject, URLSessionTaskDelegate {
        func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
                        completionHandler: @escaping (URLRequest?) -> Void) {
            // (Not its `async` form: the compiler crashes on it, Swift 6.4.)
            completionHandler(LRCLIB.isHome(request.url) ? request : nil)
        }
    }

    static func isHome(_ url: URL?) -> Bool { url?.scheme == "https" && url?.host() == host }

    /// Nothing of it is kept by the system: no cookies, no cache.
    private static var configuration: URLSessionConfiguration {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpShouldSetCookies = false
        configuration.httpCookieAcceptPolicy = .never
        configuration.urlCache = nil
        configuration.timeoutIntervalForRequest = 10
        configuration.timeoutIntervalForResource = 20
        return configuration
    }

    /// Away from the main thread, which asks for them: an answer is up to two megabytes to read.
    @concurrent func lyrics(for query: LyricsQuery) async throws(LyricsFailure) -> Lyrics? {
        let exact = try await record(for: query)
        if let found = exact.flatMap({ $0.lyrics(for: query) }) {
            if case .plain = found {} else { return found }
        }
        let others = try await records(like: query.simplified).filter { query.isSame(title: $0.trackName ?? "", artist: $0.artistName ?? "") }
            .sorted { abs($0.distance(query)) < abs($1.distance(query)) }.compactMap { $0.lyrics(for: query) }
        return others.first { if case .timed = $0 { true } else { false } } ?? exact?.lyrics(for: query) ?? others.first
    }

    private func record(for query: LyricsQuery) async throws(LyricsFailure) -> Record? {
        guard let data = try await get("/api/get", ["track_name": query.title, "artist_name": query.artist, "duration": String(query.duration)]) else { return nil }
        guard let record = try? JSONDecoder().decode(Record.self, from: data) else { throw .unreachable }
        return record
    }

    private func records(like query: LyricsQuery) async throws(LyricsFailure) -> [Record] {
        guard let data = try await get("/api/search", ["track_name": query.title, "artist_name": query.artist]) else { return [] }
        guard let records = try? JSONDecoder().decode([Record].self, from: data) else { throw .unreachable }
        return records
    }

    /// The answer; nil: it knows no such song.
    private func get(_ path: String, _ values: KeyValuePairs<String, String>) async throws(LyricsFailure) -> Data? {
        guard let request = Self.request(path, values) else { throw .unreachable }
        let answer: (Data, URLResponse)
        do { answer = try await load(request) } catch { throw .unreachable }
        guard let response = answer.1 as? HTTPURLResponse, answer.0.count <= Self.largestAnswer else { throw .unreachable }
        switch response.statusCode {
        case 200: return answer.0
        case 404, 400: return nil
        case 429, 503: throw .busy(min(max(response.value(forHTTPHeaderField: "Retry-After").flatMap(TimeInterval.init) ?? 60, 10), 3600))
        default: throw .unreachable
        }
    }

    static func request(_ path: String, _ values: KeyValuePairs<String, String>) -> URLRequest? {
        var address = URLComponents()
        (address.scheme, address.host, address.path) = ("https", host, path)
        address.queryItems = values.map { URLQueryItem(name: $0.key, value: $0.value) }
        // (A plus is a space to a server; `URLComponents` leaves it.)
        address.percentEncodedQuery = address.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        guard let url = address.url else { return nil }
        var request = URLRequest(url: url)
        request.setValue(client, forHTTPHeaderField: "User-Agent")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        return request
    }

    /// What the app calls itself there.
    static let client = "macOS lyrics viewer"

    /// A song as the library has it.
    struct Record: Decodable, Sendable {
        var trackName: String?
        var artistName: String?
        var duration: Double?
        var instrumental: Bool?
        var plainLyrics: String?
        var syncedLyrics: String?
        /// The same words, each with its own time where somebody timed them so (`LyricsFile`).
        var lyricsfile: String?

        /// Its lines and their times. Those of the words one by one first: the LRC text beside them is at times spread evenly
        /// over the song by a machine.
        private func timed(_ duration: TimeInterval) -> [Lyrics.Line]? {
            lyricsfile.flatMap { LyricsFile.wordTimed($0, duration: duration) } ?? syncedLyrics.flatMap { Lyrics.timed(lrc: $0, duration: duration) }
        }

        func distance(_ query: LyricsQuery) -> Double { (duration ?? 0) - Double(query.duration) }

        /// Its words, as far as they are this recording's.
        func lyrics(for query: LyricsQuery) -> Lyrics? {
            let distance = abs(distance(query))
            if instrumental == true { return distance <= LRCLIB.plainTolerance ? .instrumental : nil }
            if distance <= LRCLIB.timedTolerance, let lines = timed(Double(query.duration)) { return .timed(lines) }
            guard distance <= LRCLIB.plainTolerance else { return nil }
            var lines = Lyrics.plain(plainLyrics ?? "")
            if lines.isEmpty, let synced = syncedLyrics { lines = Lyrics.timed(lrc: synced, duration: nil)?.map(\.text) ?? [] }
            return lines.isEmpty ? nil : .plain(lines)
        }
    }
}

/// The words of the songs heard last, on this Mac, so a song heard again is not asked for again. Files under names that do not
/// say which song they are; gone as Lyrics is turned off.
nonisolated struct LyricsStore: Sendable {
    let folder: URL
    static let most = 200
    static let keeps: TimeInterval = 90 * 86_400
    /// A song it had no words for is asked for again after this: people add them.
    static let keepsMissing: TimeInterval = 3 * 86_400

    /// In the user's Caches, where the system may clear it too.
    static var standard: LyricsStore? {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first.map {
            LyricsStore(folder: $0.appendingPathComponent(Bundle.main.bundleIdentifier ?? "NotchIsland").appendingPathComponent("Lyrics"))
        }
    }

    struct Entry: Codable, Sendable, Equatable {
        /// nil: it had none.
        var lyrics: Lyrics?
        var date: Date
        /// How it was read: an answer read in an older way is asked for again.
        var version: Int? = Entry.current
        static let current = 4
    }

    func entry(for query: LyricsQuery, now: Date = .now) -> Entry? {
        guard let data = try? Data(contentsOf: file(query)), let entry = try? JSONDecoder().decode(Entry.self, from: data),
              entry.version == Entry.current else { return nil }
        return now.timeIntervalSince(entry.date) < (entry.lyrics == nil ? Self.keepsMissing : Self.keeps) ? entry : nil
    }

    func save(_ lyrics: Lyrics?, for query: LyricsQuery, now: Date = .now) {
        guard let data = try? JSONEncoder().encode(Entry(lyrics: lyrics, date: now)) else { return }
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        try? data.write(to: file(query), options: .atomic)
        trim()
    }

    func removeAll() { try? FileManager.default.removeItem(at: folder) }

    private func trim() {
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []
        guard files.count > Self.most else { return }
        let dated = files.map { ($0, (try? $0.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast) }
        for (file, _) in dated.sorted(by: { $0.1 < $1.1 }).prefix(files.count - Self.most) { try? FileManager.default.removeItem(at: file) }
    }

    private func file(_ query: LyricsQuery) -> URL {
        let name = SHA256.hash(data: Data("\(query.title)\n\(query.artist)\n\(query.duration)".utf8)).map { String(format: "%02x", $0) }.joined()
        return folder.appendingPathComponent(name).appendingPathExtension("json")
    }
}
