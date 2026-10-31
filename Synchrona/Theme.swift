import SwiftUI
import CoreText

/// "Instrument" design system: time of day rendered as color,
/// set in the Fira superfamily (Sans for display, Mono for utility).
enum Theme {
    // MARK: Palette
    //
    // Values live in Assets.xcassets as light/dark colorset pairs; this names
    // the roles. The light palette is not an inversion — "Instrument" is a
    // night aesthetic, so the hues stay and only the luminance flips.

    /// App background. Deep night-blue after dark, a pale cool ground by day.
    static let abyss = Color.abyss
    /// Non-local card rows, a step off `abyss` in both appearances.
    static let panel = Color.panel
    /// Electric ultramarine — identity colour, local card block.
    /// **The same in both appearances**: it is the one thing that should not
    /// move. White on it measures 6.8:1, so text over the block stays legible.
    static let meridian = Color.meridian
    /// Daytime amber — sun icon and DAY badge.
    static let solar = Color.solar
    /// Moonlight silver-blue — night accents.
    static let lunar = Color.lunar
    /// Primary text on `abyss` and `panel`.
    static let paper = Color.paper
    /// Secondary text, quiet labels.
    static let mist = Color.mist
    /// Text sitting on the `meridian` block.
    ///
    /// Near-white in both appearances, and that is the point: the local row
    /// stays saturated blue in light mode while the panel rows go white, so
    /// `paper` flips and this must not. Anything drawn over `meridian` uses
    /// this instead.
    static let onMeridian = Color.onMeridian

    /// The day cycle as a 24-hour gradient: midnight → dawn → noon → dusk → midnight.
    /// Stop locations are hours / 24.
    ///
    /// **Identical in light and dark, deliberately.** This depicts the sky, not
    /// the interface. Giving it a light variant would mean inverting the
    /// subject the app exists to show.
    static let dayCycle = Gradient(stops: [
        .init(color: Color(hex: 0x101736), location: 0.0),   // 0h  midnight
        .init(color: Color(hex: 0x1C2C5C), location: 5.0 / 24),  // 5h  pre-dawn
        .init(color: Color(hex: 0xD97E5A), location: 7.0 / 24),  // 7h  dawn
        .init(color: Color(hex: 0xFFB627), location: 12.0 / 24), // 12h noon
        .init(color: Color(hex: 0xD96A4F), location: 17.0 / 24), // 17h golden hour
        .init(color: Color(hex: 0x4A3670), location: 19.0 / 24), // 19h dusk
        .init(color: Color(hex: 0x101736), location: 1.0),   // 24h midnight
    ])

    // MARK: Type
    /// Big time digits — hairline sans with tabular figures
    static func display(_ size: CGFloat, relativeTo style: Font.TextStyle? = nil) -> Font {
        custom("FiraSans-ExtraLight", size: size, relativeTo: style)
    }

    /// Wordmark and other light accents
    static func light(_ size: CGFloat, relativeTo style: Font.TextStyle? = nil) -> Font {
        custom("FiraSans-Light", size: size, relativeTo: style)
    }

    /// City names and emphasized UI text
    static func medium(_ size: CGFloat, relativeTo style: Font.TextStyle? = nil) -> Font {
        custom("FiraSans-Medium", size: size, relativeTo: style)
    }

    /// Reading-weight text (search rows)
    static func book(_ size: CGFloat, relativeTo style: Font.TextStyle? = nil) -> Font {
        custom("FiraSans-Book", size: size, relativeTo: style)
    }

    /// Instrument-panel utility text: abbreviations, hour numerals, badges
    static func mono(_ size: CGFloat, medium: Bool = false,
                     relativeTo style: Font.TextStyle? = nil) -> Font {
        custom(medium ? "FiraMono-Medium" : "FiraMono-Regular", size: size, relativeTo: style)
    }

    /// With a text style the font scales with Dynamic Type; without one it
    /// stays at `size`, as every 1.1 helper did. Everything a person reads
    /// passes a style; only the fixed-height strip's hour numerals and the Mac
    /// cursor badge do not.
    private static func custom(_ name: String, size: CGFloat,
                               relativeTo style: Font.TextStyle?) -> Font {
        guard let style else { return .custom(name, size: size) }
        return .custom(name, size: size, relativeTo: style)
    }
}

/// Literal hex colours, still used by `Theme.dayCycle`.
///
/// The rest of the palette moved to the asset catalog for its light/dark pairs;
/// the day-cycle gradient has no light variant by design, so it stays literal.
extension Color {
    init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}

/// Registers the bundled Fira fonts with CoreText at launch.
/// Runtime registration works identically on iOS, macOS, and visionOS,
/// so no UIAppFonts/ATSApplicationFontsPath Info.plist keys are needed.
enum FontLoader {
    static func registerAll() {
        let urls = Bundle.main.urls(forResourcesWithExtension: "ttf", subdirectory: nil) ?? []
        let nested = Bundle.main.urls(forResourcesWithExtension: "ttf", subdirectory: "Fonts") ?? []
        for url in urls + nested {
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }
}
