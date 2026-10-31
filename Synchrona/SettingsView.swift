import SwiftUI
#if os(iOS)
import WidgetKit
#endif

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
        #if os(iOS)
        .onChange(of: clockStyle) { WidgetCenter.shared.reloadAllTimelines() }
        #endif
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
