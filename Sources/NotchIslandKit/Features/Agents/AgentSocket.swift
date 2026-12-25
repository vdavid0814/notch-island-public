import Darwin
import Foundation

/// How the hook helper (`Sources/NotchIslandAgentHook`) and the app talk: "NIA1", the length of the header and of the rest
/// (four bytes each, the larger first), the header (what it is, the process that started it, how Claude Code was started,
/// the app it runs in; a line each), then what Claude Code wrote, as it is. The app answers "k" (it has it) and, to a
/// question, one byte more.
nonisolated enum AgentWire {
    static let magic = Data("NIA1".utf8)
    static let prefix = 12
    static let headerLimit = 1024
    static let payloadLimit = 8 << 20

    struct Message: Sendable, Equatable {
        /// It waits for an answer.
        var asks: Bool
        /// Claude Code's process.
        var parent: pid_t
        /// How it was started: "cli", "claude-desktop"…
        var entry: String
        /// The bundle ID of the app it runs in, where macOS says.
        var bundle: String
        var payload: Data

        var maker: AgentMaker { entry == "codex" ? .codex : .claude }

        /// Someone is there to answer: not a script's run of the SDK, nor one of Codex's whose questions another model answers.
        var isAttended: Bool {
            if entry.hasPrefix("sdk"), !AgentHost.isRunByApp(parent) { return false }
            return !(asks && maker == .codex && CodexReviewer.isModel(payload))
        }
    }

    enum Reading: Equatable {
        case more, invalid
        case message(Message)
    }

    /// What has come so far: a whole message, not yet one, or never one.
    static func read(_ data: Data) -> Reading {
        let data = Data(data)
        guard data.prefix(magic.count) == magic.prefix(data.count) else { return .invalid }
        guard data.count >= prefix else { return .more }
        func number(_ at: Int) -> Int { data[at..<at + 4].reduce(0) { $0 << 8 | Int($1) } }
        let header = number(4), payload = number(8)
        guard (1...headerLimit).contains(header), (1...payloadLimit).contains(payload) else { return .invalid }
        guard data.count >= prefix + header + payload else { return .more }
        let lines = String(decoding: data[prefix..<prefix + header], as: UTF8.self).split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        guard data.count == prefix + header + payload, lines.count >= 4, ["ask", "tell"].contains(lines[0]), let parent = pid_t(lines[1]), parent > 1
        else { return .invalid }
        return .message(Message(asks: lines[0] == "ask", parent: parent, entry: lines[2], bundle: lines[3], payload: data[(prefix + header)...]))
    }

    /// In the user's own directory under /var/folders: nobody else can look into it, and its path is short enough for a
    /// socket whatever the user is called.
    static var socketPath: String {
        var buffer = [CChar](repeating: 0, count: Int(PATH_MAX))
        let length = confstr(_CS_DARWIN_USER_DIR, &buffer, buffer.count)
        let root = length > 0 && length <= buffer.count ? buffer.withUnsafeBufferPointer { String(cString: $0.baseAddress!) } : NSTemporaryDirectory()
        return root + "com.davidvarga.notchisland.agents/hooks.sock"
    }
}

