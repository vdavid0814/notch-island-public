import Foundation
import Testing
@testable import NotchIslandKit

private func payload(_ event: String, _ more: [String: Any] = [:], session: String = "s1", agent: String? = nil) -> Data {
    var root: [String: Any] = ["session_id": session, "cwd": "/Users/tester/Projects/weather-app", "hook_event_name": event, "transcript_path": "/x.jsonl"]
    if let agent { root["agent_id"] = agent }
    return try! JSONSerialization.data(withJSONObject: root.merging(more) { $1 })
}

private func question(_ command: String = "npm test", session: String = "s1", agent: String? = nil) -> AgentEvent {
    AgentEvent(payload("PermissionRequest", ["tool_name": "Bash", "tool_input": ["command": command, "description": "Run the tests"]], session: session, agent: agent))!
}

@Suite struct AgentWireTests {
    private func message(_ header: String, _ payload: String) -> Data {
        func number(_ n: Int) -> Data { Data([24, 16, 8, 0].map { UInt8(truncatingIfNeeded: n >> $0) }) }
        return AgentWire.magic + number(header.utf8.count) + number(payload.utf8.count) + Data(header.utf8) + Data(payload.utf8)
    }

    @Test func aMessageIsReadOnceItIsWhole() {
        let whole = message("ask\n4242\ncli\ncom.apple.Terminal\n", "{}")
        for count in 0..<whole.count { #expect(AgentWire.read(whole.prefix(count)) == .more) }
        #expect(AgentWire.read(whole) == .message(.init(asks: true, parent: 4242, entry: "cli", bundle: "com.apple.Terminal", payload: Data("{}".utf8))))
        #expect(AgentWire.read(whole + Data([1])) == .invalid)
    }

    @Test func whatIsNotOneIsRefused() {
        #expect(AgentWire.read(Data("GET / HTTP/1.1".utf8)) == .invalid)
        #expect(AgentWire.read(message("shout\n4242\ncli\n\n", "{}")) == .invalid)
        #expect(AgentWire.read(message("ask\n1\ncli\n\n", "{}")) == .invalid)
        #expect(AgentWire.read(message("ask\nx\ncli\n\n", "{}")) == .invalid)
        #expect(AgentWire.read(message("ask\n42", "{}")) == .invalid)
        #expect(AgentWire.read(AgentWire.magic + Data([0, 0, 0, 9, 0xFF, 0xFF, 0xFF, 0xFF])) == .invalid)
    }
}

@Suite struct AgentEventTests {
    @Test func whatClaudeCodeSays() {
        #expect(AgentEvent(payload("UserPromptSubmit", ["prompt": "x"]))?.kind == .began)
        #expect(AgentEvent(payload("UserPromptSubmit"))?.project == "weather-app")
        #expect(AgentEvent(payload("Interrupt", ["source": "user"]))?.kind == .interrupted)
        #expect(AgentEvent(payload("StopFailure", ["error": "rate_limit"]))?.kind == .failed("Usage limit reached"))
        #expect(AgentEvent(payload("Notification", ["notification_type": "permission_prompt"]))?.kind == .needsUser)
        #expect(AgentEvent(payload("Notification", ["notification_type": "idle_prompt"])) == nil)
        #expect(AgentEvent(payload("SessionStart")) == nil)
        #expect(AgentEvent(Data("not json".utf8)) == nil)
        #expect(AgentEvent(Data("[]".utf8)) == nil)
    }

    @Test func doneWithItsFirstLine() {
        let text = "\n## **All tests pass**\n\nI changed `a.ts`."
        #expect(AgentEvent(payload("Stop", ["last_assistant_message": text, "background_tasks": []]))?.kind == .done("All tests pass", goesOn: false))
        // A server left running is not work that ends; an agent sent out is.
        #expect(AgentEvent(payload("Stop", ["background_tasks": [["type": "shell"]]]))?.kind == .done("", goesOn: false))
        #expect(AgentEvent(payload("Stop", ["background_tasks": [["type": "subagent"]]]))?.kind == .done("", goesOn: true))
    }

    @Test func aQuestionShowsEverythingOfTheCall() throws {
        let event = AgentEvent(payload("PermissionRequest", ["tool_name": "Bash", "tool_input": [
            "command": "rm -rf build\nnpm test", "description": "Clean and test", "dangerouslyDisableSandbox": true, "timeout": 5000]]))
        guard case .asks(let request) = event?.kind else { Issue.record("no question"); return }
        #expect(request.title == "Run a command" && request.kind == .permission && request.project == "weather-app")
        #expect(request.parts.map(\.text) == ["Clean and test", "dangerouslyDisableSandbox: true", "timeout: 5000", "rm -rf build\nnpm test"])
    }

    @Test func anEditShowsTheOldAndTheNew() throws {
        let home = NSHomeDirectory()
        let event = AgentEvent(payload("PermissionRequest", ["tool_name": "Edit", "tool_input": [
            "file_path": home + "/a.ts", "old_string": "one", "new_string": "two", "replace_all": true]]))
        guard case .asks(let request) = event?.kind else { Issue.record("no question"); return }
        #expect(request.parts.map(\.look) == [.label, .code, .removed, .added])
        #expect(request.parts.map(\.text) == ["~/a.ts", "replace_all: true", "one", "two"])
    }

    @Test func anUnknownToolShowsItsWholeInput() throws {
        let event = AgentEvent(payload("PermissionRequest", ["tool_name": "mcp__tracker__create_issue", "tool_input": ["title": "T", "labels": ["a", "b"]]]))
        guard case .asks(let request) = event?.kind else { Issue.record("no question"); return }
        #expect(request.title == "Use create_issue of tracker")
        #expect(request.text.contains("title: T") && request.text.contains("\"a\"") && request.text.contains("\"b\""))
    }

