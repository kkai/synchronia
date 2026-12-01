import SwiftUI
import CoreText

/// Which set of colours the app wears. Light and dark still follow the
/// system inside each one.
enum Palette: String, CaseIterable, Identifiable, Sendable {
    /// The original: night blue, ultramarine, amber.
    case instrument
    /// Gruvbox, after Pavel Pertsev's (morhetz) palette: warm paper and
    /// retro earth tones.
    case gruvbox

    var id: String { rawValue }

    var title: String {
        switch self {
        case .instrument: "Instrument"
        case .gruvbox: "Gruvbox"
        }
    }

    /// `-uitest-palette gruvbox`: screenshots and UI tests pick a palette
    /// without writing the preference.
    private static let launchOverride: Palette? = {
        let arguments = ProcessInfo.processInfo.arguments
        guard let flag = arguments.firstIndex(of: "-uitest-palette"),
              flag + 1 < arguments.count else { return nil }
        return Palette(rawValue: arguments[flag + 1])
    }()

    /// Read from the App Group every time, so the widget extension (its own
    /// process, alive across reloads) can never hold a stale choice. Reading
    /// also registers with `PaletteSignal`, which is what redraws the app.
    static var current: Palette {
        PaletteSignal.shared.track()
        if let launchOverride { return launchOverride }
        return UserDefaults.synchrona.string(forKey: Preference.palette)
            .flatMap(Palette.init(rawValue:)) ?? .instrument
    }
}

/// Redraws every view that used a `Theme` colour when the palette changes.
///
/// The colours are static, so nothing a view holds changes when the setting
/// does, and SwiftUI would redraw only the view owning the `@AppStorage`.
/// Rebuilding the tree with `.id` would work but dismisses the iOS settings
/// sheet the picker sits in. Instead each `Theme` colour read registers here
/// through Observation, and Settings calls `changed()`.
final class PaletteSignal: Observable, Sendable {
    static let shared = PaletteSignal()
    private let registrar = ObservationRegistrar()

    private var revision: Int { 0 }

    func track() {
        registrar.access(self, keyPath: \.revision)
    }

    func changed() {
        registrar.withMutation(of: self, keyPath: \.revision) {}
    }
}

/// "Instrument" design system: time of day rendered as color,
/// set in the Fira superfamily (Sans for display, Mono for utility).
enum Theme {
    // MARK: Palette
    //
    // Instrument's values live in Palette.xcassets as light/dark colorset
    // pairs; Gruvbox's are the hex pairs below (light, dark). The light
    // palettes are not inversions: the hues stay and the luminance flips.
    //
    // Gruvbox picks are by measured contrast, not by name. Quiet text is
    // dark3/light3 rather than gray (gray on bg1 is 4.2:1), and the light
    // sun is faded orange (faded yellow on the light ground is 3.3:1).

    /// App background. Deep night-blue after dark, a pale cool ground by day.
    static var abyss: Color { color(.abyss) }
    /// Non-local card rows, a step off `abyss` in both appearances.
    static var panel: Color { color(.panel) }
    /// Electric ultramarine — identity colour, local card block.
    /// **The same in both appearances**: it is the one thing that should not
    /// move. White on it measures 6.8:1, so text over the block stays legible.
    /// Gruvbox: faded blue, 5.8:1 under its cream text (the usual neutral
    /// blue 458588 manages 4.2:1).
    static var meridian: Color { color(.meridian) }
    /// Daytime amber — sun icon and DAY badge.
    static var solar: Color { color(.solar) }
    /// Moonlight silver-blue — night accents.
    static var lunar: Color { color(.lunar) }
    /// Primary text on `abyss` and `panel`.
    static var paper: Color { color(.paper) }
    /// Secondary text, quiet labels.
    static var mist: Color { color(.mist) }
    /// Text sitting on the `meridian` block.
    ///
    /// Near-white in both appearances, and that is the point: the local row
    /// stays saturated blue in light mode while the panel rows go white, so
    /// `paper` flips and this must not. Anything drawn over `meridian` uses
    /// this instead.
    static var onMeridian: Color { color(.onMeridian) }

    /// Secondary text on the `meridian` block (the local row's zone name).
    ///
    /// Instrument fades `onMeridian` by `instrumentOpacity`, as it always has.
    /// Gruvbox's block is lighter than ultramarine, and cream faded the same
    /// way measured 3.4:1, so it takes a solid, slightly darker cream instead.
    static func onMeridianQuiet(_ instrumentOpacity: Double) -> Color {
        switch Palette.current {
        case .instrument: Color.onMeridian.opacity(instrumentOpacity)
        case .gruvbox: color(.onMeridianQuiet)
        }
    }

    /// Tint for controls: buttons, checkmarks, the picker's value.
    ///
    /// Not the block colour itself after dark. Ultramarine measured 2.5:1 as
    /// Cancel on a dark system sheet (the audit caught it in 1.4; it shipped
    /// that way through 1.3), and Gruvbox's block blue 1.8:1. Both step up to
    /// a lighter blue in dark mode; light mode keeps the block colour.
    static var accent: Color {
        let pair = accentPair(Palette.current)
        return Color(light: pair.light, dark: pair.dark)
    }

