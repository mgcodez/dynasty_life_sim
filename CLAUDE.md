# Dynasty: Medieval Life Sim (Flutter, Android)

Offline medieval dynasty life simulator by MG Softs. Package `com.mgsofts.medieval_life_simulator`. Live on Google Play as 1.2.0+4 (careers, tabs, estate, people, AdMob, mandatory update). 1.3.0+5 (king powers/decrees, family tree, adult portraits, two more rewarded placements on existing ad units) is built, not yet uploaded.

**Read `docs/HANDOFF.md` first.** It holds the vision, scope, architecture, content format, account IDs, release state, lessons learned and the roadmap.

## Rules (from the user)
- **Never build or package for the Play Store unless the user explicitly asks.** This includes `flutter build appbundle`, AABs in `playstore_release/04_app_bundle/` and release version bumps.
- **Before any AAB is "ready": install the release APK on a real device, launch it, screenshot it.** Two release-only failures (a black screen, then a WorkManager/R8 crash) got past all tests.
- Ask before wiping app data on the user's phone (Realme RMX3868, Android 16, 360dp, wireless adb). Don't tap system dialogs or play over them.
- Never tap real ads in release builds. Debug builds use Google test units (enforced by a test).
- Store text must stay truthful: no "#1" or "best", no "no ads"; badge counts must match real numbers.
- Bump `version:` in pubspec for every Play upload.

## Code rules
- `lib/game/` is pure Dart (no Flutter imports; a test enforces this). `lib/app/` imports `package:material_ui/material_ui.dart`, not `flutter/material.dart`.
- Every `assets/events/*.json` must be listed in `GameStore.eventFiles` (a test enforces this). Activities need a `cat`.
- New save fields need defaults; `test/fixtures/save_v1_1.json` checks old saves still load.
- Lay out for 360dp; use flexible text in rows. Spanish/Portuguese run ~25% longer.
- All player-visible text goes through `tr()` (`lib/game/i18n.dart`) and needs es + pt entries in `assets/i18n/` (tests enforce this). Saves keep English; translate at display. See HANDOFF §5.
- Keep in `android/`: `work-runtime-ktx:2.10.0` + `proguard-rules.pro` keep rule (startup-crash fix), the root `lintVital*` disable for plugin modules, the explicit INTERNET permission, and the AdMob APPLICATION_ID.

## Verify
`flutter analyze` (no issues) · `flutter test` (60 passing) · release APK on device.

Signing files (`android/key.properties`, `android/app/upload-keystore.jks`) are git-ignored and must be copied by hand from the old laptop.
