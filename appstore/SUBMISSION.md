# Synchrona App Store submission runbook

State as of 2026-07-11 afternoon: metadata, screenshots, and the iOS 1.0
build are UPLOADED. Remaining steps are in section 3 and 5 only.

## App record facts (matter for every future release)

- ASC App ID: 6749289435. The record is a reused one (was bundle ID
  `de.kaikunze.infina`); I patched its bundle ID to `de.kaikunze.Synchrona`
  via the API before any build was uploaded.
- The record has FOUR platform versions, all 1.0: macOS, iOS, tvOS,
  visionOS. The app cannot ship tvOS (not in SUPPORTED_PLATFORMS) and
  visionOS lacks a layered icon; consider deleting those versions in ASC.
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
  -authenticationKeyPath ~/.appstoreconnect/private_keys/AuthKey_49X742Y226.p8 \
  -authenticationKeyID 49X742Y226 -authenticationKeyIssuerID <ISSUER>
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
