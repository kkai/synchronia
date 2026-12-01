import Foundation
import Testing
@testable import Synchrona

@Suite("Reading a time out of text")
struct TimeParserTests {
    private let berlin = TimeZone(identifier: "Europe/Berlin")!
    /// Wednesday 4 March 2026, 12:00 in Berlin.
    private let now = ISO8601DateFormatter().date(from: "2026-03-04T11:00:00Z")!

    private func parse(_ text: String, bare: Bool = false) -> ParsedTime? {
        TimeParser.parse(text, now: now, localZone: berlin, allowsBareHour: bare)
    }

    /// Wall-clock reading of the result in its own zone.
    private func wall(_ p: ParsedTime?, in zone: TimeZone? = nil) -> String {
        guard let p else { return "nil" }
        return DateFormatter.cached(format: "EEE HH:mm", timeZone: zone ?? p.timeZone,
                                    locale: Locale(identifier: "en_US_POSIX")).string(from: p.instant)
    }

    @Test("abbreviation, weekday and 12-hour time")
    func pstTuesday() {
        let p = parse("Can we do 3pm PST Tuesday?")
        #expect(p?.zoneLabel == "PST")
        #expect(p?.timeZone.identifier == "America/Los_Angeles")
        #expect(wall(p) == "Tue 15:00")
        // Next Tuesday is 10 March: the US has changed clocks, Europe not
        // yet, so Pacific is 8 hours behind Berlin that day, not 9.
        #expect(wall(p, in: berlin) == "Tue 23:00")
    }

    @Test("PST in summer means the Los Angeles clock, not UTC−8")
    func pstInSummer() {
        let summer = ISO8601DateFormatter().date(from: "2026-07-01T10:00:00Z")!
        let p = TimeParser.parse("10am PST", now: summer, localZone: berlin)
        #expect(DateFormatter.cached(format: "HH:mm", timeZone: berlin).string(from: p!.instant) == "19:00")
    }

    @Test("24-hour times with a city")
    func city() {
        let p = parse("Standup 09:30 Tokyo")
        #expect(p?.zoneLabel == "Tokyo")
        #expect(wall(p) == "Wed 09:30")
    }

    @Test("offsets")
    func offsets() {
        #expect(parse("14:00 UTC+2")?.timeZone.secondsFromGMT() == 7200)
        #expect(parse("14:00 GMT -05:30")?.timeZone.secondsFromGMT() == -(5 * 3600 + 1800))
        #expect(parse("14:00 UTC+2")?.zoneLabel == "UTC+2")
        #expect(wall(parse("noon UTC")) == "Wed 12:00")
    }

    @Test("no zone means yours")
    func local() {
        let p = parse("lunch at 12:15")
        #expect(p?.zoneLabel == nil)
        #expect(p?.timeZone.identifier == "Europe/Berlin")
        #expect(wall(p) == "Wed 12:15")
    }

    @Test("forms of 12-hour time", arguments: [
        ("3pm", "15:00"), ("3 PM", "15:00"), ("3 p.m.", "15:00"), ("3p", "15:00"),
        ("11:30am", "11:30"), ("12am", "00:00"), ("12pm", "12:00"), ("9.15pm", "21:15"),
    ])
    func twelveHour(text: String, expected: String) {
        #expect(DateFormatter.cached(format: "HH:mm", timeZone: berlin).string(from: parse(text)!.instant) == expected)
    }

    @Test("days: tomorrow, dates, ISO")
    func days() {
        #expect(wall(parse("tomorrow 8:00")) == "Thu 08:00")
        #expect(wall(parse("Mar 10 at 4pm")) == "Tue 16:00")
        #expect(wall(parse("10 March 16:00")) == "Tue 16:00")
        #expect(wall(parse("2026-03-06 07:45")) == "Fri 07:45")
        #expect(wall(parse("Sat 10am")) == "Sat 10:00")
    }

    @Test("not times")
    func notTimes() {
        #expect(parse("see you soon") == nil)
        #expect(parse("room 15") == nil)
        #expect(parse("11.12.2026") == nil)
        #expect(parse("et puis 15") == nil)
    }

    @Test("lowercase words are not zones: 'et' is French, 'Casey' a name")
    func falseZones() {
        #expect(parse("et 15:00")?.zoneLabel == nil)
        #expect(parse("call Casey at 3pm")?.zoneLabel == nil)
    }

    @Test("typed on its own, a bare hour counts")
    func bareHour() {
        #expect(wall(parse("15", bare: true)) == "Wed 15:00")
        #expect(wall(parse("9 tokyo", bare: true)) == "Wed 09:00")
        #expect(parse("15") == nil)
    }

    @Test("a spring-forward gap lands on the first real minute")
    func springGap() {
        let p = parse("2026-03-29 02:30")
        #expect(DateFormatter.cached(format: "HH:mm", timeZone: berlin).string(from: p!.instant) == "03:30"
                || DateFormatter.cached(format: "HH:mm", timeZone: berlin).string(from: p!.instant) == "03:00")
    }

    @Test("the line shown after a paste")
    func conversionLine() {
        let line = TimeZoneStore.conversionLine(parse("3pm PST Tuesday")!, now: now, localZone: berlin,
                                                clockStyle: .twentyFourHour)
        #expect(line == "Tue 15:00 PST is Tue 23:00 here")
        #expect(TimeZoneStore.conversionLine(parse("12:15")!, now: now, localZone: berlin,
                                             clockStyle: .twentyFourHour) == "Pinned at 12:15")
    }
}

@Suite("Widget arrows")
struct WidgetShiftTests {
    private let defaults: UserDefaults = {
        let suite = "SynchronaTests.\(UUID().uuidString)"
        let d = UserDefaults(suiteName: suite)!
        d.removePersistentDomain(forName: suite)
        return d
    }()
    private let start = Date(timeIntervalSince1970: 1_800_000_000)

    @Test("arrows add up and lapse after a quarter hour")
    func lapse() {
        WidgetShift.shift(by: 1, now: start, defaults: defaults)
        WidgetShift.shift(by: 1, now: start, defaults: defaults)
        #expect(WidgetShift.hours(at: start, defaults: defaults) == 2)
        #expect(WidgetShift.hours(at: start.addingTimeInterval(14 * 60), defaults: defaults) == 2)
        #expect(WidgetShift.hours(at: start.addingTimeInterval(15 * 60), defaults: defaults) == 0)
        #expect(WidgetShift.hours(at: start.addingTimeInterval(-30), defaults: defaults) == 2,
                "the timeline's entry for the minute the tap fell in")
    }

    @Test("a tap after a lapse starts from zero, and the shift is capped")
    func afterLapse() {
        WidgetShift.shift(by: 3, now: start, defaults: defaults)
        WidgetShift.shift(by: -1, now: start.addingTimeInterval(3600), defaults: defaults)
        #expect(WidgetShift.hours(at: start.addingTimeInterval(3600), defaults: defaults) == -1)
        for _ in 0..<30 { WidgetShift.shift(by: 1, now: start, defaults: defaults) }
        #expect(WidgetShift.hours(at: start, defaults: defaults) == WidgetShift.limit)
    }

    @Test("reset and labels")
    func reset() {
        WidgetShift.shift(by: 2, now: start, defaults: defaults)
        WidgetShift.reset(defaults: defaults)
        #expect(WidgetShift.hours(at: start, defaults: defaults) == 0)
        #expect(WidgetShift.label(2) == "+2h")
        #expect(WidgetShift.label(-3) == "\u{2212}3h")
        #expect(WidgetShift.label(0) == nil)
    }
}
