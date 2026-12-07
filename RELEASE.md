# Release checklist: Dynasty: Medieval Life Sim (Android)

Package: `com.mgsofts.medieval_life_simulator` · Version 1.0.0 (build 1)

## 1. Sign and build

Signing is set up. This app has its own upload key (created 2026-11-15):
- Keystore: `android/app/upload-keystore.jks` (alias `upload`, RSA 4096, valid until 2054)
- Passwords: `android/key.properties`
- Upload certificate SHA-256: `E3:44:5B:CE:FF:E6:70:11:C4:EE:02:CE:C5:2E:D3:E4:0A:19:79:8B:09:0A:A6:A5:19:08:40:EA:92:E7:E3:6B`

Both files are git-ignored. **Back them up together** (password manager or encrypted drive).
With Play App Signing an upload key lost can be reset through Play support, but that takes days.

```sh
flutter build appbundle --release
keytool -printcert -jarfile build/app/outputs/bundle/release/app-release.aab | grep Owner   # CN=MG Softs, not "Android Debug"
```

Upload `build/app/outputs/bundle/release/app-release.aab`.
The "failed to strip debug symbols" warning is harmless here: it comes from the missing Android
cmdline-tools (`apkanalyzer`). The shipped `.so` files are stripped; the symbols live in
BUNDLE-METADATA, which Play keeps for crash reports.

Every new upload needs a higher build number: bump `version: 1.0.0+N` in `pubspec.yaml`.

## 2. Play Console: create the app
- App name: **Dynasty: Medieval Life Sim** · Default language: English (United States)
- App or game: **Game** · Free · Accept declarations

## 3. App content (Policy section)
| Item | Answer |
|---|---|
| Privacy policy URL | Host `store_listing/privacy_policy.html` (GitHub Pages, Google Sites, your site) and paste the URL |
| App access | All functionality available without special access |
| Ads | **Yes, my app contains ads** (Google AdMob, from v1.2) |
| Content rating (IARC) | Category: Game. Violence: yes, mild/fantasy, no blood or gore. Sexual content: no. Language: no. Controlled substances: references to alcohol (taverns), yes. **Simulated gambling: yes** (dice with in-game gold only, no real money). User interaction / sharing: no. Expect Teen / PEGI 12. |
| Target audience | **13–15, 16–17, 18+** (do NOT pick under-13) · Not appealing to children |
| Data safety | **Collects data: Yes** (Firebase Analytics). Declare: **App activity › App interactions**, **App info and performance › Diagnostics**, **Device or other IDs** (Firebase app-instance ID), **Location › Approximate location** (derived from IP). For each: collected, not shared, processed ephemerally = No, required (users can't opt out) = Yes, purpose = **Analytics**. Encrypted in transit: Yes. Deletion request: offer via your support email. Shared with third parties: No (Google acts as a processor). Cross-check with Google's guide: https://firebase.google.com/docs/android/play-data-disclosure |
| Advertising ID | **No**: the app does not use the advertising ID (the AD_ID permission is removed in the manifest) |
| Government app / financial / health | No |
| News app | No |

## 4. Store listing
Everything is in **`playstore_release/`** (see its README): ASO text, icon, feature graphic,
7 screenshots, AAB, policy answers and the growth strategy.

## 5. Release
- If your developer account must run a **closed test** first (personal accounts created after
  Nov 2023 need 12 testers opted in for 14 days before production): Testing › Closed testing ›
  create track, upload AAB, add testers, roll out. Apply for production after 14 days.
- Otherwise: Production › Create new release › upload AAB › release notes › Review › **Start rollout**.
- Countries: start with all, or US, UK, CA, AU, DE, Nordics per the plan.
- Google review of a new app usually takes from a few hours to several days.

## Analytics (Firebase, Android only)
- Config: `android/app/google-services.json` (project `medievallifesimulator`). Code: `lib/app/analytics.dart`.
- Collection is **off in debug builds** so testing doesn't pollute data. To see events live in
  Firebase › Analytics › DebugView, install a release build and run:
  `adb shell setprop debug.firebase.analytics.app com.mgsofts.medieval_life_simulator`
- Events: `dynasty_start`, `age_milestone`, `event_choice`, `activity_used`, `rank_up`, `life_end`,
  `heir_chosen`, `dynasty_end`, `share`, plus automatic `screen_view` (home, game, life_end,
  new_dynasty, hall_of_ancestors), `first_open` and `session_start`.
- Advertising ID and ad consent signals are disabled in `AndroidManifest.xml`. Revisit when ads arrive.
- In Firebase console, register custom dimensions for params you want in reports
  (e.g. `rank_name`, `epithet`, `activity`, `event_id`, `generation`).
- iOS: add `ios/Runner/GoogleService-Info.plist` and enable iOS in `Analytics.init()`.

## Re-generating store art
```sh
flutter test tool/render_assets_test.dart   # icon + feature graphic
dart run flutter_launcher_icons             # launcher icons from store_listing/icon_1024.png
flutter test tool/screenshots_test.dart     # 5 phone screenshots
```

## Next (v1.1)
AdMob rewarded ads plus UMP consent, Remove Ads and Sovereign Mode in-app purchases (RevenueCat),
Crashlytics, more events (target 300+), Daily Chronicle, iOS build.
Update the privacy policy and Data safety form **before** shipping ads or in-app purchases.
