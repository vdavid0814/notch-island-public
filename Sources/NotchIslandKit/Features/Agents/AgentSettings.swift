import Foundation

/// Live Activities ▸ Permission Requests. Off until turned on: agents' hooks go into their settings (`ClaudeSettingsFile`),
/// and other apps are looked at through Accessibility (`WaitingApps`).
nonisolated struct AgentSettings: Codable, Sendable, Equatable {
    /// Claude Code.
    var isOn = false
    /// Codex, also in ChatGPT.
    var codex = false
    /// Codex has spoken since: its hooks have been let in there (Codex asks about new ones).
    var codexHeard = false
    /// Other apps' questions, waiting behind other windows.
    var apps = false
    /// A terminal beside the notch while an agent works.
    var showsWorking = true
    /// A notice as a turn ends.
    var saysDone = true
    /// Seconds a question stays down before it waits beside the notch.
    var duration: Double = 12

    var hasAgents: Bool { isOn || codex }
    var isAnyOn: Bool { hasAgents || apps }

    static let durations: ClosedRange<Double> = 4...30

    init() {}

    init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self), d = AgentSettings()
        isOn = try c.decodeIfPresent(Bool.self, forKey: .isOn) ?? d.isOn
        codex = try c.decodeIfPresent(Bool.self, forKey: .codex) ?? d.codex
        codexHeard = try c.decodeIfPresent(Bool.self, forKey: .codexHeard) ?? d.codexHeard
        apps = try c.decodeIfPresent(Bool.self, forKey: .apps) ?? d.apps
        showsWorking = try c.decodeIfPresent(Bool.self, forKey: .showsWorking) ?? d.showsWorking
        saysDone = try c.decodeIfPresent(Bool.self, forKey: .saysDone) ?? d.saysDone
        let seconds = try c.decodeIfPresent(Double.self, forKey: .duration) ?? d.duration
        duration = seconds.isFinite ? min(max(seconds, Self.durations.lowerBound), Self.durations.upperBound) : d.duration
    }
}

/// Made-up agents (`demo/agent`): nothing is behind them, and what is pressed on them goes nowhere.
nonisolated enum AgentDemo: String, Sendable, CaseIterable {
    case working, several, command, edit, long, tool, question, plan, queue, done, failed, needs, codex, app

    static let project = "weather-app"

    var requests: [AgentRequest] {
        switch self {
        case .command: [Self.request("Bash", ["command": "npm run build && npm test", "description": "Build the app and run its tests"])]
        case .edit:
            [Self.request("Edit", ["file_path": NSHomeDirectory() + "/Projects/weather-app/src/forecast.ts",
                                   "old_string": "const days = 5;\nreturn forecast.slice(0, days);", "new_string": "const days = settings.days;\nreturn forecast.slice(0, days);"])]
        case .long:
            [Self.request("Bash", ["command": (1...60).map { "echo \"Step \($0) of the made-up script, long enough to be broken over more than one line of the card\"" }.joined(separator: "\n"),
                                   "description": "Run every step of the release script, one after the other, and stop at the first that fails", "run_in_background": true])]
        case .tool: [Self.request("mcp__tracker__create_issue", ["title": "Rain icon is missing", "labels": ["bug", "icons"], "priority": 2])]
        case .question:
            [Self.request("AskUserQuestion", ["questions": [["question": "Which units should the forecast use?", "options": [
                ["label": "Celsius", "description": "As most of the world has it"], ["label": "By the Mac's region", "description": "Follows Language & Region"]]]]])]
        case .plan: [Self.request("ExitPlanMode", ["plan": "1. Read the days from Settings\n2. Show a week at most\n3. Test an empty forecast"])]
        case .queue: AgentDemo.command.requests + AgentDemo.edit.requests + AgentDemo.tool.requests
        case .codex:
            [AgentRequest(["tool_name": "Bash", "tool_input": ["command": "git push origin forecast-week", "description": "Push the finished branch?"]],
                          maker: .codex, session: "demo", agent: nil, project: Self.project)!]
        case .app:
            [WaitingQuestion(pid: 0, app: "Weather Studio", headline: "“Weather Studio” would like to use your location", texts: ["Your location shows the forecast where you are."],
                             buttons: ["Allow Once", "Allow While Using App", "Don’t Allow"], origin: .window).request]
        default: []
        }
    }

    private static func request(_ tool: String, _ input: [String: Any]) -> AgentRequest {
        AgentRequest(["tool_name": tool, "tool_input": input], session: "demo", agent: nil, project: project)!
    }
}
