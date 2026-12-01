import Foundation
import Observation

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

    /// A line shown for a few seconds after a pasted or typed time: what was
    /// read, and what it is here. Nil the rest of the time.
    private(set) var notice: String?
    @ObservationIgnored private var noticeTask: Task<Void, Never>?

    @ObservationIgnored private let userDefaults: UserDefaults
    @ObservationIgnored private let currentTimeZone: () -> TimeZone
    @ObservationIgnored private let clock: () -> Date
    @ObservationIgnored private let calendar: () -> Calendar
    /// Runs after every save; the app reloads the widgets here.
    @ObservationIgnored var onSave: () -> Void = {}
    // Written once in init and read again only in deinit, which is not
    // isolated; the tokens themselves are only handed back to NotificationCenter.
    @ObservationIgnored nonisolated(unsafe) private var timeZoneObserver: NSObjectProtocol?
    @ObservationIgnored nonisolated(unsafe) private var clockObserver: NSObjectProtocol?
    @ObservationIgnored nonisolated(unsafe) private var clockTask: Task<Void, Never>?

    init(userDefaults: UserDefaults = .synchrona,
         arguments: [String] = ProcessInfo.processInfo.arguments,
         currentTimeZone: @escaping () -> TimeZone = { .current },
         clock: @escaping () -> Date = Date.init,
         calendar: @escaping () -> Calendar = { .current }) {
        self.userDefaults = userDefaults
        self.currentTimeZone = currentTimeZone
        // `-uitest-date 2026-03-04T12:00:00Z`: the clock runs from that moment,
        // for screenshots and checks that need a date near a clock change.
        if let flag = arguments.firstIndex(of: "-uitest-date"), flag + 1 < arguments.count,
           let start = ISO8601DateFormatter().date(from: arguments[flag + 1]) {
            let skew = start.timeIntervalSince(clock())
            self.clock = { clock().addingTimeInterval(skew) }
        } else {
            self.clock = clock
        }
        self.calendar = calendar
        self.now = clock()
        // UI tests pass -uitest-reset for a deterministic starting state
        if arguments.contains("-uitest-reset") {
            userDefaults.removeObject(forKey: CityStorage.key)
        }
        // Test and screenshot runs start in the default colours. A run that
        // failed half way through a Settings test once left Dark and Gruvbox
        // saved, and every later audit measured the wrong screen.
        if arguments.contains("-uitest-reset") || arguments.contains("-uitest-demo") {
            userDefaults.removeObject(forKey: Preference.palette)
            userDefaults.removeObject(forKey: Preference.appearance)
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
        #if DEBUG
        // iPhone Duo screenshots (`tools/capture_duo.py`): four cities that
        // spread the day bands, pinned at 14:20 so every run reads the same.
        if arguments.contains("-uitest-duo") {
            cities.removeAll { !$0.isLocal }
            for demo in [("Tokyo", "Asia/Tokyo"),
                         ("San Francisco", "America/Los_Angeles"),
                         ("New York", "America/New_York"),
                         ("Bengaluru", "Asia/Kolkata")] {
                cities.append(CityTimeZone(cityName: demo.0, timeZoneIdentifier: demo.1, isLocal: false))
            }
            pin(offset: 14 * 3600 + 20 * 60)
        }
        #endif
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

    /// Pins `instant` exactly, on whatever day it falls: a pasted "3pm PST
    /// Tuesday" lands on Tuesday, which the readout then names.
    func pin(at instant: Date) {
        let parts = calendar().dateComponents([.hour, .minute], from: instant)
        selection = .pinned(day: instant,
                            offset: TimeInterval((parts.hour ?? 0) * 3600 + (parts.minute ?? 0) * 60))
    }

    /// Reads a time out of `text` and shows it. Returns false, and says so,
    /// when there is none.
    @discardableResult
    func show(timeIn text: String, clockStyle: ClockStyle, allowsBareHour: Bool = false) -> Bool {
        guard let parsed = TimeParser.parse(text, now: now, localZone: currentTimeZone(),
                                            cities: cities, allowsBareHour: allowsBareHour) else {
            let quoted = text.trimmingCharacters(in: .whitespacesAndNewlines)
            flash("No time found in \u{201C}\(quoted.prefix(40))\u{201D}")
            return false
        }
        pin(at: parsed.instant)
        flash(Self.conversionLine(parsed, now: now, localZone: currentTimeZone(), clockStyle: clockStyle))
        return true
    }

    /// "15:00 PST is Wed 00:00 here", or "Pinned at 15:30" for a time with no
    /// zone. The weekday appears only when the day differs from today.
    nonisolated static func conversionLine(_ parsed: ParsedTime, now: Date, localZone: TimeZone,
                                           clockStyle: ClockStyle) -> String {
        var format = clockStyle.timeFormat()
        if clockStyle.showsMeridiem() { format += " a" }
        func stamp(in zone: TimeZone) -> String {
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = zone
            let sameDay = calendar.isDate(parsed.instant, inSameDayAs: now)
            return DateFormatter.cached(format: sameDay ? format : "EEE " + format, timeZone: zone,
                                        locale: Locale(identifier: "en_US_POSIX")).string(from: parsed.instant)
        }
        guard let label = parsed.zoneLabel else { return "Pinned at \(stamp(in: localZone))" }
        return "\(stamp(in: parsed.timeZone)) \(label) is \(stamp(in: localZone)) here"
    }

    func flash(_ text: String) {
        notice = text
        noticeTask?.cancel()
        noticeTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(5))
            guard !Task.isCancelled else { return }
            self?.notice = nil
        }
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
    /// Berlin. The row keeps its place in the list and is renamed from the
    /// zone's city (`CityTimeZone.local(in:)`) whenever that differs.
    func refreshLocalCity(to zone: TimeZone) {
        if let index = cities.firstIndex(where: \.isLocal) {
            let local = CityTimeZone.local(in: zone)
            // The name check renames rows saved by 1.1 under the zone's long name.
            guard cities[index] != local else { return }
            cities[index] = local
        } else {
            cities.insert(CityTimeZone.local(in: zone), at: 0)
        }
        saveCities()
    }

    private func saveCities() {
        CityStorage.save(cities, to: userDefaults)
        onSave()
    }

    private func loadCities() {
        cities = CityStorage.load(from: userDefaults)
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
