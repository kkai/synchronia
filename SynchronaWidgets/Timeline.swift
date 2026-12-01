import WidgetKit
import Foundation

/// One minute of the widget: the instant, your zone, and the cities to show.
struct ClockEntry: TimelineEntry {
    let date: Date
    /// Your time zone now. Read from the device rather than the saved list,
    /// which only catches up when the app next opens.
    let local: CityTimeZone
    /// The other cities, in list order (the chosen one first where there is one).
    let cities: [CityTimeZone]
    let clockStyle: ClockStyle
    /// Hours the list widget's arrows moved it (0 for the other widgets).
    var shiftHours = 0

    var city: CityTimeZone? { cities.first }

    /// The instant the rows show: now, moved by the arrows.
    var shown: Date { date.addingTimeInterval(TimeInterval(shiftHours) * 3600) }

    static func make(at date: Date, chosenID: String?, appliesShift: Bool = false,
                     defaults: UserDefaults = .synchrona) -> ClockEntry {
        let saved = CityStorage.load(from: defaults)
        var others = saved.filter { !$0.isLocal }
        if let chosenID, let index = others.firstIndex(where: { $0.id == chosenID }) {
            others.insert(others.remove(at: index), at: 0)
        }
        let zone = TimeZone.current
        let savedLocal = saved.first(where: \.isLocal)
        let local = savedLocal?.timeZoneIdentifier == zone.identifier
            ? savedLocal!
            : CityTimeZone.local(in: zone)
        let style = defaults.string(forKey: Preference.clockStyle).flatMap(ClockStyle.init(rawValue:)) ?? .system
        return ClockEntry(date: date, local: local, cities: others, clockStyle: style,
                          shiftHours: appliesShift ? WidgetShift.hours(at: date, defaults: defaults) : 0)
    }

    /// A stand-in for the gallery, before the app has saved anything.
    static let placeholder = ClockEntry(
        date: .now,
        local: CityTimeZone(cityName: "Berlin", timeZoneIdentifier: "Europe/Berlin", isLocal: true),
        cities: [("Tokyo", "Asia/Tokyo"), ("New York", "America/New_York"), ("London", "Europe/London"),
                 ("Sydney", "Australia/Sydney"), ("San Francisco", "America/Los_Angeles"),
                 ("Dubai", "Asia/Dubai"), ("Singapore", "Asia/Singapore")]
            .map { CityTimeZone(cityName: $0.0, timeZoneIdentifier: $0.1, isLocal: false) },
        clockStyle: .system)
}

/// One entry per minute, on the minute, for the next hour; WidgetKit asks
/// again when they run out.
enum MinuteTimeline {
    static func entries(from now: Date, make: (Date) -> ClockEntry) -> Timeline<ClockEntry> {
        let calendar = Calendar.current
        let start = calendar.dateInterval(of: .minute, for: now)?.start ?? now
        let entries = (0..<60).compactMap { minute in
            calendar.date(byAdding: .minute, value: minute, to: start).map(make)
        }
        return Timeline(entries: entries, policy: .atEnd)
    }
}

struct ChosenCityProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> ClockEntry { .placeholder }

    func snapshot(for configuration: SelectCityIntent, in context: Context) async -> ClockEntry {
        let entry = ClockEntry.make(at: .now, chosenID: configuration.city?.id)
        return context.isPreview && entry.cities.isEmpty ? .placeholder : entry
    }

    func timeline(for configuration: SelectCityIntent, in context: Context) async -> Timeline<ClockEntry> {
        MinuteTimeline.entries(from: .now) { ClockEntry.make(at: $0, chosenID: configuration.city?.id) }
    }
}

struct CityListProvider: TimelineProvider {
    func placeholder(in context: Context) -> ClockEntry { .placeholder }

    func getSnapshot(in context: Context, completion: @escaping (ClockEntry) -> Void) {
        let entry = ClockEntry.make(at: .now, chosenID: nil, appliesShift: true)
        completion(context.isPreview && entry.cities.isEmpty ? .placeholder : entry)
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ClockEntry>) -> Void) {
        completion(MinuteTimeline.entries(from: .now) { ClockEntry.make(at: $0, chosenID: nil, appliesShift: true) })
    }
}
