import SwiftUI

/// A city's 24 hours as the `dayCycle` gradient: night, dawn, noon, dusk.
///
/// Two uses. On a ledger row (iPad and iPhone Duo inner display, portrait) the
/// band is the city's own day, midnight to midnight, with a cursor at its time:
/// who is asleep reads at a glance, without sums. In the planner (the same
/// displays in landscape) every band runs along *your* day instead, so each
/// one is the gradient shifted by the city's offset, and one cursor crosses
/// them all at the scrubbed time.
///
/// In `Shared/` so the widgets and the Mac can draw the same band.
struct DayBand: View {
    /// The city's local hour at the band's leading edge. 0 on a ledger row;
    /// in the planner, the city's hour at your midnight (Tokyo: 8 from Berlin).
    var startHour: Double = 0
    /// Where the cursor sits, 0…1 along the band; nil draws none.
    var cursor: Double?
    /// Faint marks at the city's 6:00, 12:00 and 18:00.
    var showsQuarterTicks = true

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let shift = CGFloat(Self.normalizedHour(startHour) / 24) * width
            ZStack(alignment: .leading) {
                // Two days end to end, slid left by the start hour, so a band
                // that starts at 8:00 wraps through midnight to 8:00 again.
                HStack(spacing: 0) {
                    LinearGradient(gradient: Theme.dayCycle, startPoint: .leading, endPoint: .trailing)
                        .frame(width: width)
                    LinearGradient(gradient: Theme.dayCycle, startPoint: .leading, endPoint: .trailing)
                        .frame(width: width)
                }
                .offset(x: -shift)

                if showsQuarterTicks {
                    ForEach([6.0, 12.0, 18.0], id: \.self) { hour in
                        Rectangle()
                            .fill(Color.white.opacity(hour == 12 ? 0.22 : 0.16))
                            .frame(width: 1)
                            .offset(x: CGFloat(Self.position(ofCityHour: hour, startHour: startHour)) * width)
                    }
                }
            }
            .frame(width: width, height: proxy.size.height, alignment: .leading)
            .clipShape(Capsule())
            .overlay(alignment: .leading) {
                if let cursor {
                    Capsule()
                        .fill(Color.white)
                        .frame(width: 3, height: proxy.size.height + 6)
                        .shadow(color: .black.opacity(0.35), radius: 1)
                        .offset(x: CGFloat(min(max(cursor, 0), 1)) * width - 1.5)
                }
            }
        }
        .accessibilityHidden(true)
    }
}

extension DayBand {
    /// The wall-clock hour in `zone` at `date`, with minutes as a fraction:
    /// 14:30 in Berlin is 14.5.
    nonisolated static func localHour(in zone: TimeZone, at date: Date) -> Double {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        return Double(parts.hour ?? 0) + Double(parts.minute ?? 0) / 60
    }

    /// An hour folded into 0..<24.
    nonisolated static func normalizedHour(_ hour: Double) -> Double {
        let folded = hour.truncatingRemainder(dividingBy: 24)
        return folded < 0 ? folded + 24 : folded
    }

    /// Where the city's `hour` falls along a band that starts at `startHour`,
    /// as 0..<1.
    nonisolated static func position(ofCityHour hour: Double, startHour: Double) -> Double {
        normalizedHour(hour - startHour) / 24
    }
}

#Preview {
    VStack(spacing: 16) {
        DayBand(cursor: 14.33 / 24).frame(height: 10)
        DayBand(startHour: 8, cursor: 14.33 / 24).frame(height: 26)
        DayBand(startHour: 15, cursor: 14.33 / 24).frame(height: 26)
        DayBand(startHour: 4.5).frame(height: 26)
    }
    .padding()
    .background(Theme.abyss)
}
