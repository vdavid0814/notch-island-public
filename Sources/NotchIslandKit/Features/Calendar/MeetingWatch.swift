import AppKit
import Observation

/// Says at the notch that an event is about to start (Live Activities ▸ Calendar): the notice a few minutes
/// before, for a call again as it starts, and between the two the time left beside the notch — Join wherever
/// it is seen.
///
/// Energy: it holds the calendar's lease only while it is on and the calendars are allowed, and sleeps until the next
/// moment something changes (`MeetingSchedule.nextChange`) — hours, most of the time; once a minute in the few before a
/// start. Nothing polls.
///
/// A notice nobody asked for: it takes no other notice's place and waits for an open island, a locked Mac and a video in
/// full screen, coming after them while it still says something new. One that a volume key or the like took the place of
/// comes back for the time it had left.
@Observable final class MeetingWatch {
    /// The call whose time left stands beside the notch.
    private(set) var ongoing: MeetingNotice?
    /// The same, also while its card closes.
    private(set) var lastOngoing: MeetingNotice?
    /// What the notice shows, also while it goes.
    private(set) var shown: MeetingNotice?

    @ObservationIgnored private var settings = MeetingSettings()
    @ObservationIgnored private var events: [CalendarEvent] = []
    /// Made-up events (`demo/meeting`), in the calendar's place.
    private(set) var demoEvents: [CalendarEvent]?
    @ObservationIgnored private var demoSettings = MeetingSettings()
    /// Joined or closed, and said already: each until it is over.
    @ObservationIgnored private var done: [String: Date] = [:]
    @ObservationIgnored private var said: [Announcement: Date] = [:]
    @ObservationIgnored private var showing: (announcement: Announcement, until: Date)?
    /// The last one joined, and when.
    @ObservationIgnored private var joined: (event: String, at: Date)?
    /// What was left of a notice another took the place of.
    @ObservationIgnored private var rest: [Announcement: TimeInterval] = [:]
    @ObservationIgnored private let timer = DelayedAction()
    @ObservationIgnored private let clock: () -> Date
    /// The time a picture stands at, while its made-up event is shown.
    @ObservationIgnored private var pictureTime: Date?
    private var now: () -> Date { { [pictureTime, clock] in pictureTime ?? clock() } }
    @ObservationIgnored var hooks = Hooks()

    private struct Announcement: Hashable {
        var event: String
        var moment: MeetingSchedule.Moment
    }

    /// What it needs of the island.
    struct Hooks {
        /// A notice may come up now: nothing else is up, open or in full screen, and someone is there to see it.
        var isFree: () -> Bool = { false }
        /// Its notice is the one up.
        var isUp: () -> Bool = { false }
        /// The card of the time left is open: what a notice would say is being read.
        var isCardOpen: () -> Bool = { false }
        var post: (TimeInterval) -> Void = { _ in }
        var dismiss: () -> Void = {}
        /// The time left comes beside the notch, or has gone.
        var ongoingBegins: () -> Void = {}
        var ongoingEnded: () -> Void = {}
        var open: (MeetingLink) -> Void = { $0.open() }
    }

    init(now: @escaping () -> Date = { Date() }) { clock = now }

    var isDemo: Bool { demoEvents != nil }

    private var current: [CalendarEvent] { demoEvents ?? events }
    private var schedule: MeetingSchedule { MeetingSchedule(settings: isDemo ? demoSettings : settings) }

    /// The events and settings to go by; none while it is off or the calendars are not allowed.
    func update(events: [CalendarEvent], settings: MeetingSettings) {
        guard events != self.events || settings != self.settings else { return }
        self.events = events
        self.settings = settings
        refresh()
    }

