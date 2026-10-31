import Foundation

/// The App Group the iOS app and its widgets share, and the one-time move of
/// the 1.1 data into it.
///
/// Up to 1.1 the city list and the clock style lived in the app's own
/// `UserDefaults.standard`, which a widget extension cannot read. From 1.2 on
/// iOS they live in the group's suite. The Mac has no widgets, so it keeps
/// `.standard` and needs no group entitlement.
enum AppGroup {
    static let identifier = "group.de.kaikunze.Synchrona"

    /// Set in the group suite once the copy has run, so it runs once.
    static let migratedKey = "migratedFromStandardDefaults"

    /// Everything the app stores.
    static let migratedKeys = [CityStorage.key, Preference.clockStyle]

    /// Copies the app's keys from `old` into `new`, once. A key the new
    /// suite already holds is left alone, and `old` is not cleared, so a
    /// downgrade to 1.1 still finds its data. Returns whether it copied.
    ///
    /// Only the app calls this: a widget's `.standard` is its own, empty, and
    /// running it there would mark the move done with nothing moved.
    @discardableResult
    static func migrate(from old: UserDefaults, to new: UserDefaults) -> Bool {
        guard !new.bool(forKey: migratedKey) else { return false }
        for key in migratedKeys where new.object(forKey: key) == nil {
            if let value = old.object(forKey: key) { new.set(value, forKey: key) }
        }
        new.set(true, forKey: migratedKey)
        return true
    }
}

extension UserDefaults {
    /// Where the city list and the preferences live: the App Group's suite on
    /// iOS, the app's own defaults on the Mac.
    nonisolated(unsafe) static let synchrona: UserDefaults = {
        #if os(iOS)
        UserDefaults(suiteName: AppGroup.identifier) ?? .standard
        #else
        .standard
        #endif
    }()
}

/// The saved city list, readable by the app and the widgets alike.
enum CityStorage {
    static let key = "SavedCities"

    static func load(from defaults: UserDefaults) -> [CityTimeZone] {
        guard let data = defaults.data(forKey: key),
              let decoded = try? JSONDecoder().decode([CityTimeZone].self, from: data) else { return [] }
        // Drop duplicates 1.0 allowed in, keeping the first of each.
        var seen = Set<CityTimeZone.ID>()
        return decoded.filter { seen.insert($0.id).inserted }
    }

    static func save(_ cities: [CityTimeZone], to defaults: UserDefaults) {
        if let encoded = try? JSONEncoder().encode(cities) {
            defaults.set(encoded, forKey: key)
        }
    }
}
