# Synchrona App Store submission runbook

State as of 2026-07-11 afternoon: metadata, screenshots, and the iOS 1.0
build are UPLOADED. Remaining steps are in section 3 and 5 only.

## App record facts (matter for every future release)

- ASC App ID: 6749289435. The record is a reused one (was bundle ID
  `de.kaikunze.infina`); I patched its bundle ID to `de.kaikunze.Synchrona`
  via the API before any build was uploaded.
- The record has FOUR platform versions, all 1.0: macOS, iOS, tvOS,
  visionOS. The app cannot ship tvOS, and from 1.2 visionOS is gone from
  `SUPPORTED_PLATFORMS` too; delete the tvOS and visionOS 1.0 versions in ASC.
- **AppShip gotcha**: its version lookup takes the first version returned,
  which is the macOS one on this record. The macOS localization received the
  same description/promo/keywords (harmless, it needs them anyway), but for
  iOS use the API directly or fix AppShip's platform filter. iOS 1.0
  version id: `935af7ec-cc37-405d-b8dc-51b7e3a1ec21`, en-US localization:
  `db99b4a9-ab1b-430e-ba61-45865c0f9f28`.
- `whatsNew` returns 409 on a first version (the field only exists for
  updates); send description/promo/keywords only.
- The iOS localization accepted APP_IPHONE_67, 65, and iPad set creation;
  per the December gotcha (67 never displays) the 67 set was deleted and
  6.5" + iPad were uploaded. All assets reached state COMPLETE.

## 1. Create the app record (manual, one time)

The ASC API cannot create app records. In App Store Connect > My Apps > "+":

- Platforms: iOS (macOS can be added later on the same record)
- Name: `Synchrona`  (if taken, fallback: `Synchrona – World Time`)
- Primary language: English (U.S.)
- Bundle ID: `de.kaikunze.Synchrona`
- SKU: `synchrona-001`

## 2. Push metadata and screenshots (prepared, one command each)

From `/Users/kai/work/areas/ios/studio/appstoreconnect/appship`:

```bash
.build/debug/AppShip metadata \
  --bundle-id de.kaikunze.Synchrona \
  --create-version 1.0 --locale en-US \
  --description-file ../../../tools/synchrona/appstore/en-US/description.txt \
  --whats-new-file   ../../../tools/synchrona/appstore/en-US/whats_new.txt \
  --promo-file       ../../../tools/synchrona/appstore/en-US/promotional_text.txt \
  --keywords-file    ../../../tools/synchrona/appstore/en-US/keywords.txt \
  --verbose

.build/debug/AppShip screenshots \
  --bundle-id de.kaikunze.Synchrona \
  --create-version 1.0 --locale en-US \
  --iphone-dir ../screenshots/synchrona-1.0/iphone-65 \
  --ipad-dir   ../screenshots/synchrona-1.0/ipad \
  --replace --verbose
```

Screenshots are 3 iPhone PNGs at 1242x2688 (APP_IPHONE_65) and 3 iPad PNGs
at 2048x2732 (APP_IPAD_PRO_3GEN_129), per the AppShip gotcha that
APP_IPHONE_67 uploads never display. Regenerate any time with:

```bash
xcodebuild test -project Synchrona.xcodeproj -scheme SynchronaUITests \
  -only-testing:SynchronaUITests/AppStoreScreenshots \
  -destination "platform=iOS Simulator,id=<UDID>" \
  -resultBundlePath build/shots.xcresult
xcrun xcresulttool export attachments --path build/shots.xcresult --output-path <dir>
```

(Set the 9:41 status bar override first; the test relaunches once to clear
the back-breadcrumb.)

## 3. Fields AppShip does not set (ASC UI, once per app)

- Subtitle: `World clock with a time slider`  (exactly 30 chars)
- Category: primary Utilities, secondary Travel
- Age rating: answer all questionnaire items "No" -> 4+
- Support URL: `https://kaikunze.de`
- Privacy policy URL: host `appstore/privacy-policy.md` somewhere public
  (e.g. a page on kaikunze.de or a GitHub gist) and paste the URL
