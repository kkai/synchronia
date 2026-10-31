import Foundation
import Testing
@testable import Synchrona

@Suite("Share snapshot")
struct SnapshotTests {
    private let enUS = Locale(identifier: "en_US")

    private func instant(_ zone: String, _ y: Int, _ mo: Int, _ d: Int, _ h: Int, _ mi: Int = 0) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: zone)!
        return calendar.date(from: DateComponents(year: y, month: mo, day: d, hour: h, minute: mi))!
    }

    private let cities = [
        CityTimeZone(cityName: "New York", timeZoneIdentifier: "America/New_York", isLocal: false),
        CityTimeZone(cityName: "Central European Time", timeZoneIdentifier: "Europe/Berlin", isLocal: true),
        CityTimeZone(cityName: "Tokyo", timeZoneIdentifier: "Asia/Tokyo", isLocal: false),
    ]

    @Test("your city first, named as a city; the other day's weekday shown")
    func twentyFourHour() {
        // Friday 6 Nov 2026, 16:00 in Berlin: Tokyo is already on Saturday.
        let moment = instant("Europe/Berlin", 2026, 11, 6, 16)
        let text = TimeSnapshot.text(for: cities, at: moment, now: moment,
                                     clockStyle: .twentyFourHour, locale: enUS)
        #expect(text == "16:00 CET (Berlin) = 10:00 EST (New York) = 00:00 JST (Tokyo, Sat)")
    }

    @Test("a 12-hour clock writes AM and PM")
    func twelveHour() {
        let moment = instant("Europe/Berlin", 2026, 11, 6, 16)
        let text = TimeSnapshot.text(for: cities, at: moment, now: moment,
                                     clockStyle: .twelveHour, locale: enUS)
        #expect(text == "4:00 PM CET (Berlin) = 10:00 AM EST (New York) = 12:00 AM JST (Tokyo, Sat)")
    }

    @Test("a moment on another day than today names your weekday too")
    func otherDay() {
        let now = instant("Europe/Berlin", 2026, 11, 6, 9)
        let moment = instant("Europe/Berlin", 2026, 11, 7, 9)
        let text = TimeSnapshot.text(for: Array(cities.prefix(2)), at: moment, now: now,
                                     clockStyle: .twentyFourHour, locale: enUS)
        #expect(text == "09:00 CET (Berlin, Sat) = 03:00 EST (New York)")
    }

    @Test("the store shares what the cards show")
    @MainActor
    func fromStore() {
        let suite = "SynchronaTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        let moment = instant("Europe/Berlin", 2026, 11, 6, 16)
        let store = TimeZoneStore(userDefaults: defaults, arguments: [],
                                  currentTimeZone: { TimeZone(identifier: "Europe/Berlin")! },
                                  clock: { moment })
        store.addCity(cities[2])
        #expect(store.snapshotText(clockStyle: .twentyFourHour).hasSuffix("(Tokyo, Sat)"))
        defaults.removePersistentDomain(forName: suite)
    }
}
