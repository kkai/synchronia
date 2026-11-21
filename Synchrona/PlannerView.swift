#if os(iOS)
import SwiftUI

/// `LedgerLayout.planner`: every city's band along *your* 24 hours, one
/// cursor through all of them at the scrubbed time, and the grid itself as
/// the scrubber.
///
/// The cursor writes `TimeZoneStore.timeOffset`, the same value the strip
/// writes, so opening, closing or turning the device mid-scrub keeps the
/// time, and the strip picks it up again when the ledger comes back.
struct PlannerView: View {
    @Environment(TimeZoneStore.self) private var store
    @AppStorage(Preference.clockStyle, store: .synchrona) private var clockStyle: ClockStyle = .system

    /// The fold, read by ContentView. In book pose (a vertical, active fold)
    /// the names and times take the leading page and the bands the trailing
    /// one, so no band and no cursor sits in the crease.
    var fold: DisplayFold?

    @State private var width: CGFloat = 0
    @State private var isDragging = false

    private let maxOffset: TimeInterval = 24 * 3600
    private let trailingInset: CGFloat = 24
    private let gap: CGFloat = 28

    /// Where the name-and-time column ends and the bands begin.
    private var labelWidth: CGFloat {
        if let fold, fold.isActive, fold.isVertical, fold.frame.minX > 200 {
            return fold.frame.minX - gap
        }
        return min(max(width * 0.3, 240), 320)
    }

    private var bandStart: CGFloat {
        if let fold, fold.isActive, fold.isVertical, fold.frame.minX > 200 {
            return fold.frame.maxX + 16
        }
        return labelWidth + gap
    }

    private var bandWidth: CGFloat { max(width - bandStart - trailingInset, 1) }

    private var cursorFraction: Double { store.timeOffset / maxOffset }

    /// Your midnight on the scrubbed day; every band starts at the city's
    /// hour at this instant.
    private var dayStart: Date {
        TimeZoneStore.projectedTime(on: store.projectedTime, offset: 0)
    }

    var body: some View {
        VStack(spacing: 0) {
            axis
            ScrollView {
                VStack(spacing: 1) {
                    ForEach(store.cities) { city in
                        row(for: city)
                    }
                }
                .overlay(alignment: .topLeading) { cursorLine }
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .sensoryFeedback(.selection, trigger: Int(store.timeOffset / 3600)) { _, _ in isDragging }
    }

    // MARK: - Axis

    /// Hour labels over the bands, and the cursor's head. Also the planner's
    /// one adjustable element for VoiceOver, as the strip is in the ledger.
    private var axis: some View {
        ZStack(alignment: .topLeading) {
            ForEach(Array(stride(from: 0, through: 24, by: 6)), id: \.self) { hour in
                Text(hourLabel(hour))
                    .font(Theme.mono(12, relativeTo: .caption2))
                    .foregroundColor(Theme.mist)
                    .fixedSize()
                    .frame(width: 44)
                    .offset(x: bandStart + CGFloat(hour) / 24 * bandWidth - 22, y: 8)
            }
            Triangle()
                .fill(Theme.paper)
                .frame(width: 14, height: 9)
                .rotationEffect(.degrees(180))
                .offset(x: bandStart + CGFloat(cursorFraction) * bandWidth - 7, y: 31)
        }
        .frame(maxWidth: .infinity, minHeight: 40, alignment: .topLeading)
        .contentShape(Rectangle())
        .gesture(scrub)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Time")
        .accessibilityValue(store.selectionDescription(clockStyle: clockStyle))
        .accessibilityHint("Drag across the bands to change the time in every city")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: step(by: 1)
            case .decrement: step(by: -1)
            @unknown default: break
            }
        }
        .accessibilityIdentifier("plannerTime")
    }

    private func hourLabel(_ hour: Int) -> String {
        if clockStyle.showsMeridiem() {
            return TimeSlider.hourLabel(hour, twelveHour: true, every: 6) ?? ""
        }
        return String(format: "%02d", hour)
    }