- App Privacy questionnaire: "Data Not Collected" (the app stores the city
  list in UserDefaults on device and makes no network requests)
- Copyright: `2026 Kai Kunze`
- Pricing: Free (or as desired)

## 4. Build upload

No local distribution cert on this Mac; use cloud signing with the standard
API key (same pattern as ai-Memo):

```bash
cd /Users/kai/work/areas/ios/tools/synchrona
xcodebuild archive -project Synchrona.xcodeproj -scheme Synchrona \
  -destination 'generic/platform=iOS' \
  -archivePath build/Synchrona.xcarchive \
  -allowProvisioningUpdates \
  -authenticationKeyPath /Users/kai/work/areas/ios/studio/appstoreconnect/AuthKey_<KEY_ID>.p8 \
  -authenticationKeyID <KEY_ID> \
  -authenticationKeyIssuerID <ISSUER_ID>

xcodebuild -exportArchive -archivePath build/Synchrona.xcarchive \
  -exportPath build/export \
  -exportOptionsPlist appstore/ExportOptions.plist \
  -allowProvisioningUpdates \
  -authenticationKeyPath /Users/kai/work/areas/ios/studio/appstoreconnect/AuthKey_<KEY_ID>.p8 \
  -authenticationKeyID <KEY_ID> \
  -authenticationKeyIssuerID <ISSUER_ID>
```

`ExportOptions.plist` uses `method: app-store-connect` with
`destination: upload`, so the export step uploads straight to ASC
(requires the app record from step 1). Change `destination` to `export`
to produce a local .ipa instead.

## 5. Submit

After the build finishes processing in ASC (~15 min): pick it on the 1.0
version page, complete export compliance (uses only standard encryption:
none beyond HTTPS/none at all -> exempt), then "Add for Review".

## Notes

- visionOS is in SUPPORTED_PLATFORMS but has no layered app icon yet; ship
  iOS (+ macOS later) and add visionOS when its icon exists.
- The description avoids any Vision Pro claim for that reason.
- macOS listing needs its own screenshots (2880x1800 or similar) when the
  Mac build ships.

---

# macOS 1.0 — prepared 2026-08-13

Version `d9c0fcdd-a597-4299-9453-529cab5f8d08` on record `6749289435`, state
`PREPARE_FOR_SUBMISSION`. Everything below is done; only the browser-only items
in "Left for Kai" remain before Submit.

## What shipped in the app

- **Light mode.** The palette moved from hardcoded `Color(hex:)` constants into
  asset-catalog colorsets with Any/Dark appearances; `Theme` stays as the layer
  that names the roles. `dayCycle` is deliberately identical in both appearances
  because it depicts the sky, not the interface.
- **A scrubber that works with a mouse.** A horizontal `ScrollView` cannot be
  dragged with a pointer on macOS, so the app's headline interaction was inert
  for anyone not on a trackpad. macOS now fits the whole day, 0–24, across the
  window width and moves a cursor along it. Arrow keys step an hour, Shift five
  minutes.
- **Single-window scene.** `Window`, not `WindowGroup`. Two windows shared one
  `UserDefaults` key with no observation between them and silently clobbered
  each other. `WindowGroup` also hands out File ▸ New Window, whose ⌘N this app
  wants for Add City — and taking that shortcut away from a `WindowGroup` left
  no command able to open a window at all, so ⌘W stranded the app with no UI.
- **Menus** (Add City ⌘N, Remove City ⌫, Jump to Now ⌘0) and a **Settings**
  scene at ⌘,.
- **Clock format follows the system.** The app hardcoded `"h:mm"`, forcing a
  12-hour clock regardless of the user's 24-Hour Time setting. `ClockStyle`
  resolves the locale's preferred hour field via the `j` template, with explicit
  12/24 overrides in Settings.
- `LSApplicationCategoryType = public.app-category.utilities`.

## Store state

