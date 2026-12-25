import SwiftUI

/// Live Activities ▸ Permission Requests: Claude Code, Codex and other apps' questions at the notch (`AgentCenter`).
struct AgentSettingsSection: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var preferences = model.preferences
        let agents = model.agents, settings = preferences.agents
        Section {
            Toggle(isOn: agent(.claude, settings.isOn) { preferences.agents.isOn = $0 }) {
                InfoLabel("Claude Code", "When Claude Code asks for a permission, the notch shows all of what it asks, with Allow and Deny under it, also over a video in full screen. In the terminal, the Claude app, editors and apps that run it, such as T3 Code. Hooks of your own stay as they are. Runs with nobody at them (claude -p) are left alone. Everything stays on this Mac.")
            }
            if let problem = agents.problems[.claude] {
                problemRow(problem, .claude)
            } else if settings.isOn, ClaudeSettingsFile.user(.claude).disablesHooks {
                StatusLabel(title: String(localized: "All hooks are switched off in Claude Code's settings"), tone: .attention)
            }
            Toggle(isOn: agent(.codex, settings.codex) { on in
                preferences.agents.codex = on
                preferences.agents.codexHeard = false
            }) {
                InfoLabel("Codex and ChatGPT", "The same for Codex, in the terminal, the ChatGPT app and apps that run it. Codex asks in its own window only after the notch: while the question is at the notch it waits there, then Codex asks itself and the notch leads you to it. While you are looking at Codex, it asks there at once. ChatGPT's own chats run at OpenAI, not on this Mac: only its Codex mode can be seen here.")
            }
            if let problem = agents.problems[.codex] {
                problemRow(problem, .codex)
            } else if settings.codex, !settings.codexHeard {
                LabeledContent {
                    Text("Type /hooks in Codex, or open Settings ▸ Hooks in ChatGPT, and trust NotchIsland's")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.trailing)
                } label: {
                    StatusLabel(title: String(localized: "Codex has to let it in once"), tone: .attention)
                }
            }
            if settings.hasAgents, !agents.isListening {
                StatusLabel(title: String(localized: "Agents cannot reach NotchIsland; restart NotchIsland"), tone: .attention)
            }
            Toggle(isOn: $preferences.agents.apps) {
                InfoLabel("Other apps", "When an app, or macOS itself, asks something in a window behind others, or a notification asks for an approval, the notch says so and takes you there. It never answers for you: those are pressed in the app. Only dialogs and notifications are looked at, and nothing of them is kept. One in plain sight comes only when it has stood unanswered for 20 seconds, one you are looking at not at all. Messages and mail are left out.")
            }
            if settings.apps, !model.permissions.accessibilityTrusted {
                LabeledContent {
                    Button("Open System Settings") { model.permissions.promptOrOpenAccessibilitySettings() }
                } label: {
                    StatusLabel(title: String(localized: "Accessibility access needed"), tone: .attention)
                }
            }
            SettingPictureRow { ActivityPicture(activity: .agent) { AgentPicture() } }
            NoticeDuration(title: "A question stays for", value: $preferences.agents.duration, range: AgentSettings.durations, step: 1)
                .settingsFolded(!settings.isAnyOn)
            Toggle(isOn: $preferences.agents.showsWorking) {
                InfoLabel("Show agents at work", "While Claude Code or Codex works, a terminal and a slowly fading dot stand beside the notch; with several at work, how many. The panel then says under its widgets which, on what and for how long, with a button to go there. Music, a timer or a call keeps the place.")
            }
            .settingsFolded(!settings.hasAgents)
            Toggle(isOn: $preferences.agents.saysDone) {
                InfoLabel("Say when they are done", "As an agent finishes, or is stopped by an error, a notice comes with the first line of what it said. Not while you are looking at the app it runs in.")
            }
            .settingsFolded(!settings.hasAgents)
        } header: {
            Text("Permission Requests")
        } footer: {
            Text("Turning an agent on adds NotchIsland's hooks to its settings (~/.claude/settings.json, ~/.codex/hooks.json) and keeps a copy of the file; turning it off takes them out. Only your click allows anything.")
        }
    }

    /// Off stays on when the hooks could not be taken out: the switch says how it is.
    private func agent(_ maker: AgentMaker, _ isOn: Bool, set: @escaping (Bool) -> Void) -> Binding<Bool> {
        Binding { isOn } set: { on in if model.agents.turn(on, maker) { set(on) } }
    }

    private func problemRow(_ problem: ClaudeSettingsFile.Failure, _ maker: AgentMaker) -> some View {
        LabeledContent {
            if problem == .unreadable { Button("Show File") { NSWorkspace.shared.activateFileViewerSelecting([ClaudeSettingsFile.user(maker).url]) } }
        } label: {
            StatusLabel(title: Self.text(problem, maker), tone: .attention)
        }
    }

    private static func text(_ problem: ClaudeSettingsFile.Failure, _ maker: AgentMaker) -> String {
        switch problem {
        case .notFound: String(localized: "\(maker.name) was not found on this Mac")
        case .unreadable: String(localized: "\(maker.name)'s settings could not be read; nothing was changed")
        case .appNotInstalled: String(localized: "Move NotchIsland to Applications first")
        case .notWritten(let why): String(localized: "\(maker.name)'s settings could not be saved: \(why)")
        }
    }
}

/// The question in miniature, where there is no photograph of it (tests, a bare `swift run`).
struct AgentPicture: View {
    @Environment(\.settingsPictureScale) private var k

    var body: some View {
        MiniDesktop(width: 150, height: 66) {
            MiniIsland(width: 104, height: MiniMetrics.menuBar + 32) {
                VStack(alignment: .leading, spacing: 3 * k) {
                    Text(verbatim: "npm run build")
                        .font(.system(size: 5.5 * k, design: .monospaced))
                        .padding(3 * k)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(.white.opacity(0.1), in: .rect(cornerRadius: 3 * k))
                    HStack(spacing: 3 * k) {
                        Spacer(minLength: 0)
                        Text("Deny").padding(.horizontal, 5 * k).padding(.vertical, 2 * k).background(.white.opacity(0.2), in: .capsule)
                        Text("Allow").padding(.horizontal, 5 * k).padding(.vertical, 2 * k).background(UpdateStyle.green, in: .capsule)
                    }
                    .font(.system(size: 6 * k, weight: .semibold))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 7 * k)
                .padding(.top, (MiniMetrics.menuBar + 2) * k)
            }
        }
    }
}
