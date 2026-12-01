import SwiftUI

struct CitySearchView: View {
    let store: TimeZoneStore
    @Environment(\.dismiss) private var dismiss
    @State private var searchText = ""

    var filteredCities: [WorldCity] {
        WorldCity.search(searchText)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                #if os(macOS)
                SearchBar(text: $searchText)
                    .padding()
                #endif

                List(filteredCities, id: \.timeZoneIdentifier) { city in
                    CityRow(city: city,
                            isAdded: store.hasCity(named: city.name,
                                                   timeZoneIdentifier: city.timeZoneIdentifier)) {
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
            #if !os(macOS)
            // The system field: it brings Dictation, the clear button and the
            // keyboard's Search key, and sits where people look for it. The
            // Mac keeps its own field, because `.searchable` in a sheet there
            // lands in a toolbar the sheet does not have.
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $searchText,
                        placement: .navigationBarDrawer(displayMode: .always),
                        prompt: "Search cities…")
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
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

#if os(macOS)
struct SearchBar: View {
    @Binding var text: String
    @FocusState private var isFocused: Bool

    var body: some View {
        HStack {
            Image(systemName: "magnifyingglass")
                .foregroundColor(Theme.mist)

            field
                .font(Theme.book(16, relativeTo: .body))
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

    /// Unstyled, because the stock macOS field draws its own bezel on top of
    /// the panel background this view already provides, and rings it in
    /// `keyboardFocusIndicatorColor` — the *system* accent, which SwiftUI's
    /// `.tint` does not reach. On a Mac whose accent is orange that made the
    /// search field the one warm thing in an otherwise blue sheet.
    private var field: some View {
        TextField("Search cities…", text: $text)
            .textFieldStyle(.plain)
            .focused($isFocused)
    }

    private var focusRing: Color { isFocused ? Theme.meridian : .clear }
}

#endif

struct CityRow: View {
    #if os(macOS)
    @State private var isHovered = false
    #endif
    @AppStorage(Preference.clockStyle, store: .synchrona) private var clockStyle: ClockStyle = .system

    let city: WorldCity
    /// Already in the list: shown with a checkmark and not offered again.
    var isAdded = false
    let onTap: () -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Button(action: onTap) {
            HStack {
                // At accessibility sizes the time drops under the name, as on
                // the main screen's cards, instead of squeezing it to one word
                // per line.
                if dynamicTypeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: 6) {
                        nameBlock
                        timeBlock(alignment: .leading)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    nameBlock
                    Spacer()
                    timeBlock(alignment: .trailing)
                }

                if isAdded {
                    Image(systemName: "checkmark")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Theme.meridian)
                        .accessibilityHidden(true)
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
        // `.plain` fades a disabled row to well under 4.5:1, which made the
        // "Already added" rows hard to read; this style keeps them at full
        // contrast and lets the checkmark carry the state. VoiceOver still
        // hears the row as dimmed.
        .buttonStyle(CityRowButtonStyle())
        .disabled(isAdded)
        .accessibilityValue(isAdded ? "Already added" : "")
        #if os(macOS)
        .onHover { isHovered = $0 }
        #endif
    }

    private var nameBlock: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(city.name)
                .font(Theme.medium(16, relativeTo: .body))
                .foregroundColor(Theme.paper)

            Text(isAdded ? "Already added" : city.country)
                .font(Theme.book(13, relativeTo: .footnote))
                .foregroundColor(Theme.mist)
        }
    }

    private func timeBlock(alignment: HorizontalAlignment) -> some View {
        VStack(alignment: alignment, spacing: 4) {
            Text(currentTime(for: city))
                .font(Theme.light(20, relativeTo: .title3))
                .foregroundColor(Theme.paper)
                .monospacedDigit()

            Text(timeZoneAbbreviation(for: city))
                // Medium, not Regular: the audit samples the drawn pixels, and
                // the hairline 11pt mono read as "nearly passed" at 4.9:1.
                .font(Theme.mono(11, medium: true, relativeTo: .caption2))
                .foregroundColor(Theme.mist)
        }
    }

    private func currentTime(for city: WorldCity) -> String {
        guard let timeZone = TimeZone(identifier: city.timeZoneIdentifier) else {
            return "--:--"
        }

        let format = clockStyle.showsMeridiem()
            ? clockStyle.timeFormat() + " a"
            : clockStyle.timeFormat()
        return DateFormatter.cached(format: format, timeZone: timeZone).string(from: Date())
    }

    private func timeZoneAbbreviation(for city: WorldCity) -> String {
        guard let timeZone = TimeZone(identifier: city.timeZoneIdentifier) else {
            return ""
        }
        return timeZone.shortName(at: Date())
    }
}

#Preview {
    CitySearchView(store: TimeZoneStore())
}

/// A press state and nothing else: no disabled fade (see `CityRow`).
private struct CityRowButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}
