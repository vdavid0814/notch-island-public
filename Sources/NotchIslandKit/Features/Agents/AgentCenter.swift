import AppKit
import Observation

/// Permissions at the notch (Live Activities ▸ Permission Requests): Claude Code and Codex, which work, are done, or wait for a
/// permission — which can be given there — and other apps' questions waiting unseen (`WaitingApps`), which are only led to.
///
/// The rules a permission is given by:
/// - Only the user's click on Allow does it (`click`, from the card's button). No time-out, setting, demo or URL leads there, and
///   what is let go unanswered is answered with nothing.
/// - The card shows all of what is asked (`AgentRequest.parts`), hidden letters by their number.
/// - A button pressed in the moment a question comes up, or takes the place of the one before, does nothing (`calm`): the
///   click was meant for something else.
/// - Claude Code asks in the terminal at the same time. Whichever is answered first counts; when the app is not there, or lets
///   go, the terminal's question is all there is, as without it.
/// - Codex asks by itself only once the hook has ended. So its question is held only while its card or row is in sight, and not at all
///   while the user looks at Codex; let go, Codex asks, and the notch leads there (`handBack`).
///
/// Energy: a socket nobody speaks on costs nothing; there is no timer. Off, there is no socket either.
@Observable final class AgentCenter {
    struct Session: Equatable {
        var id: String
        var project: String
        /// nil: it was at work before the app came to know of it.
        var since: Date?
        var host: AgentHost?
        var asker = AgentMaker.claude.name
    }

    struct Notice: Equatable {
        enum Kind: Equatable { case done, failed, needsUser }
        var kind: Kind
        var project: String
        var text: String
        /// How long the turn took.
        var seconds: TimeInterval?
        var host: AgentHost?
        var asker = AgentMaker.claude.name
    }

    /// Seconds after a turn's end in which a tool it used may still be told of, each by a process of its own.
    static let late: TimeInterval = 3
    /// Seconds after a question comes up in which its buttons do nothing.
    static let calm: TimeInterval = 0.6

    /// The sessions at work, the first begun first.
    private(set) var working: [Session] = []
    /// What waits for the user, the first asked first.
    private(set) var requests: [AgentRequest] = []
    /// The last one shown, also while its card closes.
    private(set) var shown: AgentRequest?
    private(set) var notice: Notice?
    /// One that waits for the open panel to close; it stands under its widgets meanwhile (`LiveItem`).
    private(set) var pending: Notice?
    /// The card's height under the notch, for what it shows.
    private(set) var cardHeight: CGFloat = 0
    /// Why the hooks could not be put in or taken out.
    private(set) var problems: [AgentMaker: ClaudeSettingsFile.Failure] = [:]
    private(set) var isListening = false
    /// Made-up agents are shown.
    private(set) var isDemo = false

    @ObservationIgnored private var hosts: [String: AgentHost] = [:]
    @ObservationIgnored private var connections: [UUID: AgentConnection] = [:]
    /// Where other apps' questions stand.
    @ObservationIgnored private var places: [UUID: WaitingQuestion] = [:]
    @ObservationIgnored private var appWatch: WaitingApps?
    @ObservationIgnored private var frontToken: (any NSObjectProtocol)?
    @ObservationIgnored private var watches: [String: any DispatchSourceProcess] = [:]
    @ObservationIgnored private var said: Set<UUID> = []
    /// When each session heard of last stopped working (nil: not since).
    @ObservationIgnored private var ends: [String: Date?] = [:]
    @ObservationIgnored private var showing: (request: UUID?, until: Date)?
    @ObservationIgnored private var calmUntil = Date.distantPast
    @ObservationIgnored private var settings = AgentSettings()
    @ObservationIgnored private var socket: AgentSocket?
    @ObservationIgnored private let clock: () -> Date
    @ObservationIgnored var hooks = Hooks()

