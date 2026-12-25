import Foundation

/// Live Activities ▸ Calendar: what the notch says of the coming events, stored whole.
nonisolated struct MeetingSettings: Codable, Equatable, Sendable {
    /// On, it asks nothing and reads nothing until the user has allowed the calendars.
    var isOn = true
    /// Minutes before the start.
    var lead = 5
    /// Only events held in a call.
    var callsOnly = false
    /// From then until a few minutes in, the time left stays beside the notch (calls only), Join under the pointer.
    var showsCountdown = true
    /// Seconds the notice stays up.
    var duration = Self.usualDuration
    /// The calendars switched off, by identifier: one added later is on.
    var hiddenCalendars: Set<String> = []

    static let leads = [1, 2, 5, 10, 15]
    static let durations: ClosedRange<Double> = 3...30
    static let usualDuration: Double = 10

    init() {}

    /// Kept through versions: what is missing, or no longer offered, is as usual.
    init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let usual = MeetingSettings()
        isOn = try c.decodeIfPresent(Bool.self, forKey: .isOn) ?? usual.isOn
        lead = try c.decodeIfPresent(Int.self, forKey: .lead).flatMap { Self.leads.contains($0) ? $0 : nil } ?? usual.lead
        callsOnly = try c.decodeIfPresent(Bool.self, forKey: .callsOnly) ?? usual.callsOnly
        showsCountdown = try c.decodeIfPresent(Bool.self, forKey: .showsCountdown) ?? usual.showsCountdown
        let seconds = try c.decodeIfPresent(Double.self, forKey: .duration) ?? usual.duration
        duration = seconds.isFinite ? min(max(seconds.rounded(), Self.durations.lowerBound), Self.durations.upperBound) : usual.duration
        hiddenCalendars = try c.decodeIfPresent(Set<String>.self, forKey: .hiddenCalendars) ?? usual.hiddenCalendars
    }
}

/// When an event has something to say at the notch, as a pure function of the events and the time.
nonisolated struct MeetingSchedule: Equatable, Sendable {
    var settings: MeetingSettings

    /// How long after its start one can still be joined from the notch: whoever is late looks for the link then.
    static let lateness: TimeInterval = 5 * 60

    enum Moment: Hashable, Sendable {
        /// It starts in a few minutes.
        case ahead
        /// It has started (said again for calls: the time to press Join).
        case started
    }

    /// Whether an event is one to speak of: at a time of the day, not declined or cancelled, in a calendar switched on.
    func concerns(_ event: CalendarEvent) -> Bool {
        !event.isAllDay && !event.isOff && !settings.hiddenCalendars.contains(event.calendarID)
            && (!settings.callsOnly || event.call != nil)
    }

    func opens(_ event: CalendarEvent) -> Date { event.start.addingTimeInterval(-Double(settings.lead) * 60) }

    /// Never past its end — nor in its first minute, however short it is.
    func closes(_ event: CalendarEvent) -> Date {
        max(min(event.end, event.start.addingTimeInterval(Self.lateness)), event.start.addingTimeInterval(60))
    }

    static func moment(of event: CalendarEvent, at now: Date) -> Moment { now < event.start ? .ahead : .started }

    /// The events to speak of now, the one whose start is nearest first: a call before anything else at the
    /// same time. `done`: joined or closed already (`CalendarEvent.occurrence`).
    func due(_ events: [CalendarEvent], at now: Date, done: Set<String> = []) -> [CalendarEvent] {
        var seen = Set<String>()
        return events
            .filter { concerns($0) && opens($0) <= now && now < closes($0) && !done.contains($0.occurrence) }
            .sorted { a, b in
                let near = (abs(a.start.timeIntervalSince(now)), abs(b.start.timeIntervalSince(now)))
                if near.0 != near.1 { return near.0 < near.1 }
                if (a.call != nil) != (b.call != nil) { return a.call != nil }
                return a.title < b.title
            }
            // The same meeting in two calendars.
            .filter { seen.insert($0.occurrence).inserted }
    }

    /// The next moment anything here changes: an event comes into reach, starts, is over, or one shown has a minute less.
    func nextChange(_ events: [CalendarEvent], after now: Date, done: Set<String> = []) -> Date? {
        events.lazy.filter { concerns($0) && !done.contains($0.occurrence) }.flatMap { event -> [Date] in
            guard opens(event) <= now else { return [opens(event)] }
            guard now < event.start else { return [closes(event)] }
            return [event.start.addingTimeInterval(-60 * Double(Self.minutes(until: event.start, from: now) - 1))]
        }
        .filter { $0 > now }.min()
    }

    /// The minutes left, counted as people do: "5 min" until there are four; 0 once it starts.
    static func minutes(until start: Date, from now: Date) -> Int {
        max(Int(((start.timeIntervalSince(now) - 0.05) / 60).rounded(.up)), 0)
    }
}

