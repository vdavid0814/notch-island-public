import Foundation

/// What an agent wants to do and waits for a yes to, as the card shows it: everything of it, in the open.
nonisolated struct AgentRequest: Sendable, Equatable, Identifiable {
    enum Kind: Sendable, Equatable {
        /// Allow or Deny.
        case permission
        /// Questions with answers to pick, or a plan to go through: answered where it runs.
        case question, plan
        /// More than a card can show: nothing is allowed that could not be read, so it is answered where it runs too.
        case tooLong
        /// Asked by the app itself, which only it can be answered in: here it is told of, and led to.
        case elsewhere
    }

    /// A piece of what the card shows.
    struct Part: Sendable, Equatable {
        enum Look: Sendable, Equatable { case plain, code, label, removed, added }
        var look: Look
        var text: String
    }

    let id: UUID
    var session: String
    /// The agent of the session it came from; nil: the one the user talks to.
    var agent: String?
    var agentName: String?
    var kind: Kind
    /// Who asks: "Claude Code", "Codex", an app's name.
    var asker = "Claude Code"
    var project: String
    /// "Run a command", "Edit a file".
    var title: String
    var parts: [Part]
    /// The same use of the same tool, when it comes back as done.
    var signature: String
    /// The asker's own question comes only once this one is let go (Codex): it is held no longer than its card is seen.
    var holdsAsker = false

    /// All of it as one text, for measuring and for reading out.
    var text: String { parts.map(\.text).joined(separator: "\n") }
}

/// What Claude Code tells of itself through a hook (https://code.claude.com/docs/en/hooks), and Codex in the same words.
nonisolated struct AgentEvent: Sendable, Equatable {
    enum Kind: Sendable, Equatable {
        /// A turn has begun.
        case began
        case asks(AgentRequest)
        /// A tool was used (or failed): a question about it is answered.
        case used(signature: String)
        /// The turn is over; `goesOn`: agents of its own still work in the background.
        case done(String, goesOn: Bool)
        case failed(String)
        case interrupted
        /// It waits for the user where it runs (a form, a network permission): there is nothing to answer from here.
        case needsUser
    }

    var session: String
    var agent: String?
    var project: String
    var kind: Kind
    var asker = AgentMaker.claude.name

    /// nil: something else, or not what the documentation says it looks like. Then nothing is shown, and Claude Code asks by
    /// itself as ever.
    init?(_ payload: Data, by maker: AgentMaker = .claude) {
        guard let root = try? JSONSerialization.jsonObject(with: payload) as? [String: Any],
              let name = root["hook_event_name"] as? String, let session = root["session_id"] as? String, !session.isEmpty else { return nil }
        // Codex going through its own memories after a while is no work of the user's.
        if maker == .codex, (root["cwd"] as? String ?? "").hasSuffix("/.codex/memories") { return nil }
        self.session = session
        asker = maker.name
        agent = root["agent_id"] as? String
        project = Self.project(root["cwd"] as? String ?? "", else: maker.name)
        switch name {
        case "UserPromptSubmit": kind = .began
        case "PermissionRequest":
            guard let request = AgentRequest(root, maker: maker, session: session, agent: agent, project: project) else { return nil }
            kind = .asks(request)
        case "PostToolUse", "PostToolUseFailure":
            guard let tool = root["tool_name"] as? String else { return nil }
            kind = .used(signature: AgentRequest.signature(tool, root["tool_input"] as? [String: Any] ?? [:]))
        case "Stop":
            let tasks = root["background_tasks"] as? [[String: Any]] ?? []
            // A server or a log left running is not work that ends by itself.
            let goesOn = tasks.contains { ["subagent", "workflow", "teammate", "cloud session"].contains($0["type"] as? String ?? "") }
            kind = .done(Self.firstLine(root["last_assistant_message"] as? String ?? ""), goesOn: goesOn)
        case "StopFailure": kind = .failed(Self.failure(root["error"] as? String ?? ""))
        case "Interrupt": kind = .interrupted
        case "Notification":
            guard ["permission_prompt", "elicitation_dialog", "elicitation_url_dialog", "agent_needs_input"].contains(root["notification_type"] as? String ?? "")
            else { return nil }
            kind = .needsUser
        default: return nil
        }
    }

    init(session: String, agent: String? = nil, project: String, kind: Kind) {
        (self.session, self.agent, self.project, self.kind) = (session, agent, project, kind)
    }

    /// The folder it works in, by its name.
    static func project(_ path: String, else name: String = "Claude Code") -> String {
        let fallback = name
        let name = AgentText.visible((path as NSString).lastPathComponent)
        return path.isEmpty || name.isEmpty || name == "/" ? fallback : name
    }

    /// The first line that says something, without Markdown's marks.
    static func firstLine(_ text: String) -> String {
        for line in text.split(whereSeparator: \.isNewline) {
            let line = line.trimmingCharacters(in: CharacterSet(charactersIn: "#>-*_` \t")).replacing("**", with: "").replacing("`", with: "")
            if line.contains(where: { $0.isLetter || $0.isNumber }) { return AgentText.visible(String(line.prefix(300))) }
        }
        return ""
    }

    static func failure(_ error: String) -> String {
        switch error {
        case "rate_limit": String(localized: "Usage limit reached")
        case "authentication_failed", "oauth_org_not_allowed", "cloud_credential_error": String(localized: "Sign-in needed")
        case "billing_error", "account_on_hold": String(localized: "Billing problem")
        case "server_error": String(localized: "Claude is not reachable")
        case "max_output_tokens": String(localized: "The answer was too long")
        default: String(localized: "Stopped by an error")
        }
    }
}