    /// What it needs of the island.
    struct Hooks {
        /// Something may come up now: nothing else is up or open, and someone is there to see it.
        var isFree: () -> Bool = { false }
        /// A video is watched in full screen: a question comes over it all the same, a notice waits for its end.
        var isVideoFullscreen: () -> Bool = { false }
        var isInFront: (AgentHost) -> Bool = { $0.isInFront }
        var isUp: (BannerKind) -> Bool = { _ in false }
        var isCardOpen: () -> Bool = { false }
        /// The open panel, where what waits first has a row that leads to its card (`LiveItem`).
        var isRowOpen: () -> Bool = { false }
        var post: (BannerKind, TimeInterval) -> Void = { _, _ in }
        var dismiss: (BannerKind) -> Void = { _ in }
        /// A question begins to wait beside the notch; none waits any more.
        var waitingBegins: () -> Void = {}
        var waitingEnded: () -> Void = {}
    }

    init(now: @escaping () -> Date = { Date() }) { clock = now }

    /// The one the card shows.
    var request: AgentRequest? { requests.first }
    var isWaiting: Bool { !requests.isEmpty }
    /// A terminal stands beside the notch.
    var isWorking: Bool { !working.isEmpty && (isDemo || settings.showsWorking) }

    func host(of request: AgentRequest) -> AgentHost? { hosts[request.session] }

    // MARK: What the agents say

    /// `connection`: where an answer goes; `process`: Claude Code's own.
    func receive(_ event: AgentEvent, process: pid_t = 0, bundle: String = "", connection: AgentConnection? = nil) {
        // Made-up agents are shown: the real ones ask in their terminal meanwhile.
        guard !isDemo else { connection?.answer(.leave); return }
        if process > 1 { watch(event.session, process: process, bundle: bundle) }
        // Asked anew, or gone on: what was handed back to it is over.
        if case .began = event.kind { withdraw(handedBack(event.session)) }
        switch event.kind {
        case .began: begin(event)
        case .asks(let request):
            if !working.contains(where: { $0.id == event.session }) { begin(event) }
            let host = hosts[event.session]
            // One who looks at Codex is asked there, at once; so is one who looks at Claude's app, where only it takes the answer.
            if request.holdsAsker || request.kind == .elsewhere, let host, hooks.isInFront(host) { connection?.answer(.leave); return }
            if let connection { connections[request.id] = connection }
            // The app's own notification of the same.
            if let host { withdraw(places.values.filter { $0.pid == host.pid && $0.origin != .window }.map(\.id)) }
            add(request)
        case .used(let signature):
            takeUp(event)
            if let match = requests.first(where: { $0.session == event.session && $0.agent == event.agent && $0.signature == signature }) { withdraw([match.id]) }
        case .done(let text, let goesOn):
            withdraw(own(event.session))
            guard !goesOn else { return }
            let since = end(event.session)
            announce(Notice(kind: .done, project: event.project, text: text, seconds: since.map { clock().timeIntervalSince($0) }, host: hosts[event.session], asker: event.asker))
        case .failed(let text):
            withdraw(own(event.session))
            end(event.session)
            announce(Notice(kind: .failed, project: event.project, text: text, host: hosts[event.session], asker: event.asker))
        case .interrupted:
            withdraw(own(event.session))
            end(event.session)
        case .needsUser:
            // Also said of what is asked here already.
            guard !requests.contains(where: { $0.session == event.session }) else { return }
            announce(Notice(kind: .needsUser, project: event.project, text: String(localized: "\(event.asker) is waiting for an answer"), host: hosts[event.session]))
        }
    }

    /// The questions of the agent the user talks to; those of the agents it sent out stay until they are answered.
    /// What the session's agent asks by itself since its card went.
    private func handedBack(_ session: String) -> [UUID] { requests.filter { $0.session == session && $0.kind == .elsewhere }.map(\.id) }

    private func own(_ session: String) -> [UUID] { requests.filter { $0.session == session && $0.agent == nil }.map(\.id) }

