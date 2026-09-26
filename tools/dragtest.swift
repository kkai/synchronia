// Synthesise a pointer drag across Synchrona's time strip, to check that a
// mouse can actually scrub it.
//
// This exists because the bug it verifies is invisible to every other kind of
// test: the control compiled, laid out and looked right, and simply did not
// respond to a mouse. Only a real press-move-release finds that.
//
//   swift tools/dragtest.swift [dx]

import CoreGraphics
import Foundation

let dx = CommandLine.arguments.count > 1 ? Double(CommandLine.arguments[1]) ?? -240 : -240

guard let windows = CGWindowListCopyWindowInfo(
    [.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID
) as? [[String: Any]],
      let window = windows.first(where: {
          ($0[kCGWindowOwnerName as String] as? String) == "Synchrona"
              && ($0[kCGWindowLayer as String] as? Int) == 0
              && (($0[kCGWindowBounds as String] as? [String: Any])?["Height"] as? Double ?? 0) > 100
      }),
      let bounds = window[kCGWindowBounds as String] as? [String: Any],
      let x = bounds["X"] as? Double, let y = bounds["Y"] as? Double,
      let w = bounds["Width"] as? Double, let h = bounds["Height"] as? Double
else {
    FileHandle.standardError.write(Data("no Synchrona window\n".utf8))
    exit(1)
}

// The strip is the bottom 80pt band; aim at the middle of it.
let start = CGPoint(x: x + w / 2, y: y + h - 40)
let end = CGPoint(x: start.x + dx, y: start.y)
print("dragging from \(Int(start.x)),\(Int(start.y)) by \(Int(dx))")

func post(_ type: CGEventType, _ point: CGPoint) {
    CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: point,
            mouseButton: .left)?.post(tap: .cghidEventTap)
}

post(.mouseMoved, start)
usleep(120_000)
post(.leftMouseDown, start)
usleep(120_000)
// Move in steps: a single jump can be coalesced away, and SwiftUI's
// DragGesture needs intermediate values to report a translation at all.
let steps = 24
for i in 1...steps {
    let t = Double(i) / Double(steps)
    post(.leftMouseDragged, CGPoint(x: start.x + dx * t, y: start.y))
    usleep(18_000)
}
usleep(120_000)
post(.leftMouseUp, end)
print("done")
