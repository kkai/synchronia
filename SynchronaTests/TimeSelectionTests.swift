import Foundation
import Testing
@testable import Synchrona

/// A clock the test can move.
private final class FakeClock: @unchecked Sendable {
    var now: Date
    init(_ now: Date) { self.now = now }
}

@Suite("Following now and pinning")
@MainActor
struct TimeSelectionTests {
    private let defaults: UserDefaults
    private let zone = TimeZone(identifier: "Europe/Berlin")!
    private var calendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = zone
        return cal
    }

    init() {
        let suite = "SynchronaTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
    }

    private func instant(_ d: Int, _ h: Int, _ mi: Int, _ s: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 10, day: d, hour: h, minute: mi, second: s))!
    }

    private func makeStore(_ clock: FakeClock) -> TimeZoneStore {
        let cal = calendar
        let zone = zone
        return TimeZoneStore(userDefaults: defaults, arguments: [],
                             currentTimeZone: { zone },
                             clock: { clock.now },
                             calendar: { cal })
    }

    private func wallClock(_ date: Date) -> (day: Int, hour: Int, minute: Int) {
        let c = calendar.dateComponents([.day, .hour, .minute], from: date)
        return (c.day!, c.hour!, c.minute!)
    }

    @Test("opened at 14:37 the cards say 14:37; 1.1 said 14:00 forever")
    func launchShowsCurrentMinute() {
        let clock = FakeClock(instant(30, 14, 37, 20))
        let store = makeStore(clock)
        #expect(store.isFollowingNow)
        #expect(wallClock(store.projectedTime) == (30, 14, 37))
        #expect(store.timeOffset == 14 * 3600 + 37 * 60)
    }

    @Test("following now advances with the clock, across midnight too")
    func followsTheClock() {
        let clock = FakeClock(instant(30, 14, 37))
        let store = makeStore(clock)

        clock.now = instant(30, 14, 38)
        store.tick()
        #expect(wallClock(store.projectedTime) == (30, 14, 38))

        clock.now = instant(31, 0, 5)
        store.tick()
        #expect(wallClock(store.projectedTime) == (31, 0, 5))
        #expect(store.timeOffset == 5 * 60)
    }

    @Test("scrubbing pins, and a pin survives minute ticks")
    func pinSurvivesTicks() {
        let clock = FakeClock(instant(30, 14, 37))
        let store = makeStore(clock)

        store.timeOffset = 16 * 3600
        #expect(!store.isFollowingNow)
        #expect(wallClock(store.projectedTime) == (30, 16, 0))

        clock.now = instant(30, 14, 52)
        store.tick()
        #expect(wallClock(store.projectedTime) == (30, 16, 0))
        #expect(store.timeOffset == 16 * 3600)
    }

    @Test("a pin left at 23:00 stays on its day after midnight")
    func pinKeepsItsDay() {
        let clock = FakeClock(instant(30, 22, 10))
        let store = makeStore(clock)
        store.timeOffset = 23 * 3600

        clock.now = instant(31, 0, 30)
        store.tick()
        #expect(wallClock(store.projectedTime) == (30, 23, 0))

        // Scrubbing again moves within the pinned day rather than jumping.
        store.timeOffset = 22 * 3600
        #expect(wallClock(store.projectedTime) == (30, 22, 0))
    }

    @Test("Now returns to the current minute and follows it again")
    func jumpToNowFollows() {
        let clock = FakeClock(instant(30, 14, 37))
        let store = makeStore(clock)
        store.timeOffset = 9 * 3600

        clock.now = instant(30, 15, 2)
        store.jumpToNow()
        #expect(store.isFollowingNow)
        #expect(wallClock(store.projectedTime) == (30, 15, 2))

        clock.now = instant(30, 15, 3)
        store.tick()
        #expect(wallClock(store.projectedTime) == (30, 15, 3))
    }

    @Test("the scrubber is clamped to the 0-24 strip")
    func pinIsClamped() {
        let store = makeStore(FakeClock(instant(30, 12, 0)))
        store.timeOffset = 30 * 3600
        #expect(store.timeOffset == 24 * 3600)
        store.timeOffset = -60
        #expect(store.timeOffset == 0)
    }
}
