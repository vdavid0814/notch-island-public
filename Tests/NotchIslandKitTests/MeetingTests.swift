import AppKit
import Foundation
import Testing
@testable import NotchIslandKit

/// The call an event is held in, found in made-up invitations worded as each service words its own.
struct MeetingLinkTests {
    @Test(arguments: [
        ("https://us02web.zoom.us/j/81234567890?pwd=QWxhZGRpbg.1", MeetingService.zoom),
        ("https://zoom.us/j/81234567890", .zoom),
        ("https://example.zoom.us/my/room.name", .zoom),
        ("https://us06web.zoom.us/w/81234567890?tk=abc&pwd=def", .zoom),
        ("https://app.zoom.us/wc/81234567890/join", .zoom),
        ("https://example.zoomgov.com/j/1612345678", .zoom),
        ("https://meet.google.com/abc-defg-hij", .googleMeet),
        ("https://meet.google.com/abc-defg-hij?authuser=0&hs=122", .googleMeet),
        ("https://meet.google.com/lookup/abcdef123", .googleMeet),
        ("https://teams.microsoft.com/l/meetup-join/19%3ameeting_ABC%40thread.v2/0?context=%7b%22Tid%22%3a%22x%22%7d", .teams),
        ("https://teams.microsoft.com/meet/21234567890?p=AbCdEf", .teams),
        ("https://teams.live.com/meet/9312345678901", .teams),
        ("https://example.webex.com/example/j.php?MTID=m0123456789abcdef", .webex),
        ("https://example.webex.com/meet/first.last", .webex),
        ("https://example.webex.com/join/first.last", .webex),
        ("https://facetime.apple.com/join#v=1&p=abc&k=def", .faceTime),
        ("https://app.slack.com/huddle/T01ABC/C01ABC", .slack),
        ("https://example.whereby.com/standup", .whereby),
        ("https://meet.jit.si/ExampleRoom", .jitsi),
        ("https://global.gotomeeting.com/join/123456789", .goTo),
        ("https://meet.goto.com/123456789", .goTo),
    ])
    func joins(address: String, service: MeetingService) throws {
        let link = try #require(MeetingLink.find(in: address))
        #expect(link.service == service)
        #expect(link.url.absoluteString == address)
    }

    @Test(arguments: [
        // The services' own other pages, which invitations name as well.
        "https://us02web.zoom.us/u/kabcdef", "https://zoom.us/download", "https://support.zoom.us/hc/en-us", "https://zoom.us/j/",
        "https://meet.google.com/", "https://meet.google.com/landing", "https://tel.meet/abc-defg-hij?pin=1234567890",
        "https://teams.microsoft.com/meetingOptions/?organizerId=x", "https://aka.ms/JoinTeamsMeeting", "https://dialin.teams.microsoft.com/abc?id=1",
        "https://example.webex.com/example/globalcallin.php?MTID=x", "https://help.webex.com/docs", "https://example.webex.com/example/j.php",
        "https://facetime.apple.com/", "https://facetime.apple.com/join", "https://whereby.com/pricing", "https://app.slack.com/client/T01/C01",
        // Somebody else's address dressed as one.
        "https://zoom.us.example.com/j/81234567890", "https://notzoom.us/j/81234567890", "https://zoom.us@example.com/j/81234567890",
        "https://example.com/zoom.us/j/81234567890", "https://example.com/?next=https://zoom.us/j/81234567890",
        "https://meet.google.com.example.com/abc-defg-hij", "https://user:secret@zoom.us/j/81234567890", "https://zoom.us:8443/j/81234567890",
        "ftp://zoom.us/j/81234567890", "someone@zoom.us", "javascript:alert('zoom')",
        // Nothing at all.
        "", "Lunch", "Let's zoom in on the plan", "Room Webex, 2nd floor",
    ])
    func leavesAlone(text: String) {
        #expect(MeetingLink.find(in: text) == nil)
    }