| | |
|---|---|
| Build | `588430f1-0a16-413d-9c45-31cdb0d5b5af`, 1.0 (2), VALID, attached |
| Screenshots | one `APP_DESKTOP` set, 5 images, 2880×1800, all COMPLETE |
| Description | Mac-specific; the localization had been holding the iOS text |
| Copyright | 2026 Kai Kunze |
| Review detail | `a2098df6-9812-499e-a43d-40b08fa676e6` |
| Support / marketing URL | `https://kaikunze.de/synchronia/` (lowercase; the capitalised path 404s) |

## Reproducing the build

```
xcodebuild archive -project Synchrona.xcodeproj -scheme Synchrona \
  -configuration Release -destination 'generic/platform=macOS' \
  -archivePath build/Synchrona-mac-1.0.xcarchive -allowProvisioningUpdates \
  -authenticationKeyPath ~/.appstoreconnect/private_keys/AuthKey_<KEY_ID>.p8 \
  -authenticationKeyID <KEY_ID> -authenticationKeyIssuerID <ISSUER>
```

Export with `destination: export` to inspect locally first, then
`xcrun altool --validate-app -f build/export-mac/Synchrona.pkg -t macos` and
`--upload-app`. A macOS App Store export produces a **.pkg**, not an .ipa.
Cloud signing mints both the Apple Distribution and Mac Installer Distribution
certificates, which is what makes this work with no local Developer ID cert.

Screenshots: `python3 tools/capture_mac_screenshots.py <app-bundle> <out-dir>`.
It switches system appearance via `osascript` (the per-app `AppleInterfaceStyle`
default does not move a SwiftUI app) and composites each window capture onto a
2880×1800 canvas painted in `Theme.abyss`, because desktop screenshots must be
exactly that size with no alpha and window corners are transparent.

## Known cosmetic detail

The Mac Info.plist still carries `UIStatusBarStyle`, `UISupportedInterfaceOrientations~iphone`
and `~ipad` as **empty** values. The build settings are correctly qualified with
`[sdk=iphone*]`, so no iOS values leak; Xcode emits the key names anyway. Inert
on macOS and `altool --validate-app` passes with no errors.

## Left for Kai

- **App Privacy** — no public API, browser only.
- **Subtitle** — `appInfoLocalizations.subtitle` is null and is app-level, so it
  is shared across all platforms on this record.
- **Export compliance** and **Submit**.

---

# 1.1 (build 3), iOS and macOS: LIVE (checked in ASC 2026-10-23)

Staged 2026-09-26 and since released on both platforms. The notes below are
how it was staged, kept for the ids and the procedure.

Both versions were `READY_FOR_REVIEW` with release type `MANUAL`. Each has a
review submission with its version as the item. **The only step left is the
submit call below, once per platform.** It is outward-facing: Apple starts
reviewing.

| | iOS | macOS |
|---|---|---|
| Version | `32021842-0ad8-41b1-b75b-01a02019259b` | `389316b2-7e43-469e-ae11-cd173060bd93` |
| en-US localization | `e86bb78e-d21e-47c4-bf1e-2d256300bf5e` | `a9120824-a9c3-4ecf-a334-dcb7422357ac` |
| Build 1.1 (3), VALID, attached | `0bbe6344-59b7-4a74-b3dc-fb7429d32f79` | `ec84ded3-6410-45f4-94d4-8b28c864dd3e` |
| Review submission | `ec77a35c-0bd1-4d12-9091-3750aa06549a` | `f732fbed-a384-45eb-a7d0-ff67f5e73410` |
| Screenshots | 4 × `APP_IPHONE_65`, 4 × `APP_IPAD_PRO_3GEN_129` (new) | 5 × `APP_DESKTOP`, carried over from 1.0 |
| Copy | `en-US/description.txt`, `en-US/whats_new.txt` | `en-US/description-macos.txt`, `en-US/whats_new-macos.txt` |

Submit (from `studio/appstoreconnect`):

