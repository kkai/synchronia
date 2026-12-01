//
//  SynchronaApp.swift
//  Synchrona
//
//  Created by kai on 30.07.25.
//

import SwiftUI
import WidgetKit

@main
struct SynchronaApp: App {

    /// Owned here, not in `ContentView`.
    ///
    /// A store created per view meant each window built its own, each writing
    /// the same `UserDefaults` key with no observation between them — so two
    /// windows silently clobbered each other's cities. The macOS scene below is
    /// now single-window, which removes the second window entirely, but the
    /// store still belongs to the app: the Settings scene reads it too, and a
    /// window that can be closed and reopened must not take the data with it.
    @State private var store: TimeZoneStore

    #if os(macOS)
    @AppStorage(Preference.showsMenuBarExtra, store: .synchrona) private var showsMenuBarExtra = false
    /// Registers the Services provider at launch (see `ServicesProvider`).
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    #endif

    init() {
        FontLoader.registerAll()
        // The data moved into the App Group for the widgets: iOS in 1.2, Mac in 1.3.
        AppGroup.migrate(from: .standard, to: .synchrona)
        if !ReviewPrompt.isSuppressed { ReviewPrompt.registerLaunch() }
        let store = TimeZoneStore()
        store.onSave = { WidgetCenter.shared.reloadAllTimelines() }
        store.startClock()
        #if os(macOS)
        ServiceBridge.store = store
        #endif
        _store = State(initialValue: store)
    }

    var body: some Scene {
        #if os(macOS)
        // `Window`, not `WindowGroup`: this is one list of cities, and a second
        // window of it would only be a second view of the same rows. It also
        // settles two things `WindowGroup` got wrong here. `WindowGroup` hands
        // out File ▸ New Window, whose ⌘N this app wants for Add City — and
        // taking that shortcut away from a `WindowGroup` leaves no command that
        // can open a window at all, so ⌘W strands the app with no UI until you
        // quit it. A single `Window` puts its title in the Window menu, which
        // brings a closed window back.
        Window("Synchrona", id: WindowID.main) {
            root
        }
        // Wide enough for a city name and a time to sit either side of real
        // space, tall enough for a few rows plus the scrubber. The minimum
        // matters more than it looks: `TimeSlider` centres its content by
        // subtracting half an hour-width from the centre, which goes negative
        // below a 60pt-wide window.
        .defaultSize(width: 720, height: 520)
        .windowResizability(.contentMinSize)
        .commands { SynchronaCommands(store: store) }

        Settings {
            SettingsView()
                .environment(store)
                .modifier(ThemedTint())
        }

        // Off by default: a menu bar item is something people opt into.
        MenuBarExtra(isInserted: $showsMenuBarExtra) {
            MenuBarPanel()
                .environment(store)
                .modifier(ThemedTint())
        } label: {
            MenuBarLabel(store: store)
        }
        .menuBarExtraStyle(.window)
        #else
        WindowGroup {
            root
        }
        #endif
    }

    /// The window's content, shared by both branches above. The branches exist
    /// because scene modifiers cannot be applied conditionally mid-chain.
    private var root: some View {
        ContentView()
            .environment(store)
            .modifier(ThemedTint())
    }
}

/// The accent colour, in a view of its own so it follows a palette change:
/// read in `App.body` it would be read once.
///
/// Also where the app's own light/dark choice takes effect. On iOS that is
/// `preferredColorScheme`, which covers the window and its sheets. On the Mac
/// it is `NSApp.appearance`: one setting for every window the app owns,
/// Settings and the menu bar panel included, which a per-view scheme does not
/// reliably reach.
struct ThemedTint: ViewModifier {
    @AppStorage(Preference.appearance, store: .synchrona) private var appearance: AppAppearance = .system

    func body(content: Content) -> some View {
        #if os(macOS)
        content
            .tint(Theme.accent)
            .task(id: appearance) { AppAppearance.apply(appearance) }
        #else
        content
            .tint(Theme.accent)
            .preferredColorScheme(appearance.colorScheme)
        #endif
    }
}

extension AppAppearance {
    /// Nil follows the system.
    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }

    #if os(macOS)
    @MainActor
    static func apply(_ appearance: AppAppearance) {
        switch appearance {
        case .system: NSApp.appearance = nil
        case .light: NSApp.appearance = NSAppearance(named: .aqua)
        case .dark: NSApp.appearance = NSAppearance(named: .darkAqua)
        }
    }
    #endif
}

