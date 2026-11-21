import Foundation
import Testing
@testable import Synchrona

@Suite("App Group migration")
struct AppGroupTests {
    private func makeDefaults() -> (UserDefaults, String) {
        let suite = "SynchronaTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        return (defaults, suite)
    }

    private let tokyo = CityTimeZone(cityName: "Tokyo", timeZoneIdentifier: "Asia/Tokyo", isLocal: false)

    @Test("copies the 1.1 city list and clock style into the group suite")
    func copiesOnce() {
        let (old, oldName) = makeDefaults()
        let (new, newName) = makeDefaults()
        defer { old.removePersistentDomain(forName: oldName); new.removePersistentDomain(forName: newName) }
        CityStorage.save([tokyo], to: old)
        old.set(ClockStyle.twentyFourHour.rawValue, forKey: Preference.clockStyle)

        #expect(AppGroup.migrate(from: old, to: new))
        #expect(CityStorage.load(from: new) == [tokyo])
        #expect(new.string(forKey: Preference.clockStyle) == "twentyFourHour")
        #expect(CityStorage.load(from: old) == [tokyo], "the old copy stays, for a downgrade")
    }

    @Test("runs once: later changes in the old suite are not copied again")
    func onlyOnce() {
        let (old, oldName) = makeDefaults()
        let (new, newName) = makeDefaults()
        defer { old.removePersistentDomain(forName: oldName); new.removePersistentDomain(forName: newName) }
        AppGroup.migrate(from: old, to: new)
        CityStorage.save([tokyo], to: old)
        #expect(!AppGroup.migrate(from: old, to: new))
        #expect(CityStorage.load(from: new).isEmpty)
    }

    @Test("never overwrites data already in the group suite")
    func keepsNewData() {
        let (old, oldName) = makeDefaults()
        let (new, newName) = makeDefaults()
        defer { old.removePersistentDomain(forName: oldName); new.removePersistentDomain(forName: newName) }
        let london = CityTimeZone(cityName: "London", timeZoneIdentifier: "Europe/London", isLocal: false)
        CityStorage.save([tokyo], to: old)
        CityStorage.save([london], to: new)
        AppGroup.migrate(from: old, to: new)
        #expect(CityStorage.load(from: new) == [london])
    }

    @Test("a fresh install has nothing to copy and still marks the move done")
    func freshInstall() {
        let (old, oldName) = makeDefaults()
        let (new, newName) = makeDefaults()
        defer { old.removePersistentDomain(forName: oldName); new.removePersistentDomain(forName: newName) }
        #expect(AppGroup.migrate(from: old, to: new))
        #expect(new.bool(forKey: AppGroup.migratedKey))
        #expect(new.object(forKey: CityStorage.key) == nil)
    }

    @Test("a store on the migrated suite shows the 1.1 cities")
    @MainActor
    func storeReadsMigrated() {
        let (old, oldName) = makeDefaults()
        let (new, newName) = makeDefaults()
        defer { old.removePersistentDomain(forName: oldName); new.removePersistentDomain(forName: newName) }
        CityStorage.save([tokyo], to: old)
        AppGroup.migrate(from: old, to: new)
        let store = TimeZoneStore(userDefaults: new, arguments: [])
        #expect(store.cities.contains(tokyo))
    }

    @Test("copies the Mac's menu bar settings too (1.3 moved the Mac into the group)")
    func copiesMenuBarKeys() {
        let (old, oldName) = makeDefaults()
        let (new, newName) = makeDefaults()
        defer { old.removePersistentDomain(forName: oldName); new.removePersistentDomain(forName: newName) }
        CityStorage.save([tokyo], to: old)
        old.set(true, forKey: Preference.showsMenuBarExtra)
        old.set(tokyo.id, forKey: Preference.menuBarCityID)

        #expect(AppGroup.migrate(from: old, to: new))
        #expect(new.bool(forKey: Preference.showsMenuBarExtra))
        #expect(new.string(forKey: Preference.menuBarCityID) == tokyo.id)
        #expect(CityStorage.load(from: new) == [tokyo])
    }

    @Test("the app's store is the group suite on every platform, not its own defaults")
    func synchronaIsTheGroupSuite() {
        let key = "SynchronaTests.probe.\(UUID().uuidString)"
        defer { UserDefaults.synchrona.removeObject(forKey: key) }
        UserDefaults.synchrona.set("x", forKey: key)
        #expect(UserDefaults(suiteName: AppGroup.identifier)?.string(forKey: key) == "x")
        #expect(UserDefaults.synchrona !== UserDefaults.standard)
    }
}
