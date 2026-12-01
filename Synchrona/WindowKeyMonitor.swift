#if os(macOS)
import SwiftUI
import AppKit

extension View {
    /// Hands this window's key presses to `handle`, which returns whether it
    /// used the key; unused keys go on to the menus and the system.
    ///
    /// Not SwiftUI focus. `.focusable()` + `.onKeyPress` drops keys on the
    /// Mac: focus set in `onAppear` lands before the window is key, and a
    /// click never puts it back (measured in Numeriqo; Just Kakuro's iPad did
    /// the same with every key). A local monitor sees every key in the app, so
    /// this one is scoped to the view's own window (not Settings, not the menu
    /// bar panel), stands down while a sheet is attached (Add City), and
    /// leaves text fields their typing.
    func windowKeyMonitor(_ handle: @escaping (NSEvent) -> Bool) -> some View {
        modifier(WindowKeyMonitor(handle: handle))
    }
}

private struct WindowKeyMonitor: ViewModifier {
    let handle: (NSEvent) -> Bool
    @State private var monitor: Any?
    @State private var window: NSWindow?

    func body(content: Content) -> some View {
        content
            .background(WindowReader(window: $window).frame(width: 0, height: 0))
            .onAppear {
                guard monitor == nil else { return }
                monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
                    guard let window, event.window === window, window.attachedSheet == nil,
                          !(window.firstResponder is NSTextView) else { return event }
                    let used = MainActor.assumeIsolated { handle(event) }
                    return used ? nil : event
                }
            }
            .onDisappear {
                if let monitor { NSEvent.removeMonitor(monitor) }
                monitor = nil
            }
    }
}

/// Reports the `NSWindow` a view sits in (nil until it is in one).
private struct WindowReader: NSViewRepresentable {
    @Binding var window: NSWindow?

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async { window = view.window }
        return view
    }

    func updateNSView(_ view: NSView, context: Context) {
        if view.window !== window {
            DispatchQueue.main.async { window = view.window }
        }
    }
}
#endif
