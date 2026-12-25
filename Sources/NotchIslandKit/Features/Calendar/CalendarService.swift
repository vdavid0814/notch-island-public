import AppKit
import EventKit
import Foundation
import Observation

/// One coming event, as the Up Next widget and Spotlight show it.
nonisolated struct CalendarEvent: Sendable, Hashable, Identifiable {
    var id: String
    var title: String
    var start: Date
    var end: Date
    var isAllDay: Bool
    var calendarID: String
    /// The calendar's colour.
    var red: Double
    var green: Double
    var blue: Double
    var location: String?
    /// The call it is held in, where it names one: what Join opens.
    var call: MeetingLink? = nil
    /// Declined by the user, or cancelled: nothing to get ready for.
    var isOff = false
    /// What Calendar opens it by (`calendarURL`); nil: a made-up one.
    var item: String? = nil
    /// One day of an event that repeats.
    var repeats = false
}

nonisolated extension CalendarEvent {
    /// The same meeting in two of the user's calendars, and each day of one that repeats, told apart: by its
    /// start and its call (or its title). An `id` is all of a repeating event's days'.
    var occurrence: String { "\(start.timeIntervalSinceReferenceDate)|\(call?.url.absoluteString ?? title)" }

    /// Calendar with this event picked (the day of one that repeats named before it, in UTC).
    var calendarURL: URL? {
        guard let item, let item = item.addingPercentEncoding(withAllowedCharacters: .alphanumerics.union(CharacterSet(charactersIn: "-"))) else { return nil }
        let day = repeats ? start.formatted(.iso8601.dateSeparator(.omitted).timeSeparator(.omitted)) + "/" : ""
        return URL(string: "ical://ekevent/\(day)\(item)?method=show&options=more")
    }
}

nonisolated struct CalendarInfo: Sendable, Equatable, Identifiable {
    var id: String
    var title: String
}

private nonisolated struct StoreBox: @unchecked Sendable {
    let store: EKEventStore
}

/// The user's coming events, for the Up Next widget and Spotlight's calendar.
///
/// Energy: nothing is read until someone holds a lease, and nothing polls. While held, the events
/// are read once off the main thread, again when Calendar's store says it changed (its own
/// notification; a burst of changes is one read), once as the first of them ends and once a day at
/// midnight — never on a timer. Access is asked for only
/// by `requestAccess` (an explicit button), never by showing a widget or a picture of one.
@Observable final class CalendarService {
    nonisolated enum Access: Sendable, Equatable {
        case notDetermined, denied, granted
    }

    private(set) var access: Access
    /// From now, soonest first: at most `limit` at a time of the day and `allDayLimit` that last whole days, up to a week ahead.
    /// Empty until a lease reads them.
    private(set) var events: [CalendarEvent] = []
    private(set) var calendars: [CalendarInfo] = []
    /// The calendars have been read: no events are none.
    private(set) var hasRead = false

    /// Many, for a full calendar the user does not even show (matches, a team's) stands before their own events here.
    nonisolated static let limit = 120
    nonisolated static let allDayLimit = 24
    /// What Spotlight lists of them.
    nonisolated static let searchLimit = 12
    nonisolated static let horizon: TimeInterval = 7 * 86400

    @ObservationIgnored private let store = EKEventStore()
    @ObservationIgnored private var holders = 0
    @ObservationIgnored private var changeToken: (any NSObjectProtocol)?
    /// A new day: events a week off that nothing announced come into reach.
    @ObservationIgnored private var dayToken: (any NSObjectProtocol)?
    /// Another time zone: events without one of their own are at another moment now.
    @ObservationIgnored private var zoneToken: (any NSObjectProtocol)?
    /// A synchronizing account changes the store many times in a row: read once, after them.
    @ObservationIgnored private var changeTask: Task<Void, Never>?
    @ObservationIgnored private var readTask: Task<Void, Never>?
    @ObservationIgnored private var expiryTask: Task<Void, Never>?

    init() {
        access = Self.currentAccess()
    }

    nonisolated static func currentAccess() -> Access {
        switch EKEventStore.authorizationStatus(for: .event) {
        case .fullAccess: .granted
        case .notDetermined: .notDetermined
        default: .denied
        }
    }