```bash
python3 asc.py PATCH reviewSubmissions/ec77a35c-0bd1-4d12-9091-3750aa06549a \
  '{"data":{"type":"reviewSubmissions","id":"ec77a35c-0bd1-4d12-9091-3750aa06549a","attributes":{"submitted":true}}}'
python3 asc.py PATCH reviewSubmissions/f732fbed-a384-45eb-a7d0-ff67f5e73410 \
  '{"data":{"type":"reviewSubmissions","id":"f732fbed-a384-45eb-a7d0-ff67f5e73410","attributes":{"submitted":true}}}'
```

After approval, release each version from ASC (release type is MANUAL).

## What 1.1 changes

- Day badges compare calendar dates (1.0 showed -30 DAY across a month end).
- The scrubber builds wall-clock time, so DST days are no longer an hour off.
- The local row follows the system time zone (1.0 froze it at first launch).
- Stable city ids; 1.0 saves still load and duplicates are dropped.
- iOS: light mode, Settings sheet (12/24-hour), swipe to delete, hold-and-drag
  to reorder. The Mac keeps its 1.0 layout and menus.
- Search covers every time zone Foundation knows, not only the curated 20.
- Privacy manifest (UserDefaults, CA92.1), `ITSAppUsesNonExemptEncryption = NO`,
  unused `files.user-selected.read-only` entitlement removed.
- Swift 6 language mode; `SynchronaTests` (24 Swift Testing tests) and six UI tests.

## Reproducing

Archive and export exactly as in section 4, once with
`-destination 'generic/platform=iOS'` and once with `generic/platform=macOS`.
Metadata went up with AppShip `metadata --create-version 1.1 --platform IOS|MAC_OS`
and the iOS screenshots with AppShip `screenshots --platform IOS --replace`
from `studio/appstoreconnect/screenshots/synchrona-1.1/`. Those were captured by
the `AppStoreScreenshots` UI test on iPhone 11 Pro Max and iPad Pro 12.9" (6th
gen), iOS 18.5, once per appearance.

---

# 1.2 (build 5), iOS and macOS: branch `release-1.2`

State on 2026-10-31: **SUBMITTED on iOS (build 6) and macOS (build 5), 09:52 UTC,
WAITING_FOR_REVIEW.** Release type MANUAL: press Release after approval.
Review submissions: iOS `8205d35d-ebd3-44eb-a2eb-82a2c46370ff`, macOS
`28fdf0e2-d7f8-49cc-b095-a9147cd94d01`. After submitting, also set: the
promotional text (both; it had been empty since 1.0), iOS review notes (they
were empty; now explain the widgets and the App Group), and the subtitle
"World clock with a time slider" on the pending app info (live listing shows
it from the 1.2 release on).

| Platform | 1.2 version id | Build 5 |
|---|---|---|
| iOS | `9076499c-8b69-4da1-b7b2-9d66f36c7c06` | build **6** `ddfa468b-37d3-4195-83f4-890764f5b22a` (4-city small, 8-city medium, new large widget); build 5 `f915406c-…` superseded |
| macOS | `a804e0ca-de68-4b6e-9f34-7aec0a344f26` | `df1c7a18-a413-4efd-8fbd-d1a590edeacd`, uploaded 2026-10-31 |

What's New and description set on both from `en-US/whats_new*.txt` and
`en-US/description*.txt`; keywords, promo text and screenshots carried over
from 1.1. Release type MANUAL, as for 1.1. Portal setup done 2026-10-31: App Group `group.de.kaikunze.Synchrona` created
(by Kai) and assigned to `de.kaikunze.Synchrona` and to the widget App ID
`de.kaikunze.Synchrona.SynchronaWidgets` (id `4TN6KJT9Z7`, created by API).
Trap: the API can switch on APP_GROUPS but cannot pick the group; until the
group is ticked in the portal, the archive fails with "Provisioning profile
... doesn't support the group" plus a misleading "Authentication failed".
Both signed binaries carry the group entitlement. The macOS build uses no App Group.
Archive script: `build/1.2-5/archive.sh` (ignored).

