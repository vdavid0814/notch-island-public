import Foundation

/// A JSON file changed in one place and left as it is everywhere else: the order of its keys, its numbers, its spacing.
/// What is not touched is written back letter for letter.
nonisolated indirect enum JSONPiece: Equatable, Sendable {
    /// Its own text, never looked into again.
    case raw(String)
    case object([Member])
    case array([JSONPiece])

    struct Member: Equatable, Sendable {
        /// With its quotes, as written.
        var key: String
        var value: JSONPiece
        init(_ key: String, _ value: JSONPiece) { (self.key, self.value) = (key, value) }
    }

    static func string(_ text: String) -> JSONPiece {
        let data = try? JSONSerialization.data(withJSONObject: text, options: [.fragmentsAllowed, .withoutEscapingSlashes])
        return .raw(data.map { String(decoding: $0, as: UTF8.self) } ?? "\"\"")
    }
}

/// Finds an object's members and an array's elements in a text that has been checked to be JSON.
nonisolated private struct JSONSplitter {
    let bytes: [UInt8]
    var at = 0

    static func members(_ text: String) -> [JSONPiece.Member]? {
        var splitter = JSONSplitter(bytes: Array(text.utf8))
        return splitter.split(open: "{", close: "}", keyed: true)?.map { JSONPiece.Member($0.0, .raw($0.1)) }
    }

    static func elements(_ text: String) -> [JSONPiece]? {
        var splitter = JSONSplitter(bytes: Array(text.utf8))
        return splitter.split(open: "[", close: "]", keyed: false)?.map { .raw($0.1) }
    }

    private mutating func split(open: Unicode.Scalar, close: Unicode.Scalar, keyed: Bool) -> [(String, String)]? {
        skipSpace()
        guard take(open) else { return nil }
        var result: [(String, String)] = []
        skipSpace()
        if take(close) { return result }
        while at < bytes.count {
            var key = ""
            if keyed {
                guard let name = value() else { return nil }
                key = name
                skipSpace()
                guard take(":") else { return nil }
            }
            skipSpace()
            guard let value = value() else { return nil }
            result.append((key, value))
            skipSpace()
            if take(close) { return result }
            guard take(",") else { return nil }
            skipSpace()
        }
        return nil
    }

    private mutating func skipSpace() { while at < bytes.count, [0x20, 0x09, 0x0A, 0x0D].contains(bytes[at]) { at += 1 } }

    private mutating func take(_ scalar: Unicode.Scalar) -> Bool {
        guard at < bytes.count, bytes[at] == UInt8(ascii: scalar) else { return false }
        at += 1
        return true
    }

    /// One whole value from here, as its own text.
    private mutating func value() -> String? {
        let start = at
        var depth = 0, isText = false
        while at < bytes.count {
            let byte = bytes[at]
            if isText {
                if byte == UInt8(ascii: "\\") { at += 1 } else if byte == UInt8(ascii: "\"") { isText = false }
            } else {
                switch byte {
                case UInt8(ascii: "\""): isText = true
                case UInt8(ascii: "{"), UInt8(ascii: "["): depth += 1
                case UInt8(ascii: "}"), UInt8(ascii: "]"):
                    if depth == 0 { return at > start ? slice(start) : nil }
                    depth -= 1
                case UInt8(ascii: ","), UInt8(ascii: ":"), 0x20, 0x09, 0x0A, 0x0D:
                    if depth == 0 { return at > start ? slice(start) : nil }
                default: break
                }
            }
            at += 1
            if depth == 0, !isText, [UInt8(ascii: "\""), UInt8(ascii: "}"), UInt8(ascii: "]")].contains(byte) { return slice(start) }
        }
        return at > start && !isText && depth == 0 ? slice(start) : nil
    }

    private func slice(_ start: Int) -> String { String(decoding: bytes[start..<min(at, bytes.count)], as: UTF8.self) }
}

/// The agents there are. Codex is the one in ChatGPT, its own app and the terminal alike.
nonisolated enum AgentMaker: String, Sendable, CaseIterable {
    case claude, codex

    var name: String { self == .claude ? "Claude Code" : "Codex" }
}

