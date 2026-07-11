import SwiftUI

struct TimeZoneCard: View {
    let city: CityTimeZone
    let time: Date
    let referenceTime: Date

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(city.cityName)
                        .font(Theme.medium(20))
                        .foregroundColor(Theme.paper)

                    Spacer()

                    if city.isDaytime(for: time) {
                        Image(systemName: "sun.max.fill")
                            .foregroundColor(city.isLocal ? Theme.paper : Theme.solar)
                            .font(.title3)
                    } else {
                        Image(systemName: "moon.fill")
                            .foregroundColor(city.isLocal ? Theme.paper.opacity(0.7) : Theme.lunar)
                            .font(.title3)
                    }
                }

                Text(city.abbreviation)
                    .font(Theme.mono(13))
                    .foregroundColor(city.isLocal ? Theme.paper.opacity(0.65) : Theme.mist)
            }

            Spacer()

            VStack(alignment: .trailing) {
                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text(city.timeString(for: time))
                        .font(Theme.display(52))
                        .foregroundColor(Theme.paper)
                        .monospacedDigit()
                        .accessibilityIdentifier("cardTime-\(city.cityName)")

                    VStack(alignment: .leading) {
                        Text(city.amPmString(for: time))
                            .font(Theme.mono(15))
                            .foregroundColor(city.isLocal ? Theme.paper.opacity(0.65) : Theme.mist)
                            .offset(y: -8)

                        let dayOffset = city.dayOffset(from: referenceTime, for: time)
                        if dayOffset != 0 {
                            Text(dayOffset > 0 ? "+\(dayOffset) DAY" : "\(dayOffset) DAY")
                                .font(Theme.mono(10, medium: true))
                                .foregroundColor(city.isLocal ? Theme.paper : Theme.solar)
                                .offset(y: -4)
                        }
                    }
                }
            }
        }
        .padding(.vertical, 20)
        .padding(.horizontal, 20)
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