    // MARK: - Rows

    private func row(for city: CityTimeZone) -> some View {
        let time = store.projectedTime
        let primary = city.isLocal ? Theme.onMeridian : Theme.paper
        let secondary = city.isLocal ? Theme.onMeridian.opacity(0.8) : Theme.mist
        var subtitle = city.abbreviation(at: time)
        if let offset = city.offsetLabel(from: .current, at: time) { subtitle += "  " + offset }
        let dayOffset = city.dayOffset(from: store.now, for: time)

        return ZStack(alignment: .topLeading) {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(city.cityName)
                        .font(Theme.medium(20, relativeTo: .title3))
                        .foregroundColor(primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Text(subtitle)
                        .font(Theme.mono(13, relativeTo: .footnote))
                        .foregroundColor(secondary)
                        .lineLimit(1)
                    if dayOffset != 0 {
                        Text(dayOffset > 0 ? "+\(dayOffset) DAY" : "\(dayOffset) DAY")
                            .font(Theme.mono(12, medium: true, relativeTo: .caption2))
                            .foregroundColor(city.isLocal ? Theme.onMeridian : Theme.solar)
                    }
                }
                Spacer(minLength: 8)
                Text(timeText(city, at: time))
                    .font(Theme.display(44, relativeTo: .largeTitle))
                    .foregroundColor(primary)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
            }
            .padding(.leading, 24)
            .frame(width: labelWidth, alignment: .leading)
            .frame(maxHeight: .infinity)

            DayBand(startHour: DayBand.localHour(in: city.timeZone, at: dayStart))
                .frame(width: bandWidth, height: 26)
                .frame(maxHeight: .infinity)
                .offset(x: bandStart)
        }
        .frame(maxWidth: .infinity, minHeight: 92, alignment: .leading)
        .background(Rectangle().fill(city.isLocal ? Theme.meridian : Theme.panel))
        .contentShape(Rectangle())
        .gesture(scrub, including: .gesture)
        .contextMenu {
            if !city.isLocal {
                Button("Remove", role: .destructive) { store.removeCity(city) }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(city.spokenDescription(at: time, reference: store.now, clockStyle: clockStyle))
        .accessibilityAddTraits(.isStaticText)
        .accessibilityIdentifier("plannerRow-\(city.cityName)")
    }

    private func timeText(_ city: CityTimeZone, at time: Date) -> String {
        var text = city.timeString(for: time, format: clockStyle.timeFormat())
        if clockStyle.showsMeridiem() { text += " " + city.amPmString(for: time) }
        return text
    }

    /// One line through every band at the scrubbed time.
    private var cursorLine: some View {
        Rectangle()
            .fill(Theme.paper)
            .frame(width: 2)
            .frame(maxHeight: .infinity)
            .offset(x: bandStart + CGFloat(cursorFraction) * bandWidth - 1)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    // MARK: - Scrubbing

    /// A horizontal drag anywhere on the grid moves the cursor to the finger.
    /// Mostly-vertical drags are left to the scroll view.
    private var scrub: some Gesture {
        DragGesture(minimumDistance: 6, coordinateSpace: .local)
            .onChanged { value in
                if !isDragging {
                    guard abs(value.translation.width) > abs(value.translation.height) else { return }
                    isDragging = true
                }
                setOffset(Double((value.location.x - bandStart) / bandWidth) * maxOffset)
            }
            .onEnded { _ in
                guard isDragging else { return }
                isDragging = false
                setOffset((store.timeOffset / 300).rounded() * 300)
            }
    }

    private func setOffset(_ value: TimeInterval) {
        store.timeOffset = min(max(value, 0), maxOffset)
    }

    /// VoiceOver's increment and decrement: to the next quarter hour.
    private func step(by direction: Int) {
        let quarter: TimeInterval = 900
        let current = store.timeOffset / quarter
        let next = direction > 0 ? current.rounded(.down) + 1 : current.rounded(.up) - 1
        setOffset(next * quarter)
    }
}
#endif
