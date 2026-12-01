import Foundation
import Testing
@testable import Synchrona

@Suite("Daylight-saving heads-up")
struct DSTNoticeTests {
    private let berlin = TimeZone(identifier: "Europe/Berlin")!
    private let newYork = TimeZone(identifier: "America/New_York")!
    private let london = TimeZone(identifier: "Europe/London")!
    private let sydney = TimeZone(identifier: "Australia/Sydney")!
    private let tokyo = TimeZone(identifier: "Asia/Tokyo")!

    private func date(_ iso: String) -> Date {
        ISO8601DateFormatter().date(from: iso)!
    }

    /// 2026: the US moves on 8 March, Europe on 29 March. Between the two the
    /// Berlin–New York gap is 5h instead of 6h.
    @Test("New York moves first in spring: 6h becomes 5h")
    func newYorkSpring() throws {
        let now = date("2026-03-04T12:00:00Z")   // a Wednesday
        let notice = try #require(DSTNotice.upcoming(city: newYork, local: berlin, after: now))
        #expect(notice.mover == .city)
        #expect(notice.gapBefore == -6 * 3600 && notice.gapAfter == -5 * 3600)
        #expect(notice.sentence(cityName: "New York", relativeTo: now)
                == "New York changes clocks Sunday: your gap goes from 6h to 5h.")
        #expect(notice.shortLine(relativeTo: now) == "Clocks change Sunday · gap 6h → 5h")
    }

    @Test("then Europe moves: your clocks change, back to 6h")
    func berlinSpring() throws {
        let now = date("2026-03-25T12:00:00Z")
        let notice = try #require(DSTNotice.upcoming(city: newYork, local: berlin, after: now))
        #expect(notice.mover == .you)
        #expect(notice.sentence(cityName: "New York", relativeTo: now)
                == "Your clocks change Sunday: your gap to New York goes from 5h to 6h.")
    }

    @Test("zones that change together have no gap to warn about")
    func sameRules() {
        let now = date("2026-03-25T12:00:00Z")
        #expect(DSTNotice.upcoming(city: london, local: berlin, after: now) == nil)
    }

    @Test("a zone without daylight saving still sees your change")
    func tokyo_() throws {
        let now = date("2026-03-25T12:00:00Z")
        let notice = try #require(DSTNotice.upcoming(city: tokyo, local: berlin, after: now))
        #expect(notice.mover == .you)
        #expect(DSTNotice.gapText(notice.gapBefore) == "8h" && DSTNotice.gapText(notice.gapAfter) == "7h")
    }

    /// Sydney moves at 2:00 Sunday its time, still Saturday afternoon in
    /// Berlin. The day is Sydney's.
    @Test("the changing city's own calendar names the day")
    func sydneyDay() throws {
        let now = date("2026-04-01T12:00:00Z")
        let notice = try #require(DSTNotice.upcoming(city: sydney, local: berlin, after: now))
        #expect(notice.mover == .city)
        #expect(notice.day(relativeTo: now) == "Sunday")
    }

    @Test("nothing more than a week out")
    func window() {
        let now = date("2026-02-20T12:00:00Z")
        #expect(DSTNotice.upcoming(city: newYork, local: berlin, after: now) == nil)
    }

    @Test("today, tomorrow, weekday, next weekday")
    func dayPhrases() {
        let now = date("2026-03-04T12:00:00Z")   // Wednesday
        #expect(DSTNotice.dayPhrase(for: date("2026-03-04T20:00:00Z"), in: berlin, relativeTo: now) == "today")
        #expect(DSTNotice.dayPhrase(for: date("2026-03-05T20:00:00Z"), in: berlin, relativeTo: now) == "tomorrow")
        #expect(DSTNotice.dayPhrase(for: date("2026-03-08T12:00:00Z"), in: berlin, relativeTo: now) == "Sunday")
        #expect(DSTNotice.dayPhrase(for: date("2026-03-11T12:00:00Z"), in: berlin, relativeTo: now) == "next Wednesday")
    }

    @Test("half-hour gaps read as hours and minutes")
    func halfHours() {
        #expect(DSTNotice.gapText(-(5 * 3600 + 1800)) == "5h 30m")
        #expect(DSTNotice.gapText(0) == "0h")
    }

    @Test("your own row: forward or back")
    func ownChange() throws {
        let change = try #require(ClockChange.upcoming(in: berlin, after: date("2026-10-21T12:00:00Z")))
        #expect(change.shift == -3600)
        #expect(change.line(relativeTo: date("2026-10-21T12:00:00Z")) == "Your clocks go back 1h Sunday")
    }

    @Test("reminders: the morning before, both spring changes, nothing for the local row")
    func reminders() {
        let cities = [CityTimeZone(cityName: "Berlin", timeZoneIdentifier: "Europe/Berlin", isLocal: true),
                      CityTimeZone(cityName: "New York", timeZoneIdentifier: "America/New_York", isLocal: false)]
        let plan = DSTReminders.plan(cities: cities, local: berlin, now: date("2026-03-01T12:00:00Z"))
        #expect(plan.count == 2)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = berlin
        let first = plan[0]
        #expect(calendar.component(.hour, from: first.fire) == DSTReminders.hour)
        #expect(calendar.component(.day, from: first.fire) == 7)   // Saturday before 8 March
        #expect(first.title == "Clocks change tomorrow")
        #expect(first.body == "New York changes clocks tomorrow: your gap goes from 6h to 5h.")
    }
}