    /// Made-up events in the calendar's place, shown whatever the settings are, `lead` minutes ahead; nil: the
    /// calendar's again. (`now`: a picture's time.)
    func demo(_ events: [CalendarEvent]?, lead: Double = 0, duration: Double? = nil, now date: Date? = nil) {
        guard events != nil || demoEvents != nil else { return }
        if showing != nil { takeDown() }
        pictureTime = date
        demoEvents = events
        demoSettings = MeetingSettings()
        demoSettings.lead = max(Int(lead.rounded(.up)), demoSettings.lead)
        demoSettings.duration = duration ?? settings.duration
        (done, said, rest) = ([:], [:], [:])
        refresh()
    }

    /// What there is to say at this moment, and when to look again.
    func refresh() {
        let now = now()
        done = done.filter { $0.value > now }
        said = said.filter { $0.value > now }
        rest = rest.filter { said[$0.key] == nil }
        let finished = Set(done.keys), due = schedule.due(current, at: now, done: finished)

        let call = schedule.settings.showsCountdown ? due.first { $0.call != nil } : nil
        setOngoing(call.map { notice($0, now) })
        if let showing {
            if let event = due.first(where: { $0.occurrence == showing.announcement.event }) {
                let fresh = notice(event, now)
                if fresh != shown { shown = fresh }
            } else {
                // Moved, declined or deleted while its notice was up.
                takeDown()
            }
        }
        present()
        guard let next = schedule.nextChange(current, after: now, done: finished) else { return timer.cancel() }
        timer.schedule(after: next.timeIntervalSince(now) + 0.02) { [weak self] in self?.refresh() }
    }

    /// The island shows something else now: a notice waiting may come, one that was replaced waits again.
    func islandChanged() {
        if let showing, !hooks.isUp() {
            let left = showing.until.timeIntervalSince(now())
            self.showing = nil
            if left > 1.5 {
                said[showing.announcement] = nil
                rest[showing.announcement] = max(left, 3)
            }
        }
        present()
    }

    /// Its time was up.
    func bannerExpired() { showing = nil }

    private func present() {
        let now = now()
        let waiting = schedule.due(current, at: now, done: Set(done.keys)).lazy.compactMap { event -> (CalendarEvent, Announcement)? in
            let announcement = Announcement(event: event.occurrence, moment: MeetingSchedule.moment(of: event, at: now))
            // That it has started is said for a call: there is something to press.
            guard self.said[announcement] == nil, announcement.moment == .ahead || event.call != nil else { return nil }
            return (event, announcement)
        }
        guard let (event, announcement) = waiting.first else { return }
        if hooks.isCardOpen(), ongoing?.event.occurrence == announcement.event {
            said[announcement] = schedule.closes(event)
            return
        }
        // The one up says the same event has started; any other waits for it to go.
        let continues = showing?.announcement.event == announcement.event && hooks.isUp()
        guard continues || hooks.isFree() else { return }
        let seconds = rest.removeValue(forKey: announcement) ?? schedule.settings.duration
        said[announcement] = schedule.closes(event)
        showing = (announcement, now.addingTimeInterval(seconds))
        shown = notice(event, now)
        Log.app.info("meeting notice: \(String(describing: announcement.moment), privacy: .public), \(event.call?.service.rawValue ?? "no call", privacy: .public)")
        hooks.post(seconds)
    }

    private func notice(_ event: CalendarEvent, _ now: Date) -> MeetingNotice {
        MeetingNotice(event: event, minutes: MeetingSchedule.minutes(until: event.start, from: now))
    }

    private func setOngoing(_ new: MeetingNotice?) {
        guard new != ongoing else { return }
        if ongoing == nil { hooks.ongoingBegins() }
        ongoing = new
        if let new { lastOngoing = new } else { hooks.ongoingEnded() }
    }

    private func takeDown() {
        showing = nil
        if hooks.isUp() { hooks.dismiss() }
    }

    // MARK: Its buttons

    /// Joins the event's call; the notch has nothing more to say of it — of one looked into long before (from Up
    /// Next), it has.
    func join(_ event: CalendarEvent) {
        guard let call = event.call else { return }
        // Pressed twice: once.
        let now = now()
        if let last = joined, last.event == event.occurrence, now.timeIntervalSince(last.at) < 1 { return }
        joined = (event.occurrence, now)
        if schedule.opens(event) <= now { finish(event) }
        if !isDemo { hooks.open(call) }
    }

