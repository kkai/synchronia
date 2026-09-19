// Print the CGWindowID of an app's front window, so `screencapture -l<id>` can
// grab that window alone.
//
// This exists for two reasons. The App Store wants a picture of the app, not of
// the desktop it happens to sit on; and a full-screen grab sweeps up whatever
// else is open, which on a working machine is other people's mail, calls and
// documents. `screencapture -w` can target a window but only interactively, and
// there is no scriptable flag for "the front window of app X" — hence this.
//
// `-o` on screencapture drops the window shadow, which matters because the
// shadow is transparent and App Store screenshots may not carry alpha.
//
//   swift tools/winid.swift Synchrona
//   screencapture -x -o -l$(swift tools/winid.swift Synchrona) shot.png
//
// Requires Screen Recording permission for the invoking terminal.

import CoreGraphics
import Foundation

let appName = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "Synchrona"

guard let windows = CGWindowListCopyWindowInfo(
    [.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID
) as? [[String: Any]] else {
    FileHandle.standardError.write(Data("could not read the window list\n".utf8))
    exit(1)
}

// Front-to-back order, so the first match is the frontmost window of that app.
// Layer 0 skips panels, menus and other chrome. The size floor skips the
// zero-height helper windows SwiftUI keeps around.
let match = windows.first { window in
    guard let owner = window[kCGWindowOwnerName as String] as? String, owner == appName,
          let layer = window[kCGWindowLayer as String] as? Int, layer == 0,
          let bounds = window[kCGWindowBounds as String] as? [String: Any],
          let height = bounds["Height"] as? Double, height > 100,
          let width = bounds["Width"] as? Double, width > 100
    else { return false }
    return true
}

guard let window = match, let id = window[kCGWindowNumber as String] as? Int else {
    FileHandle.standardError.write(Data("no on-screen window found for \(appName)\n".utf8))
    exit(1)
}

print(id)
