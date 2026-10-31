import Foundation
import Synchronization

extension TimeZone {
    /// A short name for the zone at `date`: "JST", "CET", "EDT".
    ///
    /// `abbreviation(for:)` follows the device's locale, and most locales only
    /// know the abbreviations of their own region: with an American locale
    /// Tokyo is "GMT+9", with a German one New York is "GMT-4". When that
    /// happens this asks the English locales of the regions that do use a
    /// letter abbreviation, then a short table for zones no locale names.
    /// Only if all of that fails does the offset stand.
    func shortName(at date: Date, locale: Locale = .current) -> String {
        let isDaylight = isDaylightSavingTime(for: date)
        let key = "\(identifier)|\(isDaylight)|\(locale.identifier)"
        if let cached = Self.shortNames.withLock({ $0[key] }) { return cached }

        let style: NSTimeZone.NameStyle = isDaylight ? .shortDaylightSaving : .shortStandard
        let candidates = [abbreviation(for: date), localizedName(for: style, locale: locale)]
            + Self.abbreviationLocales.map { localizedName(for: style, locale: $0) }
        let name = candidates.compactMap { $0 }.first(where: Self.isLetterAbbreviation)
            ?? (isDaylight ? nil : Self.standardAbbreviations[identifier])
            ?? abbreviation(for: date)
            ?? ""
        Self.shortNames.withLock { $0[key] = name }
        return name
    }

    /// "GMT" and "UTC" on their own are real names; "GMT+9" is a placeholder.
    static func isLetterAbbreviation(_ name: String) -> Bool {
        guard !name.isEmpty else { return false }
        if name == "GMT" || name == "UTC" { return true }
        return !name.hasPrefix("GMT") && !name.hasPrefix("UTC")
            && name.allSatisfy { $0.isLetter }
    }

    /// English locales whose CLDR data carries letter abbreviations for their
    /// own zones (US, UK and Europe, Australia, India, New Zealand, Japan,
    /// Singapore, Hong Kong, and West Africa).
    private static let abbreviationLocales = ["en_US", "en_GB", "en_AU", "en_IN", "en_NZ",
                                              "en_JP", "en_SG", "en_HK", "en_NG"]
        .map(Locale.init(identifier:))

    /// Zones without daylight saving that no locale abbreviates, by their
    /// common English abbreviation.
    private static let standardAbbreviations = [
        "Asia/Seoul": "KST",
        "Asia/Shanghai": "CST",
        "Asia/Taipei": "CST",
        "Europe/Moscow": "MSK",
        "America/Sao_Paulo": "BRT",
        "America/Argentina/Buenos_Aires": "ART",
        "Asia/Bangkok": "ICT",
        "Asia/Ho_Chi_Minh": "ICT",
        "Asia/Jakarta": "WIB",
        "Asia/Karachi": "PKT",
        "Asia/Manila": "PHT",
        "Asia/Kuala_Lumpur": "MYT",
        "Asia/Dhaka": "BST",
    ]

    private static let shortNames = Mutex<[String: String]>([:])
}

extension DateFormatter {
    /// A formatter per zone and pattern, made once.
    ///
    /// 1.1 built two formatters per card per render and one per search row,
    /// and the strip re-renders on every frame of a scrub.
    static func cached(format: String, timeZone: TimeZone,
                       locale: Locale = .current) -> DateFormatter {
        formatterCache.formatter(format: format, timeZone: timeZone, locale: locale)
    }
}

/// DateFormatter is thread-safe for formatting once configured, which is all
/// that happens after one leaves this cache; the lock guards the dictionary.
private final class FormatterCache: @unchecked Sendable {
    private let lock = NSLock()
    private var formatters: [String: DateFormatter] = [:]

    func formatter(format: String, timeZone: TimeZone, locale: Locale) -> DateFormatter {
        let key = "\(timeZone.identifier)|\(format)|\(locale.identifier)"
        lock.lock()
        defer { lock.unlock() }
        if let formatter = formatters[key] { return formatter }
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.timeZone = timeZone
        formatter.dateFormat = format
        formatters[key] = formatter
        return formatter
    }
}

private let formatterCache = FormatterCache()