Branch `release-1.2` (from `release-1.1.1`, which holds the "follow now" fix
as 1.1.1 build 4). 
## What 1.2 changes

- Widgets (iOS): small (your time over one chosen city), medium (your time and
  three cities), Lock Screen rectangular/inline/circular (one city). New
  extension target `SynchronaWidgetsExtension`, bundle id
  `de.kaikunze.Synchrona.SynchronaWidgets`.
- App Group `group.de.kaikunze.Synchrona` (iOS app + widget). The city list
  and clock style are copied once from the 1.1 defaults into the group suite.
- Share the selected time as text (iOS share button; Mac toolbar Share, File >
  Share Times, Edit > Copy Times Shift-Cmd-C, plain Cmd-C).
- Mac: optional menu bar item (Settings > Menu Bar, off by default); Move
  Up/Down (Opt-Cmd-Up/Down) and drag to reorder.
- Zone abbreviations for the moment shown, with letters where locales give
  "GMT+9" (JST, CET, IST, KST ...). Strip labels follow the 12/24-hour setting.
- Search marks cities already in the list; `.searchable` on iOS.
- Accessibility: Dynamic Type on all text, stacked cards at accessibility
  sizes, the strip as one adjustable VoiceOver element, one sentence per card.
  Haptic ticks while scrubbing.
- iPad: card content capped at 820 pt. iOS minimum lowered to 18.0. visionOS
  dropped from the target.

## Before uploading (Kai)

1. Developer portal: register the App Group `group.de.kaikunze.Synchrona`,
   enable it on `de.kaikunze.Synchrona`, and create the widget App ID
   `de.kaikunze.Synchrona.SynchronaWidgets` with the same group. Automatic
   signing with `-allowProvisioningUpdates` should do this on the first
   device or archive build; check the portal afterwards. The Mac build uses
   no App Group.
2. Run on a device: widgets in the gallery, a widget after editing cities in
   the app, the 1.1 → 1.2 migration over an installed 1.1 (the cities must
   survive), haptics while scrubbing.
3. Screenshots: the main screen changed little; a widget screenshot is new
   material for the listing. Re-run `AppStoreScreenshots` if wanted.
4. ASC: create version 1.2 for iOS and macOS (AppShip `--platform IOS|MAC_OS`;
   mind the platform gotcha above).

## What's New (draft)

iOS:

```
Widgets for your Home Screen and Lock Screen.
Share the selected time in all your cities as text.
Larger text sizes and VoiceOver now work across the app.
Zone names like JST and CET show for the time you pick.
```

macOS:

```
Show your time and one city in the menu bar (Settings).
Copy or share the selected time in all your cities.
Reorder cities with Move Up and Move Down, or by dragging.
Zone names like JST and CET show for the time you pick.
```


## 1.2 released 2026-11-06

Both 1.2 versions (iOS build 6, macOS build 5) were approved and released
through `POST appStoreVersionReleaseRequests`; both READY_FOR_SALE the same
hour. Next: 1.3 (Mac widgets, ROADMAP.md).

# 1.3 (build 7), macOS only: SUBMITTED 2026-11-21 03:27 UTC (WAITING_FOR_REVIEW, MANUAL release)

Mac widgets (small with city picker, medium, large) on branch `release-1.3`.
iOS 1.3 not created (no user-facing change on iOS).

| | macOS |
|---|---|
| Version | 1.3, id `b93cb554-308b-4cdc-9b79-05f4d4a565f2`, release MANUAL |
| Build | 7, id `91256b10-9406-41fc-bfee-e2940f7dffd4` (VALID, attached) |
| Draft review submission | `18c615ee-181c-4793-82f9-8d22db6be3cc` (gate passed) |
| Copy | `en-US/description-macos.txt` (gained a widgets sentence), `en-US/whats_new-macos.txt` |
| Screenshots | 5 × `APP_DESKTOP` carried over from 1.2; no widget shot yet |
| Review notes | gained a WIDGETS section (Edit Widgets path) |