    private func begin(_ event: AgentEvent) {
        let session = Session(id: event.session, project: event.project, since: clock(), host: hosts[event.session], asker: event.asker)
        ends[event.session] = .some(nil)
        if let at = working.firstIndex(where: { $0.id == event.session }) { working[at] = session } else { working.append(session) }
    }

    /// At work without having been asked just now: the app was started meanwhile, or the agent went on by itself (something it
    /// had left running came to its end).
    private func takeUp(_ event: AgentEvent) {
        guard !working.contains(where: { $0.id == event.session }) else { return }
        if let end = ends[event.session] {
            guard let end, clock().timeIntervalSince(end) > Self.late else { return }
            begin(event)
        } else {
            begin(event)
            working[working.count - 1].since = nil
        }
    }

    /// Since when it had been working.
    @discardableResult private func end(_ session: String) -> Date? {
        ends[session] = clock()
        guard let at = working.firstIndex(where: { $0.id == session }) else { return nil }
        return working.remove(at: at).since
    }

    /// Its app, and its end: Claude Code closed or crashed says nothing itself.
    private func watch(_ session: String, process: pid_t, bundle: String) {
        guard watches[session] == nil else { return }
        hosts[session] = AgentHost(process: process, bundle: bundle)
        guard kill(process, 0) == 0 else { return }
        let source = DispatchSource.makeProcessSource(identifier: process, eventMask: .exit, queue: .main)
        source.setEventHandler { [weak self] in MainActor.assumeIsolated { self?.gone(session) } }
        watches[session] = source
        source.resume()
    }

    private func gone(_ session: String) {
        watches.removeValue(forKey: session)?.cancel()
        end(session)
        withdraw(requests.filter { $0.session == session }.map(\.id))
        hosts[session] = nil
        ends[session] = nil
    }

    /// To where it works, from its row on the card.
    func open(_ session: Session) { if !isDemo { session.host?.open() } }

    // MARK: Questions

    private func add(_ request: AgentRequest) {
        if requests.isEmpty { hooks.waitingBegins() }
        // One told of and left waiting does not keep a new one untold: the new one comes before it. Never under a card that is
        // seen, whose buttons would then mean something else.
        let comesFirst = requests.first.map { said.contains($0.id) && !hooks.isUp(.agentRequest) && !hooks.isCardOpen() } ?? true
        requests.insert(request, at: comesFirst ? 0 : requests.count)
        if comesFirst { currentChanged() }
        Log.agents.info("agent question: \(self.requests.count) waiting")
        present()
        handBack()
        watchFront()
    }

    /// A question that keeps its asker from asking (Codex) is held only while its card is seen; then the asker asks, and what
    /// is here leads there. Nothing is answered by it.
    private func handBack() {
        guard !isDemo else { return }
        let isSeen = hooks.isUp(.agentRequest) || hooks.isCardOpen() || hooks.isRowOpen()
        for at in requests.indices where requests[at].holdsAsker && !(isSeen && at == 0) { letGo(at) }
    }

    private func letGo(_ at: Int) {
        requests[at].holdsAsker = false
        if requests[at].kind == .permission { requests[at].kind = .elsewhere }
        connections.removeValue(forKey: requests[at].id)?.answer(.leave)
        if at == 0 { currentChanged() }
    }

    // MARK: Other apps

    /// Seconds a notification's question is told of at most: nothing says that it was answered elsewhere.
    static let longestNotification: TimeInterval = 600
    static let mostOfApps = 5

    func appAsks(_ question: WaitingQuestion) {
        guard !isDemo, places.count < Self.mostOfApps else { return }
        if case .notification = question.origin {
            // Of what an agent there asks here already.
            guard !requests.contains(where: { hosts[$0.session]?.pid == question.pid }) else { return }
            Task { [weak self] in
                try? await Task.sleep(for: .seconds(Self.longestNotification))
                self?.withdraw([question.id])
            }
        }
        places[question.id] = question
        hosts[WaitingQuestion.session(question.pid)] = AgentHost(pid: question.pid, name: question.app == "macOS" ? "" : question.app)
        add(question.request)
    }