    /// Claude's app keeps asking for the Mac's apps and the screen in its own window, whatever a hook says (found on Dec 25).
    @Test func whatClaudesAppAsksItselfIsLedTo() {
        func request(_ tool: String, _ input: [String: Any]) -> AgentRequest? {
            guard case .asks(let request) = AgentEvent(payload("PermissionRequest", ["tool_name": tool, "tool_input": input]))?.kind else { return nil }
            return request
        }
        let apps = request("mcp__computer-use__request_access", ["apps": ["Notes", "Mail"], "reason": "To write it down."])
        #expect(apps?.kind == .elsewhere && apps?.text == "To write it down.\nNotes, Mail")
        let screen = request("mcp__computer-use__request_full_control", [:])
        #expect(screen?.kind == .elsewhere && screen?.title == "Take over the screen" && screen?.text.isEmpty == false)
        // A connector's own tool of that name runs once it is allowed.
        #expect(request("mcp__drive__request_access", ["fileId": "x"])?.kind == .permission)
        #expect(request("mcp__computer-use__app_click", ["app": "x"])?.kind == .permission)
    }

    @Test func questionsAndPlansAndWhatIsTooLongAreNotAllowedHere() {
        func kind(_ tool: String, _ input: [String: Any]) -> AgentRequest.Kind? {
            guard case .asks(let request) = AgentEvent(payload("PermissionRequest", ["tool_name": tool, "tool_input": input]))?.kind else { return nil }
            return request.kind
        }
        #expect(kind("AskUserQuestion", ["questions": [["question": "Which?", "options": [["label": "A", "description": "a"]]]]]) == .question)
        #expect(kind("ExitPlanMode", ["plan": "1. Do"]) == .plan)
        #expect(kind("Write", ["file_path": "/a", "content": String(repeating: "x", count: AgentRequest.longest + 1)]) == .tooLong)
        #expect(kind("Write", ["file_path": "/a", "content": String(repeating: "x", count: 1000)]) == .permission)
    }

    @Test(arguments: [
        ("echo ok\u{202E}fr- mr", "echo ok⟨U+202E⟩fr- mr"), ("a\u{200B}b", "a⟨U+200B⟩b"), ("a\u{1B}[2Kb", "a⟨U+001B⟩[2Kb"), ("a\rb", "a⟨U+000D⟩b"),
        ("a\u{A0}b", "a⟨U+00A0⟩b"), ("a\u{3164}b", "a⟨U+3164⟩b"), ("a\u{E0041}b", "a⟨U+E0041⟩b"), ("a\r\nb\tc", "a\nb\tc"), ("árvíztűrő 日本 👩‍💻 ❤️", "árvíztűrő 日本 👩‍💻 ❤️"),
    ]) func hiddenLettersAreShown(_ text: String, _ shown: String) { #expect(AgentText.visible(text) == shown) }

    @Test func theSameCallIsKnownAgain() {
        let used = AgentEvent(payload("PostToolUse", ["tool_name": "Bash", "tool_input": ["command": "npm test", "description": "other words"], "tool_response": [:]]))
        guard case .asks(let request) = question().kind else { return }
        #expect(used?.kind == .used(signature: request.signature))
        #expect(AgentRequest.signature("Bash", ["command": "ls"]) != request.signature)
    }
}

@Suite struct ClaudeHooksTests {
    nonisolated static let helper = "/Applications/Notch's app/NotchIsland.app/Contents/Helpers/NotchIslandAgentHook"

    nonisolated static let plain = "{\n  \"model\": \"opus\",\n  \"big\": 1.0e3,\n  \"path\": \"a\\/b\\u00e9\"\n}\n"
    nonisolated static let withHooks = """
    {
      "hooks": {
        "PermissionRequest": [
          { "matcher": "Bash", "hooks": [{ "type": "command", "command": "~/mine.sh" }] }
        ],
        "SessionStart": [{"hooks":[{"type":"command","command":"echo \\"}{][,:\\""}]}]
      },
      "permissions": {
        "allow": ["Bash(npm test)", "Read"]
      }
    }
    """
    nonisolated static let tabs = "{\n\t\"hooks\": {\n\t\t\"Stop\": [\n\t\t\t{\n\t\t\t\t\"hooks\": []\n\t\t\t}\n\t\t]\n\t},\n\t\"a\": [1, 2]\n}"

