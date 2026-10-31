import WidgetKit
import SwiftUI

@main
struct SynchronaWidgets: WidgetBundle {
    init() {
        // The extension is its own process with its own bundle; the Fira
        // fonts are copied into it from Shared/ and registered here.
        FontLoader.registerAll()
    }

    var body: some Widget {
        ChosenCityWidget()
        CityListWidget()
    }
}

/// Small: your time over one chosen city. Lock Screen: the chosen city.
struct ChosenCityWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "ChosenCity", intent: SelectCityIntent.self,
                               provider: ChosenCityProvider()) { entry in
            ChosenCityView(entry: entry)
        }
        .configurationDisplayName("City")
        .description("Your time and one of your cities.")
        .supportedFamilies([.systemSmall, .accessoryRectangular, .accessoryInline, .accessoryCircular])
        .contentMarginsDisabled()
    }
}

/// Medium: your time and up to three of your cities.
struct CityListWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "CityList", provider: CityListProvider()) { entry in
            CityListView(entry: entry)
        }
        .configurationDisplayName("Cities")
        .description("Your time and the first three cities in your list.")
        .supportedFamilies([.systemMedium])
        .contentMarginsDisabled()
    }
}
