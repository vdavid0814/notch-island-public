import Darwin

// What Claude Code and Codex run at the moments NotchIsland shows at the notch (Live Activities ▸ Permission Requests): it hands what
// they wrote to its standard input to the running app over a socket only this user can reach, and is gone.
//
//     NotchIslandAgentHook tell [socket]    something happened; nothing comes back
//     NotchIslandAgentHook ask  [socket]    a permission is asked for: waits for the user's click at the notch
//     … --codex …                           Codex runs it: it asks by itself only once this has ended, so the wait has a limit
//
// Two rules it keeps by itself, whatever the app does:
// - Without the app (not running, not answering, someone else's socket, anything unexpected) it says nothing and ends
//   as if all were well, so Claude Code goes on exactly as it does without it, with its own question in the terminal.
// - It says "allow" only when the app sent the byte for it, which the app does on a click and on nothing else. A
//   connection that ends, an unknown byte or a time-out is never a yes.
//
// Only Darwin, no Foundation: it starts in a few milliseconds, and Claude Code starts it once per tool used.

/// One text of Claude Code's own form for each answer, whole or not at all.
let allow = #"{"hookSpecificOutput":{"hookEventName":"PermissionRequest","decision":{"behavior":"allow"}}}"#
let deny = #"{"hookSpecificOutput":{"hookEventName":"PermissionRequest","decision":{"behavior":"deny","message":"The user denied this request."}}}"#

/// Nothing to say: what Claude Code does without a hook.
func leave() -> Never { exit(0) }

func environment(_ name: String) -> String { getenv(name).map { String(cString: $0) } ?? "" }

let limit = 8 << 20

/// Everything on standard input; nil: too much of it, or unreadable.
func input() -> [UInt8]? {
    var all: [UInt8] = [], chunk = [UInt8](repeating: 0, count: 1 << 16)
    while true {
        let count = read(STDIN_FILENO, &chunk, chunk.count)
        if count < 0, errno == EINTR { continue }
        guard count >= 0 else { return nil }
        if count == 0 { return all }
        guard all.count + count <= limit else { return nil }
        all.append(contentsOf: chunk[0..<count])
    }
}

/// The user's own directory under /var/folders, which the app finds the same way (`AgentWire.socketPath`).
func defaultSocket() -> String {
    var buffer = [CChar](repeating: 0, count: Int(PATH_MAX))
    let length = confstr(_CS_DARWIN_USER_DIR, &buffer, buffer.count)
    guard length > 0, length <= buffer.count else { leave() }
    return String(cString: buffer) + "com.davidvarga.notchisland.agents/hooks.sock"
}

func connected(to path: String) -> Int32? {
    var address = sockaddr_un()
    address.sun_family = sa_family_t(AF_UNIX)
    let bytes = Array(path.utf8), room = MemoryLayout.size(ofValue: address.sun_path)
    guard bytes.count < room else { return nil }
    withUnsafeMutableBytes(of: &address.sun_path) { $0.copyBytes(from: bytes) }
    let fd = socket(AF_UNIX, SOCK_STREAM, 0)
    guard fd >= 0 else { return nil }
    var on: Int32 = 1
    setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &on, socklen_t(MemoryLayout<Int32>.size))
    let size = socklen_t(MemoryLayout<sockaddr_un>.size)
    let result = withUnsafePointer(to: &address) { $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { connect(fd, $0, size) } }
    var user: uid_t = 0, group: gid_t = 0
    // The one listening is the same user's program.
    guard result == 0, getpeereid(fd, &user, &group) == 0, user == getuid() else { return nil }
    return fd
}

func patience(_ fd: Int32, _ option: Int32, seconds: Int) {
    var time = timeval(tv_sec: seconds, tv_usec: 0)
    setsockopt(fd, SOL_SOCKET, option, &time, socklen_t(MemoryLayout<timeval>.size))
}

func send(_ bytes: [UInt8], to fd: Int32) -> Bool {
    var sent = 0
    while sent < bytes.count {
        let count = bytes.withUnsafeBytes { write(fd, $0.baseAddress! + sent, bytes.count - sent) }
        if count < 0, errno == EINTR { continue }
        guard count > 0 else { return false }
        sent += count
    }
    return true
}

func receive(from fd: Int32) -> UInt8? {
    var byte: UInt8 = 0
    while true {
        let count = read(fd, &byte, 1)
        if count < 0, errno == EINTR { continue }
        return count == 1 ? byte : nil
    }
}

func bigEndian(_ value: Int) -> [UInt8] { [24, 16, 8, 0].map { UInt8(truncatingIfNeeded: value >> $0) } }

let isCodex = CommandLine.arguments.contains("--codex")
let arguments = CommandLine.arguments.filter { $0 != "--codex" }
guard arguments.count >= 2, ["tell", "ask"].contains(arguments[1]) else { leave() }
let entry = isCodex ? "codex" : environment("CLAUDE_CODE_ENTRYPOINT")
// `claude -p`: nobody is at it, and a question kept open would hold it up. Other programs' runs the app tells apart.
guard entry != "sdk-cli" else { leave() }
guard let payload = input(), let fd = connected(to: arguments.count > 2 ? arguments[2] : defaultSocket()) else { leave() }
patience(fd, SO_SNDTIMEO, seconds: 2)
patience(fd, SO_RCVTIMEO, seconds: 2)

/// A name or an ID as one plain word; the app takes nothing else in the header.
func word(_ text: String) -> String { String(text.unicodeScalars.filter { $0.value > 32 && $0.value < 127 }.prefix(120).map(Character.init)) }
let header = Array("\(arguments[1])\n\(getppid())\n\(word(entry))\n\(word(environment("__CFBundleIdentifier")))\n".utf8)
guard send(Array("NIA1".utf8) + bigEndian(header.count) + bigEndian(payload.count) + header + payload, to: fd) else { leave() }
guard arguments[1] == "ask" else { leave() }

// The app has it (within two seconds, or it is not answering), then as long as the user takes. Claude Code asks in the
// terminal at the same time: answered there, or with Claude Code gone, the connection or this process is ended.
guard receive(from: fd) == UInt8(ascii: "k") else { leave() }
// Codex waits for this before it asks: the app lets go as its card goes, and a hung app holds it up no longer than this.
patience(fd, SO_RCVTIMEO, seconds: isCodex ? 180 : 0)
switch receive(from: fd) {
case UInt8(ascii: "a"): _ = send(Array(allow.utf8), to: STDOUT_FILENO)
case UInt8(ascii: "d"): _ = send(Array(deny.utf8), to: STDOUT_FILENO)
default: break
}
leave()