    @Test(arguments: [plain, withHooks, tabs, "{}", "{\"a\":1}\n"]) func inAndOutAgain(_ text: String) throws {
        let with = try ClaudeHooks.adding(helper: Self.helper, to: text)
        #expect(try ClaudeHooks.commands(in: with).count == ClaudeHooks.events().count)
        #expect(try ClaudeHooks.adding(helper: Self.helper, to: with) == with)
        // Everything else is there, in its own words.
        let root = try #require(try JSONSerialization.jsonObject(with: Data(with.utf8)) as? [String: Any])
        for event in ClaudeHooks.events() { #expect((root["hooks"] as? [String: Any])?[event] != nil) }
        let without = try ClaudeHooks.removing(from: with)
        #expect(try ClaudeHooks.commands(in: without).isEmpty)
        let old = try JSONSerialization.jsonObject(with: Data(text.utf8)) as! NSDictionary, new = try JSONSerialization.jsonObject(with: Data(without.utf8)) as! NSDictionary
        #expect(old == new)
        #expect(try ClaudeHooks.removing(from: text) == text)
    }

    @Test func aFileAsClaudeCodeWritesItComesBackLetterForLetter() throws {
        #expect(try ClaudeHooks.removing(from: ClaudeHooks.adding(helper: Self.helper, to: Self.plain)) == Self.plain)
        #expect(try ClaudeHooks.removing(from: ClaudeHooks.adding(helper: Self.helper, to: Self.tabs)) == Self.tabs)
    }

    @Test func othersBesideOursStay() throws {
        let with = try ClaudeHooks.adding(helper: Self.helper, to: Self.withHooks)
        #expect(with.contains("~/mine.sh") && with.contains("\"allow\": [\"Bash(npm test)\", \"Read\"]"))
        // One put into our own group by hand.
        let ours = ClaudeHooks.command(helper: Self.helper, asks: false), quoted = String(decoding: try JSONSerialization.data(withJSONObject: ours, options: [.fragmentsAllowed, .withoutEscapingSlashes]), as: UTF8.self)
        let shared = "{\"hooks\":{\"Stop\":[{\"hooks\":[{\"type\":\"command\",\"command\":\(quoted)},{\"type\":\"command\",\"command\":\"say done\"}]}]}}"
        let left = try ClaudeHooks.removing(from: shared)
        #expect(left.contains("say done") && !left.contains(ClaudeHooks.helperName))
        // One that only names ours is not ours.
        let named = "{\"hooks\":{\"Stop\":[{\"hooks\":[{\"type\":\"command\",\"command\":\"pgrep NotchIslandAgentHook\"}]}]}}"
        #expect(try ClaudeHooks.removing(from: named) == named)
    }

    @Test(arguments: ["{ // mine\n \"a\": 1 }", "", "[]", "{\"a\":1", "{\"hooks\": []}", "{\"hooks\": {\"Stop\": {}}}"])
    func whatIsNotUnderstoodIsLeftAlone(_ text: String) {
        #expect(throws: ClaudeHooks.Problem.unreadable) { try ClaudeHooks.adding(helper: Self.helper, to: text) }
    }

    @Test func onlyTheQuestionIsWaitedFor() throws {
        let root = try JSONSerialization.jsonObject(with: Data(ClaudeHooks.adding(helper: Self.helper, to: "{}").utf8)) as! [String: Any]
        for (event, groups) in root["hooks"] as! [String: [[String: Any]]] {
            let handler = (groups[0]["hooks"] as! [[String: Any]])[0], command = handler["command"] as! String
            #expect(command.hasSuffix("; exit 0"))
            #expect(command.contains(" ask;") == (event == "PermissionRequest"))
            #expect((handler["async"] as? Bool == true) == !["PermissionRequest", "Interrupt"].contains(event))
            #expect(handler["onFailure"] == nil)
        }
    }
}

@Suite struct ClaudeSettingsFileTests {
    private func folder() throws -> (ClaudeSettingsFile, URL) {
        let root = FileManager.default.temporaryDirectory.appending(path: "ni-agents-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: root.appending(path: "dot"), withIntermediateDirectories: true)
        let helper = root.appending(path: "NotchIslandAgentHook")
        try Data("#!/bin/sh\n".utf8).write(to: helper)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: helper.path)
        return (ClaudeSettingsFile(folder: root.appending(path: "dot", directoryHint: .isDirectory)), helper)
    }

    @Test func aCopyIsKeptUntilTheyAreOut() throws {
        let (file, helper) = try folder(), manager = FileManager.default
        try Data(ClaudeHooksTests.withHooks.utf8).write(to: file.url)
        try manager.setAttributes([.posixPermissions: 0o640], ofItemAtPath: file.url.path)
        try file.install(helper: helper)
        #expect(try file.commands().count == ClaudeHooks.events().count)
        #expect(try String(contentsOf: file.backup, encoding: .utf8) == ClaudeHooksTests.withHooks)
        #expect(try manager.attributesOfItem(atPath: file.backup.path)[.posixPermissions] as? Int == 0o600)
        #expect(try manager.attributesOfItem(atPath: file.url.path)[.posixPermissions] as? Int == 0o640)
        // Again: the copy stays the one without them.
        try file.install(helper: helper)
        #expect(try String(contentsOf: file.backup, encoding: .utf8) == ClaudeHooksTests.withHooks)
        try file.remove()
        #expect(try String(contentsOf: file.url, encoding: .utf8) == ClaudeHooksTests.withHooks)
        #expect(!manager.fileExists(atPath: file.backup.path))
        #expect(try manager.contentsOfDirectory(atPath: file.folder.path) == ["settings.json"])
    }

    @Test func whatWasChangedMeanwhileStays() throws {
        let (file, helper) = try folder()
        try Data("{\n  \"a\": 1\n}\n".utf8).write(to: file.url)
        try file.install(helper: helper)
        let text = try String(contentsOf: file.url, encoding: .utf8).replacing("\"a\": 1", with: "\"a\": 2")
        try Data(text.utf8).write(to: file.url)
        try file.remove()
        #expect(try String(contentsOf: file.url, encoding: .utf8) == "{\n  \"a\": 2\n}\n")
    }

    @Test func withoutAFileThereIsNoneAfter() throws {
        let (file, helper) = try folder()
        try file.install(helper: helper)
        #expect(try file.commands().count == ClaudeHooks.events().count)
        try file.remove()
        #expect(!FileManager.default.fileExists(atPath: file.url.path))
    }

    @Test func aLinkStaysALink() throws {
        let (file, helper) = try folder()
        let real = file.folder.deletingLastPathComponent().appending(path: "real.json")
        try Data("{}\n".utf8).write(to: real)
        try FileManager.default.createSymbolicLink(at: file.url, withDestinationURL: real)
        try file.install(helper: helper)
        #expect(try FileManager.default.destinationOfSymbolicLink(atPath: file.url.path) == real.path)
        #expect(try String(contentsOf: real, encoding: .utf8).contains(ClaudeHooks.helperName))
    }

    @Test func nothingIsTouchedWhereItCannotBeDone() throws {
        let (file, helper) = try folder(), broken = "{ // comment\n}"
        try Data(broken.utf8).write(to: file.url)
        #expect(throws: ClaudeSettingsFile.Failure.unreadable) { try file.install(helper: helper) }
        #expect(try String(contentsOf: file.url, encoding: .utf8) == broken && !FileManager.default.fileExists(atPath: file.backup.path))
        #expect(throws: ClaudeSettingsFile.Failure.notFound) { try ClaudeSettingsFile(folder: URL(filePath: "/nowhere/at/all")).install(helper: helper) }
        #expect(throws: ClaudeSettingsFile.Failure.appNotInstalled) { try file.install(helper: URL(filePath: "/Volumes/NotchIsland/x")) }
    }
}

/// The helper as Claude Code starts it, against the app's own socket.
@Suite(.serialized) struct AgentHookTests {
    private nonisolated final class Box: @unchecked Sendable {
        let lock = NSLock()
        var messages: [AgentWire.Message] = [], gone = 0
    }