    /// Nothing more of this one: neither the time left nor that it has started.
    func close(_ event: CalendarEvent) { finish(event) }

    private func finish(_ event: CalendarEvent) {
        done[event.occurrence] = max(schedule.closes(event), now().addingTimeInterval(1))
        if showing?.announcement.event == event.occurrence { takeDown() }
        refresh()
    }

    // MARK: Lifecycle

    @ObservationIgnored private weak var model: AppModel?
    @ObservationIgnored private var holdsLease = false
    @ObservationIgnored private var generation = 0
    @ObservationIgnored private var clockToken: (any NSObjectProtocol)?
    @ObservationIgnored private var settingsToken: (any NSObjectProtocol)?

    func start(_ model: AppModel) {
        guard self.model == nil else { return }
        self.model = model
        hooks.isFree = { [weak self, weak model] in
            guard let self, let model else { return false }
            return model.banners.current == nil && !model.island.presentation.isOpen && !model.hidesForFullscreenVideo
                && !model.activity.isSuspended && (!model.isPictureScene || self.isDemo)
        }
        hooks.isUp = { [weak model] in model?.banners.current == .meeting }
        hooks.isCardOpen = { [weak model] in
            guard let model, case .expanded(let page) = model.island.presentation else { return false }
            return page == .meeting || page.hasLiveStrip && model.liveItems.contains { $0.kind == .meeting }
        }
        hooks.post = { [weak model] seconds in
            model?.banners.post(.meeting, duration: seconds, preempting: false)
            model?.haptics.play(.alert)
        }
        hooks.dismiss = { [weak model] in model?.banners.dismiss(.meeting) }
        hooks.ongoingBegins = { [weak model] in model?.controller.noticeCardBegins() }
        hooks.ongoingEnded = { [weak model] in model?.controller.noticeCardEnded(.meeting) }
        clockToken = NotificationCenter.default.addObserver(forName: .NSSystemClockDidChange, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.refresh() }
        }
        // The calendars allowed, or no more, in System Settings: nothing says so but its user coming back from there.
        settingsToken = NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didDeactivateApplicationNotification, object: nil, queue: .main) { [weak self] note in
            guard (note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication)?.bundleIdentifier == "com.apple.systempreferences" else { return }
            MainActor.assumeIsolated { self?.model?.calendar.refreshAccess() }
        }
        observe()
    }

    func stop() {
        guard let model else { return }
        generation += 1
        self.model = nil
        if let clockToken { NotificationCenter.default.removeObserver(clockToken) }
        clockToken = nil
        if let settingsToken { NSWorkspace.shared.notificationCenter.removeObserver(settingsToken) }
        settingsToken = nil
        demoEvents = nil
        update(events: [], settings: MeetingSettings())
        timer.cancel()
        if holdsLease { model.calendar.release() }
        holdsLease = false
        hooks = Hooks()
    }

    /// Woken, unlocked, or out of a full-screen video: what became due meanwhile comes now.
    func returned() {
        model?.calendar.returned()
        refresh()
    }

    /// Follows the switch, the calendars' permission and the events (re-arming, as the features' loop is).
    private func observe() {
        guard let model else { return }
        let generation = generation
        let (settings, isAllowed, events) = withObservationTracking {
            (model.preferences.meetings, model.calendar.access == .granted, model.calendar.events)
        } onChange: { [weak self] in
            Task { @MainActor [weak self] in
                guard let self, self.generation == generation else { return }
                self.observe()
            }
        }
        let runs = settings.isOn && isAllowed
        if runs != holdsLease {
            holdsLease = runs
            if runs { model.calendar.acquire() } else { model.calendar.release() }
        }
        update(events: runs ? events : [], settings: settings)
    }
}
