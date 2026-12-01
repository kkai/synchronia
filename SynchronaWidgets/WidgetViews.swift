import WidgetKit
import SwiftUI

/// What a widget row shows for one city at one instant.
private struct Reading {
    let city: CityTimeZone
    let date: Date
    let reference: Date
    let style: ClockStyle

    var time: String { city.timeString(for: date, format: style.timeFormat()) }
    var meridiem: String? { style.showsMeridiem() ? city.amPmString(for: date) : nil }
    /// Time with AM/PM, for the one-line accessories.
    var fullTime: String { [time, meridiem].compactMap { $0 }.joined(separator: " ") }
    var abbreviation: String { city.abbreviation(at: date) }
    var isDaytime: Bool { city.isDaytime(for: date) }
    var dayOffset: Int { city.dayOffset(from: reference, for: date) }
    var dayBadge: String? {
        switch dayOffset {
        case 0: nil
        case let days where days > 0: "+\(days) DAY"
        case let days: "\(days) DAY"
        }
    }
    var spoken: String {
        city.spokenDescription(at: date, reference: reference, clockStyle: style)
    }
}

/// The app's ledger row, sized for a widget: name and zone on the left, the
/// time on the right, the local row on the ultramarine block.
private struct LedgerRow: View {
    let reading: Reading
    var timeSize: CGFloat
    var stacked = false

    private var isLocal: Bool { reading.city.isLocal }
    private var primary: Color { isLocal ? Theme.onMeridian : Theme.paper }
    private var secondary: Color { isLocal ? Theme.onMeridianQuiet(0.7) : Theme.mist }
    private var accent: Color { isLocal ? Theme.onMeridian : Theme.solar }