    private static var helper: URL { Bundle(for: BundleMark.self).bundleURL.deletingLastPathComponent().appending(path: "NotchIslandAgentHook") }
    private final class BundleMark {}

    private func path() -> String { NSTemporaryDirectory() + "ni\(UInt32.random(in: 0...9_999_999))/s.sock" }

    private func run(_ kind: String, _ socket: String, input: Data, entry: String = "cli") async throws -> (output: String, status: Int32, seconds: Double) {
        let process = Process(), output = Pipe(), stdin = Pipe(), start = Date()
        process.executableURL = Self.helper
        process.arguments = [kind, socket]
        process.environment = ["CLAUDE_CODE_ENTRYPOINT": entry, "__CFBundleIdentifier": "com.example.terminal"]
        process.standardInput = stdin
        process.standardOutput = output
        try process.run()
        return await withCheckedContinuation { continuation in
            DispatchQueue.global().async {
                try? stdin.fileHandleForWriting.write(contentsOf: input)
                try? stdin.fileHandleForWriting.close()
                let data = output.fileHandleForReading.readDataToEndOfFile()
                process.waitUntilExit()
                continuation.resume(returning: (String(decoding: data, as: UTF8.self), process.terminationStatus, Date().timeIntervalSince(start)))
            }
        }
    }

    private func decision(_ output: String) -> String? {
        let root = (try? JSONSerialization.jsonObject(with: Data(output.utf8))) as? [String: Any], specific = root?["hookSpecificOutput"] as? [String: Any]
        return specific?["hookEventName"] as? String == "PermissionRequest" ? (specific?["decision"] as? [String: Any])?["behavior"] as? String : nil
    }

    @Test(arguments: [(AgentConnection.Answer.allow, "allow"), (.deny, "deny"), (.leave, nil)] as [(AgentConnection.Answer, String?)])
    func theAnswerIsTheOneGiven(_ answer: AgentConnection.Answer, _ expected: String?) async throws {
        let box = Box(), path = path()
        let socket = AgentSocket(path: path) { message, connection in
            box.lock.withLock { box.messages.append(message) }
            DispatchQueue.global().asyncAfter(deadline: .now() + 0.15) { connection?.answer(answer) }
        } gone: { _ in }
        #expect(socket.start())
        // Larger than a socket takes at once.
        let input = payload("PermissionRequest", ["tool_name": "Write", "tool_input": ["file_path": "/a", "content": String(repeating: "é", count: 300_000)]])
        let result = try await run("ask", path, input: input)
        #expect(decision(result.output) == expected && result.status == 0)
        if expected == nil { #expect(result.output.isEmpty) }
        let message = try #require(box.lock.withLock { box.messages.first })
        #expect(message.asks && message.payload == input && message.entry == "cli" && message.bundle == "com.example.terminal" && message.parent == getpid())
        socket.stop()
        #expect(!FileManager.default.fileExists(atPath: path))
    }

    @Test func withoutTheAppItSaysNothing() async throws {
        for kind in ["ask", "tell", "else"] {
            let result = try await run(kind, path(), input: payload("PermissionRequest"))
            #expect(result.output.isEmpty && result.status == 0)
        }
    }

    @Test func anAppThatGoesLeavesTheQuestionToTheTerminal() async throws {
        let path = path()
        let socket = AgentSocket(path: path) { _, _ in } gone: { _ in }
        #expect(socket.start())
        DispatchQueue.global().asyncAfter(deadline: .now() + 0.4) { socket.stop() }
        let result = try await run("ask", path, input: payload("PermissionRequest"))
        #expect(result.output.isEmpty && result.status == 0)
    }

    /// Listening, but hung: nothing comes back at all.
    @Test func anAppThatHangsIsNotWaitedFor() async throws {
        let path = path(), folder = (path as NSString).deletingLastPathComponent
        try FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
        var address = sockaddr_un()
        address.sun_family = sa_family_t(AF_UNIX)
        withUnsafeMutableBytes(of: &address.sun_path) { $0.copyBytes(from: Array(path.utf8)) }
        let fd = socket(AF_UNIX, SOCK_STREAM, 0)
        let bound = withUnsafePointer(to: &address) { $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { bind(fd, $0, socklen_t(MemoryLayout<sockaddr_un>.size)) } }
        #expect(bound == 0 && listen(fd, 4) == 0)
        defer { close(fd) }
        let result = try await run("ask", path, input: payload("PermissionRequest"))
        #expect(result.output.isEmpty && result.status == 0 && result.seconds < 6)
    }

    /// `claude -p`: nobody is there, and a question held open would hold it up.
    @Test func unattendedRunsAreLeftAlone() async throws {
        let box = Box(), path = path()
        let socket = AgentSocket(path: path) { message, _ in box.lock.withLock { box.messages.append(message) } } gone: { _ in }
        #expect(socket.start())
        let result = try await run("ask", path, input: payload("PermissionRequest"), entry: "sdk-cli")
        #expect(result.output.isEmpty && result.status == 0 && box.lock.withLock { box.messages.isEmpty })
        socket.stop()
    }

    @Test func onlyTheUserCanOpenIt() throws {
        let path = path()
        let socket = AgentSocket(path: path) { _, _ in } gone: { _ in }
        #expect(socket.start())
        #expect(try FileManager.default.attributesOfItem(atPath: path)[.posixPermissions] as? Int == 0o600)
        #expect(try FileManager.default.attributesOfItem(atPath: (path as NSString).deletingLastPathComponent)[.posixPermissions] as? Int == 0o700)
        socket.stop()
    }
}

@Suite struct AgentCenterTests {
    /// An island of the test's own: what is up, and the time.
    private final class Stage {
        var time = Date(timeIntervalSince1970: 1_000_000), up: BannerKind?, isFree = true, isCardOpen = false, isRowOpen = false, posts: [BannerKind] = [], ended = 0
        lazy var center: AgentCenter = {
            let center = AgentCenter { [self] in time }
            center.hooks.isFree = { [self] in isFree && up == nil }
            center.hooks.isUp = { [self] in up == $0 }
            center.hooks.isCardOpen = { [self] in isCardOpen }
            center.hooks.isRowOpen = { [self] in isRowOpen }
            center.hooks.post = { [self] kind, _ in up = kind; posts.append(kind) }
            center.hooks.dismiss = { [self] in if up == $0 { up = nil } }
            center.hooks.waitingEnded = { [self] in ended += 1 }
            return center
        }()
    }