    /// An app come to the front has its user there: its own questions are seen.
    func cameToFront(_ pid: pid_t) {
        withdraw(requests.filter { ($0.kind == .elsewhere || $0.holdsAsker) && hosts[$0.session]?.pid == pid }.map(\.id))
    }

    private func watchFront() {
        let isNeeded = !isDemo && requests.contains { $0.kind == .elsewhere || $0.holdsAsker }
        guard isNeeded != (frontToken != nil) else { return }
        let center = NSWorkspace.shared.notificationCenter
        if let frontToken { center.removeObserver(frontToken); self.frontToken = nil; return }
        frontToken = center.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { [weak self] note in
            let pid = (note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication)?.processIdentifier
            MainActor.assumeIsolated { if let pid { self?.cameToFront(pid) } }
        }
    }

    // MARK: Answers

    /// Answered elsewhere, or its asker gone.
    func withdraw(_ ids: [UUID]) {
        guard !ids.isEmpty, requests.contains(where: { ids.contains($0.id) }) else { return }
        for id in ids { settle(id, .leave) }
        afterSettling()
    }

    /// The helper at the other end is gone (`AgentSocket`'s word).
    func ended(_ connection: AgentConnection) {
        guard let id = connections.first(where: { $0.value === connection })?.key else { return }
        // Codex has waited as long as it does and asks by itself now; that it ended is told of apart (`gone`, `interrupted`).
        if let at = requests.firstIndex(where: { $0.id == id && $0.holdsAsker }) { return letGo(at) }
        withdraw([id])
    }

    /// The only way to a yes: Allow or Deny pressed on the card that shows this very question. False: too soon, or not the
    /// one shown.
    @discardableResult func click(_ answer: AgentConnection.Answer, on request: AgentRequest) -> Bool {
        guard request.id == self.request?.id, answer == .leave || (request.kind == .permission && clock() >= calmUntil) else { return false }
        Log.agents.info("agent question answered by a click: \(String(describing: answer), privacy: .public)")
        settle(request.id, answer)
        afterSettling()
        return true
    }

    /// Where the agent runs, to answer it there.
    func answerThere(_ request: AgentRequest) {
        let host = host(of: request), place = places[request.id]
        guard click(.leave, on: request), !isDemo else { return }
        host?.open()
        if let place { appWatch?.open(place) }
    }

    /// The card has come in sight, or shows another question.
    func cardShown() { calmUntil = clock().addingTimeInterval(Self.calm) }

    private func settle(_ id: UUID, _ answer: AgentConnection.Answer) {
        connections.removeValue(forKey: id)?.answer(answer)
        if let place = places.removeValue(forKey: id), !places.values.contains(where: { $0.pid == place.pid }) { hosts[WaitingQuestion.session(place.pid)] = nil }
        requests.removeAll { $0.id == id }
        said.remove(id)
    }

    private func afterSettling() {
        watchFront()
        guard shown?.id != request?.id || request == nil else { return }
        guard request != nil else {
            showing = nil
            if hooks.isUp(.agentRequest) { hooks.dismiss(.agentRequest) }
            hooks.waitingEnded()
            present()
            return
        }
        currentChanged()
        present()
    }

    private func currentChanged() {
        shown = request
        cardHeight = request.map(AgentCardMetrics.height) ?? 0
        cardShown()
    }

    // MARK: Notices

    private func announce(_ new: Notice) {
        // One who looks at it sees it there.
        guard isDemo || new.host.map(hooks.isInFront) != true, new.kind == .needsUser || isDemo || settings.saysDone else { return }
        pending = new
        present()
    }

    func open(_ notice: Notice) {
        if pending == notice { pending = nil }
        hooks.dismiss(.agentNotice)
        if !isDemo { notice.host?.open() }
    }

