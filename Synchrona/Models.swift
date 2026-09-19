import Foundation

struct CityTimeZone: Identifiable, Codable {
    let id = UUID()
    let cityName: String
    let timeZoneIdentifier: String
    let isLocal: Bool
    
    var timeZone: TimeZone {
        TimeZone(identifier: timeZoneIdentifier) ?? TimeZone.current
    }
    
    var abbreviation: String {
        timeZone.abbreviation() ?? ""
    }
    
    func time(for date: Date) -> Date {
        return date
    }
    
    func timeString(for date: Date, format: String = "h:mm") -> String {
        let formatter = DateFormatter()
        formatter.timeZone = timeZone
        formatter.dateFormat = format
        return formatter.string(from: date)
    }

    /// Only meaningful on a 12-hour clock; the caller decides whether to show it.
    func amPmString(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.timeZone = timeZone
        formatter.dateFormat = "a"
        return formatter.string(from: date)
    }
    
    func isDaytime(for date: Date) -> Bool {
        var calendar = Calendar.current
        calendar.timeZone = timeZone
        let hour = calendar.component(.hour, from: date)
        return hour >= 6 && hour < 20
    }
    
    func dayOffset(from referenceDate: Date, for date: Date) -> Int {
        let calendar = Calendar.current
        
        // Get the day in the local timezone (reference)
        let localComponents = calendar.dateComponents([.day], from: referenceDate)
        let refDay = localComponents.day ?? 0
        
        // Get the day in this city's timezone
        let targetComponents = calendar.dateComponents(in: timeZone, from: date)
        let targetDay = targetComponents.day ?? 0
        
        return targetDay - refDay
    }
}

class TimeZoneStore: ObservableObject {
    @Published var cities: [CityTimeZone] = []
    @Published var selectedTime = Date()
    @Published var timeOffset: TimeInterval = 0

    /// Whether the add-city sheet is up.
    ///
    /// This lives on the store rather than in a view because on macOS the File
    /// menu has to be able to open it, and a menu command cannot reach a
    /// `@State` inside `ContentView`.
    @Published var isPresentingCitySearch = false

    /// The row the user has selected, for Remove City. `nil` on iOS, where
    /// removal is a context menu on a specific row instead.
    @Published var selectedCityID: CityTimeZone.ID?

    /// The hour the app opened at, so "Jump to Now" has somewhere to go back to.
    private(set) var openedAtHour: TimeInterval = 0
    
    private let userDefaults = UserDefaults.standard
    private let citiesKey = "SavedCities"
    
    init() {
        // UI tests pass -uitest-reset for a deterministic starting state
        if ProcessInfo.processInfo.arguments.contains("-uitest-reset") {
            userDefaults.removeObject(forKey: citiesKey)
        }
        loadCities()
        addLocalCityIfNeeded()
        // App Store screenshot runs pass -uitest-demo for a populated city list
        if ProcessInfo.processInfo.arguments.contains("-uitest-demo") {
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
        // Initialize to current hour (0-23)
        let currentHour = Calendar.current.component(.hour, from: Date())
        timeOffset = TimeInterval(currentHour) * 3600
        openedAtHour = timeOffset
    }

    /// Return the scrubber to the present.
    func jumpToNow() {
        selectedTime = Date()
        let hour = Calendar.current.component(.hour, from: selectedTime)
        let minute = Calendar.current.component(.minute, from: selectedTime)
        timeOffset = TimeInterval(hour) * 3600 + TimeInterval(minute) * 60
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
    
    var projectedTime: Date {
        // Calculate the projected time based on the slider position (0-24 hours)
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: selectedTime)
        let hoursFromSlider = timeOffset / 3600
        
        return today.addingTimeInterval(hoursFromSlider * 3600)
    }
    
    func addCity(_ city: CityTimeZone) {
        cities.append(city)
        saveCities()
    }
    
    func removeCity(_ city: CityTimeZone) {
        cities.removeAll { $0.id == city.id }
        saveCities()
    }
    
    private func addLocalCityIfNeeded() {
        if cities.isEmpty {
            let localTimeZone = TimeZone.current
            let cityName = localTimeZone.localizedName(for: .generic, locale: .current) ?? "Local"
            let localCity = CityTimeZone(
                cityName: cityName,
                timeZoneIdentifier: localTimeZone.identifier,
                isLocal: true
            )
            addCity(localCity)
        }
    }
    
    private func saveCities() {
        if let encoded = try? JSONEncoder().encode(cities) {
            userDefaults.set(encoded, forKey: citiesKey)
        }
    }
    
    private func loadCities() {
        if let data = userDefaults.data(forKey: citiesKey),
           let decoded = try? JSONDecoder().decode([CityTimeZone].self, from: data) {
            cities = decoded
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
}