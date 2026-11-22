import Foundation

/// Where a preference is stored, and the one place that name is spelled.
enum Preference {
    static let clockStyle = "clockStyle"
    /// Mac: show the menu bar item.
    static let showsMenuBarExtra = "showsMenuBarExtra"
    /// Mac: the city the menu bar item shows beside local time (a city id).
    static let menuBarCityID = "menuBarCityID"
}

/// How times are written.
///
/// The app hardcoded `"h:mm"`, which forced a 12-hour clock on everyone
/// regardless of their system's 24-Hour Time setting — so in most of the world
/// it disagreed with every other clock on the machine, and on the Mac it
/// disagreed with its own 0–24 strip. `.system` follows the locale, which is
/// what it should always have done.
enum ClockStyle: String, CaseIterable, Identifiable {
    case system
    case twelveHour
    case twentyFourHour

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: "Follow system"
        case .twelveHour: "12-hour"
        case .twentyFourHour: "24-hour"
        }
    }

    /// `j` is the locale's preferred hour field: it resolves to `H` where the
    /// region uses a 24-hour clock and `h` where it does not.
    func timeFormat(locale: Locale = .current) -> String {
        switch self {
        case .twelveHour: "h:mm"
        case .twentyFourHour: "HH:mm"
        case .system:
            // A 12-hour locale's "jmm" comes back with its AM/PM ("h:mm a",
            // "a h:mm"). Every caller adds the meridiem itself when
            // `showsMeridiem`, so keep it out of here or it shows twice
            // ("2:20 PM PM", shipped in 1.2 and 1.3).
            (DateFormatter.dateFormat(fromTemplate: "jmm", options: 0, locale: locale) ?? "h:mm")
                .replacingOccurrences(of: "a", with: "")
                .trimmingCharacters(in: .whitespaces)
        }
    }

    /// The stored choice, for code that is not a view (menu commands).
    static var current: ClockStyle {
        UserDefaults.synchrona.string(forKey: Preference.clockStyle)
            .flatMap(ClockStyle.init(rawValue:)) ?? .system
    }

    /// Whether an AM/PM label is needed alongside the time.
    func showsMeridiem(locale: Locale = .current) -> Bool {
        timeFormat(locale: locale).contains("h")
    }
}
