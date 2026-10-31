import Foundation
import Testing
@testable import Synchrona

@Suite("City list persistence")
@MainActor
struct StoreTests {
    /// A private defaults domain per test, so tests neither see nor touch the
    /// app's own saved cities.
    private let defaults: UserDefaults

    init() {
        let suite = "SynchronaTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
    }

    private func makeStore(in zone: String? = nil) -> TimeZoneStore {
        guard let zone else { return TimeZoneStore(userDefaults: defaults, arguments: []) }
        return TimeZoneStore(userDefaults: defaults, arguments: [],
                             currentTimeZone: { TimeZone(identifier: zone)! })
    }

    private let newYork = CityTimeZone(cityName: "New York", timeZoneIdentifier: "America/New_York", isLocal: false)
    private let tokyo = CityTimeZone(cityName: "Tokyo", timeZoneIdentifier: "Asia/Tokyo", isLocal: false)
    private let london = CityTimeZone(cityName: "London", timeZoneIdentifier: "Europe/London", isLocal: false)

    @Test("a fresh store holds just the local city")
    func freshStore() {
        let store = makeStore()
        #expect(store.cities.count == 1)
        #expect(store.cities.first?.isLocal == true)
    }

    @Test("ids survive a save and reload; 1.0 minted new ones every launch")
    func stableIDs() {
        let store = makeStore()
        store.addCity(newYork)
        store.addCity(tokyo)
        let before = store.cities.map(\.id)

        let reloaded = makeStore()
        #expect(reloaded.cities.map(\.id) == before)
    }

    @Test("adding a city twice keeps one row")
    func duplicatesRefused() {
        let store = makeStore()
        store.addCity(tokyo)
        store.addCity(tokyo)
        #expect(store.cities.filter { $0.timeZoneIdentifier == "Asia/Tokyo" }.count == 1)
    }

    @Test("the search list can tell which cities are already rows")
    func duplicateDetection() {
        let store = makeStore()
        #expect(!store.hasCity(named: "Tokyo", timeZoneIdentifier: "Asia/Tokyo"))
        store.addCity(tokyo)
        #expect(store.hasCity(named: "Tokyo", timeZoneIdentifier: "Asia/Tokyo"))
        // Another name in the same zone is another row.
        #expect(!store.hasCity(named: "Osaka", timeZoneIdentifier: "Asia/Tokyo"))
    }

    @Test("a reorder is remembered")
    func reorderPersists() {
        let store = makeStore()
        [newYork, tokyo, london].forEach(store.addCity)
        // local, NY, Tokyo, London → move London to the top
        store.moveCities(from: IndexSet(integer: 3), to: 0)
        #expect(store.cities.map(\.cityName).first == "London")

        let reloaded = makeStore()
        #expect(reloaded.cities.map(\.id) == store.cities.map(\.id))
    }

    @Test("moving down uses List.onMove's pre-move destination index")
    func moveDown() {
        let store = makeStore()
        [newYork, tokyo, london].forEach(store.addCity)
        let local = store.cities[0].cityName
        // Drag the local row to just below Tokyo: destination 3 in the old list.
        store.moveCities(from: IndexSet(integer: 0), to: 3)
        #expect(store.cities.map(\.cityName) == ["New York", "Tokyo", local, "London"])
    }

    @Test("swipe-delete never removes the local city")
    func localIsKept() {
        let store = makeStore()
        store.addCity(tokyo)
        store.removeCities(at: IndexSet([0, 1]))
        #expect(store.cities.count == 1)
        #expect(store.cities.first?.isLocal == true)
    }

    @Test("reads a 1.0 save, which carried a UUID id and could hold duplicates")
    func readsVersion1Data() throws {
        let saved = """
        [
          {"id": "\(UUID().uuidString)", "cityName": "Berlin", "timeZoneIdentifier": "Europe/Berlin", "isLocal": true},
          {"id": "\(UUID().uuidString)", "cityName": "Tokyo", "timeZoneIdentifier": "Asia/Tokyo", "isLocal": false},
          {"id": "\(UUID().uuidString)", "cityName": "Tokyo", "timeZoneIdentifier": "Asia/Tokyo", "isLocal": false}
        ]
        """
        defaults.set(Data(saved.utf8), forKey: "SavedCities")

        let store = makeStore(in: "Europe/Berlin")
        #expect(store.cities.map(\.cityName) == ["Berlin", "Tokyo"])
        #expect(store.cities.first?.isLocal == true)
    }

    @Test("the local row follows the device to a new time zone; 1.0 kept the first one forever")
    func localFollowsTravel() {
        let tokyoStore = makeStore(in: "Asia/Tokyo")
        tokyoStore.addCity(newYork)
        #expect(tokyoStore.cities.first?.timeZoneIdentifier == "Asia/Tokyo")

        let berlinStore = makeStore(in: "Europe/Berlin")
        #expect(berlinStore.cities.first?.isLocal == true)
        #expect(berlinStore.cities.first?.timeZoneIdentifier == "Europe/Berlin")
        #expect(berlinStore.cities.map(\.cityName).contains("New York"), "other cities are kept")
        #expect(berlinStore.cities.filter(\.isLocal).count == 1)
    }

    @Test("a time-zone change while running moves the local row, keeping its place")
    func localFollowsLiveChange() {
        let store = makeStore(in: "Asia/Tokyo")
        store.addCity(newYork)
        store.moveCities(from: IndexSet(integer: 0), to: 2)  // local now last

        store.refreshLocalCity(to: TimeZone(identifier: "America/Los_Angeles")!)
        #expect(store.cities.last?.isLocal == true)
        #expect(store.cities.last?.timeZoneIdentifier == "America/Los_Angeles")
        #expect(makeStore(in: "America/Los_Angeles").cities.map(\.id) == store.cities.map(\.id))
    }

    @Test("a local row saved by 1.1 under the zone's long name is renamed to its city")
    func localRowRenamedFromLongName() {
        let old = CityTimeZone(cityName: "Central European Standard Time",
                               timeZoneIdentifier: "Europe/Berlin", isLocal: true)
        CityStorage.save([old, newYork], to: defaults)
        let store = makeStore(in: "Europe/Berlin")
        #expect(store.cities.first?.cityName == "Berlin")
        #expect(store.cities.map(\.cityName).contains("New York"))
    }

    @Test("Mac Move Up and Move Down shift the selected row and stop at the ends")
    func moveSelection() {
        let store = makeStore()
        [newYork, tokyo, london].forEach(store.addCity)   // local, NY, Tokyo, London
        store.selectedCityID = tokyo.id
        store.moveSelectedCity(by: -1)
        #expect(store.cities.map(\.cityName).suffix(3) == ["Tokyo", "New York", "London"])
        store.moveSelectedCity(by: 1)
        store.moveSelectedCity(by: 1)
        #expect(store.cities.last?.cityName == "Tokyo")
        #expect(!store.canMoveSelection(by: 1))
        #expect(makeStore().cities.last?.cityName == "Tokyo", "the order is saved")
    }

    @Test("a drop moves a row to the target's place")
    func dropMoves() {
        let store = makeStore()
        [newYork, tokyo, london].forEach(store.addCity)
        store.moveCity(withID: london.id, onto: newYork.id)
        #expect(store.cities.map(\.cityName).suffix(3) == ["London", "New York", "Tokyo"])
        store.moveCity(withID: london.id, onto: tokyo.id)
        #expect(store.cities.map(\.cityName).suffix(3) == ["New York", "Tokyo", "London"])
    }
}