#if os(macOS)
/// Scene identifiers, spelled once.
enum WindowID {
    static let main = "main"
}

/// The menu bar.
///
/// Without this the app gets only the auto-generated File/Edit/View/Window/Help,
/// so every action it can perform is reachable only by pointing at something.
/// The App Store description still tells people to "long press to remove",
/// which is not a gesture a Mac has.
struct SynchronaCommands: Commands {
    var store: TimeZoneStore

    /// Adding a city has to be able to bring the window back: with the window
    /// closed the sheet has nothing to attach to, so ⌘N would otherwise do
    /// nothing at all.
    @Environment(\.openWindow) private var openWindow

    var body: some Commands {
        // Replaces "New Window" as the primary ⌘N. Adding a city is what a new
        // window would be for, and a second window of the same list is not.
        CommandGroup(replacing: .newItem) {
            Button("Add City…") {
                openWindow(id: WindowID.main)
                store.isPresentingCitySearch = true
            }
            .keyboardShortcut("n", modifiers: .command)
        }

        CommandGroup(after: .newItem) {
            ShareLink(item: store.snapshotText(clockStyle: .current)) {
                Text("Share Times…")
            }
        }

        CommandGroup(after: .pasteboard) {
            Divider()
            // ⇧⌘C so the search field keeps ⌘C; the window answers plain ⌘C
            // itself when no field has the focus (`onCopyCommand`).
            Button("Copy Times") {
                let pasteboard = NSPasteboard.general
                pasteboard.clearContents()
                pasteboard.setString(store.snapshotText(clockStyle: .current), forType: .string)
            }
            .keyboardShortcut("c", modifiers: [.command, .shift])
            .disabled(store.isPresentingCitySearch)
            // ⌘⌫, not bare Delete. AppKit offers a key to the menu bar's key
            // equivalents before the focused text field sees it, so a bare
            // Delete here took Backspace away from the Add City search field
            // and removed the selected row instead of a typed letter. The
            // sheet check is belt and braces for the same reason.
            Button("Remove City") { store.removeSelectedCity() }
                .keyboardShortcut(.delete, modifiers: .command)
                .disabled(!store.canRemoveSelection || store.isPresentingCitySearch)
            Button("Move Up") { store.moveSelectedCity(by: -1) }
                .keyboardShortcut(.upArrow, modifiers: [.command, .option])
                .disabled(!store.canMoveSelection(by: -1) || store.isPresentingCitySearch)
            Button("Move Down") { store.moveSelectedCity(by: 1) }
                .keyboardShortcut(.downArrow, modifiers: [.command, .option])
                .disabled(!store.canMoveSelection(by: 1) || store.isPresentingCitySearch)
        }

        CommandGroup(before: .toolbar) {
            Button("Jump to Now") { store.jumpToNow() }
                .keyboardShortcut("0", modifiers: .command)
            Divider()
        }
    }
}
#endif

#if os(macOS)
import AppKit

/// Services ▸ Show Time in Synchrona: select "3pm PST Tuesday" in any app,
/// and the window comes forward showing that moment. Declared under
/// `NSServices` in `Config/Synchrona-macOS-Info.plist` (merged into the
/// generated Info.plist on the Mac only).
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let provider = ServicesProvider()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.servicesProvider = provider
        NSUpdateDynamicServices()
    }
}

final class ServicesProvider: NSObject {
    /// The selector named by `NSMessage`; AppKit calls it on the main thread.
    @objc func showTime(_ pasteboard: NSPasteboard, userData: String?,
                        error: AutoreleasingUnsafeMutablePointer<NSString?>) {
        guard let text = pasteboard.string(forType: .string) else { return }
        MainActor.assumeIsolated { ServiceBridge.show(text) }
    }
}

/// The way from a Services call (AppKit, outside SwiftUI) to the store.
@MainActor
enum ServiceBridge {
    static weak var store: TimeZoneStore?

    static func show(_ text: String) {
        guard let store else { return }
        if !store.show(timeIn: text, clockStyle: .current) { NSSound.beep() }
        NSApp.activate()
        if let window = NSApp.windows.first(where: { $0.identifier?.rawValue == WindowID.main && $0.canBecomeMain }) {
            window.makeKeyAndOrderFront(nil)
        } else {
            // Closed: reopening the running app is what the Dock icon does,
            // and SwiftUI answers it by bringing the window back.
            NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL,
                                               configuration: NSWorkspace.OpenConfiguration())
        }
    }
}
#endif
