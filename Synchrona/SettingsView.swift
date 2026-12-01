import SwiftUI
import WidgetKit

/// Settings: the Settings scene at ⌘, on the Mac, a sheet off the header's
/// gear on iPhone and iPad.
///
/// On macOS settings belong in their own window off the app menu, not inside
/// the document window; on iOS a sheet is the native shape. The form is the
/// same in both.
struct SettingsView: View {
    @AppStorage(Preference.clockStyle, store: .synchrona) private var clockStyle: ClockStyle = .system
    @AppStorage(Preference.palette, store: .synchrona) private var palette: Palette = .instrument
    @AppStorage(Preference.appearance, store: .synchrona) private var appearance: AppAppearance = .system
    @AppStorage(Preference.dstReminders, store: .synchrona) private var dstReminders = false
    @Environment(TimeZoneStore.self) private var store
    /// Set when the system said no, so the footnote can say where to fix it.
    @State private var remindersDenied = false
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
        .presentationDetents([.medium, .large])
        #endif
    }

    private var form: some View {
        Form {
            Section {
                Picker("Colours", selection: $palette) {
                    ForEach(Palette.allCases) { palette in
                        Text(palette.title).tag(palette)
                    }
                }
                // A menu, and first: on an iPhone the sheet opens at half
                // height so the rows behind it show the change, and an
                // inline list under Clock sat below the fold.
                .pickerStyle(.menu)
                .accessibilityIdentifier("palettePicker")
                Picker("Appearance", selection: $appearance) {
                    ForEach(AppAppearance.allCases) { appearance in
                        Text(appearance.title).tag(appearance)
                    }
                }
                .pickerStyle(.menu)
                .accessibilityIdentifier("appearancePicker")
                Text("Appearance sets light or dark for Synchrona alone; widgets follow the system. Gruvbox is Pavel Pertsev's palette.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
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
            Section {
                Toggle("Daylight-saving reminders", isOn: $dstReminders)
                    .accessibilityIdentifier("dstRemindersToggle")
                Text(remindersDenied
                     ? "Notifications are off for Synchrona. Turn them on in System Settings, then try again."
                     : "A note the day before a clock change moves the gap to one of your cities. Every row shows the change for a week ahead either way.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            #if os(macOS)
            MenuBarSettings()
            #endif
        }
        .onChange(of: dstReminders) { _, enabled in
            Task {
                if enabled, !(await DSTReminders.requestPermission()) {
                    remindersDenied = true
                    dstReminders = false
                    return
                }
                remindersDenied = false
                await DSTReminders.reschedule(cities: store.cities, enabled: enabled)
            }
        }
        .onChange(of: clockStyle) { WidgetCenter.shared.reloadAllTimelines() }
        .onChange(of: palette) {
            PaletteSignal.shared.changed()
            WidgetCenter.shared.reloadAllTimelines()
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
        .environment(TimeZoneStore())
}