    @Test func onlyAClickOnTheQuestionShownAnswersIt() throws {
        let stage = Stage(), center = stage.center
        center.receive(question("one"))
        center.receive(question("two", session: "s2"))
        let first = try #require(center.request), second = center.requests[1]
        #expect(stage.up == .agentRequest && center.isWaiting)
        // Too soon, and another one's.
        #expect(!center.click(.allow, on: first))
        stage.time += AgentCenter.calm + 0.1
        #expect(!center.click(.allow, on: second))
        #expect(center.requests.count == 2)
        #expect(center.click(.allow, on: first))
        // The next takes its place: the second half of a double click is not meant for it.
        #expect(center.request == second)
        #expect(!center.click(.allow, on: second) && !center.click(.allow, on: first))
        stage.time += AgentCenter.calm + 0.1
        #expect(center.click(.deny, on: second))
        #expect(!center.isWaiting && stage.up == nil && stage.ended == 1)
    }

    @Test func timeAloneAnswersNothing() {
        let stage = Stage(), center = stage.center
        center.receive(question())
        center.bannerExpired()
        stage.up = nil
        stage.time += 100_000
        center.islandChanged()
        center.returned()
        #expect(center.requests.count == 1)
        // Its notice has had its time; it waits beside the notch and does not come down again.
        #expect(stage.posts == [.agentRequest])
    }

    /// One left waiting beside the notch does not keep the next one from being told.
    @Test func aNewQuestionComesBeforeOneLeftWaiting() throws {
        let stage = Stage(), center = stage.center
        center.receive(question("old"))
        let old = try #require(center.request)
        center.receive(question("beside it", session: "s2"))
        // The card stands: nothing changes under the pointer.
        #expect(center.request == old && stage.posts == [.agentRequest])
        center.bannerExpired()
        stage.up = nil
        stage.time += 60
        center.receive(question("new", session: "s3"))
        let new = try #require(center.request)
        #expect(new.session == "s3" && center.requests.count == 3 && stage.posts == [.agentRequest, .agentRequest])
        // It has come just now: a click meant for what was there is not its answer.
        #expect(!center.click(.allow, on: new))
        stage.time += AgentCenter.calm + 0.1
        #expect(center.click(.allow, on: new) && center.request == old)
        // In the open panel's card neither.
        stage.up = nil
        stage.isCardOpen = true
        center.receive(question("last", session: "s4"))
        #expect(center.request == old)
    }

    @Test func aQuestionOfAnotherKindCannotBeAllowed() throws {
        let stage = Stage(), center = stage.center
        center.receive(AgentEvent(payload("PermissionRequest", ["tool_name": "ExitPlanMode", "tool_input": ["plan": "x"]]))!)
        stage.time += 5
        let request = try #require(center.request)
        #expect(!center.click(.allow, on: request) && !center.click(.deny, on: request) && center.isWaiting)
        #expect(center.click(.leave, on: request) && !center.isWaiting)
    }

    @Test func answeredInTheTerminalItGoes() {
        let stage = Stage(), center = stage.center
        center.receive(question("npm test"))
        center.receive(AgentEvent(payload("PostToolUse", ["tool_name": "Read", "tool_input": ["file_path": "/x"]]))!)
        #expect(center.isWaiting)
        center.receive(AgentEvent(payload("PostToolUse", ["tool_name": "Bash", "tool_input": ["command": "npm test"]]))!)
        #expect(!center.isWaiting && stage.up == nil)
        center.receive(question("npm test"))
        center.receive(AgentEvent(payload("Interrupt"))!)
        #expect(!center.isWaiting && !center.isWorking)
    }

    @Test func aSentOutAgentsQuestionOutlivesTheTurn() {
        let stage = Stage(), center = stage.center
        defer { withExtendedLifetime(stage) {} }
        center.receive(question("a", agent: "sub"))
        center.receive(AgentEvent(payload("Stop", ["background_tasks": [["type": "subagent"]]]))!)
        #expect(center.isWaiting && center.isWorking)
        center.receive(AgentEvent(payload("PostToolUse", ["tool_name": "Bash", "tool_input": ["command": "a"]], agent: "sub"))!)
        #expect(!center.isWaiting && center.isWorking)
    }

    @Test func atWorkThenDone() {
        let stage = Stage(), center = stage.center
        center.receive(AgentEvent(payload("UserPromptSubmit"))!)
        center.receive(AgentEvent(payload("UserPromptSubmit", session: "s2"))!)
        #expect(center.working.count == 2)
        stage.time += 300
        center.receive(AgentEvent(payload("Stop", ["last_assistant_message": "Ready."]))!)
        #expect(center.working.map(\.id) == ["s2"] && stage.up == .agentNotice)
        #expect(center.notice?.text == "Ready." && center.notice?.seconds == 300 && center.notice?.kind == .done)
    }

