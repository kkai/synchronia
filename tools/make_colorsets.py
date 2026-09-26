#!/usr/bin/env python3
"""Generate Synchrona's palette as asset catalog colorsets.

The app was dark-only: seven `Color(hex:)` constants in Theme.swift and a forced
`.preferredColorScheme(.dark)`. The catalog is the only thing that expresses a
light/dark pair declaratively, and the project already generates type-safe Swift
symbols from it, so `Theme` keeps naming the roles and the values live here.

Light values are not inversions. "Instrument" is a night aesthetic; the light
palette is the same instrument in daylight, so the hues stay and only the
luminance relationships flip.

Deliberately NOT here: `dayCycle`. That gradient depicts the sky from midnight
through dawn to noon and back. It is the subject, not the interface, and it is
identical in both appearances.
"""
import json
import os

CATALOG = "/Users/kai/work/areas/ios/tools/synchrona/Synchrona/Assets.xcassets"

# name: (light hex, dark hex, note)
COLORS = {
    # Ground. Dark is the original night-blue; light is a pale cool ground
    # rather than white, so rows still have something to lift off.
    "Abyss":     ("EEF1F8", "0A0F1C"),
    # Non-local rows. Rows are separated by 1pt of Abyss showing through, so
    # the pair has to stay distinguishable at hairline width.
    "Panel":     ("FFFFFF", "0F1526"),
    # The identity colour, and the local row's block. Unchanged between
    # appearances: it is the one thing that should not move. White on it
    # measures 6.8:1, so text over the block stays legible in both.
    "Meridian":  ("2E45E6", "2E45E6"),
    # Daytime amber. #FFB627 is only ~1.7:1 on white, so the light value is a
    # deep amber that keeps the warmth and clears 5:1.
    "Solar":     ("9A6100", "FFB627"),
    # Night silver-blue, likewise darkened for a light ground.
    "Lunar":     ("46587D", "9BB0D4"),
    # Primary text on Abyss and Panel.
    "Paper":     ("10182B", "F2F5FA"),
    # Secondary text. Re-picked rather than inverted; 6.0:1 on Panel in light.
    "Mist":      ("5A6478", "7C8698"),
    # Text sitting on the Meridian block.
    #
    # This role exists because `Paper` cannot serve both: the local row stays
    # saturated blue in light mode while the panel rows go white, so one flips
    # and the other must not. Near-white in both appearances, by design.
    "OnMeridian": ("F2F5FA", "F2F5FA"),
}


def component(hex_value):
    return {
        "color-space": "srgb",
        "components": {
            "alpha": "1.000",
            "red": f"0x{hex_value[0:2]}",
            "green": f"0x{hex_value[2:4]}",
            "blue": f"0x{hex_value[4:6]}",
        },
    }


def write(name, light, dark):
    folder = os.path.join(CATALOG, f"{name}.colorset")
    os.makedirs(folder, exist_ok=True)
    payload = {
        "colors": [
            {"color": component(light), "idiom": "universal"},
            {
                "appearances": [{"appearance": "luminosity", "value": "dark"}],
                "color": component(dark),
                "idiom": "universal",
            },
        ],
        "info": {"author": "xcode", "version": 1},
    }
    with open(os.path.join(folder, "Contents.json"), "w") as f:
        json.dump(payload, f, indent=2)
        f.write("\n")


def main():
    for name, (light, dark) in COLORS.items():
        write(name, light, dark)
        print(f"  {name:<11} #{light} / #{dark}")

    # AccentColor is declared in the build settings but has never held a value,
    # so every system control has been tinting itself with the SwiftUI default.
    # Point it at Meridian, which is what `.tint()` already applies by hand.
    write("AccentColor", COLORS["Meridian"][0], COLORS["Meridian"][1])
    print("  AccentColor -> Meridian")


if __name__ == "__main__":
    main()
