import SwiftUI

/// How the main window lays out its rows, decided from the window: its size
/// class and its shape, never the device or the interface orientation.
/// iPhone Duo's outer display is a compact window, its inner display a
/// regular one that is taller than wide in portrait and wider in landscape.
enum LedgerLayout: Equatable {
    /// The 1.0 ledger: city rows, the selection bar, the 24-hour strip.
    /// iPhone, iPhone Duo's outer display, and the Mac window.
    case ledger
    /// The ledger with a 24-hour day band on every row (each city's own day,
    /// a cursor at its time). Regular width, taller than wide: iPad and
    /// iPhone Duo's inner display in portrait, where the rows sit above the
    /// fold in tabletop pose and the strip stays under the thumb.
    case bands
    /// The planner: names and times on the leading side, a band per city
    /// along *your* 24 hours, one cursor through all of them; dragging the
    /// grid scrubs, so the strip gives way. Regular width, wider than tall.
    case planner

    /// `isRegularWidth`: the window's horizontal size class is regular (a
    /// Bool, because the Mac has no size classes).
    static func resolve(isRegularWidth: Bool, size: CGSize) -> LedgerLayout {
        guard isRegularWidth, size.width > 0, size.height > 0 else { return .ledger }
        return size.width > size.height ? .planner : .bands
    }
}