    static func accentPair(_ palette: Palette) -> (light: UInt32, dark: UInt32) {
        switch palette {
        case .instrument: (0x2E45E6, 0x7D8CFF)
        case .gruvbox: (0x076678, 0x83A598)
        }
    }

    /// What a colour is for. The names are Instrument's.
    enum Role: CaseIterable, Sendable {
        case abyss, panel, meridian, solar, lunar, paper, mist, onMeridian, onMeridianQuiet
    }

    /// Gruvbox, role by role, as (light, dark) hex. In one table so the
    /// contrast tests can measure every pair that carries text.
    static func gruvbox(_ role: Role) -> (light: UInt32, dark: UInt32) {
        switch role {
        case .abyss: (0xFBF1C7, 0x282828)      // bg0
        case .panel: (0xF2E5BC, 0x3C3836)      // bg0_s, bg1
        case .meridian: (0x076678, 0x076678)   // faded blue
        case .solar: (0xAF3A03, 0xFABD2F)      // faded orange, bright yellow
        case .lunar: (0x076678, 0x83A598)      // faded blue, bright blue
        case .paper: (0x3C3836, 0xEBDBB2)      // fg1
        case .mist: (0x665C54, 0xBDAE93)       // fg3
        case .onMeridian: (0xFBF1C7, 0xFBF1C7) // light bg0, in both
        case .onMeridianQuiet: (0xEBDBB2, 0xEBDBB2) // fg1: 4.8:1 on the block
        }
    }

    private static func color(_ role: Role) -> Color {
        switch Palette.current {
        case .instrument:
            switch role {
            case .abyss: .abyss
            case .panel: .panel
            case .meridian: .meridian
            case .solar: .solar
            case .lunar: .lunar
            case .paper: .paper
            case .mist: .mist
            case .onMeridian: .onMeridian
            case .onMeridianQuiet: Color.onMeridian.opacity(0.8)
            }
        case .gruvbox:
            Color(light: gruvbox(role).light, dark: gruvbox(role).dark)
        }
    }

    /// The day cycle as a 24-hour gradient: midnight → dawn → noon → dusk → midnight.
    /// Stop locations are hours / 24.
    ///
    /// **Identical in light and dark, deliberately.** This depicts the sky, not
    /// the interface. Giving it a light variant would mean inverting the
    /// subject the app exists to show. Each palette has its own sky, though:
    /// Instrument's blues beside Gruvbox's browns read as two apps.
    static var dayCycle: Gradient {
        switch Palette.current {
        case .instrument: instrumentDay
        case .gruvbox: gruvboxDay
        }
    }

    private static let instrumentDay = Gradient(stops: [
        .init(color: Color(hex: 0x101736), location: 0.0),   // 0h  midnight
        .init(color: Color(hex: 0x1C2C5C), location: 5.0 / 24),  // 5h  pre-dawn
        .init(color: Color(hex: 0xD97E5A), location: 7.0 / 24),  // 7h  dawn
        .init(color: Color(hex: 0xFFB627), location: 12.0 / 24), // 12h noon
        .init(color: Color(hex: 0xD96A4F), location: 17.0 / 24), // 17h golden hour
        .init(color: Color(hex: 0x4A3670), location: 19.0 / 24), // 19h dusk
        .init(color: Color(hex: 0x101736), location: 1.0),   // 24h midnight
    ])

    /// Night is bg2, not the darkest brown: bg0_h is darker than the dark
    /// ground, and the night end of the strip vanished into it.
    private static let gruvboxDay = Gradient(stops: [
        .init(color: Color(hex: 0x504945), location: 0.0),       // 0h  bg2
        .init(color: Color(hex: 0x458588), location: 5.0 / 24),  // 5h  blue (not the block's own)
        .init(color: Color(hex: 0xD65D0E), location: 7.0 / 24),  // 7h  orange
        .init(color: Color(hex: 0xFABD2F), location: 12.0 / 24), // 12h bright yellow
        .init(color: Color(hex: 0xFE8019), location: 17.0 / 24), // 17h bright orange
        .init(color: Color(hex: 0x8F3F71), location: 19.0 / 24), // 19h faded purple
        .init(color: Color(hex: 0x504945), location: 1.0),       // 24h bg2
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

/// Literal hex colours: the day-cycle gradients (no light variant by design)
/// and the Gruvbox palette. Instrument's pairs are in the asset catalog.
extension Color {
    /// A colour that follows the system appearance.
    init(light: UInt32, dark: UInt32) {
        #if os(macOS)
        self.init(nsColor: NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            return NSColor(Color(hex: isDark ? dark : light))
        })
        #else
        self.init(uiColor: UIColor { traits in
            UIColor(Color(hex: traits.userInterfaceStyle == .dark ? dark : light))
        })
        #endif
    }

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