nonisolated enum AgentText {
    /// Letters nobody sees but which change what is read — written backwards, hidden, moved about, control codes — by their
    /// number, so that what is approved is what is seen.
    static func visible(_ text: String) -> String {
        guard text.unicodeScalars.contains(where: isHidden) else { return text }
        var result = String.UnicodeScalarView()
        let scalars = Array(text.unicodeScalars)
        for (index, scalar) in scalars.enumerated() {
            // A line end as Windows writes it is a line end; the joiner within an emoji is part of it.
            if scalar == "\r", index + 1 < scalars.count, scalars[index + 1] == "\n" { continue }
            if scalar == "\u{200D}", index > 0, isPicture(scalars[index - 1]), index + 1 < scalars.count, isPicture(scalars[index + 1]) { result.append(scalar); continue }
            if isHidden(scalar) {
                result.append(contentsOf: "⟨U+\(String(format: "%04X", scalar.value))⟩".unicodeScalars)
            } else {
                result.append(scalar)
            }
        }
        return String(result)
    }

    private static func isPicture(_ scalar: Unicode.Scalar) -> Bool { scalar.properties.isEmoji && scalar.value > 0x7F || scalar == "\u{FE0F}" }

    private static func isHidden(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar.properties.generalCategory {
        case .control: scalar != "\n" && scalar != "\t"
        case .format, .lineSeparator, .paragraphSeparator, .privateUse, .surrogate, .unassigned: true
        // Spaces that are not the space bar's, and letters drawn as nothing.
        case .spaceSeparator: scalar != " "
        default: scalar.properties.isDefaultIgnorableCodePoint && scalar != "\u{FE0F}"
        }
    }

    static func path(_ path: String, home: String = NSHomeDirectory()) -> String {
        visible(path.hasPrefix(home + "/") ? "~" + path.dropFirst(home.count) : path)
    }
}