    private func present() {
        if let request {
            guard !said.contains(request.id) else { return }
            if hooks.isCardOpen() { said.insert(request.id); return }
            guard hooks.isUp(.agentRequest) || hooks.isUp(.agentNotice) || hooks.isFree() else { return }
            said.insert(request.id)
            showing = (request.id, clock().addingTimeInterval(settings.duration))
            cardShown()
            hooks.post(.agentRequest, isDemo ? AgentSettings.durations.upperBound : settings.duration)
        } else if let pending, !hooks.isVideoFullscreen(), hooks.isFree() || hooks.isUp(.agentNotice) {
            self.pending = nil
            notice = pending
            showing = (nil, clock().addingTimeInterval(Self.noticeDuration))
            hooks.post(.agentNotice, Self.noticeDuration)
        }
    }

    static let noticeDuration: TimeInterval = 5

    /// The island shows something else now: what waits may come; a question another notice took the place of comes again.
    func islandChanged() {
        if let showing, !hooks.isUp(.agentRequest), !hooks.isUp(.agentNotice) {
            self.showing = nil
            if let id = showing.request, !hooks.isCardOpen(), showing.until.timeIntervalSince(clock()) > 1.5 { said.remove(id) }
        }
        present()
        handBack()
    }

    func bannerExpired() {
        showing = nil
        handBack()
    }

    /// Woken, unlocked, or out of a full-screen video. What was done meanwhile is not told late.
    func returned() { present() }

    // MARK: The switch

    /// Turned by the user: the hooks go into the agent's settings, or out of them.
    func turn(_ on: Bool, _ maker: AgentMaker) -> Bool {
        let file = ClaudeSettingsFile.user(maker)
        do throws(ClaudeSettingsFile.Failure) {
            if on { try file.install() } else { try file.remove() }
            problems[maker] = nil
            Log.agents.notice("agent hooks \(on ? "put in" : "taken out", privacy: .public)")
            return true
        } catch {
            problems[maker] = error
            Log.agents.error("agent hooks not \(on ? "put in" : "taken out", privacy: .public)")
            return false
        }
    }

    // MARK: Lifecycle

    @ObservationIgnored private weak var model: AppModel?
    @ObservationIgnored private var generation = 0

    func start(_ model: AppModel) {
        guard self.model == nil else { return }
        self.model = model
        hooks.isFree = { [weak self, weak model] in
            guard let self, let model else { return false }
            return model.banners.current == nil && !model.island.presentation.isOpen
                && !model.activity.isSuspended && (!model.isPictureScene || self.isDemo)
        }
        hooks.isVideoFullscreen = { [weak model] in model?.hidesForFullscreenVideo ?? false }
        hooks.isUp = { [weak model] in model?.banners.current == $0 }
        hooks.isCardOpen = { [weak model] in model?.island.presentation == .expanded(.agent) }
        hooks.isRowOpen = { [weak model] in
            if case .expanded(let page) = model?.island.presentation { page.hasLiveStrip } else { false }
        }
        hooks.post = { [weak model] kind, seconds in
            model?.banners.post(kind, duration: seconds, preempting: kind == .agentRequest)
            model?.haptics.play(.alert)
        }
        hooks.dismiss = { [weak model] in model?.banners.dismiss($0) }
        hooks.waitingBegins = { [weak model] in model?.controller.noticeCardBegins() }
        hooks.waitingEnded = { [weak model] in model?.controller.noticeCardEnded(.agent) }
        checkHooks(model, .claude)
        checkHooks(model, .codex)
        observe()
    }

    /// The hooks taken out by hand: the switch follows. The app moved since: they lead to where it is now. Still in with the
    /// switch off: out, as the switch does it. No file of an agent's is touched when none are in it.
    private func checkHooks(_ model: AppModel, _ maker: AgentMaker) {
        let isOn = maker == .claude ? model.preferences.agents.isOn : model.preferences.agents.codex
        switch try? ClaudeSettingsFile.user(maker).finding(isOn: isOn) {
        case .takenOut: if maker == .claude { model.preferences.agents.isOn = false } else { model.preferences.agents.codex = false }
        case .moved: _ = turn(true, maker)
        case .leftBehind: _ = turn(false, maker)
        case .asItShouldBe, nil: break
        }
    }

