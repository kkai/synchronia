import SwiftUI

/// Where a preference is stored, and the one place that name is spelled.
enum Preference {
    static let clockStyle = "clockStyle"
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

    /// Whether an AM/PM label is needed alongside the time.
    func showsMeridiem(locale: Locale = .current) -> Bool {
        timeFormat(locale: locale).contains("h")
    }
}

#if os(macOS)
/// The Settings scene, at ⌘,.
///
/// A Mac app is expected to have one, and `ROADMAP.md` 1.1 wants a settings
/// surface anyway — but it sketches a phone-shaped screen pushed onto a
/// navigation stack. On macOS that is the wrong shape: settings belong in their
/// own window off the app menu, not inside the document window.
struct SettingsView: View {
    @AppStorage(Preference.clockStyle) private var clockStyle: ClockStyle = .system

    var body: some View {
        Form {
            Picker("Clock", selection: $clockStyle) {
                ForEach(ClockStyle.allCases) { style in
                    Text(style.title).tag(style)
                }
            }
            .pickerStyle(.inline)
            Text("Following the system uses whatever your Mac uses: \(ClockStyle.system.timeFormat().contains("H") ? "18:30" : "6:30 PM") here.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .formStyle(.grouped)
        .frame(width: 380)
        .fixedSize()
    }
}

#Preview {
    SettingsView()
}
#endif
