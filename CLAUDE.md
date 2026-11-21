# CLAUDE.md

Guidance for Claude Code (and other agents; `AGENTS.md` points here) in this
repository.

## Project Overview

Synchrona is a world clock for iOS (iPhone and iPad) and macOS, built from one
SwiftUI target. Every city is a full-width row ("ledger"), and one 24-hour
strip at the bottom scrubs all of them at once. Fira Sans/Mono throughout.

- Follows the current minute by default (`TimeSelection.now`); scrubbing pins a
  moment, the Now button (iOS) or View > Jump to Now (Mac, Cmd-0) goes back
- The local row sits on the ultramarine `meridian` block and follows the
  device's time zone
- City search over every Foundation time zone, already-added cities marked
- Day/night sun and moon icons, "+1 DAY" badges, short zone names at the
  projected instant (`TimeZone.shortName(at:)`)
- 12/24-hour setting; the strip labels follow it
- Share the selected time as text ("16:00 CET (Berlin) = 10:00 EST (New York)")
- Widgets: iOS small, medium, large and Lock Screen; Mac small, medium, large (desktop, Notification Center)
- iOS: swipe to delete, hold and drag to reorder
- Mac: single window, menus, Move Up/Down and drag to reorder, optional menu bar item

## Development Commands

```bash
# Build (iOS simulator; pin the 18.5 runtime, see the workspace CLAUDE.md)
xcodebuild -project Synchrona.xcodeproj -scheme Synchrona \
  -destination 'platform=iOS Simulator,name=iPhone 16 Pro,OS=18.5' build
# Build (Mac)
xcodebuild -project Synchrona.xcodeproj -scheme Synchrona -destination 'platform=macOS' build
# Unit tests (Swift Testing, SynchronaTests); the Synchrona scheme runs them
xcodebuild test -project Synchrona.xcodeproj -scheme Synchrona \
  -destination 'platform=iOS Simulator,name=iPhone 16 Pro,OS=18.5'
# UI tests (scrubber, search, reorder, delete, settings, accessibility audits)
xcodebuild test -project Synchrona.xcodeproj -scheme SynchronaUITests \
  -destination 'platform=iOS Simulator,name=iPhone 16 Pro,OS=18.5'
```

Launch arguments: `-uitest-reset` (empty city list), `-uitest-demo` (New York,
Tokyo, London, Sydney; not saved).

## Project Structure

All folders are synchronized root groups: add files on disk, never by editing
`project.pbxproj`.

```
Shared/                     compiled into the app AND the widget extension
├── CityTimeZone.swift      the row model, day offset, spoken description
├── Preferences.swift       Preference keys, ClockStyle
├── AppGroup.swift          App Group suite, the one-time .standard → group copy, CityStorage
├── TimeFormatting.swift    TimeZone.shortName(at:), cached DateFormatters
├── Theme.swift             palette roles, Fira font helpers (relativeTo:), FontLoader
├── Palette.xcassets        light/dark colorsets (abyss, panel, meridian, ...)
└── Fonts/                  Fira Sans/Mono TTFs, registered at runtime
Synchrona/                  the app (iOS + macOS)
├── SynchronaApp.swift      scenes, Mac commands, menu bar item
├── Models.swift            TimeSelection, TimeZoneStore (@MainActor @Observable), WorldCity
├── ContentView.swift       header (iOS), city list, selection bar, strip
├── TimeZoneCard.swift      one ledger row (stacks at accessibility sizes)
├── TimeSlider.swift        the 24-hour strip (iOS scroll, Mac ruler), one adjustable a11y element
├── CitySearchView.swift    add-city sheet (.searchable on iOS, own field on Mac)
├── SettingsView.swift      clock style; Mac adds the menu bar section
├── MenuBarExtra.swift      Mac menu bar label, panel and settings
├── TimeSnapshot.swift      share/copy text
├── Synchrona.entitlements  Mac: App Sandbox + App Group
└── Synchrona-iOS.entitlements  iOS: App Group
SynchronaWidgets/           WidgetKit extension target SynchronaWidgetsExtension (iOS + Mac; Mac entitlements in SynchronaWidgets-macOS.entitlements)
SynchronaTests/             Swift Testing unit tests
SynchronaUITests/           XCUITest: interactions + AppStoreScreenshots
appstore/                   listing copy, SUBMISSION.md runbook
```

## Key Configuration

- **Bundle IDs**: `de.kaikunze.Synchrona`, widget `de.kaikunze.Synchrona.SynchronaWidgets`
- **App Group** (iOS and Mac): `group.de.kaikunze.Synchrona`
- **Development Team**: 8H42EZRCCP
- **Deployment targets**: iOS 18.0, macOS 15.5. No visionOS or tvOS build.
- **Swift**: 6.0 language mode
- **ASC**: app id 6749289435 (see `appstore/SUBMISSION.md` for its quirks)

## Architecture Notes

- MV: `TimeZoneStore` is `@MainActor @Observable`, owned by `SynchronaApp`
  and passed via `.environment`. No view models.
- Persistence: the city list (JSON under `SavedCities`) and `clockStyle` live
  in `UserDefaults.synchrona`, the App Group suite, so the widgets can read
  it (iOS since 1.2, Mac since 1.3). `AppGroup.migrate` copies the old
  `.standard` data once at launch and leaves the old copy in place.
- The Mac Debug build shares the container of the installed App Store app,
  and its test host runs the migration on Kai's real list. After a Mac test
  run, `defaults delete ~/Library/Group\ Containers/group.de.kaikunze.Synchrona/Library/Preferences/group.de.kaikunze.Synchrona`
  so the real 1.3 install still copies the current list.
- Time: the store keeps `now` (ticked on the minute by `startClock()`, on
  foreground, and on clock/zone changes) and a `selection`. A pin is a
  wall-clock offset into a fixed day, built from hour and minute so DST days
  line up with the strip labels.
- The app reloads widget timelines after every save and on a clock-style
  change. Widgets carry one entry per minute for the next hour.
- Accessibility: Theme fonts take `relativeTo:`; cards are one VoiceOver
  element each; the strip is one adjustable element (15-minute steps).
  `AccessibilityAuditTests` runs Apple's audit on the main screen and Add
  City; its `isAccepted` list documents the findings left on purpose.
- The local row is named after the zone's city (`CityTimeZone.local(in:)`,
  "Europe/Berlin" → "Berlin"); rows saved by 1.1 under the long name are
  renamed at launch.
