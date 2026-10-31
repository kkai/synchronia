import Foundation
import Observation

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

/// What the cards show: the present, or a moment the user picked.
///
/// 1.0 and 1.1 had only "a day plus an offset", set once at launch to the
/// whole hour. Opened at 14:37, every card said 14:00 and kept saying it. Now
/// the default is `.now`, which follows the clock minute by minute; scrubbing
/// pins a moment, and Now (or Jump to Now) goes back.
enum TimeSelection: Equatable {
    case now
    /// A wall-clock `offset` into the local day containing `day`. The day is
    /// fixed when the user pins, so a pin left at 23:00 stays at that 23:00
    /// after midnight instead of every card jumping a day forward.
    case pinned(day: Date, offset: TimeInterval)
}

/// Main-actor isolated: the views, the menu commands and the system
/// notifications below all touch it, and they all run on the main thread.
/// Saying so lets the compiler check it rather than trust it.
@MainActor
@Observable
final class TimeZoneStore {
    var cities: [CityTimeZone] = []

    /// The present, to the last tick. `ContentView` calls `tick()` on every
    /// minute boundary and when the app comes back to the foreground.
    private(set) var now: Date

    /// Following the clock, or pinned by the scrubber.
    private(set) var selection: TimeSelection = .now

    /// Whether the add-city sheet is up.
    ///
    /// This lives on the store rather than in a view because on macOS the File
    /// menu has to be able to open it, and a menu command cannot reach a
    /// `@State` inside `ContentView`.
    var isPresentingCitySearch = false

    /// The row the user has selected, for Remove City. `nil` on iOS, where
    /// removal is a swipe or a context menu on a specific row instead.
    var selectedCityID: CityTimeZone.ID?

    /// Whether the settings sheet is up (iOS; the Mac has a Settings scene).
    var isPresentingSettings = false

    @ObservationIgnored private let userDefaults: UserDefaults
    @ObservationIgnored private let citiesKey = "SavedCities"
    @ObservationIgnored private let currentTimeZone: () -> TimeZone
    @ObservationIgnored private let clock: () -> Date
    @ObservationIgnored private let calendar: () -> Calendar
    // Written once in init and read again only in deinit, which is not
    // isolated; the tokens themselves are only handed back to NotificationCenter.
    @ObservationIgnored nonisolated(unsafe) private var timeZoneObserver: NSObjectProtocol?
    @ObservationIgnored nonisolated(unsafe) private var clockObserver: NSObjectProtocol?
    @ObservationIgnored nonisolated(unsafe) private var clockTask: Task<Void, Never>?