    /// Asks macOS for the calendars (its own prompt, once). Only from a button the user pressed.
    func requestAccess() {
        guard access == .notDetermined else {
            // Decided before: only System Settings changes it.
            if access == .denied, let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Calendars") {
                NSWorkspace.shared.open(url)
            }
            return
        }
        Task { [weak self] in
            guard let self else { return }
            _ = try? await self.store.requestFullAccessToEvents()
            self.access = Self.currentAccess()
            if self.holders > 0 { self.read() }
        }
    }

    func acquire() {
        holders += 1
        guard holders == 1 else { return }
        access = Self.currentAccess()
        changeToken = NotificationCenter.default.addObserver(forName: .EKEventStoreChanged, object: store, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.readSoon() }
        }
        dayToken = NotificationCenter.default.addObserver(forName: .NSCalendarDayChanged, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.read() }
        }
        zoneToken = NotificationCenter.default.addObserver(forName: .NSSystemTimeZoneDidChange, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.readSoon() }
        }
        read()
    }

    func release() {
        holders = max(holders - 1, 0)
        guard holders == 0 else { return }
        if let changeToken { NotificationCenter.default.removeObserver(changeToken) }
        changeToken = nil
        if let dayToken { NotificationCenter.default.removeObserver(dayToken) }
        dayToken = nil
        if let zoneToken { NotificationCenter.default.removeObserver(zoneToken) }
        zoneToken = nil
        changeTask?.cancel()
        changeTask = nil
        readTask?.cancel()
        readTask = nil
        expiryTask?.cancel()
        expiryTask = nil
    }

    /// Given or taken away in System Settings while the app runs: read again (a plain query, no prompt).
    func refreshAccess() {
        let now = Self.currentAccess()
        guard now != access else { return }
        access = now
        // What a store made before was refused, it goes on refusing until it is told to look again.
        if now == .granted { store.reset(); read() } else if !events.isEmpty { events = [] }
    }

    /// Woken or unlocked: what an account brought while nobody listened.
    func returned() {
        refreshAccess()
        if holders > 0 { readSoon() }
    }

    private func readSoon() {
        guard changeTask == nil else { return }
        changeTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(1), tolerance: .seconds(1))
            guard !Task.isCancelled, let self else { return }
            self.changeTask = nil
            self.refreshAccess()
            self.read()
        }
    }

    private func read() {
        guard access == .granted, holders > 0 else { return }
        readTask?.cancel()
        // The store is read off the main thread (EventKit's stores may be used from any one).
        let box = StoreBox(store: store)
        readTask = Task { [weak self] in
            let result = await Task.detached(priority: .utility) { Self.fetch(box.store, now: Date()) }.value
            guard !Task.isCancelled, let self, self.holders > 0 else { return }
            Log.app.info("calendar read: \(result.events.count) events, changed \(result.events != self.events)")
            if result.events != self.events { self.events = result.events }
            if result.calendars != self.calendars { self.calendars = result.calendars }
            if !self.hasRead { self.hasRead = true }
            self.scheduleExpiry()
        }
    }

    /// Once, as the first event ends: it leaves the list then.
    private func scheduleExpiry() {
        expiryTask?.cancel()
        guard let end = events.map(\.end).min() else { return }
        let wait = max(end.timeIntervalSinceNow, 1) + 1
        expiryTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(wait), tolerance: .seconds(10))
            guard !Task.isCancelled else { return }
            self?.read()
        }
    }

    nonisolated private static func fetch(_ store: EKEventStore, now: Date) -> (events: [CalendarEvent], calendars: [CalendarInfo]) {
        let calendars = store.calendars(for: .event)
        let predicate = store.predicateForEvents(withStart: now, end: now.addingTimeInterval(horizon), calendars: nil)
        let coming = store.events(matching: predicate)
            // EventKit promises none of these: one deleted while it is read has lost its calendar.
            .filter { $0.calendar != nil && $0.startDate != nil && ($0.endDate ?? .distantPast) > now }
            .sorted { ($0.startDate, $0.title ?? "") < ($1.startDate, $1.title ?? "") }
        let events = kept(coming, isAllDay: \.isAllDay)
            .map { event -> CalendarEvent in
                let color = (event.calendar.cgColor).flatMap { NSColor(cgColor: $0)?.usingColorSpace(.sRGB) }
                return CalendarEvent(id: event.eventIdentifier ?? event.calendarItemIdentifier, title: event.title ?? "",
                                     start: event.startDate, end: event.endDate, isAllDay: event.isAllDay,
                                     calendarID: event.calendar.calendarIdentifier,
                                     red: Double(color?.redComponent ?? 0.4), green: Double(color?.greenComponent ?? 0.6),
                                     blue: Double(color?.blueComponent ?? 1), location: event.location,
                                     call: call(in: event), isOff: isOff(event), item: event.calendarItemIdentifier,
                                     repeats: event.hasRecurrenceRules || event.isDetached)
            }
        return (events, calendars.map { CalendarInfo(id: $0.calendarIdentifier, title: $0.title) }.sorted { $0.title < $1.title })
    }

    /// The first of them, whole days counted apart: a week of holidays and birthdays takes no meeting's place.
    nonisolated static func kept<Event>(_ events: [Event], isAllDay: (Event) -> Bool) -> [Event] {
        var (days, times) = (0, 0)
        return events.filter { event in
            if isAllDay(event) { days += 1; return days <= allDayLimit }
            times += 1
            return times <= limit
        }
    }

    /// The call an event names: in its own link, its place or its notes, else where macOS itself finds one
    /// (the calls Calendar adds, FaceTime's among them, are kept apart from all three).
    nonisolated private static func call(in event: EKEvent) -> MeetingLink? {
        if let link = MeetingLink.find(in: [event.url?.absoluteString, event.location, event.hasNotes ? event.notes : nil]) { return link }
        return systemLinks(of: event).lazy.compactMap { MeetingLink($0.absoluteString) }.first
    }

    /// The links EventKit has worked out for an event and does not hand out by itself (`conferenceURLForDisplay`,
    /// `virtualConference`): asked for only where this macOS has them, and used only where they are a service's own.
    nonisolated private static func systemLinks(of event: EKEvent) -> [URL] {
        func value(_ name: String, of object: NSObject) -> Any? {
            object.responds(to: NSSelectorFromString(name)) ? object.value(forKey: name) : nil
        }
        var links = [value("conferenceURLForDisplay", of: event) as? URL]
        if let conference = value("virtualConference", of: event) as? NSObject {
            let methods = value("joinMethods", of: conference) as? [NSObject] ?? []
            links += methods.map { value("URL", of: $0) as? URL }
        }
        return links.compactMap(\.self)
    }

    nonisolated private static func isOff(_ event: EKEvent) -> Bool {
        event.status == .canceled
            || event.hasAttendees && event.attendees?.contains { $0.isCurrentUser && $0.participantStatus == .declined } == true
    }

    /// The first `count` of `events` whose title has `query` (all of them for an empty one). Searched
    /// before it is cut: an event after the first dozen was not found by its name.
    nonisolated static func upcoming(_ events: [CalendarEvent], matching query: String, count: Int = searchLimit) -> [CalendarEvent] {
        let found = query.isEmpty ? events : events.filter { $0.title.localizedCaseInsensitiveContains(query) }
        return Array(found.prefix(count))
    }

    /// For the pictures in Settings: nothing is read.
    nonisolated static func samples(now: Date, calendar: Calendar = .current) -> [CalendarEvent] {
        let hour = calendar.dateInterval(of: .hour, for: now)?.end ?? now
        return [
            CalendarEvent(id: "1", title: String(localized: "Design Review"), start: hour, end: hour.addingTimeInterval(3600), isAllDay: false,
                          calendarID: "", red: 0.35, green: 0.62, blue: 1, location: nil, call: MeetingLink("https://zoom.us/j/1234567890")),
            CalendarEvent(id: "2", title: String(localized: "Lunch with Anna"), start: hour.addingTimeInterval(2 * 3600),
                          end: hour.addingTimeInterval(3 * 3600), isAllDay: false, calendarID: "", red: 1, green: 0.55, blue: 0.2, location: nil),
            CalendarEvent(id: "3", title: String(localized: "Gym"), start: hour.addingTimeInterval(6 * 3600),
                          end: hour.addingTimeInterval(7 * 3600), isAllDay: false, calendarID: "", red: 0.3, green: 0.8, blue: 0.45, location: nil),
            CalendarEvent(id: "4", title: String(localized: "Flight to Lisbon"), start: hour.addingTimeInterval(22 * 3600),
                          end: hour.addingTimeInterval(25 * 3600), isAllDay: false, calendarID: "", red: 0.8, green: 0.4, blue: 0.95, location: nil),
        ]
    }
}
