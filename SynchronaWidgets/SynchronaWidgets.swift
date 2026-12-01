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

/// Small: your time and three cities, the chosen one first. Lock Screen: the chosen city.
struct ChosenCityWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "ChosenCity", intent: SelectCityIntent.self,
                               provider: ChosenCityProvider()) { entry in
            ChosenCityView(entry: entry)
        }
        .configurationDisplayName("City")
        .description("Your time and three of your cities. Pick which comes first.")
        .supportedFamilies(Self.families)
        .contentMarginsDisabled()
    }
}

extension ChosenCityWidget {
    /// The Mac has no Lock Screen, so only the desktop size.
    static var families: [WidgetFamily] {
        #if os(macOS)
        [.systemSmall]
        #else
        [.systemSmall, .accessoryRectangular, .accessoryInline, .accessoryCircular]
        #endif
    }
}

/// Medium: your time and up to seven cities in two columns. Large: the same eight as full rows.
struct CityListWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "CityList", provider: CityListProvider()) { entry in
            CityListView(entry: entry)
        }
        .configurationDisplayName("Cities")
        .description("Your time and up to seven of your cities. The arrows look an hour ahead or back.")
        .supportedFamilies([.systemMedium, .systemLarge])
        .contentMarginsDisabled()
    }
}