    init(userDefaults: UserDefaults = .standard,
         arguments: [String] = ProcessInfo.processInfo.arguments,
         currentTimeZone: @escaping () -> TimeZone = { .current },
         clock: @escaping () -> Date = Date.init,
         calendar: @escaping () -> Calendar = { .current }) {
        self.userDefaults = userDefaults
        self.currentTimeZone = currentTimeZone
        self.clock = clock
        self.calendar = calendar
        self.now = clock()
        // UI tests pass -uitest-reset for a deterministic starting state
        if arguments.contains("-uitest-reset") {
            userDefaults.removeObject(forKey: citiesKey)
        }
        loadCities()
        refreshLocalCity(to: currentTimeZone())
        // App Store screenshot runs pass -uitest-demo for a populated city list
        if arguments.contains("-uitest-demo") {
            cities.removeAll { !$0.isLocal }
            for demo in [("New York", "America/New_York"),
                         ("Tokyo", "Asia/Tokyo"),
                         ("London", "Europe/London"),
                         ("Sydney", "Australia/Sydney")] {
                cities.append(CityTimeZone(cityName: demo.0,
                                           timeZoneIdentifier: demo.1,
                                           isLocal: false))
            }
        }
        // Landing somewhere new while the app is open moves the local row too.
        timeZoneObserver = NotificationCenter.default.addObserver(
            forName: .NSSystemTimeZoneDidChange, object: nil, queue: .main
        ) { [weak self] _ in
            // `queue: .main` runs this on the main thread; the closure type
            // just cannot say so.
            MainActor.assumeIsolated {
                guard let self else { return }
                self.refreshLocalCity(to: self.currentTimeZone())
                self.tick()
            }
        }
        // The user (or the network) set the clock: re-read it rather than
        // waiting up to a minute for the next tick.
        clockObserver = NotificationCenter.default.addObserver(
            forName: .NSSystemClockDidChange, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
    }

    deinit {
        if let timeZoneObserver { NotificationCenter.default.removeObserver(timeZoneObserver) }
        if let clockObserver { NotificationCenter.default.removeObserver(clockObserver) }
        clockTask?.cancel()
    }

    /// Ticks on every minute boundary, so the cards change when every other
    /// clock on the device does. Started once by the app. This used to live
    /// in `ContentView`; on the Mac the menu bar item has to keep time with
    /// the window closed, so the store keeps it now.
    func startClock() {
        guard clockTask == nil else { return }
        clockTask = Task { [weak self] in
            while !Task.isCancelled {
                let now = Date()
                let next = Calendar.current.nextDate(after: now, matching: DateComponents(second: 0),
                                                     matchingPolicy: .nextTime)
                    ?? now.addingTimeInterval(60)
                try? await Task.sleep(for: .seconds(max(next.timeIntervalSince(now), 0) + 0.05))
                guard let self else { return }
                self.tick()
            }
        }
    }

    /// Re-reads the clock. In `.now` the cards move with it; a pin stays put.
    func tick() {
        now = clock()
    }

    /// Return to the present and follow it again.
    func jumpToNow() {
        selection = .now
        tick()
    }

    var isFollowingNow: Bool { selection == .now }

    /// Pins the moment `offset` into today, as the scrubber reads it.
    func pin(offset: TimeInterval) {
        let day: Date
        if case .pinned(let pinnedDay, _) = selection {
            day = pinnedDay   // keep the day the pin was made on
        } else {
            day = now
        }
        selection = .pinned(day: day, offset: min(max(offset, 0), 24 * 3600))
    }

    /// The scrubber's position: wall-clock seconds into the day. Following now,
    /// that is the current minute; writing it pins.
    var timeOffset: TimeInterval {
        get {
            switch selection {
            case .now:
                let parts = calendar().dateComponents([.hour, .minute], from: now)
                return TimeInterval((parts.hour ?? 0) * 3600 + (parts.minute ?? 0) * 60)
            case .pinned(_, let offset):
                return offset
            }
        }
        set { pin(offset: newValue) }
    }

    /// Removes the selected city, if it is one that may be removed. The local
    /// city is not removable — it is the reference every other row is read
    /// against.
    func removeSelectedCity() {
        guard let id = selectedCityID,
              let city = cities.first(where: { $0.id == id }),
              !city.isLocal else { return }
        removeCity(city)
        selectedCityID = nil
    }

    var canRemoveSelection: Bool {
        guard let id = selectedCityID,
              let city = cities.first(where: { $0.id == id }) else { return false }
        return !city.isLocal
    }
    
    /// The instant every card shows.
    var projectedTime: Date {
        switch selection {
        case .now:
            return now
        case .pinned(let day, let offset):
            return Self.projectedTime(on: day, offset: offset, calendar: calendar())
        }
    }

    /// The instant the scrubber points at: the wall-clock time `offset` into
    /// the local day containing `day`.
    ///
    /// The strip is labelled in wall-clock hours, so this builds the time from
    /// hour and minute rather than adding seconds to midnight. On the day the
    /// clocks change, 1.0's `startOfDay + offset` ran an hour off from the
    /// labels for the rest of the day.
    nonisolated static func projectedTime(on day: Date, offset: TimeInterval,
                              calendar: Calendar = .current) -> Date {
        let startOfDay = calendar.startOfDay(for: day)
        let totalMinutes = Int((offset / 60).rounded())
        if totalMinutes >= 24 * 60 {
            return calendar.date(byAdding: .day, value: 1, to: startOfDay) ?? startOfDay
        }
        let hour = max(totalMinutes, 0) / 60
        let minute = max(totalMinutes, 0) % 60
        // `.nextTime` resolves a time the spring-forward gap skips (02:30) to
        // the first valid instant after it, rather than failing.
        return calendar.date(bySettingHour: hour, minute: minute, second: 0,
                             of: startOfDay, matchingPolicy: .nextTime)
            ?? startOfDay.addingTimeInterval(offset)
    }

    /// Whether this city is already a row, so the search list can mark it
    /// instead of offering it again. 1.1 dropped the second add silently and
    /// closed the sheet as if it had worked.
    func hasCity(named name: String, timeZoneIdentifier: String) -> Bool {
        let id = CityTimeZone(cityName: name, timeZoneIdentifier: timeZoneIdentifier,
                              isLocal: false).id
        return cities.contains { $0.id == id }
    }

    /// The scrubber's value for VoiceOver: "Now, 5:35 PM" while following the
    /// clock, "5:35 PM, 3 hours ahead of now" once pinned. A pin on another
    /// day names it: "Saturday 12:00 AM, …".
    func selectionDescription(clockStyle: ClockStyle) -> String {
        guard let local = cities.first(where: \.isLocal) else { return "" }
        let time = projectedTime
        var format = clockStyle.timeFormat()
        if clockStyle.showsMeridiem() { format += " a" }
        if local.dayOffset(from: now, for: time, referenceTimeZone: local.timeZone) != 0 {
            format = "EEEE " + format
        }
        let stamp = local.timeString(for: time, format: format)
        if isFollowingNow { return "Now, \(stamp)" }
        guard let relative = Self.relativeDescription(from: now, to: time) else {
            return "\(stamp), now"
        }
        return "\(stamp), \(relative)"
    }

    /// "3 hours 30 minutes ahead of now", "1 hour behind now"; nil within a
    /// minute of now.
    nonisolated static func relativeDescription(from now: Date, to target: Date) -> String? {
        let minutes = Int((target.timeIntervalSince(now) / 60).rounded())
        guard minutes != 0 else { return nil }
        let hours = abs(minutes) / 60, rest = abs(minutes) % 60
        var parts: [String] = []
        if hours > 0 { parts.append(hours == 1 ? "1 hour" : "\(hours) hours") }
        if rest > 0 { parts.append(rest == 1 ? "1 minute" : "\(rest) minutes") }
        return parts.joined(separator: " ") + (minutes > 0 ? " ahead of now" : " behind now")
    }

    /// The selected moment across every city, as text to share or copy.
    func snapshotText(clockStyle: ClockStyle) -> String {
        TimeSnapshot.text(for: cities, at: projectedTime, now: now, clockStyle: clockStyle)
    }

    /// Adds `city` unless the same city is already in the list.
    func addCity(_ city: CityTimeZone) {
        guard !cities.contains(where: { $0.id == city.id }) else { return }
        cities.append(city)
        saveCities()
    }
    
    func removeCity(_ city: CityTimeZone) {
        cities.removeAll { $0.id == city.id }
        saveCities()
    }

    /// Removes the rows at `offsets`, skipping the local city.
    func removeCities(at offsets: IndexSet) {
        let doomed = offsets.map { cities[$0] }.filter { !$0.isLocal }.map(\.id)
        cities.removeAll { doomed.contains($0.id) }
        saveCities()
    }

    /// Reorders the list and remembers the new order.
    func moveCities(from source: IndexSet, to destination: Int) {
        // `List.onMove` semantics: `destination` indexes the list before the
        // move. Spelled out because `move(fromOffsets:toOffset:)` is SwiftUI's
        // and the model stays Foundation-only.
        let moving = source.map { cities[$0] }
        let insertAt = destination - source.count(in: 0..<destination)
        for index in source.sorted(by: >) { cities.remove(at: index) }
        cities.insert(contentsOf: moving, at: min(max(insertAt, 0), cities.count))
        saveCities()
    }
    
    /// Moves the selected row one place up (`-1`) or down (`+1`): the Mac's
    /// Move Up and Move Down, which have no List to drag in.
    func moveSelectedCity(by delta: Int) {
        guard canMoveSelection(by: delta),
              let id = selectedCityID,
              let index = cities.firstIndex(where: { $0.id == id }) else { return }
        // `moveCities` takes a pre-move destination, so moving down skips one.
        moveCities(from: IndexSet(integer: index), to: delta > 0 ? index + 2 : index - 1)
    }

    func canMoveSelection(by delta: Int) -> Bool {
        guard let id = selectedCityID,
              let index = cities.firstIndex(where: { $0.id == id }) else { return false }
        return cities.indices.contains(index + delta)
    }

    /// Moves the row with `id` to where `target` is now: a drop on the Mac.
    func moveCity(withID id: CityTimeZone.ID, onto target: CityTimeZone.ID) {
        guard id != target,
              let from = cities.firstIndex(where: { $0.id == id }),
              let to = cities.firstIndex(where: { $0.id == target }) else { return }
        moveCities(from: IndexSet(integer: from), to: to > from ? to + 1 : to)
    }

    /// Points the local row at `zone`, adding it if there is none.
    ///
    /// 1.0 saved the local city once, on first launch, and never looked again:
    /// open the app in Tokyo, fly to Berlin, and the blue "here" row still said
    /// Japan Standard Time while the scrubber and the DAY badges quietly used
    /// Berlin. The row keeps its place in the list; its saved name is kept only
    /// while the zone is unchanged.
    func refreshLocalCity(to zone: TimeZone) {
        if let index = cities.firstIndex(where: \.isLocal) {
            guard cities[index].timeZoneIdentifier != zone.identifier else { return }
            cities[index] = Self.localCity(in: zone)
        } else {
            cities.insert(Self.localCity(in: zone), at: 0)
        }
        saveCities()
    }

    private static func localCity(in zone: TimeZone) -> CityTimeZone {
        CityTimeZone(
            cityName: zone.localizedName(for: .generic, locale: .current) ?? "Local",
            timeZoneIdentifier: zone.identifier,
            isLocal: true
        )
    }

    private func saveCities() {
        if let encoded = try? JSONEncoder().encode(cities) {
            userDefaults.set(encoded, forKey: citiesKey)
        }
    }
    
    private func loadCities() {
        if let data = userDefaults.data(forKey: citiesKey),
           let decoded = try? JSONDecoder().decode([CityTimeZone].self, from: data) {
            // Drop duplicates 1.0 allowed in, keeping the first of each.
            var seen = Set<CityTimeZone.ID>()
            cities = decoded.filter { seen.insert($0.id).inserted }
        }
    }
}

struct WorldCity {
    let name: String
    let timeZoneIdentifier: String
    let country: String
    