/// The hooks NotchIsland puts into Claude Code's settings file (and Codex's, laid out the same), and takes out again. A pure function of the file's text;
/// `ClaudeSettingsFile` does the reading and writing.
nonisolated enum ClaudeHooks {
    enum Problem: Error, Equatable {
        /// Not JSON, or its hooks are not laid out as Claude Code's documentation says: nothing is changed in such a file.
        case unreadable
    }

    static let helperName = "NotchIslandAgentHook"

    /// What is listened to: as little as says what the notch shows. Only the question waits for an answer; the rest run
    /// beside Claude Code's work.
    private struct Hook {
        var event: String
        var matcher: String?
        var asks = false
        var isAsync = true
    }
    private static let hooks = [
        Hook(event: "UserPromptSubmit"),
        // As long as the question stands in the terminal, which asks at the same time: a day.
        Hook(event: "PermissionRequest", asks: true, isAsync: false),
        Hook(event: "PostToolUse"), Hook(event: "PostToolUseFailure"),
        Hook(event: "Notification", matcher: "permission_prompt|elicitation_dialog|elicitation_url_dialog|agent_needs_input"),
        Hook(event: "Stop"), Hook(event: "StopFailure"),
        Hook(event: "Interrupt", isAsync: false),
    ]
    /// Codex has fewer moments, waits for every hook (these are done in milliseconds), and asks by itself only once the question's
    /// has ended: a hook that hangs is given up on after `timeout` seconds.
    private static let codexHooks = [
        Hook(event: "UserPromptSubmit", isAsync: false), Hook(event: "PermissionRequest", asks: true, isAsync: false),
        Hook(event: "PostToolUse", isAsync: false), Hook(event: "Stop", isAsync: false), Hook(event: "Interrupt", isAsync: false),
    ]
    private static func hooks(_ maker: AgentMaker) -> [Hook] { maker == .claude ? hooks : codexHooks }
    private static func timeout(_ maker: AgentMaker) -> String { maker == .claude ? "86400" : "200" }
    static func events(_ maker: AgentMaker = .claude) -> [String] { hooks(maker).map(\.event) }

    /// Runs the helper where it is; with the app gone or moved it does nothing, and says nothing.
    static func command(helper: String, asks: Bool, maker: AgentMaker = .claude, socket: String? = nil) -> String {
        let path = quoted(helper)
        return "[ -x \(path) ] && exec \(path) \(asks ? "ask" : "tell")\(maker == .codex ? " --codex" : "")\(socket.map { " " + quoted($0) } ?? ""); exit 0"
    }

    private static func quoted(_ path: String) -> String { "'" + path.replacing("'", with: "'\\''") + "'" }

    /// The settings with the app's hooks in them, each once, after what is there already.
    static func adding(helper: String, maker: AgentMaker = .claude, socket: String? = nil, to text: String) throws(Problem) -> String {
        var file = try File(text)
        try file.removeOurs()
        for hook in hooks(maker) {
            var handler: [JSONPiece.Member] = [.init("\"type\"", .string("command")), .init("\"command\"", .string(command(helper: helper, asks: hook.asks, maker: maker, socket: socket)))]
            if hook.asks { handler.append(.init("\"timeout\"", .raw(timeout(maker)))) }
            if hook.isAsync { handler.append(.init("\"async\"", .raw("true"))) }
            var group: [JSONPiece.Member] = [.init("\"hooks\"", .array([.object(handler)]))]
            if let matcher = hook.matcher { group.insert(.init("\"matcher\"", .string(matcher)), at: 0) }
            try file.append(.object(group), to: hook.event)
        }
        return try file.written(checking: text)
    }

    /// The settings without them; everything else as it was.
    static func removing(from text: String) throws(Problem) -> String {
        var file = try File(text)
        guard try file.removeOurs() else { return text }
        return try file.written(checking: text)
    }

    /// The commands of the app's in it.
    static func commands(in text: String) throws(Problem) -> [String] {
        guard let root = object(text) else { throw .unreadable }
        return ((root["hooks"] as? [String: Any]) ?? [:]).values.flatMap { groups in
            (groups as? [[String: Any]] ?? []).flatMap { ($0["hooks"] as? [[String: Any]] ?? []).compactMap { $0["command"] as? String } }
        }.filter(isOurs)
    }

    /// All hooks are switched off in the file.
    static func disablesHooks(_ text: String) -> Bool { object(text)?["disableAllHooks"] as? Bool == true }

    static func isOurs(_ command: String) -> Bool { command.hasPrefix("[ -x '") && command.contains("/\(helperName)' ] && exec '") }

    private static func object(_ text: String) -> [String: Any]? {
        (try? JSONSerialization.jsonObject(with: Data(text.utf8))) as? [String: Any]
    }

    private struct File {
        var root: [JSONPiece.Member]
        /// nil: no hooks in it.
        var hooks: [JSONPiece.Member]?
        var indent = "  "
        var ending = ""

        init(_ text: String) throws(Problem) {
            guard object(text) != nil, let members = JSONSplitter.members(text) else { throw .unreadable }
            root = members
            // The first thing on a line of its own shows how the file is set in.
            if let line = text.split(separator: "\n", omittingEmptySubsequences: false).dropFirst().first(where: { $0.contains("\"") }) {
                let space = line.prefix { $0 == " " || $0 == "\t" }
                if !space.isEmpty { indent = String(space) }
            }
            ending = String(text.reversed().prefix { $0.isWhitespace }.reversed())
            guard let value = root.first(where: { $0.key == "\"hooks\"" })?.value, case .raw(let raw) = value else { return }
            guard root.filter({ $0.key == "\"hooks\"" }).count == 1, let members = JSONSplitter.members(raw) else { throw .unreadable }
            hooks = members
        }

        /// True: there were some.
        @discardableResult mutating func removeOurs() throws(Problem) -> Bool {
            guard let members = hooks else { return false }
            var found = false, kept: [JSONPiece.Member] = []
            for var member in members {
                guard case .raw(let raw) = member.value, raw.contains(helperName) else { kept.append(member); continue }
                guard let groups = JSONSplitter.elements(raw) else { throw .unreadable }
                var left: [JSONPiece] = [], changed = false
                for group in groups {
                    guard case .raw(let text) = group, text.contains(helperName), var parts = JSONSplitter.members(text),
                          let at = parts.firstIndex(where: { $0.key == "\"hooks\"" }), case .raw(let list) = parts[at].value,
                          let handlers = JSONSplitter.elements(list) else { left.append(group); continue }
                    let others = handlers.filter { handler in
                        guard case .raw(let text) = handler else { return true }
                        return !((object(text)?["command"] as? String).map(isOurs) ?? false)
                    }
                    guard others.count < handlers.count else { left.append(group); continue }
                    changed = true
                    // Someone put another hook beside ours: that one stays.
                    guard !others.isEmpty else { continue }
                    parts[at].value = .array(others)
                    left.append(.object(parts))
                }
                guard changed else { kept.append(member); continue }
                found = true
                guard !left.isEmpty else { continue }
                member.value = .array(left)
                kept.append(member)
            }
            if found { hooks = kept.isEmpty ? nil : kept }
            return found
        }

        mutating func append(_ group: JSONPiece, to event: String) throws(Problem) {
            var members = hooks ?? []
            let key = "\"\(event)\""
            if let at = members.firstIndex(where: { $0.key == key }) {
                switch members[at].value {
                case .raw(let raw):
                    guard let groups = JSONSplitter.elements(raw) else { throw .unreadable }
                    members[at].value = .array(groups + [group])
                case .array(let groups): members[at].value = .array(groups + [group])
                case .object: throw .unreadable
                }
            } else {
                members.append(.init(key, .array([group])))
            }
            hooks = members
        }

        /// The file's text, once it is certain that nothing but the app's own hooks differs from `before`.
        func written(checking before: String) throws(Problem) -> String {
            var root = root
            let at = root.firstIndex { $0.key == "\"hooks\"" }
            if let hooks {
                if let at { root[at].value = .object(hooks) } else { root.append(.init("\"hooks\"", .object(hooks))) }
            } else if let at {
                root.remove(at: at)
            }
            let text = write(.object(root), depth: 0) + ending
            guard let old = object(before), let new = object(text), Self.others(old).isEqual(to: Self.others(new)) else { throw .unreadable }
            return text
        }

        /// Everything in the settings but the app's hooks and what is empty without them.
        private static func others(_ root: [String: Any]) -> NSDictionary {
            var root = root
            guard let hooks = root["hooks"] as? [String: Any] else { return root as NSDictionary }
            var kept: [String: Any] = [:]
            for (event, value) in hooks {
                guard let groups = value as? [[String: Any]] else { kept[event] = value; continue }
                let left = groups.compactMap { group -> [String: Any]? in
                    guard let handlers = group["hooks"] as? [[String: Any]] else { return group }
                    let others = handlers.filter { !(($0["command"] as? String).map(isOurs) ?? false) }
                    guard others.count < handlers.count else { return group }
                    return others.isEmpty ? nil : group.merging(["hooks": others]) { $1 }
                }
                if !left.isEmpty { kept[event] = left }
            }
            root["hooks"] = kept.isEmpty ? nil : kept
            return root as NSDictionary
        }

        private func write(_ piece: JSONPiece, depth: Int) -> String {
            let inner = String(repeating: indent, count: depth + 1), outer = String(repeating: indent, count: depth)
            switch piece {
            case .raw(let text): return text
            case .object(let members):
                guard !members.isEmpty else { return "{}" }
                return "{\n" + members.map { inner + $0.key + ": " + write($0.value, depth: depth + 1) }.joined(separator: ",\n") + "\n" + outer + "}"
            case .array(let elements):
                guard !elements.isEmpty else { return "[]" }
                return "[\n" + elements.map { inner + write($0, depth: depth + 1) }.joined(separator: ",\n") + "\n" + outer + "]"
            }
        }
    }
}

