import AppIntents
import WidgetKit

/// The list widget's arrows: an hour earlier or later. WidgetKit reloads the
/// widget's timeline after `perform`, which reads the new shift.
struct ShiftWidgetTimeIntent: AppIntent {
    static let title: LocalizedStringResource = "Shift Widget Time"
    static let isDiscoverable = false

    @Parameter(title: "Hours")
    var hours: Int

    init() {}

    init(hours: Int) {
        self.hours = hours
    }

    func perform() async throws -> some IntentResult {
        WidgetShift.shift(by: hours)
        return .result()
    }
}

/// The middle of the bar: back to now.
struct ResetWidgetTimeIntent: AppIntent {
    static let title: LocalizedStringResource = "Widget Back to Now"
    static let isDiscoverable = false

    init() {}

    func perform() async throws -> some IntentResult {
        WidgetShift.reset()
        return .result()
    }
}