/// Codex can have another model go through what is asked ("auto_review"). Its hook does not say so; the session's own record,
/// which the hook names, does, at the beginning of each turn.
nonisolated enum CodexReviewer {
    static func isModel(_ payload: Data) -> Bool {
        guard let root = try? JSONSerialization.jsonObject(with: payload) as? [String: Any], let path = root["transcript_path"] as? String,
              let file = FileHandle(forReadingAtPath: path), let end = try? file.seekToEnd() else { return false }
        defer { try? file.close() }
        let most: UInt64 = 4 << 20
        guard (try? file.seek(toOffset: end > most ? end - most : 0)) != nil, let data = try? file.readToEnd() else { return false }
        return isModel(record: data)
    }

    static func isModel(record: Data) -> Bool {
        let mark = Data(#""approvals_reviewer":""#.utf8)
        guard let found = record.range(of: mark, options: .backwards) else { return false }
        return !record[found.upperBound...].starts(with: Data(#"user""#.utf8))
    }
}

/// One helper waiting at the other end.
nonisolated final class AgentConnection: @unchecked Sendable {
    /// The one byte a question is answered with.
    enum Answer: String, Sendable { case allow = "a", deny = "d", leave = "n" }

    fileprivate let fd: Int32
    fileprivate let source: any DispatchSourceRead
    fileprivate var buffer = Data()
    fileprivate var isRead = false
    private let queue: DispatchQueue
    private var isClosed = false
    /// The helper is gone: Claude Code ended it, or itself.
    fileprivate var gone: (@Sendable () -> Void)?
    /// Off the socket's list.
    fileprivate var removed: (@Sendable () -> Void)?

    fileprivate init(fd: Int32, queue: DispatchQueue) {
        self.fd = fd
        self.queue = queue
        source = DispatchSource.makeReadSource(fileDescriptor: fd, queue: queue)
        source.setCancelHandler { close(fd) }
    }

    /// Answers and hangs up. The second answer to one question is none.
    func answer(_ answer: Answer) {
        queue.async { [self] in
            guard !isClosed else { return }
            send(answer.rawValue)
            end()
        }
    }

    fileprivate func send(_ text: String) {
        _ = Array(text.utf8).withUnsafeBytes { write(fd, $0.baseAddress!, $0.count) }
    }

    fileprivate func end() {
        guard !isClosed else { return }
        isClosed = true
        source.cancel()
        let gone = gone
        self.gone = nil
        removed?()
        removed = nil
        gone?()
    }

    fileprivate var isOpen: Bool { !isClosed }
}

/// The app's end: a socket only this user can open, listened to only while the feature is on. Asleep until a helper calls.
nonisolated final class AgentSocket: @unchecked Sendable {
    /// A helper that has said nothing whole by then is let go.
    static let patience: TimeInterval = 5
    static let mostConnections = 48

    let path: String
    private let queue = DispatchQueue(label: "com.davidvarga.notchisland.agents", qos: .userInitiated)
    private var listener: (any DispatchSourceRead)?
    private var identity: (dev_t, ino_t)?
    private var connections: [ObjectIdentifier: AgentConnection] = [:]
    private let receive: @Sendable (AgentWire.Message, AgentConnection?) -> Void
    private let gone: @Sendable (AgentConnection) -> Void

    /// `receive`: a message, with the connection to answer on when it asks; `gone`: that one ended before (or after) an answer.
    /// Both on the socket's queue.
    init(path: String = AgentWire.socketPath, receive: @escaping @Sendable (AgentWire.Message, AgentConnection?) -> Void,
         gone: @escaping @Sendable (AgentConnection) -> Void) {
        self.path = path
        self.receive = receive
        self.gone = gone
    }

    /// False: it could not be opened (the reason is in the log).
    func start() -> Bool { queue.sync { listener != nil || open() } }

    /// Everyone still waiting is let go without an answer.
    func stop() {
        queue.sync {
            listener?.cancel()
            listener = nil
            for connection in Array(connections.values) { connection.end() }
            // Another copy of the app may have put its own there since.
            var info = stat()
            if let identity, lstat(path, &info) == 0, (info.st_dev, info.st_ino) == identity { unlink(path) }
            identity = nil
        }
    }

    private func open() -> Bool {
        func fail(_ what: String) -> Bool {
            Log.agents.error("agent socket: \(what, privacy: .public) failed: \(String(cString: strerror(errno)), privacy: .public)")
            return false
        }
        let folder = (path as NSString).deletingLastPathComponent
        if mkdir(folder, 0o700) != 0, errno != EEXIST { return fail("mkdir") }
        // A folder of this user's and closed to everyone else, not a link to somewhere.
        var info = stat()
        guard lstat(folder, &info) == 0, info.st_mode & S_IFMT == S_IFDIR, info.st_uid == getuid(), chmod(folder, 0o700) == 0 else { return fail("folder") }

        var address = sockaddr_un()
        address.sun_family = sa_family_t(AF_UNIX)
        let bytes = Array(path.utf8)
        guard bytes.count < MemoryLayout.size(ofValue: address.sun_path) else { errno = ENAMETOOLONG; return fail("path") }
        withUnsafeMutableBytes(of: &address.sun_path) { $0.copyBytes(from: bytes) }
        let fd = socket(AF_UNIX, SOCK_STREAM, 0)
        guard fd >= 0 else { return fail("socket") }
        _ = fcntl(fd, F_SETFD, FD_CLOEXEC)
        _ = fcntl(fd, F_SETFL, O_NONBLOCK)
        unlink(path)
        let size = socklen_t(MemoryLayout<sockaddr_un>.size)
        guard withUnsafePointer(to: &address, { $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { bind(fd, $0, size) } }) == 0,
              chmod(path, 0o600) == 0, listen(fd, 32) == 0, lstat(path, &info) == 0 else {
            let result = fail("listening")
            close(fd)
            return result
        }
        identity = (info.st_dev, info.st_ino)
        let source = DispatchSource.makeReadSource(fileDescriptor: fd, queue: queue)
        source.setEventHandler { [weak self] in self?.accept(fd) }
        source.setCancelHandler { close(fd) }
        listener = source
        source.resume()
        return true
    }

    private func accept(_ listening: Int32) {
        while true {
            let fd = Darwin.accept(listening, nil, nil)
            guard fd >= 0 else { return }
            var user: uid_t = 0, group: gid_t = 0
            guard getpeereid(fd, &user, &group) == 0, user == getuid(), connections.count < Self.mostConnections else {
                close(fd)
                continue
            }
            var on: Int32 = 1
            setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &on, socklen_t(MemoryLayout<Int32>.size))
            _ = fcntl(fd, F_SETFD, FD_CLOEXEC)
            _ = fcntl(fd, F_SETFL, O_NONBLOCK)
            let connection = AgentConnection(fd: fd, queue: queue)
            let id = ObjectIdentifier(connection)
            connections[id] = connection
            connection.removed = { [weak self] in self?.connections[id] = nil }
            connection.source.setEventHandler { [weak self, weak connection] in
                if let self, let connection { self.read(connection) }
            }
            connection.source.resume()
            queue.asyncAfter(deadline: .now() + Self.patience) { [weak self, weak connection] in
                if let self, let connection, !connection.isRead { self.drop(connection) }
            }
        }
    }

    private func read(_ connection: AgentConnection) {
        guard connection.isOpen else { return }
        var chunk = [UInt8](repeating: 0, count: 1 << 16)
        while true {
            let count = Darwin.read(connection.fd, &chunk, chunk.count)
            if count < 0, errno == EINTR { continue }
            if count < 0, errno == EAGAIN { break }
            // Hung up: a helper that only tells does so at once, with everything it said already read.
            guard count > 0 else { return drop(connection) }
            // Nothing more is to come once the message is whole.
            guard !connection.isRead, connection.buffer.count + count <= AgentWire.prefix + AgentWire.headerLimit + AgentWire.payloadLimit else {
                return drop(connection)
            }
            connection.buffer.append(contentsOf: chunk[0..<count])
            switch AgentWire.read(connection.buffer) {
            case .more: continue
            case .invalid: return drop(connection)
            case .message(let message):
                connection.isRead = true
                connection.buffer = Data()
                guard message.asks else {
                    receive(message, nil)
                    return drop(connection)
                }
                connection.gone = { [weak connection, gone] in if let connection { gone(connection) } }
                connection.send("k")
                receive(message, connection)
            }
        }
    }

    private func drop(_ connection: AgentConnection) { connection.end() }
}
