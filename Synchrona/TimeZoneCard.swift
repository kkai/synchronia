import SwiftUI

struct TimeZoneCard: View {
    let city: CityTimeZone
    let time: Date
    let referenceTime: Date
    let isVisible: Bool
    
    @State private var displayTime: Date = Date()
    @State private var lastUpdateTime: Date = Date()
    
    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(city.cityName)
                        .font(.title2)
                        .fontWeight(.medium)
                        .foregroundColor(.white)
                    
                    Spacer()
                    
                    if city.isDaytime(for: displayTime) {
                        Image(systemName: "sun.max.fill")
                            .foregroundColor(.yellow)
                            .font(.title3)
                    } else {
                        Image(systemName: "moon.fill")
                            .foregroundColor(.gray)
                            .font(.title3)
                    }
                }
                
                Text(city.abbreviation)
                    .font(.subheadline)
                    .foregroundColor(.gray)
            }
            
            Spacer()
            
            VStack(alignment: .trailing) {
                HStack(alignment: .firstTextBaseline, spacing: 0) {
                    Text(city.timeString(for: displayTime))
                        .font(.system(size: 48, weight: .ultraLight, design: .default))
                        .foregroundColor(.white)
                        .monospacedDigit()
                    
                    VStack(alignment: .leading) {
                        Text(city.amPmString(for: displayTime))
                            .font(.title3)
                            .foregroundColor(.white)
                            .offset(y: -8)
                        
                        let dayOffset = city.dayOffset(from: referenceTime, for: displayTime)
                        if dayOffset != 0 {
                            Text(dayOffset > 0 ? "+\(dayOffset) DAY" : "\(dayOffset) DAY")
                                .font(.caption)
                                .foregroundColor(.orange)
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
                .fill(city.isLocal ? Color.pink : Color.black)
        )
        .onAppear {
            updateDisplayTime()
        }
        .onChange(of: time) { _, newTime in
            updateDisplayTime()
        }
        .onChange(of: isVisible) { _, visible in
            if visible {
                updateDisplayTime()
            }
        }
        .onReceive(Timer.publish(every: 60, on: .main, in: .common).autoconnect()) { _ in
            // Only update if this card is visible
            if isVisible {
                updateDisplayTime()
            }
        }
    }
    
    private func updateDisplayTime() {
        displayTime = time
        lastUpdateTime = Date()
    }
}

#Preview {
    let store = TimeZoneStore()
    let city = CityTimeZone(cityName: "New York", timeZoneIdentifier: "America/New_York", isLocal: false)
    
    TimeZoneCard(city: city, time: Date(), referenceTime: Date(), isVisible: true)
}