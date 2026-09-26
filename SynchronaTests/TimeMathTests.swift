import Foundation
import Testing
@testable import Synchrona

/// An instant given as wall-clock time in a named zone.
private func instant(_ zone: String, _ y: Int, _ mo: Int, _ d: Int, _ h: Int, _ mi: Int = 0) -> Date {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: zone)!
    return calendar.date(from: DateComponents(year: y, month: mo, day: d, hour: h, minute: mi))!
}

private func city(_ zone: String) -> CityTimeZone {
    CityTimeZone(cityName: zone, timeZoneIdentifier: zone, isLocal: false)
}

private let berlin = TimeZone(identifier: "Europe/Berlin")!

@Suite("Day offset: the +1 DAY badge")
struct DayOffsetTests {

    @Test("reads +1 across a month boundary; 1.0 read -30")
    func monthBoundary() {
        let now = instant("Europe/Berlin", 2026, 7, 31, 23, 30)
        #expect(city("Asia/Tokyo").dayOffset(from: now, for: now, referenceTimeZone: berlin) == 1)
    }

    @Test("reads +1 across a year boundary; 1.0 read -30")
    func yearBoundary() {
        let now = instant("Europe/Berlin", 2026, 12, 31, 20)
        #expect(city("Asia/Tokyo").dayOffset(from: now, for: now, referenceTimeZone: berlin) == 1)
    }

    @Test("reads -1 for a city still on yesterday, across a month boundary")
    func behindAcrossMonth() {
        let now = instant("Europe/Berlin", 2026, 8, 1, 1)
        #expect(city("America/New_York").dayOffset(from: now, for: now, referenceTimeZone: berlin) == -1)
    }

    @Test("reads 0 on the same date")
    func sameDay() {
        let now = instant("Europe/Berlin", 2026, 7, 15, 12)
        #expect(city("Europe/London").dayOffset(from: now, for: now, referenceTimeZone: berlin) == 0)
    }

    @Test("counts from today, not from the scrubbed time")
    func scrubbedIntoTomorrow() {
        let now = instant("Europe/Berlin", 2026, 7, 31, 20)
        let scrubbed = instant("Europe/Berlin", 2026, 7, 31, 23, 55)
        // 23:55 in Berlin is 06:55 on Aug 1 in Tokyo.
        #expect(city("Asia/Tokyo").dayOffset(from: now, for: scrubbed, referenceTimeZone: berlin) == 1)
    }

    @Test("spans the full 26-hour spread between UTC-10 and UTC+14")
    func widestSpread() {
        let now = instant("Pacific/Honolulu", 2026, 2, 28, 12)
        let honolulu = TimeZone(identifier: "Pacific/Honolulu")!
        #expect(city("Pacific/Kiritimati").dayOffset(from: now, for: now, referenceTimeZone: honolulu) == 1)
    }
}

@Suite("Projection: the scrubber's wall-clock time")
struct ProjectionTests {

    private func calendar(_ zone: String) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: zone)!
        return calendar
    }

    private func wallClock(_ date: Date, _ calendar: Calendar) -> (Int, Int, Int) {
        let parts = calendar.dateComponents([.day, .hour, .minute], from: date)
        return (parts.day!, parts.hour!, parts.minute!)
    }

    @Test("lands on the labelled hour on an ordinary day")
    func ordinaryDay() {
        let cal = calendar("Europe/Berlin")
        let day = instant("Europe/Berlin", 2026, 7, 15, 9)
        let result = TimeZoneStore.projectedTime(on: day, offset: 14.5 * 3600, calendar: cal)
        #expect(wallClock(result, cal) == (15, 14, 30))
    }

    @Test("lands on the labelled hour when clocks go back; 1.0 was an hour early",
          arguments: [("Europe/Berlin", 10, 25), ("America/New_York", 11, 1)])
    func fallBack(zone: String, month: Int, day: Int) {
        let cal = calendar(zone)
        let date = instant(zone, 2026, month, day, 9)
        let result = TimeZoneStore.projectedTime(on: date, offset: 15 * 3600, calendar: cal)
        #expect(wallClock(result, cal) == (day, 15, 0))
    }

    @Test("lands on the labelled hour when clocks go forward; 1.0 was an hour late",
          arguments: [("Europe/Berlin", 3, 29), ("America/New_York", 3, 8)])
    func springForward(zone: String, month: Int, day: Int) {
        let cal = calendar(zone)
        let date = instant(zone, 2026, month, day, 9)
        let result = TimeZoneStore.projectedTime(on: date, offset: 15 * 3600, calendar: cal)
        #expect(wallClock(result, cal) == (day, 15, 0))
    }

    @Test("resolves the skipped 02:30 to the first valid time after it")
    func skippedHour() {
        let cal = calendar("Europe/Berlin")
        let date = instant("Europe/Berlin", 2026, 3, 29, 9)
        let result = TimeZoneStore.projectedTime(on: date, offset: 2.5 * 3600, calendar: cal)
        let (d, h, _) = wallClock(result, cal)
        #expect(d == 29 && h == 3)
    }

    @Test("0 is midnight and 24 is the next midnight")
    func ends() {
        let cal = calendar("Europe/Berlin")
        let date = instant("Europe/Berlin", 2026, 7, 31, 9)
        #expect(wallClock(TimeZoneStore.projectedTime(on: date, offset: 0, calendar: cal), cal) == (31, 0, 0))
        #expect(wallClock(TimeZoneStore.projectedTime(on: date, offset: 24 * 3600, calendar: cal), cal) == (1, 0, 0))
    }
}
