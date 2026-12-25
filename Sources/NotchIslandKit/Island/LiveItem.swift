import SwiftUI

/// Something going on that stands under the open panel's widgets (`LiveStrip`), a row each: a recording, an agent's question,
/// a call about to start, an update, agents at work. What it says and what its button does, as plain values.
struct LiveItem: Equatable, Identifiable {
    enum Kind: Equatable { case recording, question, meeting, update, done, working }

    var id: String
    var kind: Kind
    var symbol: String
    var color: Color
    var title: String
    var text: String
    /// Counted up after the text, by the text itself.
    var since: Date?
    /// How many more there is no row for, said last.
    var more = 0
    /// The button at the row's end; nil: none (an update under way).
    var action: String?
    var help = ""
    /// ✕ before it.
    var isClosable = false

    /// At most this many rows; what comes after them is counted on the last.
    nonisolated static let most = 3

    static func fitted(_ items: [LiveItem]) -> [LiveItem] {
        guard items.count > most else { return items }
        var shown = Array(items.prefix(most))
        shown[most - 1].more = items.count - most
        return shown
    }
}

extension AppModel {
    /// What is going on now, the most pressing first (the pill's own order). A timer and what plays are not among them: they
    /// have their widgets.
    var currentLiveItems: [LiveItem] {
        guard !isPictureScene else { return [] }
        var items: [LiveItem] = []
        if recorder.isRecording {
            items.append(LiveItem(id: "recording", kind: .recording, symbol: "record.circle", color: RecordingStyle.red, title: String(localized: "Recording the screen"),
                                  text: "", since: recorder.startedAt, action: "stop.fill", help: String(localized: "Stop recording")))
        }
        if let request = agents.request {
            let more = agents.requests.count - 1
            let place = request.asker == request.project ? request.asker : "\(request.asker) · \(request.project)"
            items.append(LiveItem(id: "question", kind: .question, symbol: "hand.raised.fill", color: AgentStyle.waiting, title: request.title,
                                  text: more > 0 ? place + " · " + String(localized: "\(more) more") : place,
                                  action: "chevron.right", help: String(localized: "See what it asks")))
        }
        if let notice = meetings.ongoing {
            let call = notice.event.call
            items.append(LiveItem(id: "meeting", kind: .meeting, symbol: call == nil ? "calendar" : "video.fill", color: MeetingStyle.color(notice.event),
                                  title: MeetingStyle.title(notice.event), text: "\(notice.timeLeft) · \(notice.detail)",
                                  action: call == nil ? "calendar" : "video.fill",
                                  help: call.map { String(localized: "Join in \($0.service.title)") } ?? String(localized: "Show in Calendar"), isClosable: true))
        }
        if let release = updater.notice {
            let progress = UpdateCard.progress(updater.state)
            items.append(LiveItem(id: "update", kind: .update, symbol: "arrow.down.circle.fill", color: UpdateStyle.green, title: String(localized: "Update available"),
                                  text: progress ?? "NotchIsland \(release.version)", action: progress == nil ? "arrow.down" : nil,
                                  help: String(localized: "Install the new version"), isClosable: progress == nil))
        }
        if let notice = agents.pending {
            items.append(LiveItem(id: "done", kind: .done, symbol: AgentNoticeBanner.symbol(notice.kind), color: notice.kind == .done ? UpdateStyle.green : AgentStyle.waiting,
                                  title: AgentNoticeBanner.title(notice), text: notice.text.isEmpty ? notice.asker : notice.text,
                                  action: notice.host == nil && !agents.isDemo ? nil : "arrow.up.forward", help: notice.host.map { String(localized: "Open \($0.name)") } ?? ""))
        }
        if agents.isWorking {
            // One that waits for an answer is told of above.
            let asking = Set(agents.requests.map(\.session))
            for session in agents.working where !asking.contains(session.id) {
                items.append(LiveItem(id: "working " + session.id, kind: .working, symbol: AgentStyle.symbol, color: AgentStyle.working,
                                      title: String(localized: "\(session.asker) is working"), text: session.project, since: session.since,
                                      action: session.host == nil && !agents.isDemo ? nil : "arrow.up.forward", help: session.host.map { String(localized: "Open \($0.name)") } ?? ""))
            }
        }
        return LiveItem.fitted(items)
    }

    /// The row's button.
    func act(on item: LiveItem) {
        haptics.play(.tick)
        switch item.kind {
        case .recording: recorder.stop()
        case .question: controller.showAgentQuestion()
        case .meeting:
            guard let event = meetings.ongoing?.event else { return }
            if event.call != nil { meetings.join(event) } else { showInCalendar(event) }
        case .update:
            switch updater.state {
            // Signed differently, or to be installed by hand: About explains it.
            case .differentSigner, .manual: controller.openSettings(pane: .about)
            default: updater.installFromNotice()
            }
        case .done: if let notice = agents.pending { agents.open(notice) }
        case .working: if let session = agents.working.first(where: { "working " + $0.id == item.id }) { agents.open(session) }
        }
    }

    /// A click on the row beside its buttons: where there is more to see. Never what stops or installs something.
    func look(at item: LiveItem) {
        switch item.kind {
        case .recording, .update: break
        case .meeting: if let event = meetings.ongoing?.event { showInCalendar(event) }
        case .question, .done, .working: if item.action != nil { act(on: item) }
        }
    }

    /// ✕.
    func close(_ item: LiveItem) {
        haptics.play(.tick)
        switch item.kind {
        case .meeting: if let event = meetings.ongoing?.event { meetings.close(event) }
        case .update: updater.dismissNotice()
        default: break
        }
    }

    private func showInCalendar(_ event: CalendarEvent) {
        guard !meetings.isDemo else { return }
        MeetingStyle.showInCalendar(event)
        controller.collapse()
    }
}
