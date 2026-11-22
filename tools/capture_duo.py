#!/usr/bin/env python3
"""Capture Synchrona's iPhone Duo screenshots, the App Store upload set.

    DUO_UDID=<your iPhone Duo simulator> python3 tools/capture_duo.py   # from the repo root

Writes studio/appstoreconnect/screenshots/synchrona-1.4/duo-upload/, numbered in
display order, dark first like the iPhone listing:

    01-inner-dark-bands.png             2007×2853  inner portrait: day bands
    02-inner-dark-planner-landscape.png 2853×2007  inner landscape: the planner
    03-outer-dark-cities.png            1398×2034  outer display, closed
    04-inner-light-bands.png            2007×2853
    05-outer-light-cities.png           1398×2034

`-uitest-duo` (DEBUG) seeds Tokyo, San Francisco, New York and Bengaluru beside
the local row and pins 14:20. The app's own clocks stay 24-hour like the listing
(the app's setting, as a launch argument), while the status bar reads 9:41. The shared helper
studio/duo/tools/duo_capture.py poses the simulator with duo-pose.sh, reinstalls
the app per shot and asserts the sizes. Upload: studio/appstoreconnect/tools/
duo_record.py synchrona (DUO-MANIFEST.md).
"""
import os, subprocess, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
WORKSPACE = os.path.normpath(os.path.join(ROOT, "..", ".."))
sys.path.insert(0, os.path.join(WORKSPACE, "studio", "duo", "tools"))
from duo_capture import capture   # noqa: E402

PROJECT, SCHEME, BUNDLE = "Synchrona.xcodeproj", "Synchrona", "de.kaikunze.Synchrona"
OUT = os.path.join(WORKSPACE, "studio", "appstoreconnect", "screenshots", "synchrona-1.4", "duo-upload")
# The local row is the simulator's zone (the Mac's): Berlin here.
# `-clockStyle twentyFourHour` sets the app's 12/24-hour setting through the
# argument domain (it reaches the App Group suite too).
SCENE = ["-uitest-reset", "-uitest-duo", "-clockStyle", "twentyFourHour"]
DERIVED = "/tmp/synchrona-duo-shots"
DUO = os.environ.get("DUO_UDID")   # an iPhone Duo simulator (iOS 27.1) you created
SHOTS = [("portrait", SCENE, "01-inner-dark-bands.png", "dark"),
         ("landscape", SCENE, "02-inner-dark-planner-landscape.png", "dark"),
         ("close", SCENE, "03-outer-dark-cities.png", "dark"),
         ("portrait", SCENE, "04-inner-light-bands.png", "light"),
         ("close", SCENE, "05-outer-light-cities.png", "light")]


def build():
    subprocess.run(["xcodebuild", "-project", os.path.join(ROOT, PROJECT), "-scheme", SCHEME,
                    "-configuration", "Debug", "-destination", "generic/platform=iOS Simulator",
                    "-derivedDataPath", DERIVED, "build"], check=True, capture_output=True)
    return os.path.join(DERIVED, f"Build/Products/Debug-iphonesimulator/{SCHEME}.app")


def main():
    if not DUO:
        sys.exit("set DUO_UDID to an iPhone Duo simulator (iOS 27.1)")
    problems = capture(DUO, BUNDLE, build(), OUT, SHOTS, settle=6.0)
    for p in problems:
        print("PROBLEM", p)
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
