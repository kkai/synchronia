#!/usr/bin/env python3
"""Capture APP_DESKTOP screenshots of the Mac app.

App Store desktop screenshots must be exactly 2880x1800 with no alpha channel,
and a captured window is neither: it is whatever size the window happens to be,
and its rounded corners are transparent. So each shot is captured at the window
level and then composited onto a 2880x1800 canvas painted in the app's own
background colour, which makes the padding read as part of the app rather than
as a border around a screenshot.

Capture is always scoped to Synchrona's own window, never the screen. Nothing
else on this machine is allowed into the frame.

    python3 tools/capture_mac_screenshots.py <app-bundle> <output-dir>
"""
import subprocess
import sys
import pathlib
import time

from PIL import Image

CANVAS = (2880, 1800)
# Theme.abyss, the app background, in each appearance. The padding is this
# colour so the window sits in its own field rather than on an arbitrary mat.
GROUND = {"light": (0xEE, 0xF1, 0xF8), "dark": (0x0A, 0x0F, 0x1C)}

APP = pathlib.Path(sys.argv[1]).resolve()
OUT = pathlib.Path(sys.argv[2])
OUT.mkdir(parents=True, exist_ok=True)
HERE = pathlib.Path(__file__).parent


def sh(*args, **kw):
    return subprocess.run(args, capture_output=True, text=True, **kw).stdout.strip()


def osa(script):
    return sh("osascript", "-e", script)


def appearance(dark):
    osa(f'tell application "System Events" to tell appearance preferences '
        f'to set dark mode to {"true" if dark else "false"}')
    time.sleep(3)


def launch():
    subprocess.run(["pkill", "-x", "Synchrona"], capture_output=True)
    time.sleep(1)
    # The demo flag seeds a full city list; an empty list makes a poor shot.
    subprocess.run(["open", "-n", str(APP), "--args", "-uitest-demo"], capture_output=True)
    time.sleep(5)
    activate()


def activate():
    osa('tell application "Synchrona" to activate')
    time.sleep(1)


def resize(w, h):
    osa(f'tell application "System Events" to tell process "Synchrona" '
        f'to set size of window 1 to {{{w}, {h}}}')
    time.sleep(1.5)


def window_id():
    """The frontmost Synchrona window, largest first (the sheet is smaller)."""
    out = sh("swift", str(HERE / "winid.swift"), "Synchrona")
    return out.split()[0] if out else None


def capture(dest, region=None):
    if region:
        # Region capture is bounded to the app's own frame, with the app
        # frontmost, so only Synchrona is inside it. Used where a sheet is
        # attached to the window and window-level capture would miss it.
        x, y, w, h = region
        sh("screencapture", "-x", "-o", f"-R{x},{y},{w},{h}", str(dest))
    else:
        sh("screencapture", "-x", "-o", f"-l{window_id()}", str(dest))
    time.sleep(0.5)


def frame():
    pos = osa('tell application "System Events" to tell process "Synchrona" '
              'to get position of window 1')
    size = osa('tell application "System Events" to tell process "Synchrona" '
               'to get size of window 1')
    x, y = (int(v) for v in pos.split(", "))
    w, h = (int(v) for v in size.split(", "))
    return x, y, w, h


def compose(src, dest, mode):
    shot = Image.open(src).convert("RGBA")
    # Never upscale: a window wider than the canvas is shrunk to fit, a smaller
    # one is left at its captured resolution and simply centred.
    if shot.width > CANVAS[0] or shot.height > CANVAS[1]:
        shot.thumbnail(CANVAS, Image.LANCZOS)
    canvas = Image.new("RGB", CANVAS, GROUND[mode])
    canvas.paste(shot, ((CANVAS[0] - shot.width) // 2,
                        (CANVAS[1] - shot.height) // 2), shot)
    canvas.save(dest, "PNG")
    assert Image.open(dest).mode == "RGB", "alpha survived"
    print(f"  {dest.name}  {Image.open(dest).size}")


def scrub(dx):
    """Drag the scrubber, so a shot can show a projected time rather than now."""
    sh("swift", str(HERE / "dragtest.swift"), str(dx))
    time.sleep(1)


def shoot(name, mode, region=None):
    raw = OUT / f"raw-{name}.png"
    capture(raw, region)
    compose(raw, OUT / f"{name}.png", mode)
    raw.unlink()


def main():
    scenes = []
    for mode, dark in (("light", False), ("dark", True)):
        appearance(dark)
        launch()
        resize(1300, 660)

        shoot(f"1-list-{mode}", mode)
        scenes.append(f"1-list-{mode}")

        # Project forward so the day band and the cursor badge carry the shot.
        scrub(-260)
        activate()
        shoot(f"2-scrub-{mode}", mode)
        scenes.append(f"2-scrub-{mode}")

        # The add-city sheet. It is a child window, so capture the frame — and
        # the frame has to be tall enough to hold it, or the region capture
        # clips the sheet's bottom edge. Never widen the region beyond the
        # window instead: the area outside it is the rest of the desktop.
        resize(1300, 800)
        x, y, w, h = frame()
        osa('tell application "System Events" to tell process "Synchrona" '
            'to keystroke "n" using command down')
        time.sleep(2.5)
        shoot(f"3-search-{mode}", mode, region=(x, y, w, h))
        scenes.append(f"3-search-{mode}")
        osa('tell application "System Events" to key code 53')  # Escape
        time.sleep(1)

    subprocess.run(["pkill", "-x", "Synchrona"], capture_output=True)
    appearance(False)
    print("\n".join(scenes))


if __name__ == "__main__":
    main()