    @Test func inInvitations() throws {
        let zoom = """
        Somebody is inviting you to a scheduled Zoom meeting.

        Join Zoom Meeting
        https://us02web.zoom.us/j/81234567890?pwd=QWxhZGRpbg.1

        Find your local number: https://us02web.zoom.us/u/kabcdef
        """
        #expect(MeetingLink.find(in: zoom)?.url.absoluteString == "https://us02web.zoom.us/j/81234567890?pwd=QWxhZGRpbg.1")

        let teams = """
        ________________________________________________________________________________
        Microsoft Teams  Need help?<https://aka.ms/JoinTeamsMeeting?omkt=en-US>
        Join the meeting now<https://teams.microsoft.com/l/meetup-join/19%3ameeting_ABC%40thread.v2/0?context=%7b%22Tid%22%3a%22x%22%7d>
        Meeting options<https://teams.microsoft.com/meetingOptions/?organizerId=x>
        """
        #expect(MeetingLink.find(in: teams)?.url.path().contains("meetup-join") == true)

        let html = #"<p>Join: <a href="https://zoom.us/j/81234567890?pwd=abc&amp;from=addon">here</a></p>"#
        #expect(MeetingLink.find(in: html)?.url.absoluteString == "https://zoom.us/j/81234567890?pwd=abc&from=addon")

        let faceTime = "----( Video Call )----\n[FaceTime]\nhttps://facetime.apple.com/join#v=1&p=abc&k=def\n---===---"
        #expect(MeetingLink.find(in: faceTime)?.service == .faceTime)
    }

    @Test(arguments: [
        ("Call: https://meet.google.com/abc-defg-hij.", "https://meet.google.com/abc-defg-hij"),
        ("(https://meet.google.com/abc-defg-hij)", "https://meet.google.com/abc-defg-hij"),
        ("[Join](https://zoom.us/j/81234567890), then talk", "https://zoom.us/j/81234567890"),
        ("“https://zoom.us/j/81234567890”", "https://zoom.us/j/81234567890"),
        ("meet.google.com/abc-defg-hij", "https://meet.google.com/abc-defg-hij"),
        ("zoom.us/j/81234567890, Room 4", "https://zoom.us/j/81234567890"),
        ("HTTP://ZOOM.US/j/81234567890", "https://ZOOM.US/j/81234567890"),
    ])
    func fromText(text: String, expected: String) {
        #expect(MeetingLink.find(in: text)?.url.absoluteString == expected)
    }

    /// Mail filters and Google put their own link round an invitation's.
    @Test(arguments: [
        "https://eur01.safelinks.protection.outlook.com/?url=https%3A%2F%2Fzoom.us%2Fj%2F81234567890%3Fpwd%3Dabc&data=05%7C01&reserved=0",
        "https://www.google.com/url?q=https://zoom.us/j/81234567890?pwd%3Dabc&sa=D&source=calendar",
        "https://urldefense.com/v3/__https://zoom.us/j/81234567890?pwd=abc__;!!ABC!def$",
        "https://urldefense.proofpoint.com/v2/url?u=https-3A__zoom.us_j_81234567890-3Fpwd-3Dabc&d=DwMFaQ",
        // One in another.
        "https://eur01.safelinks.protection.outlook.com/?url=https%3A%2F%2Furldefense.com%2Fv3%2F__https%3A%2F%2Fzoom.us%2Fj%2F81234567890%3Fpwd%3Dabc__%3B!!A!b%24&data=1",
    ])
    func unwraps(address: String) {
        #expect(MeetingLink(address)?.url.absoluteString == "https://zoom.us/j/81234567890?pwd=abc")
    }

