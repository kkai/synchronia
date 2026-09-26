import Foundation
import Testing
@testable import Synchrona

@Suite("City search")
struct CitySearchTests {

    @Test("an empty search shows the curated cities")
    func emptyShowsCurated() {
        #expect(WorldCity.search("").map(\.name) == WorldCity.popularCities.map(\.name))
    }

    @Test("finds zones beyond the curated twenty; 1.0 could not",
          arguments: [("Honolulu", "Pacific/Honolulu"), ("Lisbon", "Europe/Lisbon"),
                      ("buenos aires", "America/Argentina/Buenos_Aires")])
    func findsAnyZone(query: String, identifier: String) {
        #expect(WorldCity.search(query).contains { $0.timeZoneIdentifier == identifier })
    }

    @Test("curated cities come first, and no zone is listed twice")
    func curatedFirstNoDuplicates() {
        let results = WorldCity.search("Tokyo")
        #expect(results.first?.name == "Tokyo")
        #expect(results.filter { $0.timeZoneIdentifier == "Asia/Tokyo" }.count == 1)

        let all = WorldCity.popularCities + WorldCity.allZones
        #expect(Set(all.map(\.timeZoneIdentifier)).count == all.count)
    }

    @Test("leaves out Etc/ offsets and bare identifiers like UTC")
    func noPseudoZones() {
        #expect(!WorldCity.allZones.contains { $0.timeZoneIdentifier.hasPrefix("Etc/") || !$0.timeZoneIdentifier.contains("/") })
    }
}
