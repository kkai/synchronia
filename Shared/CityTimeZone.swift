import Foundation

struct CityTimeZone: Identifiable, Codable, Equatable {
    let cityName: String
    let timeZoneIdentifier: String
    let isLocal: Bool

    /// Derived from what the row *is*, so it survives a save and reload.
    ///
    /// It used to be `let id = UUID()`, which Codable never decodes: every
    /// launch minted fresh ids for the same cities, so SwiftUI saw a new list
    /// each time and anything keyed on the id (the Mac's selected row) could
    /// not outlive a relaunch. `addCity` refuses duplicates, which keeps this
    /// unique.
    var id: String {
        isLocal ? "local" : "\(timeZoneIdentifier)|\(cityName)"
    }

    /// Stored keys. Data saved by 1.0 also carries an `id` key; it is ignored.
    private enum CodingKeys: String, CodingKey {
        case cityName, timeZoneIdentifier, isLocal
    }

    var timeZone: TimeZone {
        TimeZone(identifier: timeZoneIdentifier) ?? TimeZone.current
    }
    
    /// The zone's short name at `date`, the instant the card shows.
    ///
    /// 1.1 asked for today's abbreviation whatever the strip pointed at, so a
    /// pin across a DST change still said "CEST", and with most locales Tokyo
    /// read "GMT+9" instead of "JST". See `TimeZone.shortName(at:)`.
    func abbreviation(at date: Date) -> String {
        timeZone.shortName(at: date)
    }

    func timeString(for date: Date, format: String = "h:mm") -> String {
        DateFormatter.cached(format: format, timeZone: timeZone).string(from: date)
    }

    /// Only meaningful on a 12-hour clock; the caller decides whether to show it.
    func amPmString(for date: Date) -> String {
        DateFormatter.cached(format: "a", timeZone: timeZone).string(from: date)
    }
    
    /// One sentence for VoiceOver: "Tokyo, 9:35 PM, tomorrow, night". The
    /// local row adds "your time zone". 1.1 read the name, an unlabelled
    /// symbol, the abbreviation, the digits, AM/PM and "+1 DAY" as six stops.
    func spokenDescription(at date: Date, reference: Date,
                           referenceTimeZone: TimeZone = .current,
                           clockStyle: ClockStyle) -> String {
        var format = clockStyle.timeFormat()
        if clockStyle.showsMeridiem() { format += " a" }
        var parts = [cityName, timeString(for: date, format: format)]
        switch dayOffset(from: reference, for: date, referenceTimeZone: referenceTimeZone) {
        case 0: break
        case 1: parts.append("tomorrow")
        case -1: parts.append("yesterday")
        case let days where days > 1: parts.append("\(days) days ahead")
        case let days: parts.append("\(-days) days behind")
        }
        parts.append(isDaytime(for: date) ? "day" : "night")
        if isLocal { parts.append("your time zone") }
        return parts.joined(separator: ", ")
    }

    func isDaytime(for date: Date) -> Bool {
        var calendar = Calendar.current
        calendar.timeZone = timeZone
        let hour = calendar.component(.hour, from: date)
        return hour >= 6 && hour < 20
    }

    /// How many calendar days this city's date at `date` sits from the
    /// reference zone's date at `referenceDate`: the "+1 DAY" badge.
    ///
    /// 1.0 subtracted day-of-month numbers, so Jul 31 against Aug 1 read as
    /// -30 DAY. This compares whole dates instead.
    func dayOffset(from referenceDate: Date, for date: Date,
                   referenceTimeZone: TimeZone = .current) -> Int {
        Self.calendarDay(of: date, in: timeZone)
            - Self.calendarDay(of: referenceDate, in: referenceTimeZone)
    }

    /// A day number for the date `instant` falls on in `zone`, comparable
    /// across zones: the same calendar date gives the same number anywhere.
    private static func calendarDay(of instant: Date, in zone: TimeZone) -> Int {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let parts = calendar.dateComponents([.year, .month, .day], from: instant)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let midnightUTC = calendar.date(from: parts) ?? instant
        return Int((midnightUTC.timeIntervalSince1970 / 86_400).rounded(.down))
    }
}

extension CityTimeZone {
    /// A place to name in shared text and on widgets. The local row is titled
    /// with the zone's long name ("Central European Time"), which reads badly
    /// in a sentence of cities and does not fit a small widget; its
    /// identifier's city ("Berlin") is what people say.
    var placeName: String {
        guard isLocal, let last = timeZoneIdentifier.split(separator: "/").last else { return cityName }
        return last.replacingOccurrences(of: "_", with: " ")
    }
}

extension CityTimeZone {
    /// The device's own row, named after the zone's city: "Europe/Berlin"
    /// reads "Berlin", "America/Argentina/Buenos_Aires" "Buenos Aires".
    ///
    /// 1.0–1.1 used the zone's long name ("Central European Time"), which
    /// clashed with the city names every other row, the share text and the
    /// widgets use. Zones with no city in the identifier (UTC, Etc/GMT+1)
    /// keep the long name.
    static func local(in zone: TimeZone) -> CityTimeZone {
        CityTimeZone(cityName: localName(for: zone), timeZoneIdentifier: zone.identifier, isLocal: true)
    }

    static func localName(for zone: TimeZone) -> String {
        let parts = zone.identifier.split(separator: "/")
        if parts.count > 1, parts.first != "Etc", let last = parts.last {
            return last.replacingOccurrences(of: "_", with: " ")
        }
        return zone.localizedName(for: .generic, locale: .current) ?? zone.identifier
    }
}

extension CityTimeZone {
    /// How far this city's clock runs from `reference` at `date`: "+8h",
    /// "-9h", "+4½h", "+5¾h". Nil when the two read the same, and for the
    /// local row (which is the reference). Shown beside the zone name on the
    /// wide layouts, where the band already says what the hour means.
    func offsetLabel(from reference: TimeZone, at date: Date) -> String? {
        guard !isLocal else { return nil }
        let seconds = timeZone.secondsFromGMT(for: date) - reference.secondsFromGMT(for: date)
        guard seconds != 0 else { return nil }
        let quarters = abs(seconds) / 900
        let hours = quarters / 4
        let fraction = ["", "¼", "½", "¾"][quarters % 4]
        let whole = hours == 0 && !fraction.isEmpty ? "" : "\(hours)"
        return (seconds > 0 ? "+" : "-") + whole + fraction + "h"
    }
}