Archived again from the committed tree (the first archive predated the commit by a
minute), exported with `destination: export`, validated, uploaded with altool `--type macos`.

Submit: `PATCH reviewSubmissions/18c615ee-181c-4793-82f9-8d22db6be3cc`
`{"attributes":{"submitted":true}}`; release by hand after approval.

Widget missing from Edit Widgets while pluginkit lists it: install in /Applications,
`lsregister -f -R -trusted`, `pluginkit -a` + `pluginkit -e use -i de.kaikunze.Synchrona.SynchronaWidgets`,
unregister stale build copies, `killall chronod NotificationCenter`.

# 1.4 (build 8), iOS and macOS: STAGED 2026-12-01 (not submitted)

Branch `release-1.4` (from `duo`, so it carries the Duo layouts, the iPad bands and planner,
and the doubled AM/PM fix). New in this branch: clock-change notices and reminders, paste/type a time (Mac Services too), arrows on the Cities widget, an app-only Appearance (System/Light/Dark), the Gruvbox palette (Settings > Colours, both
platforms, widgets and the Mac menu bar panel included) and the review prompt.

| | iOS | macOS |
|---|---|---|
| Archive | `build/Synchrona-ios-1.4-8.xcarchive` | `build/Synchrona-mac-1.4-8.xcarchive` |
| Copy | `en-US/whats_new.txt` | `en-US/whats_new-macos.txt` |
| ASC version | not created | not created: 1.3 is still in review, and a 1.4 cannot be created until it is approved and released |

Before uploading (Kai):

- [ ] Mac: look at Gruvbox in the window, the menu bar panel and a desktop widget, light and
      dark. Not seen on a Mac yet: the Debug build shares the installed app's container, and
      the installed app was running.
- [ ] iPhone: add a Home Screen widget, switch Colours to Gruvbox, the widget follows.
- [ ] Review prompt: after five scrubs that end with Now, three days in. A Debug build shows
      the sheet every time; TestFlight never does.
- [ ] Screenshots: the 1.2 sets still match Instrument. A Gruvbox shot is optional:
      `-uitest-demo -uitest-palette gruvbox`.
- [ ] Mac: type `9a tokyo` + Return in the window; Esc returns to now; ⌘V with "3pm PST Tuesday"
      copied. (Services ▸ Show Time in Synchrona was checked 2026-11-28.)
- [ ] Widgets: the Cities widget's arrows on iPhone and Mac; it drifts back to now after 15 minutes.
- [ ] Reminders: turn on in Settings, allow notifications. A real one fires only in March.
- [ ] Review notes: mention the paste button (above the strip) and the widget arrows.
- [ ] Release the Mac 1.3 first, then create 1.4 on both platforms.

## 2026-12-01 staged

Mac 1.3 released 2026-12-01. Committed as da27ee7, archived again from that tree, exported,
validated, uploaded with altool.

| | iOS | macOS |
|---|---|---|
| Version | `3a4816e5-cc9e-4797-b46e-1917e650c401`, MANUAL | `8a25dc08-f0b9-4738-b480-aa839b383d41`, MANUAL |
| Build 8 | `55f22ea3-03e8-4223-b428-e0bcd39e322b` (VALID, attached) | `7e4c48d6-0ca2-439d-848f-8af1d81cd873` (VALID, attached) |
| Draft submission | `2dd87c62-d35c-479a-9f83-48b3cd44bd12` (gate passed) | `abdddf15-eb22-4daa-a3d6-a158cb2591da` (gate passed) |
| What's New | whats_new.txt | whats_new-macos.txt |
| Screenshots | 1.2 sets + APP_IPHONE_DUO set (5, from duo-upload) | 5 × APP_DESKTOP carried from 1.3 |
| Review notes | gained a "New in 1.4" section | gained a "New in 1.4" section |

Submit: `PATCH reviewSubmissions/<id>` `{"attributes":{"submitted":true}}` once the checklist above is done.
