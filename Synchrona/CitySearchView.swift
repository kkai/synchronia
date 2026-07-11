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
                    .listRowBackground(Theme.panel)
                    .listRowSeparatorTint(Theme.mist.opacity(0.2))
                }
                .listStyle(PlainListStyle())
                .scrollContentBackground(.hidden)
            }
            .background(Theme.abyss)
            .navigationTitle("Add City")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                    .foregroundColor(Theme.paper)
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
                .foregroundColor(Theme.mist)

            TextField("Search cities...", text: $text)
                .font(Theme.book(16))
                .foregroundColor(Theme.paper)
                .padding(.vertical, 8)
                .padding(.horizontal, 12)
                .background(Theme.panel)
                .clipShape(RoundedRectangle(cornerRadius: 8))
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
                        .font(Theme.medium(16))
                        .foregroundColor(Theme.paper)

                    Text(city.country)
                        .font(Theme.book(13))
                        .foregroundColor(Theme.mist)
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 4) {
                    Text(currentTime(for: city))
                        .font(Theme.light(20))
                        .foregroundColor(Theme.paper)
                        .monospacedDigit()

                    Text(timeZoneAbbreviation(for: city))
                        .font(Theme.mono(11))
                        .foregroundColor(Theme.mist)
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
