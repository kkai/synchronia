import Foundation
import Testing
@testable import Synchrona

@Suite("Local row name")
struct LocalNameTests {
    @Test("Named after the zone's city", arguments: [
        ("Europe/Berlin", "Berlin"),
        ("America/New_York", "New York"),
        ("America/Argentina/Buenos_Aires", "Buenos Aires"),
        ("Asia/Tokyo", "Tokyo"),
    ])
    func cityFromIdentifier(identifier: String, expected: String) {
        let zone = TimeZone(identifier: identifier)!
        #expect(CityTimeZone.localName(for: zone) == expected)
        #expect(CityTimeZone.local(in: zone).isLocal)
    }

    @Test("Zones without a city keep a readable name")
    func noCityInIdentifier() {
        for identifier in ["UTC", "Etc/GMT+1"] {
            let name = CityTimeZone.localName(for: TimeZone(identifier: identifier)!)
            #expect(!name.isEmpty)
            #expect(!name.contains("Etc/"))
        }
    }
}
