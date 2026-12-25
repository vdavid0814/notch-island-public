import Foundation
import SwiftUI
import Testing
@testable import NotchIslandKit

/// Hours, days and the time since the Mac started, as the widgets count them.
@Suite struct WidgetClockTests {
    private static func calendar(_ zone: String, _ locale: String = "hu_HU") -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: zone)!
        calendar.locale = Locale(identifier: locale)
        return calendar
    }

    /// The calendar is drawn anew at midnight, on the days the clocks change as well (Budapest: 25 hours on 25 October, 23 on
    /// 29 March 2026), and where a day has no midnight (Beirut, 29 March 2026: it starts at one).
    @Test(arguments: [("Europe/Budapest", 2026, 10, 23), ("Europe/Budapest", 2026, 3, 27), ("Asia/Beirut", 2026, 3, 27)])
    func everyMidnightIsOne(_ zone: String, _ year: Int, _ month: Int, _ day: Int) throws {
        let calendar = Self.calendar(zone)
        let start = try #require(calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 15, minute: 20)))
        let entries = Array(MidnightSchedule(calendar: calendar).entries(from: start, mode: .normal).prefix(5))
        // The last midnight first, so today is there at once.
        #expect(entries.first == calendar.startOfDay(for: start))
        #expect(entries.map { calendar.component(.day, from: $0) } == Array(day..<day + 5))
        #expect(entries.allSatisfy { $0 == calendar.startOfDay(for: $0) })
    }

    /// The hours under the battery's chart are of 24, whatever clock the Mac is set to (decided 2026-10-13).
    @Test(arguments: ["hu_HU", "en_US", "ja_JP"]) func chartHoursAreOfTheWholeDay(_ locale: String) throws {
        let calendar = Self.calendar("Europe/Budapest", locale)
        let hours = try [0, 6, 12, 18].map { hour in
            BatteryChartPlot.hour(try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 24, hour: hour))), calendar: calendar)
        }
        #expect(hours == ["00", "06", "12", "18"])
    }

    /// Since the Mac started, its sleep counted: never less than it has been awake.
    @MainActor @Test func upSinceItStarted() {
        #expect(SystemReadings.sinceStart >= ProcessInfo.processInfo.systemUptime - 1)
    }
}