    /// The app started while an agent works, and one that goes on by itself after its turn (found on Dec 25).
    @Test func atWorkIsKnownByTheToolsUsed() {
        let stage = Stage(), center = stage.center
        defer { withExtendedLifetime(stage) {} }
        let used = AgentEvent(payload("PostToolUse", ["tool_name": "Bash", "tool_input": ["command": "a"]]))!
        center.receive(used)
        #expect(center.working.count == 1 && center.working.first?.since == nil)
        center.receive(AgentEvent(payload("Stop"))!)
        // Told of late: the turn is over all the same.
        stage.time += 1
        center.receive(used)
        #expect(!center.isWorking)
        stage.time += AgentCenter.late
        center.receive(used)
        #expect(center.working.count == 1 && center.working.first?.since != nil)
        center.receive(AgentEvent(payload("Interrupt"))!)
        #expect(!center.isWorking)
    }

    @Test func waitsForTheIslandToBeFree() {
        let stage = Stage(), center = stage.center
        stage.isFree = false
        center.receive(question())
        #expect(stage.posts.isEmpty && center.isWaiting)
        stage.isFree = true
        center.islandChanged()
        #expect(stage.posts == [.agentRequest])
        // A volume key took its place: it comes back for being asked still.
        stage.up = .level(.volume)
        center.islandChanged()
        stage.up = nil
        center.islandChanged()
        #expect(stage.posts == [.agentRequest, .agentRequest])
    }

    @Test func overAVideoOnlyAQuestionComes() {
        let stage = Stage(), center = stage.center
        var isVideo = true
        center.hooks.isVideoFullscreen = { isVideo }
        center.receive(AgentEvent(payload("UserPromptSubmit", session: "s2"))!)
        center.receive(AgentEvent(payload("Stop", session: "s2"))!)
        #expect(stage.posts.isEmpty)
        center.receive(question())
        #expect(stage.posts == [.agentRequest])
        center.receive(AgentEvent(payload("Interrupt"))!)
        #expect(stage.posts == [.agentRequest] && stage.up == nil)
        isVideo = false
        center.returned()
        #expect(stage.posts == [.agentRequest, .agentNotice])
    }

    @Test func madeUpOnesAreApartFromTheReal() {
        let stage = Stage(), center = stage.center
        center.demo(.queue)
        #expect(center.requests.count == 3 && center.isDemo)
        center.receive(question())
        #expect(center.requests.count == 3)
        center.demo(nil)
        #expect(!center.isWaiting && !center.isWorking && !center.isDemo)
    }

    @Test(arguments: AgentDemo.allCases) func theCardIsAsHighAsItsText(_ demo: AgentDemo) {
        for request in demo.requests {
            let height = AgentCardMetrics.height(request)
            #expect((130...360).contains(height))
        }
        #expect(AgentCardMetrics.boxHeight(AgentDemo.long.requests[0]) == AgentCardMetrics.boxHeights.upperBound)
    }

    @Test func itsPlaceAmongTheRest() {
        var i = IslandInputs()
        i.agentWorking = true
        #expect(IslandResolver.resolve(i) == .compact(.agentWorking))
        // The panel, the agents under its widgets; a question comes before it.
        i.wantsExpanded = true
        #expect(IslandResolver.resolve(i) == .expanded(.home))
        i.agentWaiting = true
        #expect(IslandResolver.resolve(i) == .expanded(.agent))
        // The panel asked for by name keeps its place, until the question's own row is pressed.
        i.wantsPanelWhileRecording = true
        #expect(IslandResolver.resolve(i) == .expanded(.home))
        i.wantsQuestion = true
        #expect(IslandResolver.resolve(i) == .expanded(.agent))
        (i.agentWaiting, i.wantsExpanded, i.wantsQuestion, i.wantsPanelWhileRecording) = (false, false, false, false)
        i.nowPlayingActive = true
        #expect(IslandResolver.resolve(i) == .compact(.nowPlaying))
        (i.agentWaiting, i.meetingActive, i.countdownActive, i.updateNoticeActive) = (true, true, true, true)
        #expect(IslandResolver.resolve(i) == .compact(.agentWaiting))
        i.wantsExpanded = true
        #expect(IslandResolver.resolve(i) == .expanded(.agent))
        // While recording the panel, with both under it.
        i.recordingActive = true
        #expect(IslandResolver.resolve(i) == .expanded(.home))
        // A video in full screen: the question all the same, nothing else of the agents'.
        (i.wantsExpanded, i.isHidden, i.banner) = (false, true, .agentRequest)
        #expect(IslandResolver.resolve(i) == .banner(.agentRequest))
        i.banner = nil
        #expect(IslandResolver.resolve(i) == .compact(.agentWaiting))
        (i.agentWaiting, i.banner) = (false, .agentNotice)
        #expect(IslandResolver.resolve(i) == .idle)
    }