/// An event as the notch speaks of it: with how long is left, which changes once a minute.
nonisolated struct MeetingNotice: Equatable, Sendable {
    var event: CalendarEvent
    /// 0: it has started.
    var minutes: Int

    var hasStarted: Bool { minutes == 0 }

    /// "5 min", then "Now".
    var timeLeft: String { hasStarted ? String(localized: "Now") : IslandFormat.minutes(minutes) }

    /// Its time and where it is: "14:30 – 15:00 · Zoom".
    var detail: String {
        [Self.span(event), Self.place(event)].compactMap(\.self).joined(separator: " · ")
    }

    static func span(_ event: CalendarEvent, locale: Locale = .current, timeZone: TimeZone = .current) -> String {
        var time = Date.FormatStyle(date: .omitted, time: .shortened, locale: locale)
        time.timeZone = timeZone
        guard event.end > event.start else { return event.start.formatted(time) }
        var interval = Date.IntervalFormatStyle(date: .omitted, time: .shortened, locale: locale)
        interval.timeZone = timeZone
        return (event.start..<event.end).formatted(interval)
    }

    /// The call's service, or the first line of its place; nil where that says nothing to a reader (a bare link, an ID).
    static func place(_ event: CalendarEvent) -> String? {
        if let call = event.call { return call.service.title }
        let line = event.location?.split(whereSeparator: \.isNewline).first.map { $0.trimmingCharacters(in: .whitespaces) } ?? ""
        return line.isEmpty || line.contains("://") ? nil : line
    }
}

/// An event made up for the demo routes and Settings' pictures; nothing of the user's calendar.
nonisolated struct MeetingDemo: Equatable, Sendable {
    var minutes: Double = 5
    var title = String(localized: "Design Review")
    /// nil: an event in a room, without a call.
    var service: MeetingService? = .zoom

    init() {}

    /// From `demo/meeting`'s query; nil: a time or a service there is none of.
    init?(_ query: [String: String]) {
        if let raw = query["in"] {
            guard let value = Double(raw), value.isFinite, (-5...240).contains(value) else { return nil }
            minutes = value
        }
        if let title = query["title"], !title.isEmpty { self.title = title }
        if let name = query["service"]?.lowercased() {
            service = MeetingService.allCases.first { $0.rawValue.lowercased() == name }
            guard service != nil || name == "none" else { return nil }
        }
    }

    func event(now: Date) -> CalendarEvent {
        let start = now.addingTimeInterval(minutes * 60)
        return CalendarEvent(id: "demo", title: title, start: start, end: start.addingTimeInterval(45 * 60), isAllDay: false, calendarID: "",
                             red: 0.35, green: 0.62, blue: 1, location: service == nil ? String(localized: "Room 4") : nil,
                             call: service.flatMap { MeetingLink(Self.links[$0] ?? "") })
    }

    /// One of each service's kind, leading nowhere: Join does not open a made-up event's.
    static let links: [MeetingService: String] = [
        .zoom: "https://zoom.us/j/1234567890", .googleMeet: "https://meet.google.com/abc-defg-hij",
        .teams: "https://teams.microsoft.com/meet/1234567890", .webex: "https://example.webex.com/meet/example",
        .faceTime: "https://facetime.apple.com/join#v=1&p=example", .slack: "https://app.slack.com/huddle/T000/C000",
        .whereby: "https://example.whereby.com/example", .jitsi: "https://meet.jit.si/Example",
        .goTo: "https://meet.goto.com/123456789",
    ]
}
