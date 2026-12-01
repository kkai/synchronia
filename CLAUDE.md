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
├── Theme.swift             Palette, palette roles, Fira font helpers (relativeTo:), FontLoader
├── Palette.xcassets        light/dark colorsets (abyss, panel, meridian, ...)
└── Fonts/                  Fira Sans/Mono TTFs, registered at runtime
Synchrona/                  the app (iOS + macOS)
├── SynchronaApp.swift      scenes, Mac commands, menu bar item
├── Models.swift            TimeSelection, TimeZoneStore (@MainActor @Observable), WorldCity
├── ContentView.swift       header (iOS), city list, selection bar, strip
├── TimeZoneCard.swift      one ledger row (stacks at accessibility sizes)
├── TimeSlider.swift        the 24-hour strip (iOS scroll, Mac ruler), one adjustable a11y element
├── CitySearchView.swift    add-city sheet (.searchable on iOS, own field on Mac)
├── SettingsView.swift      colours, clock style; Mac adds the menu bar section
├── ReviewPrompt.swift      when to ask for a rating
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

## Palettes (1.4, branch `release-1.4`)

- Two palettes, `Palette.instrument` (asset catalog) and `.gruvbox` (hex pairs in
  `Theme.gruvbox(_:)`), chosen in Settings > Colours and stored under `Preference.palette` in the
  App Group. Light and dark follow the system inside each. Raw values are stored: never rename them.
- `Theme.abyss` and friends are computed. Each read registers with `PaletteSignal` (Observation),
  and Settings calls `PaletteSignal.shared.changed()`, which redraws every view that read a colour
  without rebuilding the tree. `.id(palette)` on the root would dismiss the iOS settings sheet.
- The widget extension reads the preference on every colour read, so a long-lived extension
  process cannot hold a stale palette; the app reloads timelines on a change.
- Controls tint with `Theme.accent`, not `meridian`: Gruvbox's block blue is unreadable as text
  on a dark sheet. `Theme.dayCycle` has one gradient per palette.
- Gruvbox colours are picked by measured contrast (`PaletteTests`), not by name: gray on bg1 and
  faded yellow on the light ground both fail 4.5:1.
- `-uitest-palette gruvbox` picks a palette for one launch without writing the preference.
  `AccessibilityAuditTests.testMainScreenAuditInGruvbox` audits it in light and dark.
- Appearance (`AppAppearance`, `Preference.appearance`): System, Light or Dark for the app alone
  (Kai, 2026-11-27: dark without switching the whole Mac). Applied in `ThemedTint`: iOS
  `preferredColorScheme`, Mac `NSApp.appearance` (covers Settings and the menu bar panel). Widgets
  follow the system on purpose. Not labelled "Follow system": the clock picker has that row.
- Review prompt (`ReviewPrompt`): after five scrubs that end with Now, three days after the code
  first ran, once per version; never under a `-uitest` argument.

## Clock changes, pasted times, widget arrows (1.4, branch `release-1.4`)

- `Shared/DSTNotice.swift`: `DSTNotice.upcoming(city:local:after:)` finds the next change within a week
  that moves the gap (skips changes both zones make together); the changing zone's calendar names the
  day. `ClockChange` is your own row's line. Cards count from `store.now`, never the scrubbed time.
- `DSTReminders` (opt-in, Settings): rebuilt on every launch, list change and toggle; removes pending
  requests with prefix `dst-` and schedules 09:00 the day before, sixty days ahead, at most 48.
- `TimeParser` (app only): zone first (offsets, capitalised abbreviations mapped to a city's wall
  clock, then your cities, curated, all zones minus Antarctica/odd names), then day, then time; each
  step blanks what it used. `allowsBareHour` only for typing. `store.show(timeIn:)` pins via
  `pin(at:)` and flashes `notice` for 5 s ("Tue 15:00 PST is Tue 23:00 here").