    var body: some View {
        Group {
            if stacked {
                VStack(alignment: .leading, spacing: 0) {
                    label
                    Spacer(minLength: 0)
                    time
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            } else {
                HStack(alignment: .center) {
                    label
                    Spacer(minLength: 8)
                    time
                }
                .frame(maxHeight: .infinity)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, stacked ? 10 : 4)
        .background(isLocal ? Theme.meridian : Theme.panel)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(reading.spoken)
    }

    private var label: some View {
        VStack(alignment: .leading, spacing: 1) {
            HStack(spacing: 4) {
                Text(reading.city.placeName)
                    .font(Theme.medium(13, relativeTo: .footnote))
                    .foregroundColor(primary)
                    .lineLimit(1)
                Image(systemName: reading.isDaytime ? "sun.max.fill" : "moon.fill")
                    .font(.caption2)
                    .foregroundColor(reading.isDaytime ? accent : (isLocal ? secondary : Theme.lunar))
            }
            HStack(spacing: 4) {
                Text(reading.abbreviation)
                    .font(Theme.mono(10, relativeTo: .caption2))
                    .foregroundColor(secondary)
                if let badge = reading.dayBadge {
                    Text(badge)
                        .font(Theme.mono(10, medium: true, relativeTo: .caption2))
                        .foregroundColor(accent)
                }
            }
            .lineLimit(1)
        }
    }

    private var time: some View {
        HStack(alignment: .firstTextBaseline, spacing: 2) {
            Text(reading.time)
                .font(Theme.display(timeSize, relativeTo: .title))
                .foregroundColor(primary)
                .monospacedDigit()
                .widgetAccentable()
            if let meridiem = reading.meridiem {
                Text(meridiem)
                    .font(Theme.mono(11, relativeTo: .caption2))
                    .foregroundColor(secondary)
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.5)
    }
}

/// A ledger row cut down for four-to-a-column layouts: name and sun or
/// moon on the left, the time on the right. The zone name is left out; at
/// this height it would be unreadable.
private struct CompactRow: View {
    let reading: Reading
    var timeSize: CGFloat = 20

    private var isLocal: Bool { reading.city.isLocal }
    private var primary: Color { isLocal ? Theme.onMeridian : Theme.paper }
    private var secondary: Color { isLocal ? Theme.onMeridianQuiet(0.7) : Theme.mist }
    private var accent: Color { isLocal ? Theme.onMeridian : Theme.solar }

    var body: some View {
        HStack(alignment: .center, spacing: 4) {
            Text(reading.city.placeName)
                .font(Theme.medium(12, relativeTo: .caption))
                .foregroundColor(primary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Image(systemName: reading.isDaytime ? "sun.max.fill" : "moon.fill")
                .font(.system(size: 9))
                .foregroundColor(reading.isDaytime ? accent : (isLocal ? secondary : Theme.lunar))
            Spacer(minLength: 4)
            if reading.dayOffset != 0 {
                Text(reading.dayOffset > 0 ? "+\(reading.dayOffset)" : "\(reading.dayOffset)")
                    .font(Theme.mono(9, medium: true, relativeTo: .caption2))
                    .foregroundColor(accent)
            }
            HStack(alignment: .firstTextBaseline, spacing: 1) {
                Text(reading.time)
                    .font(Theme.display(timeSize, relativeTo: .title3))
                    .foregroundColor(primary)
                    .monospacedDigit()
                    .widgetAccentable()
                if let meridiem = reading.meridiem {
                    Text(meridiem)
                        .font(Theme.mono(8, relativeTo: .caption2))
                        .foregroundColor(secondary)
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .layoutPriority(1)
        }
        .padding(.horizontal, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(isLocal ? Theme.meridian : Theme.panel)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(reading.spoken)
    }
}

/// "Add cities in Synchrona", filling the space a row would take.
private struct EmptyListHint: View {
    var text = "Add cities in Synchrona"
    var body: some View {
        Text(text)
            .font(Theme.book(12, relativeTo: .caption))
            .foregroundColor(Theme.mist)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.panel)
    }
}

struct ChosenCityView: View {
    let entry: ClockEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        #if os(iOS)
        switch family {
        case .accessoryInline: inline
        case .accessoryCircular: circular
        case .accessoryRectangular: rectangular
        default: small
        }
        #else
        small
        #endif
    }

    private func reading(_ city: CityTimeZone) -> Reading {
        Reading(city: city, date: entry.date, reference: entry.date, style: entry.clockStyle)
    }

    /// Your time and three cities, the chosen one first, a 1pt seam between.
    private var small: some View {
        let cities = [entry.local] + entry.cities.prefix(3)
        return VStack(spacing: 1) {
            ForEach(cities) { CompactRow(reading: reading($0)) }
            if entry.cities.isEmpty {
                EmptyListHint(text: "Add a city in Synchrona")
            }
        }
        .containerBackground(for: .widget) { Theme.abyss }
    }

    /// The chosen city, else your own.
    private var featured: Reading { reading(entry.city ?? entry.local) }

    private var rectangular: some View {
        let reading = featured
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 4) {
                Image(systemName: reading.isDaytime ? "sun.max.fill" : "moon.fill")
                    .font(.caption2)
                Text(reading.city.placeName)
                    .font(Theme.medium(13, relativeTo: .headline))
                    .lineLimit(1)
            }
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(reading.time)
                    .font(Theme.display(30, relativeTo: .title))
                    .monospacedDigit()
                    .widgetAccentable()
                if let meridiem = reading.meridiem {
                    Text(meridiem).font(Theme.mono(11, relativeTo: .caption2))
                }
                if let badge = reading.dayBadge {
                    Text(badge).font(Theme.mono(10, medium: true, relativeTo: .caption2))
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(reading.spoken)
        .containerBackground(for: .widget) { Color.clear }
    }

    private var inline: some View {
        let reading = featured
        return Label("\(reading.city.placeName) \(reading.fullTime)",
                     systemImage: reading.isDaytime ? "sun.max.fill" : "moon.fill")
            .containerBackground(for: .widget) { Color.clear }
    }

    private var circular: some View {
        let reading = featured
        return ZStack {
            AccessoryWidgetBackground()
            VStack(spacing: 0) {
                Text(reading.abbreviation)
                    .font(Theme.mono(10, medium: true, relativeTo: .caption2))
                Text(reading.time)
                    .font(Theme.medium(15, relativeTo: .body))
                    .monospacedDigit()
                    .minimumScaleFactor(0.6)
                    .widgetAccentable()
            }
            .lineLimit(1)
            .padding(.horizontal, 4)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(reading.spoken)
        .containerBackground(for: .widget) { Color.clear }
    }
}

struct CityListView: View {
    let entry: ClockEntry
    @Environment(\.widgetFamily) private var family

    /// Your time first, then the list, eight at most; one row fewer on the
    /// large widget, which gives that space to the arrows.
    private var cities: [CityTimeZone] { [entry.local] + entry.cities.prefix(family == .systemLarge ? 6 : 7) }

    /// The rows show the shifted instant; the DAY badges still count from now.
    private func reading(_ city: CityTimeZone) -> Reading {
        Reading(city: city, date: entry.shown, reference: entry.date, style: entry.clockStyle)
    }

    var body: some View {
        VStack(spacing: 1) {
            rows
            ShiftBar(entry: entry)
        }
        .containerBackground(for: .widget) { Theme.abyss }
    }

    private var rows: some View {
        Group {
            if entry.cities.isEmpty {
                VStack(spacing: 1) {
                    LedgerRow(reading: reading(entry.local), timeSize: 30)
                    EmptyListHint()
                }
            } else if family == .systemLarge {
                // Full rows, zone names included, up to seven.
                VStack(spacing: 1) {
                    ForEach(cities) { LedgerRow(reading: reading($0), timeSize: cities.count > 5 ? 24 : 28) }
                    if cities.count < 7 { Spacer(minLength: 0).frame(maxHeight: .infinity) }
                }
            } else if cities.count <= 4 {
                // Up to four fit the full-width rows of 1.2's first cut.
                VStack(spacing: 1) {
                    ForEach(cities) { LedgerRow(reading: reading($0), timeSize: cities.count > 3 ? 24 : 30) }
                }
            } else {
                // Five to eight: two columns of four, read down then across.
                HStack(spacing: 1) {
                    column(Array(cities.prefix(4)))
                    column(Array(cities.dropFirst(4)))
                }
            }
        }
    }

    private func column(_ cities: [CityTimeZone]) -> some View {
        VStack(spacing: 1) {
            ForEach(cities) { CompactRow(reading: reading($0)) }
            ForEach(cities.count..<4, id: \.self) { _ in Theme.panel }
        }
    }
}

/// An hour earlier, back to now, an hour later: the list widget scrubs
/// without opening the app. Buttons run intents in the extension (iOS 17,
/// macOS 14), so this is the whole interaction.
private struct ShiftBar: View {
    let entry: ClockEntry

    var body: some View {
        HStack(spacing: 1) {
            Button(intent: ShiftWidgetTimeIntent(hours: -1)) {
                arrow("chevron.left")
            }
            .accessibilityLabel("One hour earlier")

            Button(intent: ResetWidgetTimeIntent()) {
                Text(center)
                    .font(Theme.mono(11, medium: entry.shiftHours != 0, relativeTo: .caption2))
                    .foregroundColor(entry.shiftHours == 0 ? Theme.mist : Theme.solar)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Theme.panel)
            }
            .accessibilityLabel(entry.shiftHours == 0 ? "Now" : "\(center). Back to now")
            .disabled(entry.shiftHours == 0)

            Button(intent: ShiftWidgetTimeIntent(hours: 1)) {
                arrow("chevron.right")
            }
            .accessibilityLabel("One hour later")
        }
        .buttonStyle(.plain)
        .frame(height: 26)
    }

    /// "Now", or "+2h · back to now".
    private var center: String {
        guard let label = WidgetShift.label(entry.shiftHours) else { return "Now" }
        return "\(label) · back to now"
    }

    private func arrow(_ symbol: String) -> some View {
        Image(systemName: symbol)
            .font(.system(size: 11, weight: .semibold))
            .foregroundColor(Theme.paper)
            .frame(width: 52)
            .frame(maxHeight: .infinity)
            .background(Theme.panel)
            .contentShape(Rectangle())
    }
}

#Preview("Small", as: .systemSmall) {
    ChosenCityWidget()
} timeline: {
    ClockEntry.placeholder
}

#Preview("Medium", as: .systemMedium) {
    CityListWidget()
} timeline: {
    ClockEntry.placeholder
}

#Preview("Large", as: .systemLarge) {
    CityListWidget()
} timeline: {
    ClockEntry.placeholder
}

#if os(iOS)
#Preview("Lock Screen", as: .accessoryRectangular) {
    ChosenCityWidget()
} timeline: {
    ClockEntry.placeholder
}
#endif
