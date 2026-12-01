import Foundation

/// The hours the list widget's arrows have moved it away from now.
///
/// Kept in the App Group so the widget's buttons (which run as intents in the
/// extension) and its timeline agree. A shift lapses after `lifetime`: a
/// widget left at "+3h" would otherwise keep showing the wrong time to
/// someone glancing at it hours later, which for a clock is worse than useless.
enum WidgetShift {
    static let hoursKey = "widgetShiftHours"
    static let setAtKey = "widgetShiftSetAt"
    static let lifetime: TimeInterval = 15 * 60
    static let limit = 24

    /// The shift in force at `date`; 0 once it has lapsed. Timeline entries
    /// start on the minute, so up to a minute before the tap still counts.
    static func hours(at date: Date, defaults: UserDefaults = .synchrona) -> Int {
        let hours = defaults.integer(forKey: hoursKey)
        guard hours != 0, let setAt = defaults.object(forKey: setAtKey) as? Date,
              date >= setAt.addingTimeInterval(-60),
              date < setAt.addingTimeInterval(lifetime) else { return 0 }
        return hours
    }

    static func shift(by delta: Int, now: Date = .now, defaults: UserDefaults = .synchrona) {
        let next = min(max(hours(at: now, defaults: defaults) + delta, -limit), limit)
        defaults.set(next, forKey: hoursKey)
        defaults.set(now, forKey: setAtKey)
    }

    static func reset(defaults: UserDefaults = .synchrona) {
        defaults.removeObject(forKey: hoursKey)
        defaults.removeObject(forKey: setAtKey)
    }

    /// "+2h", "−1h"; nil at zero.
    static func label(_ hours: Int) -> String? {
        guard hours != 0 else { return nil }
        return hours > 0 ? "+\(hours)h" : "\u{2212}\(-hours)h"
    }
}