- iOS: `PasteButton` in the selection bar (no paste prompt). Mac: `windowKeyMonitor`
  (`Synchrona/WindowKeyMonitor.swift`, an `NSEvent` monitor scoped to the main window) collects a typed
  time (Return/Esc/Delete by key code), reads ⌘V and copies on plain ⌘C. Never `.focusable()` +
  `.onKeyPress` for this: it drops keys on the Mac (Numeriqo) and the iPad (Kakuro). Services ▸ Show Time in Synchrona via `NSServices` in `Config/Synchrona-macOS-Info.plist`
  (`INFOPLIST_FILE[sdk=macosx*]` on the app target, merged with the generated plist) and
  `ServicesProvider`/`ServiceBridge` in `SynchronaApp.swift`. After installing:
  `/System/Library/CoreServices/pbs -update`.
- Widget arrows: `WidgetShift` (App Group, lapses after 15 min, ±24 h) and the intents in
  `SynchronaWidgets/ShiftIntents.swift`; only the Cities widget applies the shift (large shows 7 rows).
- `-uitest-date <ISO8601>` starts the store's clock at that instant (screenshots near a clock change).
- macOS will not let a script bring the app forward from a terminal, so typing and ⌘V are checked by hand.

## iPhone Duo (1.4, branch `duo`)

Brief: `studio/duo/DUO-LAYOUTS.md` §4 (Synchrona) and `studio/duo/mockups/synchrona-*.png`. In
scope: the day band on every row and the landscape planner grid with one cursor; the full meeting
planner (2.0) is not. Widgets and the Mac window are unchanged.

- **Layout by window, never device or orientation** (`LedgerLayout.resolve`): compact = the 1.3
  ledger (iPhone, Duo outer display, Mac); regular and taller than wide = `bands` (each row gets a
  `DayBand`: that city's own 24 hours with a cursor at its time, plus "+8h" offsets); regular and
  wider than tall = `planner` (`PlannerView`: names and times leading, one band per city along *your*
  day, i.e. the gradient shifted by the city's hour at your midnight, one cursor through all bands;
  a mostly-horizontal drag anywhere on the grid scrubs and snaps to 5 minutes; the strip gives way).
  iPad gets the same bands (portrait) and planner (landscape).
- **Continuity:** the planner writes `store.timeOffset`, the strip's value, so a scrub survives a
  layout change; `TimeSlider` resyncs from the store when it reappears. View `@State` in
  `ContentView` is measurement only.
- **iOS 27.1 APIs, behind `#available`:** `toolbarVerticalEdge` (via `VerticalBarsProbe`): where the
  system draws vertical bars (Duo outer display, inner landscape) Share/Settings/Add move into the
  system toolbar of the new `NavigationStack`; elsewhere the bar is hidden and the header keeps them.
  `reservedRegions(kind: .division)` (`DisplayFold`): in book pose the planner's names end at the fold
  and the bands start after it, so no band or cursor sits in the crease.
- `Shared/DayBand.swift` compiles into the widgets and the Mac too, ready for a widget band.
- Tests: `SynchronaTests/DuoLayoutTests.swift` (layout decision, band maths, offset labels incl.
  DST), `SynchronaUITests/PlannerUITests.swift` (iPad landscape: drag pins a 5-minute time, turning to
  portrait keeps it; skipped on iPhone).
- Simulator: `studio/duo/tools/duo-pose.sh <udid> close|portrait|landscape|tabletop|book` opens,
  closes and folds the Duo simulator; `idb ui swipe` drives the planner. Checked there: bands in
  portrait, planner in landscape, book pose (names end at the fold, bands after it), a drag that
  continues through a fold to book pose (the cursor keeps following and snaps at the end), and the pin
  surviving a turn to portrait. In tabletop the rows still run past the fold (the strip is under the
  thumb, as designed). Seed cities on a simulator with
  `simctl spawn <udid> defaults write group.de.kaikunze.Synchrona SavedCities -data <hex JSON>`
  (also into `de.kaikunze.Synchrona`, which the one-time migration copies).
- Screenshots: `DUO_UDID=<udid> python3 tools/capture_duo.py` writes the upload set
  `studio/appstoreconnect/screenshots/synchrona-1.4/duo-upload/` (numbered, dark first; `-uitest-duo`
  seeds the cities and pins 14:20; `-clockStyle twentyFourHour`). Upload:
  `studio/appstoreconnect/tools/duo_record.py synchrona`.
  Older notes: (real panels, 9:41 status
  bar, pinned at 14:20: inner 2007 × 2853 bands, inner 2853 × 2007 planner, outer 1398 × 2034).
