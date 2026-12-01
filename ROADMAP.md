# Synchrona roadmap: 1.0 → 2.0

Synchrona 1.0 is a faithful take on the classic Synchronize idea: bold city
rows, one shared time, a scrubber at the bottom. This roadmap grows it into a
cross-zone planning tool without losing that one-gesture core.

Sources for each item: `[code]` = gap in the current source, `[synchronize]` /
`[miranda]` = the two inspiration apps, `[workspace]` = a pattern proven in
Kai's other apps (numeriqo, aimemo, gait, blanks), `[market]` = table stakes
among current competitors (Time Zone Slider, Horzono, World Time Widget all
ship sliders; Horzono and World Time Widget sync via iCloud and carry large
city databases).

## Status (2026-10-31)

- **1.1 shipped** (iOS + macOS, live since October): settings, every time zone
  searchable, reorder/delete, the day-badge, DST and stable-id fixes,
  `@Observable`, Swift Testing. Not done from that list: a gazetteer with
  coordinates (search covers zones, not towns) and the visionOS icon (visionOS
  is dropped instead).
- **1.1.1** (branch `release-1.1.1`): the cards follow the current minute;
  iOS Now button and readout.
- **1.2** (branch `release-1.2`, not submitted) pulled forward from below:
  the time snapshot (1.2), haptic ticks (1.2), widgets and the Mac menu bar
  item (1.3), plus Dynamic Type/VoiceOver, an App Group, Mac reorder.
- **Requested for 1.3 (Kai, 2026-10-31): widgets on the Mac.** 1.2 ships
  widgets on iOS only. Add a macOS widget extension: small/medium/large on the
  desktop and in Notification Center (macOS 14+), same layouts and Fira styling
  as the iOS widgets, and a city picker in the widget's edit menu. It needs the
  Mac app's city list in a shared container: an App Group for the Mac target
  too (sandboxed apps use `group.de.kaikunze.Synchrona` registered in the
  portal, or the team-prefixed `8H42EZRCCP.` form), plus a one-time move of the
  Mac's `.standard` defaults into it, tested like the iOS migration. Large
  widget: all cities with the day band. Mac screenshots of a widget for the
  listing.
- **1.3** (branch `release-1.3`, not uploaded, 2026-11-21): the iOS widget
  extension now builds for the Mac too (small, medium, large on the desktop and
  in Notification Center; same layouts, Fira, city picker). The Mac app moved
  its data from `.standard` into the App Group with the same one-time copy as
  iOS 1.2 (menu bar keys included). Open: Mac widget screenshots for the listing.
- **1.4** (branch `duo`, from `release-1.3`, 2026-11-21): iPhone Duo. Day band on every row
  (regular width, portrait), the landscape planner grid with one cursor (regular width, landscape;
  iPad too), toolbar buttons in the system's vertical strip on the Duo outer display. Not uploaded.
  The full meeting planner (working hours, EventKit) stays in 2.0.
- **1.4 continued** (branch `release-1.4`, from `duo`, 2026-11-27): a second palette, Gruvbox
  (Settings > Colours, widgets and menu bar panel included), and the review prompt. Built and
  archived for iOS and macOS, not uploaded.
  Then (Kai, 2026-11-28): an app-only Appearance, clock-change notices on every row plus opt-in
  reminders, paste a time (iOS paste button, Mac ⌘V and Services), type a time on the Mac, and
  hour arrows on the Cities widget. Still open from the 2026-11-27 ideas: working hours on the
  bands, share as image, a quieter menu bar item, labels/sync/extra palettes for a Plus tier.
- Still open from this plan: real sunrise/sunset (needs coordinates),
  scrubbing across days, fine scrub, watchOS, App Intents, iCloud sync,
  custom labels, the planner, the tip jar.

The sections below are the original plan, kept as written.

---

## 1.1 — Polish (correctness and quick wins)

Why first: everything later builds on a trustworthy core, a real city catalog,
and a settings surface to hang options on.

- **Settings screen.** Simple `Form`, same shape as numeriqo/aimemo settings.
  First entries: 12/24-hour toggle (Miranda has both formats; we hardcode
  `h:mm a` in `CityTimeZone.timeString`), follow-locale default. `[miranda]`
  `[workspace]` `[code]`
- **Real city catalog.** Replace the 20 hardcoded entries in
  `Models.swift` (`WorldCity.popularCities`) with a bundled catalog built from
  `TimeZone.knownTimeZoneIdentifiers` plus curated display names and
  coordinates (coordinates unlock 1.2). Horzono advertises 25,000 cities; we
  don't need that, but 20 is too few. `[code]` `[market]`
- **List management.** Drag to reorder, swipe to delete (context menu stays).
  Persist order. `[code]`