    @Test func unwrapsOnlyCalls() {
        #expect(MeetingLink("https://eur01.safelinks.protection.outlook.com/?url=https%3A%2F%2Fexample.com%2Fj%2F1") == nil)
        // The signs Proofpoint took out, put back in order; a run of them it cannot be sure of.
        let signs = Data("%%".utf8).base64EncodedString()
        #expect(MeetingLink("https://urldefense.com/v3/__https://teams.microsoft.com/l/meetup-join/19*3ameeting*40thread.v2/0__;\(signs)!!A!b$")?.url.absoluteString
                == "https://teams.microsoft.com/l/meetup-join/19%3ameeting%40thread.v2/0")
        #expect(MeetingLink("https://urldefense.com/v3/__https://teams.microsoft.com/l/meetup-join/19**Ameeting/0__;\(signs)!!A!b$") == nil)
        #expect(MeetingLink("https://urldefense.com/v3/__https://teams.microsoft.com/l/meetup-join/19*3a*40/0__;!!A!b$") == nil)
    }

    /// The event's own link first, then its place, then its notes.
    @Test func order() {
        let texts = ["https://meet.google.com/abc-defg-hij", "https://zoom.us/j/81234567890", "https://teams.live.com/meet/931234567"]
        #expect(MeetingLink.find(in: texts)?.service == .googleMeet)
        #expect(MeetingLink.find(in: [nil, "Room 4", texts[2]])?.service == .teams)
        #expect(MeetingLink.find(in: [nil, nil, nil]) == nil)
    }

    /// Pasted agendas and pictures as text: decided at once, the link at either end still found.
    @Test func longNotes() {
        let blob = String(repeating: "zoomABCDEFGHIJ0123456789", count: 20_000), clock = ContinuousClock()
        var found: MeetingLink?
        let time = clock.measure { found = MeetingLink.find(in: blob + "\nhttps://zoom.us/j/81234567890") }
        #expect(found?.service == .zoom)
        #expect(time < .seconds(1))
        #expect(MeetingLink.find(in: "https://zoom.us/j/81234567890\n" + blob)?.service == .zoom)
    }

    @Test func opensTheApp() throws {
        let zoom = try #require(MeetingLink("https://us02web.zoom.us/j/81234567890?pwd=abc.1&from=addon"))
        #expect(zoom.appURL?.absoluteString == "zoommtg://us02web.zoom.us/join?action=join&confno=81234567890&pwd=abc.1")
        // A registered guest's link, a personal room: only the page knows how to pass them on.
        #expect(MeetingLink("https://zoom.us/j/81234567890?tk=x")?.appURL == nil)
        #expect(MeetingLink("https://zoom.us/my/room.name")?.appURL == nil)
        #expect(MeetingLink("https://teams.microsoft.com/meet/21234567890?p=Ab")?.appURL?.absoluteString == "msteams://teams.microsoft.com/meet/21234567890?p=Ab")
        #expect(MeetingLink("https://meet.google.com/abc-defg-hij")?.appURL == nil)
    }
}

private let noon = Date(timeIntervalSinceReferenceDate: 800_000_000)

private func event(_ title: String = "Review", in minutes: Double, lasts: Double = 45, call: Bool = true, calendar: String = "work") -> CalendarEvent {
    CalendarEvent(id: title, title: title, start: noon.addingTimeInterval(minutes * 60), end: noon.addingTimeInterval((minutes + lasts) * 60),
                  isAllDay: false, calendarID: calendar, red: 0, green: 0, blue: 1, location: nil,
                  call: call ? MeetingLink("https://zoom.us/j/\(abs(title.hashValue % 1_000_000) + 1_000_000)") : nil)
}

struct MeetingScheduleTests {
    private func due(_ events: [CalendarEvent], at minutes: Double = 0, _ change: (inout MeetingSettings) -> Void = { _ in }) -> [String] {
        var settings = MeetingSettings()
        change(&settings)
        return MeetingSchedule(settings: settings).due(events, at: noon.addingTimeInterval(minutes * 60)).map(\.title)
    }

    @Test func fromItsLeadToFiveMinutesIn() {
        let one = [event(in: 10)]
        #expect(due(one, at: 4.9).isEmpty && due(one, at: 5) == ["Review"])
        #expect(due(one, at: 14.9) == ["Review"] && due(one, at: 15).isEmpty)
        #expect(due(one, at: 0) { $0.lead = 10 } == ["Review"])
        // A short one is over with its end, but never in its first minute.
        #expect(due([event(in: 0, lasts: 2)], at: 2).isEmpty)
        #expect(due([event(in: 0, lasts: 0)], at: 0.9) == ["Review"])
    }

    @Test func leavesOut() {
        var allDay = event("All day", in: 1), off = event("Declined", in: 1)
        allDay.isAllDay = true
        off.isOff = true
        #expect(due([allDay, off]).isEmpty)
        #expect(due([event(in: 1, calendar: "home")]) { $0.hiddenCalendars = ["home"] }.isEmpty)
        #expect(due([event("Lunch", in: 1, call: false), event("Call", in: 1)]) { $0.callsOnly = true } == ["Call"])
    }

