import SwiftUI

struct TimeZoneCard: View {
    let city: CityTimeZone
    let time: Date
    let referenceTime: Date

    @AppStorage(Preference.clockStyle) private var clockStyle: ClockStyle = .system

    /// The local row is a saturated `meridian` block in both appearances, while
    /// the other rows follow the appearance. So text colour depends on which
    /// row it is, not on light or dark — in dark mode both happen to be pale,
    /// which is why this never mattered before light mode existed.
    private var primaryText: Color { city.isLocal ? Theme.onMeridian : Theme.paper }
    private var secondaryText: Color {
        city.isLocal ? Theme.onMeridian.opacity(0.65) : Theme.mist
    }
    /// Sun, moon and the DAY badge: the accent hues read against `panel`, but
    /// over the blue block they would fight it, so there they go pale.
    private var accent: Color { city.isLocal ? Theme.onMeridian : Theme.solar }

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(city.cityName)
                        .font(Theme.medium(20))
                        .foregroundColor(primaryText)

                    Spacer()

                    if city.isDaytime(for: time) {
                        Image(systemName: "sun.max.fill")
                            .foregroundColor(accent)
                            .font(.title3)
                    } else {
                        Image(systemName: "moon.fill")
                            .foregroundColor(city.isLocal ? Theme.onMeridian.opacity(0.7) : Theme.lunar)
                            .font(.title3)
                    }
                }

                Text(city.abbreviation)
                    .font(Theme.mono(13))
                    .foregroundColor(secondaryText)
            }

            Spacer()

            VStack(alignment: .trailing) {
                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text(city.timeString(for: time, format: clockStyle.timeFormat()))
                        .font(Theme.display(52))
                        .foregroundColor(primaryText)
                        .monospacedDigit()
                        .accessibilityIdentifier("cardTime-\(city.cityName)")

                    VStack(alignment: .leading) {
                        if clockStyle.showsMeridiem() {
                            Text(city.amPmString(for: time))
                                .font(Theme.mono(15))
                                .foregroundColor(secondaryText)
                                .offset(y: -8)
                                .accessibilityIdentifier("cardMeridiem-\(city.cityName)")
                        }

                        let dayOffset = city.dayOffset(from: referenceTime, for: time)
                        if dayOffset != 0 {
                            Text(dayOffset > 0 ? "+\(dayOffset) DAY" : "\(dayOffset) DAY")
                                .font(Theme.mono(10, medium: true))
                                .foregroundColor(accent)
                                .offset(y: -4)
                        }
                    }
                }
            }
        }
        .padding(.vertical, 20)
        .padding(.horizontal, 20)
        #if os(macOS)
        // Cap the content, not the row. A Mac window can be 2000pt wide, and
        // name-hard-left with time-hard-right leaves a lake between them; the
        // ledger reading only works while the two are in the same glance. The
        // block itself still runs full width, which is the design.
        .frame(maxWidth: 820)
        .frame(maxWidth: .infinity)
        #endif
        .background(
            Rectangle()
                .fill(city.isLocal ? Theme.meridian : Theme.panel)
        )
    }
}

#Preview {
    let city = CityTimeZone(cityName: "New York", timeZoneIdentifier: "America/New_York", isLocal: false)

    TimeZoneCard(city: city, time: Date(), referenceTime: Date())
}
