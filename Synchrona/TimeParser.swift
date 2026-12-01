import Foundation

/// A time read out of text: "3pm PST Tuesday", "15:30 Tokyo", "9a".
struct ParsedTime: Equatable {
    let instant: Date
    let timeZone: TimeZone
    /// What named the zone in the text ("PST", "Tokyo", "UTC+2"); nil when
    /// nothing did and the time was read as yours.
    let zoneLabel: String?
}

/// Reads a time, and optionally a zone and a day, out of pasted or typed text.
///
/// Deliberately narrow: it finds one time and the words around it that say
/// where and when, and gives up rather than guess. Zone abbreviations count
/// only in capitals ("ET" yes, "et" no: that is French for "and"), and they
/// name a place's wall clock, not a fixed offset. People write "PST" all
/// summer and mean the time in Los Angeles.
enum TimeParser {
    static func parse(_ text: String, now: Date = .now, localZone: TimeZone = .current,
                      cities: [CityTimeZone] = [], allowsBareHour: Bool = false) -> ParsedTime? {
        var s = normalized(text)

        // Where. Each step blanks what it used, so "UTC+2" is not read as 2:00.
        var zone = localZone
        var label: String?
        if let found = findZone(in: s, cities: cities) {
            zone = found.zone
            label = found.label
            s = blank(found.range, in: s)
        }

        // Which day, in that zone's calendar.
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        var day = calendar.startOfDay(for: now)
        if let found = findDay(in: s, now: now, calendar: calendar) {
            day = found.day
            s = blank(found.range, in: s)
        }

        // What time.
        guard let (hour, minute) = findTime(in: s, allowsBareHour: allowsBareHour) else { return nil }
        // `.nextTime` resolves a time the spring-forward gap skips (02:30)
        // to the first instant after it rather than failing.
        guard let instant = calendar.date(bySettingHour: hour, minute: minute, second: 0,
                                          of: day, matchingPolicy: .nextTime) else { return nil }
        return ParsedTime(instant: instant, timeZone: zone, zoneLabel: label)
    }

    // MARK: Zones

    /// Capitalised abbreviations people write, mapped to a city's zone.
    static let abbreviations: [String: String] = [
        "PST": "America/Los_Angeles", "PDT": "America/Los_Angeles", "PT": "America/Los_Angeles",
        "MST": "America/Denver", "MDT": "America/Denver", "MT": "America/Denver",
        "CST": "America/Chicago", "CDT": "America/Chicago", "CT": "America/Chicago",
        "EST": "America/New_York", "EDT": "America/New_York", "ET": "America/New_York",
        "AKST": "America/Anchorage", "AKDT": "America/Anchorage", "HST": "Pacific/Honolulu",
        "BST": "Europe/London", "WET": "Europe/Lisbon", "WEST": "Europe/Lisbon",
        "CET": "Europe/Berlin", "CEST": "Europe/Berlin", "MEZ": "Europe/Berlin", "MESZ": "Europe/Berlin",
        "EET": "Europe/Athens", "EEST": "Europe/Athens", "MSK": "Europe/Moscow",
        "IST": "Asia/Kolkata", "SGT": "Asia/Singapore", "HKT": "Asia/Hong_Kong",
        "JST": "Asia/Tokyo", "KST": "Asia/Seoul",
        "AEST": "Australia/Sydney", "AEDT": "Australia/Sydney", "ACST": "Australia/Adelaide",
        "ACDT": "Australia/Adelaide", "AWST": "Australia/Perth",
        "NZST": "Pacific/Auckland", "NZDT": "Pacific/Auckland",
        "BRT": "America/Sao_Paulo", "ART": "America/Argentina/Buenos_Aires",
    ]

    /// Zone-named "cities" that are also everyday words or first names:
    /// "call Casey at 3pm" is not a time in Antarctica.
    private static let excludedZonePrefixes = ["Antarctica/", "Arctic/", "Indian/Christmas", "Atlantic/Stanley"]

