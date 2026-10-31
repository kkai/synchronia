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
    private var secondary: Color { isLocal ? Theme.onMeridian.opacity(0.7) : Theme.mist }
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

struct ChosenCityView: View {
    let entry: ClockEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        switch family {
        case .accessoryInline: inline
        case .accessoryCircular: circular
        case .accessoryRectangular: rectangular
        default: small
        }
    }

    private func reading(_ city: CityTimeZone) -> Reading {
        Reading(city: city, date: entry.date, reference: entry.date, style: entry.clockStyle)
    }

    /// Your time over the chosen city, one block each, a 1pt seam between.
    private var small: some View {
        VStack(spacing: 1) {
            LedgerRow(reading: reading(entry.local), timeSize: 30, stacked: true)
            if let city = entry.city {
                LedgerRow(reading: reading(city), timeSize: 30, stacked: true)
            } else {
                Text("Add a city in Synchrona")
                    .font(Theme.book(12, relativeTo: .caption))
                    .foregroundColor(Theme.mist)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Theme.panel)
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

    var body: some View {
        let cities = [entry.local] + entry.cities.prefix(3)
        VStack(spacing: 1) {
            ForEach(cities) { city in
                LedgerRow(reading: Reading(city: city, date: entry.date, reference: entry.date,
                                           style: entry.clockStyle),
                          timeSize: cities.count > 3 ? 24 : 30)
            }
            if entry.cities.isEmpty {
                Text("Add cities in Synchrona")
                    .font(Theme.book(12, relativeTo: .caption))
                    .foregroundColor(Theme.mist)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Theme.panel)
            }
        }
        .containerBackground(for: .widget) { Theme.abyss }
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

#Preview("Lock Screen", as: .accessoryRectangular) {
    ChosenCityWidget()
} timeline: {
    ClockEntry.placeholder
}
