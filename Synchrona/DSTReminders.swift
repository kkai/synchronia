import Foundation
import UserNotifications

/// Opt-in notifications the day before a clock change moves a gap.
///
/// Rebuilt from scratch every time (launch, return to the app, a change to
/// the list or the setting): pending requests with our prefix are removed and
/// the next sixty days are scheduled again. Cheap, and it can never leave a
/// reminder behind for a city that is gone.
enum DSTReminders {
    static let prefix = "dst-"
    static let horizon: TimeInterval = 60 * 86_400
    /// Morning of the day before, your time.
    static let hour = 9

    struct Planned: Equatable {
        let id: String
        let fire: Date
        let title: String
        let body: String
    }

    static func plan(cities: [CityTimeZone], local: TimeZone, now: Date) -> [Planned] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = local
        var planned: [Planned] = []
        for city in cities where !city.isLocal {
            for notice in DSTNotice.all(city: city.timeZone, local: local, after: now, within: horizon) {
                let dayBefore = calendar.date(byAdding: .day, value: -1,
                                              to: calendar.startOfDay(for: notice.transition))
                guard let dayBefore,
                      let fire = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: dayBefore),
                      fire > now else { continue }
                planned.append(Planned(
                    id: "\(prefix)\(city.id)-\(Int(notice.transition.timeIntervalSince1970))",
                    fire: fire,
                    title: "Clocks change \(notice.day(relativeTo: fire))",
                    body: notice.sentence(cityName: city.cityName, relativeTo: fire)))
            }
        }
        // The system keeps 64 pending requests per app; the soonest matter most.
        return Array(planned.sorted { $0.fire < $1.fire }.prefix(48))
    }

    static func reschedule(cities: [CityTimeZone], enabled: Bool,
                           local: TimeZone = .current, now: Date = .now) async {
        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests()
        center.removePendingNotificationRequests(
            withIdentifiers: pending.map(\.identifier).filter { $0.hasPrefix(prefix) })
        guard enabled else { return }
        let settings = await center.notificationSettings()
        guard settings.authorizationStatus == .authorized
                || settings.authorizationStatus == .provisional else { return }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = local
        for item in plan(cities: cities, local: local, now: now) {
            let content = UNMutableNotificationContent()
            content.title = item.title
            content.body = item.body
            let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: item.fire)
            let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
            try? await center.add(UNNotificationRequest(identifier: item.id, content: content, trigger: trigger))
        }
    }

    /// Asks once; false if the person declined now or earlier.
    static func requestPermission() async -> Bool {
        let center = UNUserNotificationCenter.current()
        let status = await center.notificationSettings().authorizationStatus
        switch status {
        case .authorized, .provisional: return true
        case .denied: return false
        default: return (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
        }
    }
}
