import Foundation

/// A clock change in the coming days that moves the gap between a city and you.
///
/// "New York changes clocks Sunday: your gap goes from 6h to 5h." Most world
/// clocks get the arithmetic right and still surprise people, because nothing
/// says the gap is about to change. Europe and North America change on
/// different weekends, the southern hemisphere the other way round, so for a
/// few weeks a year the gap everybody remembers is wrong.
struct DSTNotice: Equatable, Sendable {
    enum Mover: Equatable, Sendable {
        /// The city's clocks change, yours don't.
        case city
        /// Yours change, the city's don't.
        case you
        /// Both change at the same instant, by different amounts.
        case both
    }

    let transition: Date
    let mover: Mover
    /// City minus you, in seconds, just before and just after the change.
    let gapBefore: Int
    let gapAfter: Int
    /// Whose calendar names the day: the zone that changes (yours if both).
    let dayZone: TimeZone

    /// A week: far enough ahead to plan a call around, near enough that a
    /// weekday name is unambiguous.
    static let window: TimeInterval = 7 * 86_400

    /// The next change within `window` of `now` that alters the gap, or nil.
    /// A change both zones make together (same rules) is skipped: the gap
    /// stays as it is, so there is nothing to warn about.
    static func upcoming(city: TimeZone, local: TimeZone, after now: Date,
                         within window: TimeInterval = window) -> DSTNotice? {
        guard city.identifier != local.identifier else { return nil }
        let end = now.addingTimeInterval(window)
        var instants: [Date] = []
        for zone in [city, local] {
            var cursor = now
            // Two per zone covers a pair of changes inside one window.
            for _ in 0..<2 {
                guard let next = zone.nextDaylightSavingTimeTransition(after: cursor),
                      next <= end else { break }
                instants.append(next)
                cursor = next.addingTimeInterval(1)
            }
        }
        for instant in Set(instants).sorted() {
            let before = instant.addingTimeInterval(-1)
            let after = instant.addingTimeInterval(1)
            let gapBefore = city.secondsFromGMT(for: before) - local.secondsFromGMT(for: before)
            let gapAfter = city.secondsFromGMT(for: after) - local.secondsFromGMT(for: after)
            guard gapBefore != gapAfter else { continue }
            let cityMoves = city.secondsFromGMT(for: before) != city.secondsFromGMT(for: after)
            let youMove = local.secondsFromGMT(for: before) != local.secondsFromGMT(for: after)
            let mover: Mover = cityMoves && youMove ? .both : (cityMoves ? .city : .you)
            return DSTNotice(transition: instant, mover: mover, gapBefore: gapBefore,
                             gapAfter: gapAfter, dayZone: mover == .city ? city : local)
        }
        return nil
    }

    /// Every gap-changing change within `horizon`, oldest first; for the
    /// reminders, which look further ahead than the cards.
    static func all(city: TimeZone, local: TimeZone, after now: Date,
                    within horizon: TimeInterval) -> [DSTNotice] {
        var found: [DSTNotice] = []
        var cursor = now
        let end = now.addingTimeInterval(horizon)
        while found.count < 6, cursor < end,
              let next = upcoming(city: city, local: local, after: cursor,
                                  within: end.timeIntervalSince(cursor)) {
            found.append(next)
            cursor = next.transition.addingTimeInterval(1)
        }
        return found
    }

    // MARK: Words

    /// "Sunday", "tomorrow", "today", "next Sunday", in the changing zone's
    /// own calendar: Sydney changes on Sunday morning even while it is still
    /// Saturday in Berlin, and Sunday is what the news there says.
    func day(relativeTo now: Date) -> String {
        Self.dayPhrase(for: transition, in: dayZone, relativeTo: now)
    }

    static func dayPhrase(for date: Date, in zone: TimeZone, relativeTo now: Date) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: now),
                                           to: calendar.startOfDay(for: date)).day ?? 0
        let weekday = DateFormatter.cached(format: "EEEE", timeZone: zone,
                                           locale: Locale(identifier: "en_US_POSIX")).string(from: date)
        switch days {
        case ...0: return "today"
        case 1: return "tomorrow"
        case 2...6: return weekday
        default: return "next \(weekday)"
        }
    }

    /// "6h", "5h 30m", "0h": the size of a gap, without its direction.
    static func gapText(_ seconds: Int) -> String {
        let minutes = abs(seconds) / 60
        let hours = minutes / 60, rest = minutes % 60
        return rest == 0 ? "\(hours)h" : "\(hours)h \(rest)m"
    }

    /// The sentence: "New York changes clocks Sunday: your gap goes from 6h to 5h."
    func sentence(cityName: String, relativeTo now: Date) -> String {
        let day = day(relativeTo: now)
        let gaps = "from \(Self.gapText(gapBefore)) to \(Self.gapText(gapAfter))"
        switch mover {
        case .city: return "\(cityName) changes clocks \(day): your gap goes \(gaps)."
        case .you: return "Your clocks change \(day): your gap to \(cityName) goes \(gaps)."
        case .both: return "You and \(cityName) change clocks \(day): your gap goes \(gaps)."
        }
    }

    /// The line on a card: "Clocks change Sunday · gap 6h → 5h".
    func shortLine(relativeTo now: Date) -> String {
        let who = mover == .you ? "Your clocks change" : "Clocks change"
        return "\(who) \(day(relativeTo: now)) · gap \(Self.gapText(gapBefore)) → \(Self.gapText(gapAfter))"
    }
}

/// Your own next clock change, for the local row, which has no gap to itself.
struct ClockChange: Equatable, Sendable {
    let transition: Date
    /// Seconds the clocks move: +3600 forward, -3600 back.
    let shift: Int
    let zone: TimeZone

    static func upcoming(in zone: TimeZone, after now: Date,
                         within window: TimeInterval = DSTNotice.window) -> ClockChange? {
        guard let next = zone.nextDaylightSavingTimeTransition(after: now),
              next <= now.addingTimeInterval(window) else { return nil }
        let shift = zone.secondsFromGMT(for: next.addingTimeInterval(1))
            - zone.secondsFromGMT(for: next.addingTimeInterval(-1))
        guard shift != 0 else { return nil }
        return ClockChange(transition: next, shift: shift, zone: zone)
    }

    /// "Your clocks go back 1h Sunday".
    func line(relativeTo now: Date) -> String {
        let direction = shift > 0 ? "forward" : "back"
        let day = DSTNotice.dayPhrase(for: transition, in: zone, relativeTo: now)
        return "Your clocks go \(direction) \(DSTNotice.gapText(shift)) \(day)"
    }
}
