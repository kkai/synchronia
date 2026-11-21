import Foundation
import SwiftUI
import Testing
@testable import Synchrona

private func instant(_ zone: String, _ y: Int, _ mo: Int, _ d: Int, _ h: Int, _ mi: Int = 0) -> Date {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: zone)!
    return calendar.date(from: DateComponents(year: y, month: mo, day: d, hour: h, minute: mi))!
}

private let berlinZone = TimeZone(identifier: "Europe/Berlin")!

@Suite("Layout by window (iPhone Duo)")
struct LedgerLayoutTests {

    @Test("compact windows keep the 1.3 ledger: iPhone, Duo outer display")
    func compact() {
        #expect(LedgerLayout.resolve(isRegularWidth: false, size: CGSize(width: 466, height: 678)) == .ledger)
        // Even wider than tall: a compact window never gets the planner.
        #expect(LedgerLayout.resolve(isRegularWidth: false, size: CGSize(width: 678, height: 466)) == .ledger)
    }

    @Test("regular and taller than wide: bands; wider than tall: the planner")
    func regular() {
        #expect(LedgerLayout.resolve(isRegularWidth: true, size: CGSize(width: 669, height: 951)) == .bands)
        #expect(LedgerLayout.resolve(isRegularWidth: true, size: CGSize(width: 951, height: 669)) == .planner)
        #expect(LedgerLayout.resolve(isRegularWidth: true, size: CGSize(width: 1194, height: 834)) == .planner)
    }

    @Test("before the first measurement the ledger shows, not an empty planner")
    func unmeasured() {
        #expect(LedgerLayout.resolve(isRegularWidth: true, size: .zero) == .ledger)
        #expect(LedgerLayout.resolve(isRegularWidth: false, size: CGSize(width: 951, height: 669)) == .ledger)
    }
}

@Suite("Day band")
struct DayBandTests {

    @Test("local hour carries the minutes")
    func localHour() {
        let date = instant("Europe/Berlin", 2026, 11, 21, 14, 30)
        #expect(DayBand.localHour(in: berlinZone, at: date) == 14.5)
        #expect(DayBand.localHour(in: TimeZone(identifier: "Asia/Tokyo")!, at: date) == 22.5)
        #expect(DayBand.localHour(in: TimeZone(identifier: "Asia/Kolkata")!, at: date) == 19.0)
    }

    @Test("hours fold into one day either way")
    func normalized() {
        #expect(DayBand.normalizedHour(26) == 2)
        #expect(DayBand.normalizedHour(-3) == 21)
        #expect(DayBand.normalizedHour(24) == 0)
        #expect(DayBand.normalizedHour(13.25) == 13.25)
    }

    @Test("a city's noon on a band that starts at its 8:00 sits at one sixth")
    func position() {
        #expect(DayBand.position(ofCityHour: 12, startHour: 8) == 4.0 / 24)
        #expect(DayBand.position(ofCityHour: 6, startHour: 8) == 22.0 / 24)
        #expect(DayBand.position(ofCityHour: 12, startHour: 0) == 0.5)
    }

    @Test("planner bands start at the city's hour at your midnight")
    func plannerStart() {
        // Berlin's midnight on 21 November is 08:00 in Tokyo, 15:00 the day
        // before in San Francisco, 04:30 in Bengaluru.
        let midnight = TimeZoneStore.projectedTime(on: instant("Europe/Berlin", 2026, 11, 21, 14, 20),
                                                   offset: 0,
                                                   calendar: { var c = Calendar(identifier: .gregorian); c.timeZone = berlinZone; return c }())
        #expect(DayBand.localHour(in: TimeZone(identifier: "Asia/Tokyo")!, at: midnight) == 8)
        #expect(DayBand.localHour(in: TimeZone(identifier: "America/Los_Angeles")!, at: midnight) == 15)
        #expect(DayBand.localHour(in: TimeZone(identifier: "Asia/Kolkata")!, at: midnight) == 4.5)
    }
}

@Suite("Offset labels")
struct OffsetLabelTests {

    private func city(_ zone: String, local: Bool = false) -> CityTimeZone {
        CityTimeZone(cityName: zone, timeZoneIdentifier: zone, isLocal: local)
    }

    @Test("whole, half and quarter hours, ahead and behind")
    func labels() {
        let date = instant("Europe/Berlin", 2026, 11, 21, 14, 20)
        #expect(city("Asia/Tokyo").offsetLabel(from: berlinZone, at: date) == "+8h")
        #expect(city("America/Los_Angeles").offsetLabel(from: berlinZone, at: date) == "-9h")
        #expect(city("Asia/Kolkata").offsetLabel(from: berlinZone, at: date) == "+4½h")
        #expect(city("Asia/Kathmandu").offsetLabel(from: berlinZone, at: date) == "+4¾h")
        #expect(city("Europe/London").offsetLabel(from: berlinZone, at: date) == "-1h")
    }

    @Test("none for the same clock or the local row")
    func none() {
        let date = instant("Europe/Berlin", 2026, 11, 21, 14, 20)
        #expect(city("Europe/Paris").offsetLabel(from: berlinZone, at: date) == nil)
        #expect(city("Asia/Tokyo", local: true).offsetLabel(from: berlinZone, at: date) == nil)
    }

    @Test("follows daylight saving at the instant")
    func dst() {
        // New York is 6 h behind Berlin in winter, but only 5 h in the
        // weeks when Europe has changed back and the US has not.
        let ny = city("America/New_York")
        #expect(ny.offsetLabel(from: berlinZone, at: instant("Europe/Berlin", 2026, 1, 15, 12)) == "-6h")
        #expect(ny.offsetLabel(from: berlinZone, at: instant("Europe/Berlin", 2026, 10, 28, 12)) == "-5h")
    }
}