    static let popularCities = [
        WorldCity(name: "New York", timeZoneIdentifier: "America/New_York", country: "United States"),
        WorldCity(name: "Los Angeles", timeZoneIdentifier: "America/Los_Angeles", country: "United States"),
        WorldCity(name: "London", timeZoneIdentifier: "Europe/London", country: "United Kingdom"),
        WorldCity(name: "Paris", timeZoneIdentifier: "Europe/Paris", country: "France"),
        WorldCity(name: "Tokyo", timeZoneIdentifier: "Asia/Tokyo", country: "Japan"),
        WorldCity(name: "Sydney", timeZoneIdentifier: "Australia/Sydney", country: "Australia"),
        WorldCity(name: "Dubai", timeZoneIdentifier: "Asia/Dubai", country: "United Arab Emirates"),
        WorldCity(name: "Singapore", timeZoneIdentifier: "Asia/Singapore", country: "Singapore"),
        WorldCity(name: "Hong Kong", timeZoneIdentifier: "Asia/Hong_Kong", country: "Hong Kong"),
        WorldCity(name: "Mumbai", timeZoneIdentifier: "Asia/Kolkata", country: "India"),
        WorldCity(name: "Berlin", timeZoneIdentifier: "Europe/Berlin", country: "Germany"),
        WorldCity(name: "São Paulo", timeZoneIdentifier: "America/Sao_Paulo", country: "Brazil"),
        WorldCity(name: "Mexico City", timeZoneIdentifier: "America/Mexico_City", country: "Mexico"),
        WorldCity(name: "Cairo", timeZoneIdentifier: "Africa/Cairo", country: "Egypt"),
        WorldCity(name: "Moscow", timeZoneIdentifier: "Europe/Moscow", country: "Russia"),
        WorldCity(name: "Beijing", timeZoneIdentifier: "Asia/Shanghai", country: "China"),
        WorldCity(name: "Bangkok", timeZoneIdentifier: "Asia/Bangkok", country: "Thailand"),
        WorldCity(name: "Seoul", timeZoneIdentifier: "Asia/Seoul", country: "South Korea"),
        WorldCity(name: "Toronto", timeZoneIdentifier: "America/Toronto", country: "Canada"),
        WorldCity(name: "Vancouver", timeZoneIdentifier: "America/Vancouver", country: "Canada")
    ]

