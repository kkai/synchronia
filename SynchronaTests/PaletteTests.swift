import Foundation
import Testing
import SwiftUI
@testable import Synchrona

@Suite("Gruvbox palette")
struct PaletteTests {
    /// WCAG relative luminance of an sRGB hex colour.
    private func luminance(_ hex: UInt32) -> Double {
        func channel(_ value: UInt32) -> Double {
            let c = Double(value & 0xFF) / 255
            return c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * channel(hex >> 16) + 0.7152 * channel(hex >> 8) + 0.0722 * channel(hex)
    }

    private func contrast(_ a: UInt32, _ b: UInt32) -> Double {
        let (hi, lo) = (max(luminance(a), luminance(b)), min(luminance(a), luminance(b)))
        return (hi + 0.05) / (lo + 0.05)
    }

    private func pair(_ role: Theme.Role, dark: Bool) -> UInt32 {
        dark ? Theme.gruvbox(role).dark : Theme.gruvbox(role).light
    }

    /// Text roles on both grounds, in both appearances. The Gruvbox names
    /// that look right do not all pass: gray on bg1 is 4.2:1 and faded
    /// yellow on the light ground 3.3:1, which is why the table differs.
    @Test("text passes 4.5:1 on the ground and on a row", arguments: [false, true])
    func textContrast(dark: Bool) {
        for text in [Theme.Role.paper, .mist, .solar] {
            for ground in [Theme.Role.abyss, .panel] {
                let ratio = contrast(pair(text, dark: dark), pair(ground, dark: dark))
                #expect(ratio >= 4.5, "\(text) on \(ground), dark \(dark): \(ratio)")
            }
        }
    }

    @Test("the local row's text passes on its block", arguments: [false, true])
    func localRowContrast(dark: Bool) {
        #expect(contrast(pair(.onMeridian, dark: dark), pair(.meridian, dark: dark)) >= 4.5)
        #expect(contrast(pair(.onMeridianQuiet, dark: dark), pair(.meridian, dark: dark)) >= 4.5,
                "the zone name under the local city")
    }

    /// The moon is an icon, not text: 3:1.
    @Test("the night accent is visible as an icon", arguments: [false, true])
    func iconContrast(dark: Bool) {
        for ground in [Theme.Role.abyss, .panel] {
            #expect(contrast(pair(.lunar, dark: dark), pair(ground, dark: dark)) >= 3)
        }
    }

    @Test("an unknown stored value falls back to Instrument")
    func unknownValue() {
        #expect(Palette(rawValue: "solarized") == nil)
        #expect(Palette.allCases.map(\.rawValue) == ["instrument", "gruvbox"],
                "raw values are stored in the App Group: never rename them")
    }

    @Test("appearance choices map to a scheme, and their stored names stay put")
    func appearance() {
        #expect(AppAppearance.allCases.map(\.rawValue) == ["system", "light", "dark"])
        #expect(AppAppearance.system.colorScheme == nil)
        #expect(AppAppearance.light.colorScheme == .light)
        #expect(AppAppearance.dark.colorScheme == .dark)
    }

    /// Buttons and checkmarks sit on the system's own sheets and lists, not
    /// on the palette's ground.
    @Test("control tint reads on system sheets", arguments: Palette.allCases)
    func accentOnSystemSheets(palette: Palette) {
        let tint = Theme.accentPair(palette)
        for ground: UInt32 in [0xFFFFFF, 0xF2F2F7] {
            #expect(contrast(tint.light, ground) >= 4.5, "\(palette) light on \(String(ground, radix: 16))")
        }
        for ground: UInt32 in [0x1C1C1E, 0x2C2C2E] {
            #expect(contrast(tint.dark, ground) >= 4.5, "\(palette) dark on \(String(ground, radix: 16))")
        }
    }
}