/// Claude Code's own settings, `~/.claude/settings.json`, and Codex's hooks, `~/.codex/hooks.json`: changed only as the switch is turned, a copy kept beside it until
/// it is off again.
nonisolated struct ClaudeSettingsFile: Sendable {
    enum Failure: Error, Equatable {
        /// No `~/.claude` (`~/.codex`): the agent has never run here.
        case notFound
        case unreadable
        /// The app runs from a disk image or a place macOS lent it: the hooks would lead nowhere tomorrow.
        case appNotInstalled
        case notWritten(String)
    }

    var maker = AgentMaker.claude
    var folder: URL
    var name: String { maker == .claude ? "settings.json" : "hooks.json" }
    var url: URL { folder.appending(path: name) }
    var backup: URL { folder.appending(path: name + ".before-notchisland") }

    /// `NI_CLAUDE_DIR`, `NI_CODEX_DIR`: another folder, for trying things out.
    static func user(_ maker: AgentMaker) -> ClaudeSettingsFile {
        let other = ProcessInfo.processInfo.environment[maker == .claude ? "NI_CLAUDE_DIR" : "NI_CODEX_DIR"].flatMap { $0.isEmpty ? nil : URL(filePath: $0, directoryHint: .isDirectory) }
        return ClaudeSettingsFile(maker: maker, folder: other ?? URL.homeDirectory.appending(path: ".\(maker.rawValue)", directoryHint: .isDirectory))
    }

    /// The helper in the app's bundle.
    static var helper: URL { Bundle.main.bundleURL.appending(path: "Contents/Helpers/\(ClaudeHooks.helperName)") }

    /// The app stays where it is: not on a disk image, nor in the random place macOS runs a fresh download from.
    static func isPermanent(_ path: String) -> Bool { !path.contains("/AppTranslocation/") && !path.hasPrefix("/Volumes/") }

    var isFound: Bool { FileManager.default.fileExists(atPath: folder.path) }

    /// The app's commands in it, as they stand; none when there is no file.
    func commands() throws(Failure) -> [String] {
        guard let text = try read() else { return [] }
        do { return try ClaudeHooks.commands(in: text) } catch { throw .unreadable }
    }

    enum Finding: Equatable {
        case asItShouldBe
        /// The switch is on and they were taken out by hand.
        case takenOut
        /// The switch is on and they lead to where the app was.
        case moved
        /// The switch is off and they are still in it: the app's settings were reset, or a file could not be written.
        case leftBehind
    }

    /// What the file says beside the app's switch. Only reads.
    func finding(isOn: Bool, helper: URL = Self.helper) throws(Failure) -> Finding {
        let commands = try commands()
        guard isOn else { return commands.isEmpty ? .asItShouldBe : .leftBehind }
        guard !commands.isEmpty else { return .takenOut }
        let path = helper.path.replacing("'", with: "'\\''")
        return Self.isPermanent(helper.path) && !commands.allSatisfy { $0.contains(path) } ? .moved : .asItShouldBe
    }

    var disablesHooks: Bool { (try? read()).flatMap { $0 }.map(ClaudeHooks.disablesHooks) ?? false }

    func install(helper: URL = Self.helper) throws(Failure) {
        guard Self.isPermanent(helper.path), FileManager.default.isExecutableFile(atPath: helper.path) else { throw .appNotInstalled }
        guard isFound else { throw .notFound }
        let old = try read(), new: String
        do { new = try ClaudeHooks.adding(helper: helper.path, maker: maker, to: old ?? "{}\n") } catch { throw .unreadable }
        guard new != old else { return }
        // The copy is of the file as it was without the hooks: one with them in it is not written over it.
        if let old, (try? ClaudeHooks.commands(in: old))?.isEmpty == true {
            do {
                try Data(old.utf8).write(to: backup, options: .atomic)
                try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: backup.path)
            } catch { throw .notWritten(error.localizedDescription) }
        }
        try write(new, over: old)
    }

    func remove() throws(Failure) {
        guard let old = try read() else { return }
        var new: String
        do { new = try ClaudeHooks.removing(from: old) } catch { throw .unreadable }
        if new != old {
            let before = (try? Data(contentsOf: backup)).map { String(decoding: $0, as: UTF8.self) }
            // Nothing else changed meanwhile: the file as it was, letter for letter.
            if let before, Self.isSame(before, new) { new = before }
            if before == nil, Self.isSame(new, "{}") {
                // There was none before the hooks.
                do { try FileManager.default.removeItem(at: url) } catch { throw .notWritten(error.localizedDescription) }
            } else {
                try write(new, over: old)
            }
        }
        // Only once they are out for certain.
        if try commands().isEmpty { try? FileManager.default.removeItem(at: backup) }
    }

    private static func isSame(_ a: String, _ b: String) -> Bool {
        func read(_ text: String) -> NSDictionary? {
            guard var root = (try? JSONSerialization.jsonObject(with: Data(text.utf8))) as? [String: Any] else { return nil }
            if (root["hooks"] as? [String: Any])?.isEmpty == true { root["hooks"] = nil }
            return root as NSDictionary
        }
        guard let a = read(a), let b = read(b) else { return false }
        return a.isEqual(to: b as? [AnyHashable: Any] ?? [:])
    }

    /// nil: there is no file.
    private func read() throws(Failure) -> String? {
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        guard let data = try? Data(contentsOf: url), let text = String(data: data, encoding: .utf8) else { throw .unreadable }
        return text.allSatisfy(\.isWhitespace) ? nil : text
    }

    /// In one step, where a link leads (many keep their settings elsewhere), with the file's own rights; not if someone else has
    /// written it meanwhile.
    private func write(_ text: String, over old: String?) throws(Failure) {
        let target = url.resolvingSymlinksInPath(), manager = FileManager.default
        let rights = (try? manager.attributesOfItem(atPath: target.path))?[.posixPermissions] ?? 0o600
        let fresh = target.deletingLastPathComponent().appending(path: ".\(name).\(UUID().uuidString)")
        do {
            try Data(text.utf8).write(to: fresh)
            try manager.setAttributes([.posixPermissions: rights], ofItemAtPath: fresh.path)
        } catch {
            try? manager.removeItem(at: fresh)
            throw .notWritten(error.localizedDescription)
        }
        guard (try? read()) ?? nil == old, rename(fresh.path, target.path) == 0 else {
            try? manager.removeItem(at: fresh)
            throw .notWritten(String(localized: "The file was changed at the same moment."))
        }
    }
}