    @Test func nearestFirst() {
        #expect(due([event("Running", in: -4), event("Next", in: 1)]) == ["Next", "Running"])
        // At the same time: the one with a call.
        #expect(due([event("A lunch", in: 2, call: false), event("Call", in: 2)]) == ["Call", "A lunch"])
        // The same meeting in two calendars is one.
        var copy = event(in: 2)
        copy.id = "copy"
        copy.calendarID = "shared"
        #expect(due([event(in: 2), copy]) == ["Review"])
    }

    @Test func wakesOnlyWhenSomethingChanges() {
        let schedule = MeetingSchedule(settings: MeetingSettings()), one = [event(in: 60)]
        func next(_ minutes: Double, _ events: [CalendarEvent]) -> Double? {
            schedule.nextChange(events, after: noon.addingTimeInterval(minutes * 60)).map { ($0.timeIntervalSince(noon) / 60 * 100).rounded() / 100 }
        }
        #expect(next(0, one) == 55)
        // Once a minute from then, at the start, and as it is over.
        #expect(next(55, one) == 56 && next(55.5, one) == 56 && next(59, one) == 60 && next(60, one) == 65)
        #expect(next(65, one) == nil && next(0, []) == nil)
        #expect(schedule.nextChange(one, after: noon, done: [one[0].occurrence]) == nil)
    }

    @Test func countsAsPeopleDo() {
        func minutes(_ seconds: Double) -> Int { MeetingSchedule.minutes(until: noon.addingTimeInterval(seconds), from: noon) }
        let seconds: [Double] = [300, 299, 240.02, 240, 239, 60, 1]
        #expect(seconds.map(minutes) == [5, 5, 4, 4, 4, 1, 1])
        #expect(minutes(0) == 0 && minutes(-60) == 0)
    }

    @Test func says() {
        let us = Locale(identifier: "en_US"), utc = TimeZone(identifier: "UTC")!
        var meeting = event(in: 0, lasts: 30)
        // 14 November 2023, 14:30 UTC.
        meeting.start = Date(timeIntervalSince1970: 1_699_972_200)
        meeting.end = meeting.start.addingTimeInterval(1800)
        #expect(MeetingNotice.span(meeting, locale: us, timeZone: utc).filter { !$0.isWhitespace } == "2:30–3:00PM")
        #expect(MeetingNotice.place(meeting) == "Zoom")
        meeting.call = nil
        let places: [(String?, String?)] = [("Room 4\nBuilding B", "Room 4"), ("https://example.com/x", nil), ("  ", nil), (nil, nil)]
        for (place, said) in places {
            meeting.location = place
            #expect(MeetingNotice.place(meeting) == said)
        }
        #expect(MeetingNotice(event: meeting, minutes: 0).timeLeft == "Now")
    }

