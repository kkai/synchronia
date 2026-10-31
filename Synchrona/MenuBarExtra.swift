#if os(macOS)
import SwiftUI
import AppKit

/// The menu bar item's title: local time and one chosen city, "16:00 · Tokyo 00:00".
struct MenuBarLabel: View {
    let store: TimeZoneStore
    @AppStorage(Preference.clockStyle, store: .synchrona) private var clockStyle: ClockStyle = .system
    @AppStorage(Preference.menuBarCityID, store: .synchrona) private var cityID = ""

    var body: some View {
        Text(title)
            .monospacedDigit()
            .accessibilityLabel("Synchrona, \(title)")
    }

    private var title: String {
        let now = store.now
        var format = clockStyle.timeFormat()
        if clockStyle.showsMeridiem() { format += " a" }
        let local = store.cities.first(where: \.isLocal)
        let localTime = local?.timeString(for: now, format: format) ?? ""
        guard let city = MenuBarSettings.chosenCity(in: store.cities, id: cityID) else { return localTime }
        return "\(localTime) · \(city.cityName) \(city.timeString(for: now, format: format))"
    }
}

/// The window under the menu bar item: every city at the current time.
struct MenuBarPanel: View {
    @Environment(TimeZoneStore.self) private var store
    @Environment(\.openWindow) private var openWindow
    @AppStorage(Preference.clockStyle, store: .synchrona) private var clockStyle: ClockStyle = .system

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 1) {
                ForEach(store.cities) { city in
                    row(for: city)
                }
            }
            .background(Theme.abyss)

            HStack {
                Button("Open Synchrona") {
                    openWindow(id: WindowID.main)
                    NSApp.activate()
                }
                .keyboardShortcut(.defaultAction)
                Spacer()
                Button("Quit") { NSApp.terminate(nil) }
            }
            .padding(12)
        }
        .frame(width: 320)
        .background(Theme.abyss)
    }

    private func row(for city: CityTimeZone) -> some View {
        let now = store.now
        let primary = city.isLocal ? Theme.onMeridian : Theme.paper
        return HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text(city.cityName)
                    .font(Theme.medium(14, relativeTo: .body))
                    .foregroundColor(primary)
                    .lineLimit(1)
                Text(city.abbreviation(at: now))
                    .font(Theme.mono(11, relativeTo: .caption))
                    .foregroundColor(city.isLocal ? Theme.onMeridian.opacity(0.65) : Theme.mist)
            }
            Spacer()
            Text(time(for: city, at: now))
                .font(Theme.display(28, relativeTo: .title))
                .foregroundColor(primary)
                .monospacedDigit()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(city.isLocal ? Theme.meridian : Theme.panel)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(city.spokenDescription(at: now, reference: now, clockStyle: clockStyle))
    }

    private func time(for city: CityTimeZone, at date: Date) -> String {
        var format = clockStyle.timeFormat()
        if clockStyle.showsMeridiem() { format += " a" }
        return city.timeString(for: date, format: format)
    }
}

/// Settings ▸ Menu Bar.
struct MenuBarSettings: View {
    @Environment(TimeZoneStore.self) private var store
    @AppStorage(Preference.showsMenuBarExtra, store: .synchrona) private var showsMenuBarExtra = false
    @AppStorage(Preference.menuBarCityID, store: .synchrona) private var cityID = ""

    var body: some View {
        Section("Menu Bar") {
            Toggle("Show in menu bar", isOn: $showsMenuBarExtra)
            Picker("City", selection: $cityID) {
                Text("First city in the list").tag("")
                Text("None, local time only").tag(Self.localOnly)
                ForEach(store.cities.filter { !$0.isLocal }) { city in
                    Text(city.cityName).tag(city.id)
                }
            }
            .disabled(!showsMenuBarExtra)
        }
    }

    static let localOnly = "none"

    /// The saved city while it is still in the list; otherwise the first
    /// city after your own, unless the user asked for local time only.
    static func chosenCity(in cities: [CityTimeZone], id: String) -> CityTimeZone? {
        guard id != localOnly else { return nil }
        return cities.first { $0.id == id && !$0.isLocal } ?? cities.first { !$0.isLocal }
    }
}
#endif
