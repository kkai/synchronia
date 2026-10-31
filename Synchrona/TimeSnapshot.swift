import Foundation

/// The selected moment as one line of text for a message or an invite:
/// "16:00 CET (Berlin) = 10:00 EST (New York) = 00:00 JST (Tokyo, Sat)".
enum TimeSnapshot {

    /// Your own city first, then the rest in list order. A city whose date
    /// differs from yours names its weekday; so does yours when the moment is
    /// not today.
    static func text(for cities: [CityTimeZone], at instant: Date, now: Date,
                     clockStyle: ClockStyle, locale: Locale = .current) -> String {
        let local = cities.first(where: \.isLocal)
        let ordered = (local.map { [$0] } ?? []) + cities.filter { !$0.isLocal }
        let referenceZone = local?.timeZone ?? .current

        var format = clockStyle.timeFormat(locale: locale)
        if clockStyle.showsMeridiem(locale: locale) { format += " a" }

        return ordered.map { city in
            let time = DateFormatter.cached(format: format, timeZone: city.timeZone, locale: locale)
                .string(from: instant)
            let abbreviation = city.timeZone.shortName(at: instant, locale: locale)
            // Each city is read against your date at that moment; your own
            // row against today.
            let differsInDay = city.isLocal
                ? city.dayOffset(from: now, for: instant, referenceTimeZone: referenceZone) != 0
                : city.dayOffset(from: instant, for: instant, referenceTimeZone: referenceZone) != 0
            var place = city.placeName
            if differsInDay {
                place += ", " + DateFormatter.cached(format: "EEE", timeZone: city.timeZone, locale: locale)
                    .string(from: instant)
            }
            return "\(time) \(abbreviation) (\(place))"
        }
        .joined(separator: " = ")
    }
}

extension CityTimeZone {
    /// A place to name in shared text. The local row is titled with the zone's
    /// long name ("Central European Time"), which reads badly in a sentence of
    /// cities; its identifier's city ("Berlin") is what people say.
    var placeName: String {
        guard isLocal, let last = timeZoneIdentifier.split(separator: "/").last else { return cityName }
        return last.replacingOccurrences(of: "_", with: " ")
    }
}