    @Test func settingsAreKept() throws {
        var settings = MeetingSettings()
        settings.lead = 10
        settings.hiddenCalendars = ["a"]
        settings.showsCountdown = false
        #expect(try JSONDecoder().decode(MeetingSettings.self, from: JSONEncoder().encode(settings)) == settings)
        // An older or a broken one: what is missing or out of range is as usual.
        let odd = try JSONDecoder().decode(MeetingSettings.self, from: Data(#"{"lead": 7, "duration": 900}"#.utf8))
        #expect(odd.isOn && odd.lead == 5 && odd.duration == 30)
        let defaults = try #require(UserDefaults(suiteName: "meeting-tests"))
        defer { defaults.removePersistentDomain(forName: "meeting-tests") }
        let preferences = Preferences(defaults: defaults)
        #expect(preferences.meetings == MeetingSettings())
        preferences.meetings = settings
        #expect(Preferences(defaults: defaults).meetings == settings)
    }
}

/// The notice's comings and goings, with a clock and an island of the test's own.
@MainActor struct MeetingWatchTests {
    @MainActor private final class Stage {
        var now = noon
        var isFree = true, isUp = false, isCardOpen = false
        var posts: [TimeInterval] = []
        var opened: [MeetingLink] = []
        var begins = 0, ends = 0
        lazy var watch = MeetingWatch { [unowned self] in now }

        init(_ events: [CalendarEvent] = [], _ change: (inout MeetingSettings) -> Void = { _ in }) {
            watch.hooks = MeetingWatch.Hooks(
                isFree: { [unowned self] in isFree && !isUp }, isUp: { [unowned self] in isUp }, isCardOpen: { [unowned self] in isCardOpen },
                post: { [unowned self] in posts.append($0); isUp = true }, dismiss: { [unowned self] in isUp = false },
                ongoingBegins: { [unowned self] in begins += 1 }, ongoingEnded: { [unowned self] in ends += 1 },
                open: { [unowned self] in opened.append($0) })
            var settings = MeetingSettings()
            change(&settings)
            watch.update(events: events, settings: settings)
        }

        func at(_ minutes: Double) { now = noon.addingTimeInterval(minutes * 60); watch.refresh() }
        func expire() { isUp = false; watch.bannerExpired(); watch.islandChanged() }
    }

    @Test func aCall() {
        let stage = Stage([event(in: 10)])
        #expect(stage.posts.isEmpty && stage.watch.ongoing == nil)
        stage.at(5)
        #expect(stage.posts == [10] && stage.watch.shown?.minutes == 5 && stage.watch.ongoing?.minutes == 5 && stage.begins == 1)
        stage.expire()
        stage.at(6)
        #expect(stage.posts.count == 1 && stage.watch.ongoing?.minutes == 4)
        // Said again as it starts, then the pill until five minutes in.
        stage.at(10)
        #expect(stage.posts.count == 2 && stage.watch.shown?.hasStarted == true)
        stage.expire()
        stage.at(12)
        #expect(stage.posts.count == 2 && stage.watch.ongoing?.hasStarted == true && stage.ends == 0)
        stage.at(15)
        #expect(stage.watch.ongoing == nil && stage.ends == 1)
    }

    /// No call: the notice alone, once.
    @Test func anAppointment() {
        let stage = Stage([event(in: 10, call: false)])
        stage.at(5)
        #expect(stage.posts.count == 1 && stage.watch.ongoing == nil)
        stage.expire()
        stage.at(10)
        #expect(stage.posts.count == 1)
    }

    @Test func joining() {
        let one = event(in: 5), stage = Stage([one])
        #expect(stage.posts.count == 1)
        stage.watch.join(one)
        stage.watch.join(one)
        #expect(stage.opened == [one.call!] && !stage.isUp && stage.watch.ongoing == nil)
        stage.at(5)
        #expect(stage.posts.count == 1)
    }

    @Test func closing() {
        let one = event(in: 5), stage = Stage([one])
        stage.watch.close(one)
        #expect(!stage.isUp && stage.opened.isEmpty && stage.watch.ongoing == nil)
        stage.at(5)
        #expect(stage.posts.count == 1)
        // Moved to later: another one to speak of.
        stage.watch.update(events: [event(in: 30)], settings: MeetingSettings())
        stage.at(25)
        #expect(stage.posts.count == 2)
    }

    /// Two at once: one after the other, and the second is still there after the first is joined.
    @Test func twoAtOnce() {
        let a = event("A", in: 5), b = event("B", in: 5), stage = Stage([a, b])
        #expect(stage.watch.shown?.event.title == "A")
        stage.expire()
        #expect(stage.posts.count == 2 && stage.watch.shown?.event.title == "B")
        stage.expire()
        #expect(stage.posts.count == 2 && stage.watch.ongoing?.event.title == "A")
        stage.watch.join(a)
        #expect(stage.watch.ongoing?.event.title == "B" && stage.posts.count == 2)
    }

    /// Another notice up, the island open, the Mac locked: it waits — and says what is true by then.
    @Test func waits() {
        let stage = Stage()
        stage.isFree = false
        stage.watch.update(events: [event(in: 5)], settings: MeetingSettings())
        #expect(stage.posts.isEmpty && stage.watch.ongoing != nil)
        stage.at(2)
        stage.isFree = true
        stage.watch.islandChanged()
        #expect(stage.posts.count == 1 && stage.watch.shown?.minutes == 3)

        let late = Stage()
        late.isFree = false
        late.watch.update(events: [event(in: 5)], settings: MeetingSettings())
        late.at(7)
        late.isFree = true
        late.watch.islandChanged()
        #expect(late.posts.count == 1 && late.watch.shown?.hasStarted == true)
    }

    /// The volume key takes its place: it comes back for what was left.
    @Test func replaced() {
        let stage = Stage([event(in: 5)])
        stage.now = noon.addingTimeInterval(4)
        stage.isUp = false
        stage.isFree = false
        stage.watch.islandChanged()
        #expect(stage.posts == [10])
        stage.isFree = true
        stage.watch.islandChanged()
        #expect(stage.posts == [10, 6])
        // Nearly over: not again.
        stage.now = noon.addingTimeInterval(9.5)
        stage.isUp = false
        stage.watch.islandChanged()
        #expect(stage.posts == [10, 6])
    }

    /// Its card is open as the call starts: that says it.
    @Test func startsUnderThePointer() {
        let stage = Stage([event(in: 5)])
        stage.expire()
        (stage.isCardOpen, stage.isFree) = (true, false)
        stage.at(5)
        #expect(stage.watch.ongoing?.hasStarted == true)
        (stage.isCardOpen, stage.isFree) = (false, true)
        stage.watch.islandChanged()
        #expect(stage.posts.count == 1)
    }

    @Test func deletedWhileUp() {
        let stage = Stage([event(in: 5)])
        #expect(stage.isUp)
        stage.watch.update(events: [], settings: MeetingSettings())
        #expect(!stage.isUp && stage.watch.ongoing == nil && stage.ends == 1)
    }

    @Test func withoutTheTimeLeft() {
        let stage = Stage([event(in: 5)]) { $0.showsCountdown = false }
        #expect(stage.posts.count == 1 && stage.watch.ongoing == nil)
    }

    /// The demo is what the calendar's own events never mix with, and Join opens nothing.
    @Test func demo() throws {
        let stage = Stage([event("Real", in: 5)])
        stage.expire()
        let made = MeetingDemo().event(now: stage.now)
        stage.watch.demo([made], lead: 5)
        #expect(stage.watch.shown?.event.title == made.title && stage.watch.ongoing?.event.title == made.title)
        stage.watch.join(made)
        #expect(stage.opened.isEmpty && stage.watch.ongoing == nil)
        stage.watch.demo(nil)
        #expect(stage.watch.ongoing?.event.title == "Real" && !stage.watch.isDemo)
        for service in MeetingService.allCases { #expect(MeetingLink(MeetingDemo.links[service] ?? "")?.service == service) }
    }

    /// A picture's event stands at the picture's time, and the clock is right again after it.
    @Test func picture() {
        let stage = Stage([event("Real", in: 5)])
        stage.expire()
        let time = stage.now.addingTimeInterval(-40_000)
        stage.watch.demo([MeetingDemo().event(now: time)], lead: 5, now: time)
        #expect(stage.watch.shown?.timeLeft == IslandFormat.minutes(5) && stage.watch.shown?.event.start == time.addingTimeInterval(300))
        stage.watch.demo(nil)
        #expect(stage.watch.ongoing?.event.title == "Real" && stage.watch.ongoing?.minutes == 5)
    }
}

/// Up Next: what it lists, in which words, at every size.
struct UpNextTests {
    private static let us = Locale(identifier: "en_US")
    private static let calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()
    /// Tuesday 14 November 2023, 14:00 UTC.
    private static let now = Date(timeIntervalSince1970: 1_699_970_400)

    private func event(_ minutes: Double, lasts: Double = 30, allDay: Bool = false, call: Bool = false) -> CalendarEvent {
        event("Review", minutes, lasts: lasts, allDay: allDay, call: call)
    }

    private func event(_ title: String, _ minutes: Double, lasts: Double = 30, allDay: Bool = false, call: Bool = false) -> CalendarEvent {
        CalendarEvent(id: title, title: title, start: Self.now.addingTimeInterval(minutes * 60), end: Self.now.addingTimeInterval((minutes + lasts) * 60),
                      isAllDay: allDay, calendarID: "work", red: 0, green: 0, blue: 1, location: nil, call: call ? MeetingLink("https://zoom.us/j/1234567890") : nil)
    }

    private func said(_ event: CalendarEvent) -> [String] {
        // (Narrow spaces round a time are the system's.)
        UpNextTimes(now: Self.now, calendar: Self.calendar, locale: Self.us).wordings(event).map(Self.plain)
    }
    private static func plain(_ text: String) -> String { text.replacing("\u{202F}", with: " ").replacing("\u{2009}", with: " ") }

    @Test func whatIsNextFirst() {
        var off = event("Declined", 5), copy = event("Call", 60, call: true)
        off.isOff = true
        copy.id = "copy"
        let midnight = -14.0 * 60
        let events = [event("Holiday", midnight, lasts: 1440, allDay: true), event("Over", -60), event("Running", -10), off,
                      event("Call", 60, call: true), copy, event("Tomorrow", 1440), event("Trip", 1440, lasts: 1440, allDay: true)]
        #expect(UpNextWidget.coming(events, now: Self.now, calendar: Self.calendar).map(\.title) == ["Running", "Call", "Holiday", "Tomorrow", "Trip"])
        #expect(UpNextWidget.coming(events, hidden: ["work"], now: Self.now, calendar: Self.calendar).isEmpty)
    }

    @Test func whenItIs() {
        #expect(said(event(-10)) == ["Now · until 2:20 PM", "Now · until 2:20 PM", "Until 2:20 PM", "Now"])
        #expect(said(event(-10, call: true)).first == "Now · until 2:20 PM · Zoom")
        #expect(said(event(12)) == ["In 12 min · 2:12 – 2:42 PM", "In 12 min · 2:12 PM", "In 12 min"])
        #expect(said(event(90)).last == "3:30 PM" && said(event(90, call: true)).first == "3:30 – 4:00 PM · Zoom")
        #expect(said(event(1440)) == ["Tomorrow · 2:00 – 2:30 PM", "Wed · 2:00 – 2:30 PM", "Tomorrow · 2:00 PM", "Wed · 2:00 PM", "Wed"])
        #expect(said(event(3 * 1440)).first == "Friday · 2:00 – 2:30 PM")
        // A week on has today's name: the date instead.
        #expect(said(event(7 * 1440 - 60)).last == "Nov 21")
        #expect(said(event(-14 * 60, lasts: 1440, allDay: true)) == ["All day"])
        #expect(said(event(10 * 60, lasts: 1440, allDay: true)).first == "Tomorrow")
        // Past midnight, but soon.
        #expect(UpNextTimes(now: Self.now.addingTimeInterval(9.75 * 3600), calendar: Self.calendar, locale: Self.us).wordings(event(600))[2] == "In 15 min")
    }

    @Test func fitsAtEverySize() {
        for width in 3...12 {
            for height in 1...3 {
                for options in [Set<ElementID>(), [.label]] {
                    let widget = IslandWidget(kind: .upNext, frame: GridRect(column: 0, row: 0, width: width, height: height), options: options)
                    let room = WidgetRoom(outer: WidgetZoom.designSize(span: widget.frame.size), padding: WidgetMetrics.padding(for: widget))
                    let list = UpNextLayout.layout(widget, room).slots.first { $0.id == .eventList }!.frame
                    #expect(room.bounds.contains(list), "\(width) × \(height)")
                    for events in 1...UpNextLayout.most {
                        let columns = UpNextLayout.columns(widget, size: list.size, events: events)
                        #expect(columns.count <= events && columns.count <= columns.columns * columns.lines)
                        let row = (list.height + UpNextLayout.rowGap) / CGFloat(columns.lines) - UpNextLayout.rowGap
                        #expect(row >= 15 && columns.width(in: list.width) >= 100, "\(width) × \(height): \(events) events, rows \(row)")
                    }
                }
            }
        }
        #expect(UpNextLayout.rows(IslandWidget(kind: .upNext, frame: GridRect(column: 0, row: 0, width: 4, height: 2), options: [.label])) == 2)
        #expect(UpNextLayout.rows(IslandWidget(kind: .upNext, frame: GridRect(column: 0, row: 0, width: 4, height: 3), options: [.label])) >= 3)
    }

    @Test func opensInCalendar() {
        var one = event(0)
        #expect(one.calendarURL == nil)
        one.item = "AB-12:3/4"
        #expect(one.calendarURL?.absoluteString == "ical://ekevent/AB-12%3A3%2F4?method=show&options=more")
        one.repeats = true
        #expect(one.calendarURL?.absoluteString == "ical://ekevent/20231114T140000Z/AB-12%3A3%2F4?method=show&options=more")
    }
}

struct MeetingIslandTests {
    private func inputs(_ change: (inout IslandInputs) -> Void) -> IslandInputs {
        var inputs = IslandInputs()
        inputs.meetingActive = true
        change(&inputs)
        return inputs
    }

    @Test func itsPlace() {
        #expect(IslandResolver.resolve(inputs { _ in }) == .compact(.meeting))
        #expect(IslandResolver.resolve(inputs { $0.nowPlayingActive = true; $0.updateNoticeActive = true; $0.shelfCountActive = true }) == .compact(.meeting))
        #expect(IslandResolver.resolve(inputs { $0.recordingActive = true }) == .compact(.recording))
        // A timer the user set keeps its place, and the pointer opens the panel there.
        #expect(IslandResolver.resolve(inputs { $0.countdownActive = true }) == .compact(.timer))
        #expect(IslandResolver.resolve(inputs { $0.stopwatchActive = true; $0.wantsExpanded = true }) == .expanded(.home))
        #expect(IslandResolver.resolve(inputs { $0.isHidden = true }) == .idle)
        #expect(IslandResolver.resolve(inputs { $0.banner = .level(.volume) }) == .banner(.level(.volume)))
    }

    @Test func thePointerOpensThePanel() {
        #expect(IslandResolver.resolve(inputs { $0.wantsExpanded = true }) == .expanded(.home))
        #expect(ExpandedPage.meeting.isNoticeCard && !ExpandedPage.meeting.isBoard && ExpandedPage(rawValue: "meeting") == nil)
        #expect(BannerKind.meeting.isInteractive && !BannerKind.meeting.showsWhileHidden)
    }

    @Test func itsSize() {
        for notch in [CGSize(width: 185, height: 32), CGSize(width: 200, height: 38), CGSize(width: 180, height: 24)] {
            let layout = IslandLayout(notch: notch, scale: .standard)
            #expect(layout.size(for: .banner(.meeting)) == layout.size(for: .expanded(.meeting)))
            #expect(layout.size(for: .compact(.meeting)).height == notch.height)
            #expect(layout.bottomRadius(for: .banner(.meeting)) == layout.bottomRadius(for: .expanded(.meeting)))
        }
    }

    @Test func itsRoute() {
        func parse(_ text: String) -> AppCommand? { AppCommand.parse(URL(string: text)!) }
        #expect(parse("notchisland://demo/meeting") == .demo(.meeting(MeetingDemo())))
        var demo = MeetingDemo()
        (demo.minutes, demo.title, demo.service) = (0.5, "Standup", nil)
        #expect(parse("notchisland://demo/meeting?in=0.5&title=Standup&service=none") == .demo(.meeting(demo)))
        #expect(parse("notchisland://demo/meeting?service=googlemeet") != nil)
        #expect(parse("notchisland://demo/meeting?on=0") == .demo(.meeting(nil)))
        #expect(parse("notchisland://demo/meeting?in=soon") == nil && parse("notchisland://demo/meeting?service=fax") == nil)
    }

    @Test func calendarColoursAreSeenOnBlack() {
        let (r, g, b) = MeetingStyle.lifted(0.1, 0, 0.2)
        #expect(0.2126 * r + 0.7152 * g + 0.0722 * b >= 0.399 && b > r && r > g)
        #expect(MeetingStyle.lifted(1, 0.8, 0) == (1, 0.8, 0))
    }
}

@Suite struct CalendarReadTests {
    /// A calendar full of matches, or of birthdays, does not push the user's own meeting out.
    @Test func aFullCalendarTakesNoMeetingsPlace() {
        let matches = Array(repeating: false, count: 100), days = Array(repeating: true, count: 300)
        let kept = CalendarService.kept(days + matches + [false]) { $0 }
        #expect(kept.filter { !$0 }.count == 101 && kept.filter { $0 }.count == CalendarService.allDayLimit)
        #expect(CalendarService.kept(Array(repeating: false, count: 500)) { $0 }.count == CalendarService.limit)
    }
}
