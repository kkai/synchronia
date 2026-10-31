import AppIntents
import WidgetKit

/// A city from the app's list, as a widget parameter.
struct CityEntity: AppEntity {
    let id: String
    let name: String

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "City"
    static let defaultQuery = CityQuery()

    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(name)") }

    init(_ city: CityTimeZone) {
        id = city.id
        name = city.cityName
    }
}

/// The cities the user added in the app; the widget offers only those.
struct CityQuery: EntityQuery {
    func entities(for identifiers: [CityEntity.ID]) async throws -> [CityEntity] {
        Self.cities().filter { identifiers.contains($0.id) }.map(CityEntity.init)
    }

    func suggestedEntities() async throws -> [CityEntity] {
        Self.cities().map(CityEntity.init)
    }

    func defaultResult() async -> CityEntity? {
        Self.cities().first.map(CityEntity.init)
    }

    static func cities() -> [CityTimeZone] {
        CityStorage.load(from: .synchrona).filter { !$0.isLocal }
    }
}

struct SelectCityIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Choose City"
    static let description = IntentDescription("Pick which of your cities the widget shows.")

    @Parameter(title: "City")
    var city: CityEntity?

    init() {}
}