    private static func findZone(in s: String, cities: [CityTimeZone]) -> (zone: TimeZone, label: String, range: NSRange)? {
        // Offsets: "UTC+2", "GMT -05:00".
        if let m = firstMatch(#"(?i)\b(?:utc|gmt)\s*([+\-])\s*(\d{1,2})(?::?(\d{2}))?\b"#, in: s) {
            let sign = group(m, 1, in: s) == "-" ? -1 : 1
            let hours = Int(group(m, 2, in: s) ?? "") ?? 0
            let minutes = Int(group(m, 3, in: s) ?? "") ?? 0
            if hours <= 14, minutes < 60, let zone = TimeZone(secondsFromGMT: sign * (hours * 3600 + minutes * 60)) {
                let label = (s as NSString).substring(with: m.range)
                    .replacingOccurrences(of: " ", with: "").uppercased()
                return (zone, label, m.range)
            }
        }
        if let m = firstMatch(#"(?i)\b(utc|gmt)\b"#, in: s) {
            return (TimeZone(identifier: "GMT")!, (group(m, 1, in: s) ?? "UTC").uppercased(), m.range)
        }
        for key in abbreviations.keys.sorted(by: { $0.count > $1.count }) {
            if let m = firstMatch(#"\b"# + key + #"\b"#, in: s),
               let zone = TimeZone(identifier: abbreviations[key]!) {
                return (zone, key, m.range)
            }
        }
        // City names: yours first, then the curated list, then every zone.
        // Within each, the longest name wins ("New York" over "York").
        let groups: [[(String, String)]] = [
            cities.filter { !$0.isLocal }.map { ($0.cityName, $0.timeZoneIdentifier) },
            WorldCity.popularCities.map { ($0.name, $0.timeZoneIdentifier) },
            WorldCity.allZones
                .filter { city in !excludedZonePrefixes.contains { city.timeZoneIdentifier.hasPrefix($0) } }
                .filter { $0.name.count >= 4 }
                .map { ($0.name, $0.timeZoneIdentifier) },
        ]
        for group in groups {
            for (name, identifier) in group.sorted(by: { $0.0.count > $1.0.count }) {
                let pattern = #"(?i)\b"# + NSRegularExpression.escapedPattern(for: name) + #"\b"#
                if let m = firstMatch(pattern, in: s, diacriticInsensitive: true),
                   let zone = TimeZone(identifier: identifier) {
                    return (zone, name, m.range)
                }
            }
        }
        return nil
    }

    // MARK: Days

    private static let weekdays: [(String, Int)] = [
        ("sunday", 1), ("monday", 2), ("tuesday", 3), ("wednesday", 4),
        ("thursday", 5), ("friday", 6), ("saturday", 7),
    ]
    /// Short forms count only capitalised ("Sat 3pm"), so "sat at 3pm" and
    /// "the sun" stay words.
    private static let shortWeekdays: [(String, Int)] = [
        ("Sun", 1), ("Mon", 2), ("Tues", 3), ("Tue", 3), ("Wed", 4),
        ("Thurs", 5), ("Thur", 5), ("Thu", 5), ("Fri", 6), ("Sat", 7),
    ]
    private static let months = ["jan", "feb", "mar", "apr", "may", "jun",
                                 "jul", "aug", "sep", "oct", "nov", "dec"]

    private static func findDay(in s: String, now: Date, calendar: Calendar) -> (day: Date, range: NSRange)? {
        let today = calendar.startOfDay(for: now)
        func plus(_ days: Int) -> Date { calendar.date(byAdding: .day, value: days, to: today) ?? today }

        if let m = firstMatch(#"(?i)\btomorrow\b"#, in: s) { return (plus(1), m.range) }
        if let m = firstMatch(#"(?i)\b(today|tonight)\b"#, in: s) { return (today, m.range) }
        if let m = firstMatch(#"(?i)\byesterday\b"#, in: s) { return (plus(-1), m.range) }

        // ISO: 2026-11-28.
        if let m = firstMatch(#"\b(\d{4})-(\d{2})-(\d{2})\b"#, in: s),
           let y = Int(group(m, 1, in: s) ?? ""), let mo = Int(group(m, 2, in: s) ?? ""),
           let d = Int(group(m, 3, in: s) ?? ""),
           let date = calendar.date(from: DateComponents(year: y, month: mo, day: d)) {
            return (date, m.range)
        }
        // "Nov 28", "November 28th", "28 Nov", "28. November".
        let monthPattern = "(" + months.joined(separator: "|") + #")[a-z]*\.?"#
        // The day must not run on into a time: "10 March 16:00" is not March 16.
        let patterns = [(#"(?i)\b"# + monthPattern + #"\s+(\d{1,2})(?:st|nd|rd|th)?\b(?![:.h]\d)"#, 1, 2),
                        (#"(?i)\b(\d{1,2})(?:st|nd|rd|th)?\.?\s+"# + monthPattern + #"\b"#, 2, 1)]
        for (pattern, monthGroup, dayGroup) in patterns {
            if let m = firstMatch(pattern, in: s),
               let monthName = group(m, monthGroup, in: s)?.lowercased(),
               let month = months.firstIndex(of: String(monthName.prefix(3))).map({ $0 + 1 }),
               let d = Int(group(m, dayGroup, in: s) ?? ""), (1...31).contains(d) {
                var year = calendar.component(.year, from: today)
                if let date = calendar.date(from: DateComponents(year: year, month: month, day: d)),
                   date < plus(-30) {
                    year += 1   // "Jan 3" said in December means next year
                }
                if let date = calendar.date(from: DateComponents(year: year, month: month, day: d)) {
                    return (date, m.range)
                }
            }
        }
        // Weekdays: the next one, today included.
        let named = weekdays.map { (#"(?i)\b"# + $0.0 + #"\b"#, $0.1) }
            + shortWeekdays.map { (#"\b"# + $0.0 + #"\.?(?=\W|$)"#, $0.1) }
        for (pattern, weekday) in named {
            if let m = firstMatch(pattern, in: s) {
                let current = calendar.component(.weekday, from: today)
                return (plus((weekday - current + 7) % 7), m.range)
            }
        }
        return nil
    }

    // MARK: Times

    private static func findTime(in s: String, allowsBareHour: Bool) -> (Int, Int)? {
        // 12-hour: "3pm", "3 p", "11:30 am", "9.15pm".
        if let m = firstMatch(#"(?i)(?<![\d:.])(\d{1,2})(?:[:.h]([0-5]\d))?\s*(am|pm|a|p)\b"#, in: s),
           var hour = Int(group(m, 1, in: s) ?? ""), (1...12).contains(hour) {
            let minute = Int(group(m, 2, in: s) ?? "") ?? 0
            let pm = group(m, 3, in: s)?.lowercased().hasPrefix("p") == true
            hour = hour % 12 + (pm ? 12 : 0)
            return (hour, minute)
        }
        // 24-hour: "15:30", "15h30", "15.30" (but not "11.12.2026").
        if let m = firstMatch(#"(?<![\d:.])(\d{1,2})(?::|h|\.(?!\d{2}\.))([0-5]\d)(?![\d:]|\.\d)"#, in: s),
           let hour = Int(group(m, 1, in: s) ?? ""), hour <= 23 {
            return (hour, Int(group(m, 2, in: s) ?? "") ?? 0)
        }
        // "15h", French style.
        if let m = firstMatch(#"(?<![\d:.])(\d{1,2})h\b"#, in: s),
           let hour = Int(group(m, 1, in: s) ?? ""), hour <= 23 {
            return (hour, 0)
        }
        if firstMatch(#"(?i)\bnoon\b"#, in: s) != nil { return (12, 0) }
        if firstMatch(#"(?i)\bmidnight\b"#, in: s) != nil { return (0, 0) }
        // Typed on its own, "15" is a time; inside a sentence it is not.
        if allowsBareHour,
           let m = firstMatch(#"^\s*(\d{1,2})\s*$"#, in: s),
           let hour = Int(group(m, 1, in: s) ?? ""), hour <= 23 {
            return (hour, 0)
        }
        return nil
    }

    // MARK: Helpers

    private static func normalized(_ text: String) -> String {
        var s = text
        for (from, to) in [("\u{2212}", "-"), ("\u{2013}", "-"), ("\u{00A0}", " "), ("\u{202F}", " ")] {
            s = s.replacingOccurrences(of: from, with: to)
        }
        // "3 p.m." → "3 pm"
        if let regex = try? NSRegularExpression(pattern: #"(?i)\b([ap])\.\s?m\.?"#) {
            s = regex.stringByReplacingMatches(in: s, range: NSRange(s.startIndex..., in: s),
                                               withTemplate: "$1m")
        }
        return s
    }

    private static func firstMatch(_ pattern: String, in s: String,
                                   diacriticInsensitive: Bool = false) -> NSTextCheckingResult? {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        if diacriticInsensitive {
            // Same length after folding for the names in the zone list, so
            // ranges still line up with `s`.
            let folded = s.folding(options: .diacriticInsensitive, locale: nil)
            let pattern = pattern.folding(options: .diacriticInsensitive, locale: nil)
            guard (folded as NSString).length == (s as NSString).length,
                  let foldedRegex = try? NSRegularExpression(pattern: pattern) else {
                return regex.firstMatch(in: s, range: NSRange(location: 0, length: (s as NSString).length))
            }
            return foldedRegex.firstMatch(in: folded, range: NSRange(location: 0, length: (folded as NSString).length))
        }
        return regex.firstMatch(in: s, range: NSRange(location: 0, length: (s as NSString).length))
    }

    private static func group(_ m: NSTextCheckingResult, _ index: Int, in s: String) -> String? {
        guard index < m.numberOfRanges else { return nil }
        let range = m.range(at: index)
        guard range.location != NSNotFound else { return nil }
        return (s as NSString).substring(with: range)
    }

    /// Spaces over `range`, so later searches neither see it nor shift.
    private static func blank(_ range: NSRange, in s: String) -> String {
        (s as NSString).replacingCharacters(in: range, with: String(repeating: " ", count: range.length))
    }
}
