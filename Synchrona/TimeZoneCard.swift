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
                        .font(.title2)
                        .fontWeight(.medium)
                        .foregroundColor(.white)
                    
                    Spacer()
                    
                    if city.isDaytime(for: time) {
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
                    Text(city.timeString(for: time))
                        .font(.system(size: 48, weight: .ultraLight, design: .default))
                        .foregroundColor(.white)
                        .monospacedDigit()
                        .accessibilityIdentifier("cardTime-\(city.cityName)")
                    
                    VStack(alignment: .leading) {
                        Text(city.amPmString(for: time))
                            .font(.title3)
                            .foregroundColor(.white)
                            .offset(y: -8)
                        
                        let dayOffset = city.dayOffset(from: referenceTime, for: time)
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
    }
}

#Preview {
    let city = CityTimeZone(cityName: "New York", timeZoneIdentifier: "America/New_York", isLocal: false)

    TimeZoneCard(city: city, time: Date(), referenceTime: Date())
}