    /// Every zone Foundation knows, as a searchable city: the last part of the
    /// identifier is the city ("America/Argentina/Buenos_Aires" → "Buenos
    /// Aires") and the zone's own name stands where a country would.
    ///
    /// 1.0 could only add the twenty cities above. This is not a gazetteer —
    /// a zone is named for one city, so "Hamburg" still means typing Berlin —
    /// but it reaches every zone there is.
    static let allZones: [WorldCity] = {
        let curated = Set(popularCities.map(\.timeZoneIdentifier))
        return TimeZone.knownTimeZoneIdentifiers
            .filter { $0.contains("/") && !$0.hasPrefix("Etc/") && !curated.contains($0) }
            .compactMap { identifier in
                guard let zone = TimeZone(identifier: identifier),
                      let last = identifier.split(separator: "/").last else { return nil }
                return WorldCity(
                    name: last.replacingOccurrences(of: "_", with: " "),
                    timeZoneIdentifier: identifier,
                    country: zone.localizedName(for: .generic, locale: .current) ?? identifier
                )
            }
            .sorted { $0.name < $1.name }
    }()

    /// The curated cities when nothing is typed; otherwise every match,
    /// curated ones first.
    static func search(_ text: String) -> [WorldCity] {
        let query = text.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return popularCities }
        let matches: (WorldCity) -> Bool = {
            $0.name.localizedCaseInsensitiveContains(query)
                || $0.country.localizedCaseInsensitiveContains(query)
        }
        return popularCities.filter(matches) + allZones.filter(matches)
    }
}
