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
        NavigationStack {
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
                .listStyle(.plain)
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
        #if os(macOS)
        // A sheet with no size sizes to its content's ideal height, and a List's
        // ideal height is small — the picker came up as a letterbox.
        .frame(minWidth: 460, idealWidth: 520, minHeight: 420, idealHeight: 560)
        #endif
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

    #if os(macOS)
    @FocusState private var isFocused: Bool
    #endif

    var body: some View {
        HStack {
            Image(systemName: "magnifyingglass")
                .foregroundColor(Theme.mist)

            field
                .font(Theme.book(16))
                .foregroundColor(Theme.paper)
                .padding(.vertical, 8)
                .padding(.horizontal, 12)
                .background(Theme.panel)
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .overlay {
                    RoundedRectangle(cornerRadius: 8)
                        .strokeBorder(focusRing, lineWidth: 2)
                }
        }
    }

    #if os(macOS)
    /// Unstyled, because the stock macOS field draws its own bezel on top of
    /// the panel background this view already provides, and rings it in
    /// `keyboardFocusIndicatorColor` — the *system* accent, which SwiftUI's
    /// `.tint` does not reach. On a Mac whose accent is orange that made the
    /// search field the one warm thing in an otherwise blue sheet.
    private var field: some View {
        TextField("Search cities...", text: $text)
            .textFieldStyle(.plain)
            .focused($isFocused)
    }

    private var focusRing: Color { isFocused ? Theme.meridian : .clear }
    #else
    private var field: some View {
        TextField("Search cities...", text: $text)
    }

    private var focusRing: Color { .clear }
    #endif
}

struct CityRow: View {
    #if os(macOS)
    @State private var isHovered = false
    #endif
    @AppStorage(Preference.clockStyle) private var clockStyle: ClockStyle = .system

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
            .contentShape(Rectangle())
            #if os(macOS)
            .background(isHovered ? Theme.paper.opacity(0.06) : .clear)
            #endif
        }
        // `.plain` keeps the row's custom layout, but on macOS it also removes
        // every affordance: no hover, no pressed state, no focus ring, no
        // keyboard activation. The hover fill above puts back the one that
        // matters for discovering that a row is clickable at all.
        .buttonStyle(.plain)
        #if os(macOS)
        .onHover { isHovered = $0 }
        #endif
    }

    private func currentTime(for city: WorldCity) -> String {
        guard let timeZone = TimeZone(identifier: city.timeZoneIdentifier) else {
            return "--:--"
        }

        let formatter = DateFormatter()
        formatter.timeZone = timeZone
        formatter.dateFormat = clockStyle.showsMeridiem()
            ? clockStyle.timeFormat() + " a"
            : clockStyle.timeFormat()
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