    @Test func itsSettingsAreRead() throws {
        #expect(!AgentSettings().isOn)
        let read = try JSONDecoder().decode(AgentSettings.self, from: Data(#"{"isOn":true,"duration":900}"#.utf8))
        #expect(read.isOn && read.showsWorking && read.duration == AgentSettings.durations.upperBound)
        #expect(AppCommand.parse(URL(string: "notchisland://demo/agent?state=edit")!) == .demo(.agent(.edit)))
        #expect(AppCommand.parse(URL(string: "notchisland://demo/agent?on=0")!) == .demo(.agent(nil)))
        #expect(AppCommand.parse(URL(string: "notchisland://demo/agent?state=allow")!) == nil)
    }
}

// MARK: Codex

private func codexQuestion(_ command: String = "npm test", session: String = "c1") -> AgentEvent {
    AgentEvent(payload("PermissionRequest", ["turn_id": "t", "tool_name": "Bash", "tool_input": ["command": command, "description": "Run them?", "sandbox_permissions": "require_escalated"]], session: session), by: .codex)!
}

@Suite struct CodexTests {
    /// Codex goes through its own memories by itself after a while: no work of the user's (seen live on Dec 25).
    @Test func itsOwnHousekeepingIsLeftOut() {
        let more: [String: Any] = ["tool_name": "Bash", "tool_input": ["command": "ls"], "cwd": "/Users/tester/.codex/memories"]
        #expect(AgentEvent(payload("PostToolUse", more), by: .codex) == nil && AgentEvent(payload("PostToolUse", more)) != nil)
    }

    @Test func itsQuestionShowsEverything() throws {
        guard case .asks(let request) = codexQuestion().kind else { Issue.record("no question"); return }
        #expect(request.asker == "Codex" && request.holdsAsker && request.kind == .permission)
        #expect(request.parts.map(\.text) == ["Run them?", "sandbox_permissions: require_escalated", "npm test"])
        let patch = AgentEvent(payload("PermissionRequest", ["tool_name": "apply_patch", "tool_input": ["command": "*** Begin Patch\n+a"]]), by: .codex)
        guard case .asks(let edit) = patch?.kind else { Issue.record("no question"); return }
        #expect(edit.title == "Edit files" && edit.text == "*** Begin Patch\n+a")
        guard case .asks(let claude) = question().kind else { return }
        #expect(claude.asker == "Claude Code" && !claude.holdsAsker)
    }

    /// Codex runs only hooks its user has looked at, known by their place in the file: those before ours keep theirs.
    @Test func itsHooksComeAfterTheOthers() throws {
        let before = "{\"hooks\":{\"Stop\":[{\"hooks\":[{\"type\":\"command\",\"command\":\"mine.sh\"}]}]}}"
        let with = try ClaudeHooks.adding(helper: ClaudeHooksTests.helper, maker: .codex, to: before)
        let hooks = try #require((try JSONSerialization.jsonObject(with: Data(with.utf8)) as? [String: Any])?["hooks"] as? [String: [[String: Any]]])
        #expect(Set(hooks.keys) == Set(ClaudeHooks.events(.codex)) && hooks["Stop"]?.count == 2)
        #expect(((hooks["Stop"]?[0]["hooks"] as? [[String: Any]])?[0]["command"] as? String) == "mine.sh")
        for (event, groups) in hooks {
            let handler = try #require((groups.last?["hooks"] as? [[String: Any]])?.first), command = handler["command"] as? String ?? ""
            #expect(command.contains(" --codex; exit 0") && command.contains(" ask ") == (event == "PermissionRequest") && handler["async"] == nil)
        }
        #expect(try ClaudeHooks.removing(from: with) == ClaudeHooks.removing(from: ClaudeHooks.adding(helper: ClaudeHooksTests.helper, maker: .codex, to: ClaudeHooks.removing(from: with))))
        #expect(try ClaudeHooks.commands(in: ClaudeHooks.removing(from: with)).isEmpty)
    }

    @Test func itsFileIsItsOwn() {
        let file = ClaudeSettingsFile(maker: .codex, folder: URL(filePath: "/x/.codex"))
        #expect(file.url.path == "/x/.codex/hooks.json" && file.backup.path == "/x/.codex/hooks.json.before-notchisland")
    }

    @Test func whoGoesThroughItsQuestions() {
        func record(_ who: String...) -> Data { Data(who.map { #"{"type":"turn_context","payload":{"approvals_reviewer":"\#($0)"}}"# }.joined(separator: "\n").utf8) }
        #expect(CodexReviewer.isModel(record: record("user", "auto_review")))
        #expect(!CodexReviewer.isModel(record: record("auto_review", "user")))
        #expect(!CodexReviewer.isModel(record: Data("{}".utf8)))
        // Only said by someone in the conversation.
        #expect(!CodexReviewer.isModel(record: Data(#"{"text":"\"approvals_reviewer\":\"auto_review\""}"#.utf8)))
    }
}

extension AgentCenterTests {
    /// Codex asks by itself only once the hook has ended: it is held as long as the card is seen, no longer.
    @Test func codexIsHeldOnlyWhileItsCardIsSeen() throws {
        let stage = Stage(), center = stage.center
        center.receive(codexQuestion())
        let request = try #require(center.request)
        #expect(request.holdsAsker && request.kind == .permission && stage.up == .agentRequest)
        stage.up = nil
        center.bannerExpired()
        let left = try #require(center.request)
        #expect(left.id == request.id && !left.holdsAsker && left.kind == .elsewhere && left.parts == request.parts)
        stage.time += 5
        #expect(!center.click(.allow, on: left) && !center.click(.deny, on: left))
        center.receive(AgentEvent(payload("PostToolUse", ["tool_name": "Bash", "tool_input": ["command": "npm test"]], session: "c1"), by: .codex)!)
        #expect(!center.isWaiting)
    }

    @Test func codexIsHeldWhileItsCardIsOpen() throws {
        let stage = Stage(), center = stage.center
        center.receive(codexQuestion())
        (stage.up, stage.isCardOpen) = (nil, true)
        center.bannerExpired()
        center.islandChanged()
        #expect(center.request?.holdsAsker == true)
        stage.time += 1
        #expect(center.click(.allow, on: try #require(center.request)) && !center.isWaiting)
    }

    /// Asked while the panel stands open: its row leads to a card that can still allow it; once the panel is gone, the card comes.
    @Test func codexIsHeldWhileItsRowIsSeen() throws {
        let stage = Stage(), center = stage.center
        (stage.isFree, stage.isRowOpen) = (false, true)
        center.receive(codexQuestion())
        center.islandChanged()
        #expect(center.request?.holdsAsker == true && center.request?.kind == .permission && stage.up == nil)
        (stage.isFree, stage.isRowOpen) = (true, false)
        center.islandChanged()
        #expect(center.request?.holdsAsker == true && stage.up == .agentRequest)
        // Nothing of it in sight: Codex asks itself.
        stage.up = nil
        center.bannerExpired()
        #expect(center.request?.kind == .elsewhere)
    }

    @Test func codexIsNotHeldBehindAnother() {
        let stage = Stage(), center = stage.center
        center.receive(question())
        center.receive(codexQuestion())
        #expect(center.requests.map(\.kind) == [.permission, .elsewhere])
        // Nor while the island is taken.
        let busy = Stage()
        busy.isFree = false
        busy.center.receive(codexQuestion())
        #expect(busy.center.request?.kind == .elsewhere && busy.center.isWaiting)
    }

    @Test func anAppComeToTheFrontIsSeen() {
        let stage = Stage(), center = stage.center
        center.appAsks(WaitingQuestion(pid: 77, app: "Terminal", headline: "x", texts: [], buttons: [], origin: .window))
        #expect(center.isWaiting)
        center.cameToFront(78)
        #expect(center.isWaiting)
        center.cameToFront(77)
        #expect(!center.isWaiting && stage.up == nil)
    }

    @Test func anAppsQuestionIsLedToAndNeverAnswered() throws {
        let stage = Stage(), center = stage.center
        center.appAsks(WaitingQuestion(pid: 77, app: "Studio", headline: "Replace the file?", texts: ["It is there already."], buttons: ["Cancel", "Replace"], origin: .window))
        stage.time += 5
        let request = try #require(center.request)
        #expect(request.kind == .elsewhere && request.title == "Replace the file?" && request.text == "It is there already.\n[ Cancel ]  [ Replace ]")
        #expect(!center.click(.allow, on: request) && !center.click(.deny, on: request) && center.isWaiting)
        #expect(center.host(of: request)?.name == "Studio")
        #expect(center.click(.leave, on: request) && !center.isWaiting && center.host(of: request) == nil)
    }
}

@Suite struct WaitingQuestionTests {
    private func window(_ texts: [String], _ buttons: [String], _ change: (inout WaitingWindow) -> Void = { _ in }) -> WaitingQuestion? {
        var window = WaitingWindow(isDialog: true, texts: texts, buttons: buttons)
        change(&window)
        return window.question(pid: 1, app: "Studio")
    }

    @Test func aDialogWithAChoiceIsAQuestionInAnyLanguage() {
        let found = window(["Menti a módosításokat?", "Elvesznek, ha nem."], ["Mentés", "Mégsem"])
        #expect(found?.headline == "Menti a módosításokat?" && found?.texts == ["Elvesznek, ha nem."])
        #expect(window(["Save?"], ["OK", "Cancel"]) { $0 = WaitingWindow(isSheet: true, canBeClosed: true, texts: $0.texts, buttons: $0.buttons) } != nil)
        // Long: whole, under a title that says what it is.
        let long = String(repeating: "word ", count: 60)
        #expect(window([long], ["A", "B"])?.texts.first == long.trimmingCharacters(in: .whitespaces))
    }

    @Test func whatIsNoQuestionIsLeft() {
        #expect(window(["Done."], ["OK"]) == nil)
        #expect(window([], ["A", "B"]) == nil)
        #expect(window(["Colours"], ["Add", "Remove"]) { $0.canBeClosed = true } == nil)
        #expect(window(["Open"], ["Cancel", "Open"]) { $0.hasContent = true } == nil)
        #expect(window(["Name"], ["A", "B"]) { $0.isDialog = false } == nil)
    }

    /// macOS's own panel as TextEdit closes a new document; the same panel only picking a place is none.
    @Test func whetherToKeepADocumentIsAsked() {
        let asked = "Do you want to keep this new document “Untitled”?", more = "You can’t undo this action."
        let found = window(["Where:", asked, more, "Save As:", "Tags:"], ["Delete", "Cancel", "Save"]) { $0.isPanel = true }
        #expect(found?.headline == asked && found?.texts == [more])
        #expect(window(["Where:", "Save As:", "Tags:"], ["Cancel", "Save"]) { $0.isPanel = true } == nil)
        #expect(window(["Choose a place for the export", "Save As:"], ["Cancel", "Save"]) { $0.isPanel = true } == nil)
    }

    @Test func whatIsCoveredIsNotInSight() {
        let dialog = CGRect(x: 100, y: 100, width: 200, height: 100), screen = CGRect(x: 0, y: 0, width: 1280, height: 832)
        let left = CGRect(x: 0, y: 0, width: 150, height: 832), window = CGRect(x: 0, y: 0, width: 600, height: 500)
        func isInSight(_ windows: [(Int32, CGRect)]) -> Bool { WaitingWindow.isInSight(dialog, of: 7, among: windows.map { (pid: $0.0, frame: $0.1) }) }
        let (front, behind, partly) = (isInSight([(7, dialog), (8, screen)]), isInSight([(8, screen), (7, dialog)]), isInSight([(8, left), (7, dialog)]))
        #expect(front && !behind && partly)
        // On another Space; within its window.
        let (elsewhere, within) = (isInSight([(8, screen)]), isInSight([(7, window)]))
        #expect(!elsewhere && within)
    }

    @Test(arguments: [("Claude needs your permission to use Bash", true), ("Approval requested: npm test", true), ("Codex wants to run a command", true), ("Approve sign-in?", true),
                      ("Jóváhagyás szükséges", true), ("Engedélyt kér a fájlokhoz", true), ("The build is done", false), ("Disapprove of it", false), ("Your order has shipped", false)])
    func aNotificationThatAsks(_ text: String, _ asks: Bool) {
        #expect(WaitingBanner(id: "1", label: "", title: "Studio", body: text).asks == asks)
    }

    @Test func aNotificationNamesItsApp() {
        #expect(WaitingBanner(id: "1", label: "Script Editor, Made-up agent, Needs you", title: "Made-up agent", body: "Needs you").app == "Script Editor")
        #expect(WaitingBanner(id: "1", label: "Made-up agent", title: "Made-up agent", body: "").app == nil)
        #expect(WaitingBanner.isTalk(bundle: "com.apple.MobileSMS", category: "") && !WaitingBanner.isTalk(bundle: "com.openai.codex", category: "public.app-category.productivity"))
    }
}
