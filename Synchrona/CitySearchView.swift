import SwiftUI

struct CitySearchView: View {
    @ObservedObject var store: TimeZoneStore
    @Environment(\.dismiss) private var dismiss
    @State private var searchText = ""
    
    var filteredCities: [WorldCity] {
        if searchText.isEmpty {
            return WorldCity.popularCities
        }
        return WorldCity.popularCities.filter { city in
            city.name.localizedCaseInsensitiveContains(searchText) ||
            city.country.localizedCaseInsensitiveContains(searchText)
        }
    }
    
    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                SearchBar(text: $searchText)
                    .padding()
                
                List(filteredCities, id: \.timeZoneIdentifier) { city in
                    CityRow(city: city) {
                        addCity(city)
                    }
                }
                .listStyle(PlainListStyle())
            }
            .navigationTitle("Add City")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
            }
        }
    }
    
    private func addCity(_ worldCity: WorldCity) {
        let newCity = CityTimeZone(
            cityName: worldCity.name,
            timeZoneIdentifier: worldCity.timeZoneIdentifier,
            isLocal: false
        )
        store.addCity(newCity)
        dismiss()
    }
}

struct SearchBar: View {
    @Binding var text: String
    
    var body: some View {
        HStack {
            Image(systemName: "magnifyingglass")
                .foregroundColor(.gray)
            
            TextField("Search cities...", text: $text)
                .textFieldStyle(RoundedBorderTextFieldStyle())
        }
    }
}

struct CityRow: View {
    let city: WorldCity
    let onTap: () -> Void
    
    var body: some View {
        Button(action: onTap) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(city.name)
                        .font(.headline)
                        .foregroundColor(.primary)
                    
                    Text(city.country)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                VStack(alignment: .trailing, spacing: 4) {
                    Text(currentTime(for: city))
                        .font(.title2)
                        .fontWeight(.medium)
                        .foregroundColor(.primary)
                    
                    Text(timeZoneAbbreviation(for: city))
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            .padding(.vertical, 8)
        }
        .buttonStyle(PlainButtonStyle())
    }
    
    private func currentTime(for city: WorldCity) -> String {
        guard let timeZone = TimeZone(identifier: city.timeZoneIdentifier) else {
            return "--:--"
        }
        
        let formatter = DateFormatter()
        formatter.timeZone = timeZone
        formatter.dateFormat = "h:mm a"
        return formatter.string(from: Date())
    }
    
    private func timeZoneAbbreviation(for city: WorldCity) -> String {
        guard let timeZone = TimeZone(identifier: city.timeZoneIdentifier) else {
            return ""
        }
        return timeZone.abbreviation() ?? ""
    }
}

#Preview {
    CitySearchView(store: TimeZoneStore())
}