- **Bug fixes.** `dayOffset(from:for:)` compares day-of-month numbers and
  breaks across month boundaries (Jul 31 vs Aug 1 → -30). `CityTimeZone.id`
  is `let id = UUID()` so identity churns on every decode. Projection is
  `startOfDay + offset`, which drifts around DST transitions. `[code]`
- **Modernize state.** `TimeZoneStore: ObservableObject` → `@Observable`
  (the pattern in aimemo/gait). Add Swift Testing unit tests for the time
  math (offset projection, day offset, DST edges) — numeriqo's test suite is
  the maturity baseline in this workspace. `[workspace]`
- **Store hygiene.** visionOS layered app icon (blocks shipping the xros
  build); macOS screenshots for the Mac listing. `[code]`

## 1.2 — True light (deepen the signature)

Why second: the day strip is the app's identity; making it honest needs the
1.1 coordinates.

- **Real sunrise and sunset.** Compute solar times per city from coordinates
  instead of the fixed 6:00–20:00 heuristic in `isDaytime`. Sun/moon icons
  become truthful; each card can carry a thin per-city day strip whose dawn
  and dusk sit where they actually are for that city and date. This makes the
  gradient a real instrument, not a decoration. `[code]`
- **Scrub across days.** Synchronize scoped the slider to one day; keep that
  feel but let the scrub continue past midnight into adjacent days, with the
  date shown when you leave today. `[synchronize]` `[code]`
- **Fine scrub.** Press and hold to switch the strip into minute-level
  scrubbing — Miranda's expand-the-dial trick translated to our slider. Add
  haptic ticks on 5-minute snaps and hour boundaries. `[miranda]`
- **Copy a time snapshot.** One action that puts "16:00 CEST = 10:00 EST =
  23:00 JST, Fri Jul 17" on the clipboard / share sheet — Miranda's most
  practical feature. `[miranda]`

## 1.3 — Every surface

Why third: none of Kai's apps ship widgets, watch apps, menu bar extras, or
App Intents yet, so each is new infrastructure; the payoff is that a time app
is exactly the app people want at a glance rather than opened.

- **Widgets.** Home screen, lock screen, and StandBy: 2–4 chosen cities with
  day/night tinting from 1.2. `[market]` (World Clock Time Zone Widget and
  friends live entirely on this)
- **macOS menu bar.** `MenuBarExtra` with the city list and a mini slider;
  makes the Mac build genuinely mac-like instead of a ported window.
- **watchOS.** Small watch app plus a complication showing one chosen second
  zone.
- **App Intents / Siri / Shortcuts.** "What time is it in Tokyo when it's
  4 pm here?" — the scrub, as a sentence.

## 1.4 — Together (sync and identity)

Why fourth: sync is only worth shipping once the same list exists on more
than one surface (1.3).

- **iCloud sync** of the city list via `NSUbiquitousKeyValueStore` — the
  list is tiny, so key-value sync beats CloudKit in complexity. Horzono and
  World Time Widget both sync via iCloud; users will expect it. `[market]`
- **Custom labels per city** ("Mom", "SF office") — the moment zones stand
  for people, the app becomes personal. Move persistence to SwiftData (the
  aimemo pattern) when this per-city metadata lands. `[workspace]`

## 2.0 — Planner (the leap)

Why last: this is the feature that changes what the app is for, and it needs
everything above (catalog, honest daylight, sync, surfaces).

- **Meeting planner.** Select cities, see a working-hours overlap matrix
  colored by the day gradient, drag the scrubber to a slot where everyone is
  awake, and create the calendar event via EventKit with one tap. The event
  title carries the 1.2 time snapshot.
- **Live Activity.** Countdown to the scheduled cross-zone call on the lock
  screen and Dynamic Island.
- **Monetization decision.** Two proven paths in this workspace: a StoreKit 2
  tip jar (gait, blanks) or a free/pro split via
  `SWIFT_ACTIVE_COMPILATION_CONDITIONS = PRO_VERSION` (numeriqo, aimemo).
  Recommendation: tip jar in 1.x while the audience grows, then a Synchrona
  Pro SKU at 2.0 where free keeps the full clock + slider and Pro carries the
  planner, widgets, and sync. `[workspace]`
- **Localization.** String Catalog with de-DE first — nothing in the
  workspace is localized yet, and a time app has little text to translate.

---

## Engineering track (every release)

- Keep the three interaction UI tests green; extend them alongside new
  gestures (fine scrub, reorder).
- `AppStoreScreenshots` test + `-uitest-demo` seed regenerate store
  screenshots in one run; keep scenes in sync with new features.
- Submissions go through AppShip (`appstore/SUBMISSION.md` has the record's
  quirks: reused app id 6749289435, four platform versions, target the iOS
  version explicitly).
- Tag every submitted build (`v0.2.0` slider, `v0.3.0` redesign, `v1.0.0`
  first store build, then per milestone above).
