import SwiftUI

/// Where a preference is stored, and the one place that name is spelled.
enum Preference {
    static let clockStyle = "clockStyle"
    /// Mac: show the menu bar item.
    static let showsMenuBarExtra = "showsMenuBarExtra"
    /// Mac: the city the menu bar item shows beside local time (a city id).
    static let menuBarCityID = "menuBarCityID"
}

extension UserDefaults {
    /// Where the city list and the preferences live.
    nonisolated(unsafe) static let synchrona: UserDefaults = .standard
}

/// How times are written.
///
/// The app hardcoded `"h:mm"`, which forced a 12-hour clock on everyone
/// regardless of their system's 24-Hour Time setting — so in most of the world
/// it disagreed with every other clock on the machine, and on the Mac it
/// disagreed with its own 0–24 strip. `.system` follows the locale, which is
/// what it should always have done.
enum ClockStyle: String, CaseIterable, Identifiable {
    case system
    case twelveHour
    case twentyFourHour

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: "Follow system"
        case .twelveHour: "12-hour"
        case .twentyFourHour: "24-hour"
        }
    }

    /// `j` is the locale's preferred hour field: it resolves to `H` where the
    /// region uses a 24-hour clock and `h` where it does not.
    func timeFormat(locale: Locale = .current) -> String {
        switch self {
        case .twelveHour: "h:mm"
        case .twentyFourHour: "HH:mm"
        case .system:
            DateFormatter.dateFormat(fromTemplate: "jmm", options: 0, locale: locale) ?? "h:mm"
        }
    }

    /// The stored choice, for code that is not a view (menu commands).
    static var current: ClockStyle {
        UserDefaults.synchrona.string(forKey: Preference.clockStyle)
            .flatMap(ClockStyle.init(rawValue:)) ?? .system
    }

    /// Whether an AM/PM label is needed alongside the time.
    func showsMeridiem(locale: Locale = .current) -> Bool {
        timeFormat(locale: locale).contains("h")
    }
}

/// Settings: the Settings scene at ⌘, on the Mac, a sheet off the header's
/// gear on iPhone and iPad.
///
/// On macOS settings belong in their own window off the app menu, not inside
/// the document window; on iOS a sheet is the native shape. The form is the
/// same in both.
struct SettingsView: View {
    @AppStorage(Preference.clockStyle, store: .synchrona) private var clockStyle: ClockStyle = .system
    #if !os(macOS)
    @Environment(\.dismiss) private var dismiss
    #endif

    var body: some View {
        #if os(macOS)
        form
            .formStyle(.grouped)
            .frame(width: 380)
            .fixedSize()
        #else
        NavigationStack {
            form
                .navigationTitle("Settings")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { dismiss() }
                    }
                }
        }
        .presentationDetents([.medium])
        #endif
    }

    private var form: some View {
        Form {
            Section {
                Picker("Clock", selection: $clockStyle) {
                    ForEach(ClockStyle.allCases) { style in
                        Text(style.title).tag(style)
                    }
                }
                .pickerStyle(.inline)
                Text("Following the system uses whatever your \(deviceName) uses: \(ClockStyle.system.timeFormat().contains("H") ? "18:30" : "6:30 PM") here.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            #if os(macOS)
            MenuBarSettings()
            #endif
        }
    }

    private var deviceName: String {
        #if os(macOS)
        "Mac"
        #else
        UIDevice.current.userInterfaceIdiom == .pad ? "iPad" : "iPhone"
        #endif
    }
}

#Preview {
    SettingsView()
}
