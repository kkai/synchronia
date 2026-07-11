# Synchrona App Store submission runbook

State as of 2026-07-11. Metadata, screenshots, and copy are prepared; the
bundle ID `de.kaikunze.Synchrona` is registered in the developer portal
(id `DAV8D562M9`, platform UNIVERSAL). One manual step blocks the rest.

## 1. Create the app record (manual, one time)

The ASC API cannot create app records. In App Store Connect > My Apps > "+":

- Platforms: iOS (macOS can be added later on the same record)
- Name: `Synchrona`  (if taken, fallback: `Synchrona – World Time`)
- Primary language: English (U.S.)
- Bundle ID: `de.kaikunze.Synchrona`
- SKU: `synchrona-001`

## 2. Push metadata and screenshots (prepared, one command each)

From `/Users/kai/work/areas/ios/appstoreconnect/appship`:

```bash
.build/debug/AppShip metadata \
  --bundle-id de.kaikunze.Synchrona \
  --create-version 1.0 --locale en-US \
  --description-file ../../Synchrona/appstore/en-US/description.txt \
  --whats-new-file   ../../Synchrona/appstore/en-US/whats_new.txt \
  --promo-file       ../../Synchrona/appstore/en-US/promotional_text.txt \
  --keywords-file    ../../Synchrona/appstore/en-US/keywords.txt \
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
cd /Users/kai/work/areas/ios/Synchrona
xcodebuild archive -project Synchrona.xcodeproj -scheme Synchrona \
  -destination 'generic/platform=iOS' \
  -archivePath build/Synchrona.xcarchive \
  -allowProvisioningUpdates \
  -authenticationKeyPath /Users/kai/work/areas/ios/appstoreconnect/AuthKey_<KEY_ID>.p8 \
  -authenticationKeyID <KEY_ID> \
  -authenticationKeyIssuerID <ISSUER_ID>

xcodebuild -exportArchive -archivePath build/Synchrona.xcarchive \
  -exportPath build/export \
  -exportOptionsPlist appstore/ExportOptions.plist \
  -allowProvisioningUpdates \
  -authenticationKeyPath /Users/kai/work/areas/ios/appstoreconnect/AuthKey_<KEY_ID>.p8 \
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