nonisolated extension AgentRequest {
    /// From a PermissionRequest hook's input; nil without a tool to speak of.
    init?(_ root: [String: Any], maker: AgentMaker = .claude, session: String, agent: String?, project: String) {
        guard let tool = root["tool_name"] as? String, !tool.isEmpty, let input = root["tool_input"] as? [String: Any] else { return nil }
        var rest = input
        func take(_ key: String) -> String? {
            guard let text = rest[key] as? String else { return nil }
            rest[key] = nil
            return text
        }
        var parts: [Part] = [], kind = Kind.permission, title: String
        func add(_ look: Part.Look, _ text: String?) {
            if let text { parts.append(Part(look: look, text: AgentText.visible(text))) }
        }
        func file() -> String? { (take("file_path") ?? take("notebook_path")).map { AgentText.path($0) } }

        switch tool {
        case "Bash", "PowerShell", "Monitor":
            title = String(localized: "Run a command")
            // What it is for, in the agent's own words.
            add(.plain, take("description"))
            add(.code, take("command"))
        case "apply_patch":
            title = String(localized: "Edit files")
            add(.plain, take("description"))
            add(.code, take("command") ?? take("input") ?? take("patch"))
        case "Write":
            title = String(localized: "Write a file")
            add(.label, file())
            add(.code, take("content"))
        case "Edit":
            title = String(localized: "Edit a file")
            add(.label, file())
            add(.removed, take("old_string"))
            add(.added, take("new_string"))
            if rest["replace_all"] as? Bool == false { rest["replace_all"] = nil }
        case "NotebookEdit":
            title = String(localized: "Edit a notebook")
            add(.label, file())
            add(.code, take("new_source"))
        case "Read":
            title = String(localized: "Read a file")
            add(.code, file())
        case "WebFetch":
            title = String(localized: "Open a web page")
            add(.code, take("url"))
            add(.plain, take("prompt"))
        case "WebSearch":
            title = String(localized: "Search the web")
            add(.code, take("query"))
        case "AskUserQuestion":
            kind = .question
            title = String(localized: "Has a question")
            for question in rest["questions"] as? [[String: Any]] ?? [] {
                add(.plain, question["question"] as? String)
                for option in question["options"] as? [[String: Any]] ?? [] {
                    let detail = option["description"] as? String ?? ""
                    add(.code, "• " + (option["label"] as? String ?? "") + (detail.isEmpty ? "" : " — " + detail))
                }
            }
            rest = [:]
        case "ExitPlanMode":
            kind = .plan
            title = String(localized: "Its plan is ready")
            add(.plain, take("plan"))
            rest = [:]
        case _ where Self.isAskedInItsApp(tool):
            // Claude's app takes the answer in its own window only: a yes from a hook leaves its question standing there.
            kind = .elsewhere
            title = tool.hasSuffix("__request_full_control") ? String(localized: "Take over the screen") : String(localized: "Use apps on this Mac")
            add(.plain, take("reason"))
            if let apps = rest["apps"] as? [String] { add(.code, apps.joined(separator: ", ")); rest["apps"] = nil }
            if parts.isEmpty { add(.plain, String(localized: "Claude asks for this in its own window.")) }
        default:
            // A tool of an MCP server's: "mcp__server__tool".
            let names = tool.components(separatedBy: "__")
            title = names.count >= 3 && names[0] == "mcp"
                ? String(localized: "Use \(AgentText.visible(names[2...].joined(separator: " "))) of \(AgentText.visible(names[1]))")
                : String(localized: "Use \(AgentText.visible(tool))")
        }
        // Whatever else it says about the call is shown too, over what may be long: nothing is approved unseen.
        let more = rest.keys.sorted().map { Part(look: .code, text: AgentText.visible("\($0): \(Self.written(rest[$0]!))")) }
        parts.insert(contentsOf: more, at: parts.firstIndex { $0.look != .plain && $0.look != .label } ?? parts.count)
        if parts.isEmpty { add(.code, tool) }
        if parts.reduce(0, { $0 + $1.text.utf8.count }) > Self.longest {
            (kind, parts) = (.tooLong, [Part(look: .plain, text: String(localized: "This is too long to read at the notch, so it is answered where the agent runs."))])
        }
        self.init(id: UUID(), session: session, agent: agent, agentName: (root["agent_type"] as? String).map(AgentText.visible), kind: kind, asker: maker.name, project: project,
                  title: title, parts: parts, signature: Self.signature(tool, input), holdsAsker: maker == .codex)
    }

    /// What Claude's app itself asks before it hands over the Mac's apps, the screen, a site or a folder.
    static func isAskedInItsApp(_ tool: String) -> Bool {
        let names = tool.components(separatedBy: "__")
        return names.count == 3 && names[0] == "mcp" && ["computer-use", "Claude_Browser", "ccd_directory"].contains(names[1]) && names[2].hasPrefix("request_")
    }

    /// Bytes of text a card shows at most.
    static let longest = 200_000

    private static func written(_ value: Any) -> String {
        if let text = value as? String { return text }
        guard let data = try? JSONSerialization.data(withJSONObject: value, options: [.prettyPrinted, .sortedKeys, .fragmentsAllowed, .withoutEscapingSlashes]) else { return "\(value)" }
        return String(decoding: data, as: UTF8.self)
    }

    /// The tool and what it is used on: enough to know the same call again once it has run.
    static func signature(_ tool: String, _ input: [String: Any]) -> String {
        let main = ["command", "file_path", "notebook_path", "url", "query"].lazy.compactMap { input[$0] as? String }.first
        let more = input["old_string"] as? String ?? ""
        return tool + "\n" + (main.map { $0 + "\n" + more } ?? written(input))
    }
}