    func stop() {
        guard model != nil else { return }
        generation += 1
        model = nil
        appWatch?.stop()
        appWatch = nil
        hush()
        hooks = Hooks()
    }

    /// No socket; everyone waiting asks in the terminal alone.
    private func hush() {
        socket?.stop()
        socket = nil
        isListening = false
        watches.values.forEach { $0.cancel() }
        watches = [:]
        clear()
        hosts = hosts.filter { host in places.values.contains { WaitingQuestion.session($0.pid) == host.key } }
    }

    private func clear() {
        withdraw(requests.filter { places[$0.id] == nil }.map(\.id))
        working = []
        ends = [:]
        (pending, notice, showing) = (nil, nil, nil)
    }

    private func observe() {
        guard let model else { return }
        let generation = generation
        let (settings, isTrusted) = withObservationTracking { (model.preferences.agents, model.permissions.accessibilityTrusted) } onChange: { [weak self] in
            Task { @MainActor [weak self] in
                guard let self, self.generation == generation else { return }
                self.observe()
            }
        }
        if settings != self.settings { self.settings = settings }
        watchApps(settings.apps && isTrusted)
        guard settings.hasAgents != (socket != nil) else { return }
        guard settings.hasAgents else { return hush() }
        let socket = AgentSocket { message, connection in
            // On the socket's queue: a file written is read there, not on the main thread.
            let maker = message.maker
            guard message.isAttended, let event = AgentEvent(message.payload, by: maker) else { connection?.answer(.leave); return }
            Task { @MainActor [weak self] in
                guard let self, self.socket != nil, maker == .claude ? self.settings.isOn : self.settings.codex else { connection?.answer(.leave); return }
                if maker == .codex, !self.settings.codexHeard { self.model?.preferences.agents.codexHeard = true }
                self.receive(event, process: message.parent, bundle: message.bundle, connection: connection)
            }
        } gone: { connection in
            Task { @MainActor [weak self] in self?.ended(connection) }
        }
        self.socket = socket
        isListening = socket.start()
    }

    private func watchApps(_ on: Bool) {
        guard on != (appWatch != nil) else { return }
        guard on else {
            appWatch?.stop()
            appWatch = nil
            return withdraw(Array(places.keys))
        }
        let watch = WaitingApps()
        watch.asks = { [weak self] in self?.appAsks($0) }
        watch.gone = { [weak self] in self?.withdraw($0) }
        appWatch = watch
        watch.start()
    }

    // MARK: Demo

    /// Made-up agents in place of the real ones; nil: gone again.
    func demo(_ demo: AgentDemo?) {
        guard demo != nil || isDemo else { return }
        if hooks.isUp(.agentNotice) { hooks.dismiss(.agentNotice) }
        clear()
        withdraw(Array(places.keys))
        isDemo = demo != nil
        guard let demo else { return }
        let since = clock().addingTimeInterval(-134)
        working = (0..<(demo == .several ? 3 : demo == .app ? 0 : 1)).map { Session(id: "demo\($0)", project: AgentDemo.project, since: since) }
        for request in demo.requests { add(request) }
        switch demo {
        case .done:
            working = []
            announce(Notice(kind: .done, project: AgentDemo.project, text: "The forecast now shows a week, and every test passes.", seconds: 254))
        case .failed:
            working = []
            announce(Notice(kind: .failed, project: AgentDemo.project, text: AgentEvent.failure("rate_limit")))
        case .needs: announce(Notice(kind: .needsUser, project: AgentDemo.project, text: String(localized: "Claude Code is waiting for an answer")))
        default: break
        }
    }
}
