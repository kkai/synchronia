import SwiftUI
import CoreText

/// "Instrument" design system: time of day rendered as color,
/// set in the Fira superfamily (Sans for display, Mono for utility).
enum Theme {
    // MARK: Palette
    /// Deep night-blue app background
    static let abyss = Color(hex: 0x0A0F1C)
    /// Non-local card rows, subtle lift off abyss
    static let panel = Color(hex: 0x0F1526)
    /// Electric ultramarine — identity color, local card block
    static let meridian = Color(hex: 0x2E45E6)
    /// Daytime amber — sun icon, DAY badge, noon on the day strip
    static let solar = Color(hex: 0xFFB627)
    /// Moonlight silver-blue — night accents
    static let lunar = Color(hex: 0x9BB0D4)
    /// Primary text
    static let paper = Color(hex: 0xF2F5FA)
    /// Secondary text
    static let mist = Color(hex: 0x7C8698)

    /// The day cycle as a 24-hour gradient: midnight → dawn → noon → dusk → midnight.
    /// Stop locations are hours / 24.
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
    static func display(_ size: CGFloat) -> Font {
        .custom("FiraSans-ExtraLight", size: size)
    }

    /// Wordmark and other light accents
    static func light(_ size: CGFloat) -> Font {
        .custom("FiraSans-Light", size: size)
    }

    /// City names and emphasized UI text
    static func medium(_ size: CGFloat) -> Font {
        .custom("FiraSans-Medium", size: size)
    }

    /// Reading-weight text (search rows)
    static func book(_ size: CGFloat) -> Font {
        .custom("FiraSans-Book", size: size)
    }

    /// Instrument-panel utility text: abbreviations, hour numerals, badges
    static func mono(_ size: CGFloat, medium: Bool = false) -> Font {
        .custom(medium ? "FiraMono-Medium" : "FiraMono-Regular", size: size)
    }
}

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
