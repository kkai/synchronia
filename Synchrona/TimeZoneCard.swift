import SwiftUI

struct TimeZoneCard: View {
    let city: CityTimeZone
    let time: Date
    let referenceTime: Date
    /// The city's own 24 hours under the name and time, with a cursor at its
    /// time (`LedgerLayout.bands`: iPad and iPhone Duo's inner display).
    var showsDayBand = false

    @AppStorage(Preference.clockStyle, store: .synchrona) private var clockStyle: ClockStyle = .system
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// The local row is a saturated `meridian` block in both appearances, while
    /// the other rows follow the appearance. So text colour depends on which
    /// row it is, not on light or dark — in dark mode both happen to be pale,
    /// which is why this never mattered before light mode existed.
    private var primaryText: Color { city.isLocal ? Theme.onMeridian : Theme.paper }
    private var secondaryText: Color {
        city.isLocal ? Theme.onMeridianQuiet(0.8) : Theme.mist
    }
    /// Sun, moon and the DAY badge: the accent hues read against `panel`, but
    /// over the blue block they would fight it, so there they go pale.
    private var accent: Color { city.isLocal ? Theme.onMeridian : Theme.solar }

    /// A clock change in the coming week that moves this row's gap to you,
    /// or, on your own row, your next change. Counted from now, not from the
    /// scrubbed time: it is news, not a property of the moment picked.
    private var clockNotice: (line: String, sentence: String)? {
        let local = TimeZone.current
        if city.isLocal {
            guard let change = ClockChange.upcoming(in: city.timeZone, after: referenceTime) else { return nil }
            let line = change.line(relativeTo: referenceTime)
            return (line, line + ".")
        }
        guard let notice = DSTNotice.upcoming(city: city.timeZone, local: local, after: referenceTime) else { return nil }
        return (notice.shortLine(relativeTo: referenceTime),
                notice.sentence(cityName: city.cityName, relativeTo: referenceTime))
    }

    var body: some View {
        let notice = clockNotice
        return VStack(alignment: .leading, spacing: 18) {
            nameAndTime
            if let notice {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Image(systemName: "clock.arrow.circlepath")
                    Text(notice.line)
                }
                .font(Theme.mono(12, medium: true, relativeTo: .caption))
                .foregroundColor(accent)
                .padding(.top, -10)
                    .accessibilityIdentifier("dstNotice-\(city.cityName)")
            }
            if showsDayBand {
                DayBand(cursor: DayBand.localHour(in: city.timeZone, at: time) / 24)
                    .frame(height: 10)
            }
        }
        .padding(.vertical, 20)
        .padding(.horizontal, 20)
        // Cap the content, not the row. A Mac window or an iPad can be far
        // wider than a phone, and name-hard-left with time-hard-right leaves a
        // lake between them; the ledger reading only works while the two are
        // in the same glance. The block itself still runs full width, which
        // is the design.
        .frame(maxWidth: 820)
        .frame(maxWidth: .infinity)
        .background(
            Rectangle()
                .fill(city.isLocal ? Theme.meridian : Theme.panel)
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(city.spokenDescription(at: time, reference: referenceTime,
                                                   clockStyle: clockStyle)
                            + (notice.map { ". " + $0.sentence } ?? ""))
        .accessibilityAddTraits(.isStaticText)
        .accessibilityIdentifier("cardTime-\(city.cityName)")
    }

    private var nameAndTime: some View {
        Group {
            // At accessibility sizes the digits alone can fill the width, so
            // the name sits above the time instead of colliding with it.
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 8) {
                    nameBlock
                    timeBlock
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                HStack {
                    nameBlock
                    Spacer()
                    timeBlock
                }
            }
        }
    }

    /// "JST", or "JST  +8h" with the band, where the offset is worth reading.
    private var subtitle: String {
        let zone = city.abbreviation(at: time)
        guard showsDayBand, let offset = city.offsetLabel(from: .current, at: time) else { return zone }
        return zone + "  " + offset
    }

    private var nameBlock: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(city.cityName)
                    .font(Theme.medium(20, relativeTo: .title3))
                    .foregroundColor(primaryText)

                Spacer()

                if city.isDaytime(for: time) {
                    Image(systemName: "sun.max.fill")
                        .foregroundColor(accent)
                        .font(.title3)
                } else {
                    Image(systemName: "moon.fill")
                        .foregroundColor(city.isLocal ? Theme.onMeridianQuiet(0.7) : Theme.lunar)
                        .font(.title3)
                }
            }

            Text(subtitle)
                .font(Theme.mono(13, relativeTo: .footnote))
                .foregroundColor(secondaryText)
        }
    }

    private var timeBlock: some View {
        HStack(alignment: .firstTextBaseline, spacing: 2) {
            Text(city.timeString(for: time, format: clockStyle.timeFormat()))
                .font(Theme.display(52, relativeTo: .largeTitle))
                .foregroundColor(primaryText)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.6)

            VStack(alignment: .leading) {
                if clockStyle.showsMeridiem() {
                    Text(city.amPmString(for: time))
                        .font(Theme.mono(15, relativeTo: .subheadline))
                        .foregroundColor(secondaryText)
                        .offset(y: -8)
                }

                let dayOffset = city.dayOffset(from: referenceTime, for: time)
                if dayOffset != 0 {
                    Text(dayOffset > 0 ? "+\(dayOffset) DAY" : "\(dayOffset) DAY")
                        .font(Theme.mono(12, medium: true, relativeTo: .caption2))
                        .foregroundColor(accent)
                        .offset(y: -4)
                }
            }
        }
    }
}

#Preview {
    let city = CityTimeZone(cityName: "New York", timeZoneIdentifier: "America/New_York", isLocal: false)

    TimeZoneCard(city: city, time: Date(), referenceTime: Date())
}
