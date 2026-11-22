import Foundation
import Testing
@testable import Synchrona

private func instant(_ zone: String, _ y: Int, _ mo: Int, _ d: Int, _ h: Int, _ mi: Int = 0) -> Date {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: zone)!
    return calendar.date(from: DateComponents(year: y, month: mo, day: d, hour: h, minute: mi))!
}

private let enUS = Locale(identifier: "en_US")

@Suite("Zone abbreviations")
struct AbbreviationTests {

    @Test("named for the projected instant, not today: a summer pin says CEST")
    func projectedInstant() {
        let berlin = CityTimeZone(cityName: "Berlin", timeZoneIdentifier: "Europe/Berlin", isLocal: false)
        let winter = instant("Europe/Berlin", 2026, 1, 15, 12)
        let summer = instant("Europe/Berlin", 2026, 7, 15, 12)
        #expect(berlin.timeZone.shortName(at: winter, locale: enUS) == "CET")
        #expect(berlin.timeZone.shortName(at: summer, locale: enUS) == "CEST")
        #expect(berlin.abbreviation(at: winter) != berlin.abbreviation(at: summer))
    }

    @Test("New York flips EST/EDT with the instant")
    func newYork() {
        let zone = TimeZone(identifier: "America/New_York")!
        #expect(zone.shortName(at: instant("America/New_York", 2026, 1, 15, 12), locale: enUS) == "EST")
        #expect(zone.shortName(at: instant("America/New_York", 2026, 7, 15, 12), locale: enUS) == "EDT")
    }

    @Test("letters where a locale only offers an offset",
          arguments: [("Asia/Tokyo", "JST"), ("Asia/Kolkata", "IST"),
                      ("Asia/Seoul", "KST"), ("Asia/Singapore", "SGT")])
    func readableNames(identifier: String, expected: String) {
        let zone = TimeZone(identifier: identifier)!
        #expect(zone.shortName(at: instant(identifier, 2026, 1, 15, 12), locale: enUS) == expected)
        #expect(zone.shortName(at: instant(identifier, 2026, 1, 15, 12),
                               locale: Locale(identifier: "de_DE")) == expected)
    }

    @Test("a zone nobody abbreviates keeps its offset")
    func fallsBackToOffset() {
        let zone = TimeZone(identifier: "Asia/Kathmandu")!
        #expect(zone.shortName(at: instant("Asia/Kathmandu", 2026, 1, 15, 12), locale: enUS)
                    .hasPrefix("GMT+5"))
    }

    @Test("GMT counts as a name; GMT+9 does not")
    func letterAbbreviation() {
        #expect(TimeZone.isLetterAbbreviation("GMT"))
        #expect(TimeZone.isLetterAbbreviation("JST"))
        #expect(!TimeZone.isLetterAbbreviation("GMT+9"))
        #expect(!TimeZone.isLetterAbbreviation("UTC-3"))
        #expect(!TimeZone.isLetterAbbreviation(""))
    }
}

@Suite("Strip labels")
struct StripLabelTests {

    @Test("a 24-hour clock labels every hour 0…24")
    func twentyFour() {
        let labels = (0...24).map { TimeSlider.hourLabel($0, twelveHour: false) }
        #expect(labels == (0...24).map { "\($0)" })
    }

    @Test("a 12-hour clock labels every third hour as 12a 3a … 9p 12a")
    func twelve() {
        let labels = (0...24).compactMap { TimeSlider.hourLabel($0, twelveHour: true) }
        #expect(labels == ["12a", "3a", "6a", "9a", "12p", "3p", "6p", "9p", "12a"])
        #expect(TimeSlider.hourLabel(1, twelveHour: true) == nil)
    }

    @Test("the Mac thins 24-hour labels to every other hour")
    func thinned() {
        #expect(TimeSlider.hourLabel(2, twelveHour: false, every: 2) == "2")
        #expect(TimeSlider.hourLabel(3, twelveHour: false, every: 2) == nil)
    }

    @Test("the cursor badge follows the clock style")
    func clockText() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = enUS
        #expect(TimeSlider.clockText(offset: 17 * 3600 + 35 * 60, twelveHour: false) == "17:35")
        #expect(TimeSlider.clockText(offset: 17 * 3600 + 35 * 60, twelveHour: true,
                                     calendar: calendar) == "5:35 PM")
        #expect(TimeSlider.clockText(offset: 0, twelveHour: true, calendar: calendar) == "12:00 AM")
    }
}

@Suite("Spoken descriptions")
struct SpokenTests {

    @Test("a card reads as one sentence: city, time, day, night")
    func card() {
        let tokyo = CityTimeZone(cityName: "Tokyo", timeZoneIdentifier: "Asia/Tokyo", isLocal: false)
        let berlinEvening = instant("Europe/Berlin", 2026, 10, 30, 22, 35)
        let text = tokyo.spokenDescription(at: berlinEvening, reference: berlinEvening,
                                           referenceTimeZone: TimeZone(identifier: "Europe/Berlin")!,
                                           clockStyle: .twentyFourHour)
        #expect(text == "Tokyo, 06:35, tomorrow, day")
    }

    @Test("the local row says it is yours")
    func local() {
        let here = CityTimeZone(cityName: "Berlin", timeZoneIdentifier: "Europe/Berlin", isLocal: true)
        let night = instant("Europe/Berlin", 2026, 10, 30, 23, 0)
        let text = here.spokenDescription(at: night, reference: night,
                                          referenceTimeZone: here.timeZone,
                                          clockStyle: .twentyFourHour)
        #expect(text == "Berlin, 23:00, night, your time zone")
    }

    @Test("relative to now, in hours and minutes",
          arguments: [(10_800, "3 hours ahead of now"),
                      (-3_600, "1 hour behind now"),
                      (9_000, "2 hours 30 minutes ahead of now"),
                      (300, "5 minutes ahead of now")] as [(TimeInterval, String)])
    func relative(delta: TimeInterval, expected: String) {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        #expect(TimeZoneStore.relativeDescription(from: now, to: now + delta) == expected)
    }

    @Test("no relative phrase at now")
    func atNow() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        #expect(TimeZoneStore.relativeDescription(from: now, to: now) == nil)
    }
}

@Suite("Clock style")
struct ClockStyleTests {
    /// "Follow system" in a 12-hour locale drew "2:20 PM PM": the template
    /// carried the AM/PM and every caller added its own.
    @Test(arguments: ["en_US", "en_US@rg=dezzzz", "ko_KR", "de_DE", "ja_JP"])
    func systemFormatCarriesNoMeridiem(_ id: String) {
        let locale = Locale(identifier: id)
        let format = ClockStyle.system.timeFormat(locale: locale)
        #expect(!format.contains("a"))
        #expect(format == format.trimmingCharacters(in: .whitespaces))
        let date = instant("UTC", 2026, 11, 22, 14, 20)
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.dateFormat = ClockStyle.system.showsMeridiem(locale: locale) ? format + " a" : format
        let text = formatter.string(from: date)
        let pm = formatter.pmSymbol ?? "PM"
        #expect(text.components(separatedBy: pm).count <= 2, "\(id): \(text)")
    }
}
