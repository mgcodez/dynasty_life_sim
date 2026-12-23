# Dynasty: Medieval Life Sim: project hand-off

The complete context for continuing this project on another machine or in a new Claude Code session. It covers what the game is, why it exists, what's built, how it's wired, the decisions behind it, the traps already hit, and what comes next.

Last updated: 2026-12-07 (from the original development laptop). Version **1.3.0+5** (king powers, family tree, adult portraits, two rewarded placements) is built and pushed; see §10.

---

## 1. Vision, mission, scope

**Vision.** A medieval life simulator people play for years: you live one life at a time, one year at a time, and when you die you continue as your heir. Over generations a family of serfs can rise to the throne. The fun comes from funny, dramatic text events, meaningful choices, and the long arc of a dynasty.

**Mission.** Ship an original, offline-first, polished mobile game that earns steady revenue in tier-1 markets (US, UK, CA, AU, DE, Nordics) through ads, with retention driven by generational play and frequent content updates. The developer is MG Softs; the plan targets roughly $350/month and beyond.

**Positioning.** Genre: text-based life sim, in the style of BitLife and similar games. Our differentiator is the medieval dynasty theme: ranks from serf to king, heraldry, succession, estates passed down. **Never copy BitLife's name, ribbons, UI or text.** All kingdoms, people and religions are fictional. The faith is "the Lantern Church".

**Content rules.** Teen/12+ rating. Violence is brief, never graphic. No sexual content. No humour that stereotypes real groups. Not directed at children.

**Scope today (v1.2):** a single-player Android app in Flutter. iOS is scaffolded but not set up (no Firebase plist, not tested). Monetization is **AdMob only**; the user decided against in-app purchases for now. The original strategy doc is `life-simulator-plan.md` (theme rationale, monetization ideas, launch plan).

---

## 2. Identity & accounts

| Item | Value |
|---|---|
| App name (Play) | **Dynasty: Medieval Life Sim** (launcher label "Dynasty") |
| Package / applicationId | `com.mgsofts.medieval_life_simulator` (convention: `com.mgsofts.<aso_keyword_name>`) |
| Repo | https://github.com/mgcodez/dynasty_life_sim (branch `main`) |
| Version in pubspec | `1.2.0+4` |
| Live on Google Play | **1.0.0 (build 2)** since **2026-11-23** (build 1 was rejected; see §8) |
| Firebase project | `medievallifesimulator` (`android/app/google-services.json`, committed) |
| Realtime Database | `https://medievallifesimulator-default-rtdb.firebaseio.com` (holds `appConfig`) |
| AdMob app ID | `ca-app-pub-1894837382614202~9747209998` |
| Upload key | `android/app/upload-keystore.jks`, alias `upload`, RSA 4096, valid to 2054, SHA-256 `E3:44:5B:CE:FF:E6:70:11:C4:EE:02:CE:C5:2E:D3:E4:0A:19:79:8B:09:0A:A6:A5:19:08:40:EA:92:E7:E3:6B` |
| Key passwords | `android/key.properties` (**not in git**; see §9) |

AdMob ad units (in `lib/app/ads.dart` → `AdUnits`):

| Placement | Unit ID |
|---|---|
| Rewarded: extra action | `ca-app-pub-1894837382614202/1929710981` |
| Rewarded: second chance | `ca-app-pub-1894837382614202/6194464445` |
| Rewarded: royal bounty | `ca-app-pub-1894837382614202/9088221097` |
| Interstitial: between lives | `ca-app-pub-1894837382614202/7004983237` |

Each rewarded unit's reward is set to "Reward Amount = 1", "Reward Item = Reward"; the game applies its own reward.

---

## 3. Working rules (from the user; follow them)

1. **Do not build or package for the Play Store unless the user explicitly asks.** This covers `flutter build appbundle`, copying AABs into `playstore_release/04_app_bundle/`, and bumping versions for release. Feature work is verified with tests plus a release APK on the phone.
2. **Before calling any AAB "ready", install the *release* APK on a real device, launch it, and screenshot it.** Unit and widget tests are not enough: two release-only failures got past them (§8).
3. **Ask before anything that wipes data on the user's phone**, such as uninstalling an installed copy that has a different signature. Don't tap through system dialogs on their phone, and don't interact while they're playing.
4. **Never tap real ads in release builds**; AdMob can suspend the account for self-clicks. Debug builds always use Google test units, and `test/ad_units_test.dart` enforces that.
5. Keep store and listing claims truthful: no "#1" or "best", no "no ads" (ads exist now), and badge numbers must match real counts.
6. Every Play upload needs a higher `versionCode`; bump `version:` in `pubspec.yaml`.
7. The user's phone is a Realme **RMX3868, Android 16**, 360dp wide (density 480), usually connected via **wireless adb**. Lay out and test for **360dp**; the smoke tests run at that size.

---

## 4. What the game does (feature inventory)

**Core loop:** tap **AGE +1**. Each year brings world changes (war, plague, famine, monarch deaths), family ageing, births and deaths, income, then 1–3 events with choices. Players get 3 actions a year from age 14 (1 action at ages 6–13).

**Six tabs** (`lib/app/game_screen.dart`, `lib/app/tabs.dart`), with the AGE +1 bar on every tab:
- **Life:** stats (Health, Happiness, Wits, Charm, Strength, Piety) with floating +/- deltas, and the chronicle.
- **Career:** schooling (5 programmes give credentials: letters, latin, scholar, arms, ordained) and jobs (7 tracks, 23 jobs, e.g. farmhand → Lord Chancellor). One career move a year: work hard, slack off, ask for a raise, seek promotion, quit or retire. Performance drives promotion or dismissal.
- **Activities:** 42 actions in categories (Ambition, Wealth, Mind & Body, Love & Family, Leisure, Faith). Rank-up actions are gold and listed first.
- **People:** family-tree card at the top, then spouse and children with portraits and a bond meter. Interactions (once a year per person): time, gift, talk, money, argue. A neglected spouse may leave. The heir's bond affects their starting happiness.
- **Estate:** 10 properties (yearly gold, prestige or happiness; passed to the heir) and 8 possessions (one-off boosts, heirlooms). Sells at 70% (property) or 50% (possessions).
- **Realm:** kingdom status, rival house, **Path to the Throne** ladder with ✓/✗ requirements for the next rank, the Hall of Ancestors and the family tree. For a king it becomes **The reign of …** (see below).

**Progression:** ranks Serf → Peasant → Freeman → Knight → Lord → Count → Duke → King. Female titles: Freewoman, Dame, Lady, Countess, Duchess, Queen (`Tuning.rankTitle`). Rank-ups come through ambition activities with gold, prestige and stat gates. Stat gains have diminishing returns above 40. Balance: a progression-focused bot reaches King in about **4–5 generations**.

**King's power (from a Play review):** a crowned player rules in their own name (a regency card before 16). Two meters, **Lords' loyalty** and **People's love** (start 55, drift to 50; war, famine and plague cost love). High love gives happiness and prestige; high loyalty gives 400 gold tribute. Below 25, a revolt (love) or coup (loyalty) can fire. **2 royal decrees a year** (`assets/events/v4_crown.json`, `"decrees"` key, same format as activities, `rank_min` 7): taxes, court, granaries, physicians, war/peace, justice, strike the rival, great work ("the Builder"), tournament, charter. Realm tab badge shows decrees left. Engine: `decrees()`, `issueDecree`, `_reignTick`; tuning in `Tuning.reign*`.

**Family tree & remembrance (from a Play review):** `lib/app/family_tree.dart`. One card per generation (portrait, spouse, siblings with a gold star on the heir, rank risen from), gold links (dashed for a cousin). Tapping an ancestor opens a biography with chronicle highlights and **Honour their memory** (once a year): tomb visit, memorial feast, tell their tale, commission an effigy (each effigy gives +1 prestige a year). Ancestors now store spouse, kin, deeds, job, heir and honours; old saves load with defaults.

**Death & succession:** life summary card (shareable PNG), epithet ("the Bold", "the Witch"… 43 in total), choose an heir. Nobles with no child can summon a cousin (−1 rank, −50% prestige). The dynasty ends otherwise.

**Polish:** procedurally drawn **animated portraits** (`lib/app/portrait.dart`), redrawn in an **adult style** after a review called them childlike (`_Face`: age-driven head/jaw proportions, eye colours, hair and beard styles, baldness, age lines, clothing trims). They age, wear rank attire (hood, straw hat, cap, mail coif, circlet, coronet, crown), show mood, blink, breathe, and say a quip when tapped. `chibi: true` gives anime eyes, used only in store art. Other effects: rank-up confetti celebration, counting gold and prestige, staggered result chips, fade to black on death, press-squash on AGE +1. All motion respects "remove animations".

**Monetization (AdMob only):** 5 opt-in rewarded placements on the **3 existing rewarded units** (`RewardPlacement.slot` in `lib/app/ads.dart`; one ad is preloaded per unit, so new placements add no requests; Analytics `ad_rewarded.placement` tells them apart):
- **+1 action** when you're out (once a year). Unit: extra action.
- **Royal favour:** a 3rd royal decree once both are used (kings, once a year). Shares the extra-action unit.
- **Second chance:** survive a non-old-age death (once per life). Unit: second chance.
- **Ancestral blessing:** honour a second ancestor this year (once a year). Shares the second-chance unit.
- **Patron's gift:** gold scaled to rank and estate (once a year). Unit: royal bounty.

Failed loads back off (30 s doubling, capped at 10 min); an on-screen offer whose ad failed retries at once (at most every 30 s). The user asked for no new AdMob units and no extra interstitials.

Two placements share the **one interstitial unit**: **between lives** (never in the first life, at most every 3 minutes, never right after a rewarded ad) and **on AGE +1** (added 2026-12-23 after ~100 DAU earned under $0.50/day: at most once per 10 in-game years, not in a session's first 3 minutes, at least 3 minutes after any full-screen ad; `Ads.playAdDue`). Analytics `ad_interstitial.placement` is `between_lives` or `age_up`. The user lifted the earlier "no extra interstitials" rule for this. Consent comes first via **UMP** (EEA/UK), and the home screen shows "Privacy settings" where required. Reward buttons only render when an ad is loaded.

**Ops:**
- **Firebase Analytics:** events `dynasty_start`, `age_milestone`, `event_choice`, `activity_used`, `rank_up`, `life_end`, `heir_chosen`, `dynasty_end`, `share`, `job_apply`, `career_action`, `school_enrol`, `estate_buy`/`estate_sell`, `people_interact`, `royal_decree`, `ancestor_honour`, `ad_rewarded`, `ad_interstitial`, `review_prompt`, `update_*`, plus `tab_*` screen views. Collection is off in debug builds.
- **Crashlytics** reports fatal Flutter and async errors.
- **In-app review prompt:** only after at least one full life, on a rank-up, at most every 30 days and 3 times total.
- **Mandatory update** (`lib/app/update_check.dart`): reads RTDB `appConfig/{latestVersion, requiredVersion}` at launch and on resume (at most every 30 min). Below `requiredVersion` it shows a blocking full-screen page with a Play link; below `latestVersion` it shows a dismissible prompt once per version. It fails open when offline.

**Content:** 228 events, 42 activities and 11 royal decrees in JSON (§6).

---

## 5. Architecture

```
lib/game/            Pure Dart (no Flutter imports; a test enforces this)
  engine.dart        Year loop, events, requirements, effects, activities, death/succession,
                     estate, people, careers/schooling, ad rewards, autoYear bot
  models.dart        GameState, Person, Relative, Ancestor, World, Heraldry (+ JSON)
  content.dart       JSON → EventDef/ChoiceDef/OutcomeDef; activity categories
  careers.dart       Jobs (7 tracks), Programs (schools), credentials
  estate.dart        Estate catalogue
  tuning.dart        All balance numbers, rank names (+ female titles)
  names.dart, rng.dart  Fictional names; seeded mulberry32 RNG (state saved)
lib/app/             Flutter UI (imports package:material_ui/material_ui.dart, NOT flutter/material)
  store.dart         GameStore (ChangeNotifier): load/save (SharedPreferences), meta,
                     wrappers that save + log analytics; eventFiles list
  game_screen.dart   Header (portrait, gold/prestige), tabs, AGE bar, after-turn flow
                     (death → rank-up celebration → review prompt)
  tabs.dart          Career, Activities, People, Estate, Realm tabs; RewardOffer; outcome sheet
  event_dialog.dart, death_screen.dart, home_screen.dart (home, new dynasty, Hall)
  portrait.dart, effects.dart, heraldry.dart, theme.dart, activity_icons.dart
  analytics.dart (Firebase + Crashlytics wrapper, no-op without Firebase)
  ads.dart (AdUnits, consent, rewarded/interstitial), review.dart, update_check.dart
main.dart            Analytics.init → store.init → runApp; after first frame: UpdateCheck.run then Ads.init
assets/events/*.json Content. EVERY file must be listed in GameStore.eventFiles (a test enforces this)
assets/fonts         Cinzel (display) + EB Garamond (body), both OFL
assets/i18n/{es,pt}.json  Translations: English text → Spanish / Portuguese (Brazil)
lib/game/i18n.dart   tr(), trTitled(), trCause(), trEpithet(); language state
```

**Localization (added after 1.3.0, from the Play reviews):** English, Spanish and Portuguese (Brazil). The language is chosen on the home screen (globe button: phone language / English / Español / Português) and saved under `lang_v1`.
- The English text is the key: `tr('You buy a {item}.', {'item': x})`. A missing key falls back to English. `Engine.fill()` runs `tr()` on every content string, so the event JSON needs no changes.
- Saves keep English for anything logic or analytics reads (epithets, death causes, monarch/lord/rival titles, ranks). Translate them only at display: `trTitled` (King/Lord/House…), `trCause`, `trEpithet` (feminine forms live under `"♀" + English`, e.g. `"♀the Bold": "la Audaz"`). Log lines are rendered in the language active when they happened.
- `test/i18n_test.dart` scans every `tr('…')` literal in `lib/` plus the content fields and some lists, and fails if a key is untranslated or its `{placeholders}` differ. `test/i18n_layout_test.dart` plays es and pt at 360dp and fails on any overflow. **New UI text must go through `tr()`, and a new event needs es + pt translations, or the tests fail.**
- To add translations: `I18N_DUMP=1 flutter test test/i18n_test.dart` writes `build/i18n/missing_es.json`. Copy it to `build/i18n/chunks/NN.json`, write `build/i18n/done/NN.tsv` (lines `index<TAB>Spanish<TAB>Portuguese`), then run `python3 tool/i18n_merge.py`. It merges into the JSON (the JSON is the source of truth; `build/` is scratch) and rejects placeholder mismatches.
- Style: Spanish uses "tú", Portuguese "você". Glossary: gold oro/ouro, prestige prestigio/prestígio, Wits Ingenio/Astúcia, Charm Encanto/Charme, Piety Piedad/Devoção; ranks Siervo…Rey / Servo…Rei; House X → Casa X; Lantern Church → Iglesia de las Linternas / Igreja das Lanternas. `{rival}` and `{house}` render as "Casa X", so sentences put an article before them ("la {rival}" / "a {rival}"). Death causes are phrased to follow "muere/morre".

**Save format:** a single JSON in SharedPreferences under `save_v1`, with meta under `meta_v1`. New fields must have defaults so old saves load. `test/fixtures/save_v1_1.json` is a real v1.1 save and is used by the compatibility tests. Fields added over time: `Relative.bond`, `Relative.lastInt`, `GameState.estate`, and Person career fields (`job`, `jobYears`, `jobPerf`, `lastCareer`, `creds`, `enrolled`, `enrollLeft`).

---

## 6. Content format (assets/events/*.json)

`{"events": [...], "activities": [...]}`. An event:
`id, min_age, max_age, rank_min, rank_max, weight (0 = only via followup), cooldown, once, req{}, text, choices[] | outcomes[]`.

- **Choice:** `text, req{}, cost, outcomes[]`, or the shorthand `result` + `effects`.
- **Outcome:** `p` (base chance), `mod{stat: coef}` (adds coef × (value − 50); keys can include `luck` and `prestige`), `text`, `effects{}`. The **last outcome must have no `p`** (it is the fallback).
- **Activities** also have `title`, `icon`, **`cat`** (required category).
- **Req keys:** `gold_min/max`, `prestige_min`, `married`, `has_child`, `fertile`, `flag`, `not_flag`, `world` (war/plague/famine/peace), `sex`, `rank_min/max`, `age_min`, `not_king`, `child_min_age/max_age`, `<stat>_min/_max`, `has_job`, `track`, `credential`.
- **Effects:** stat deltas, `gold`, `gold_pct`, `prestige`, `rank`, `flag`, `unflag`, `marry`, `birth`, `spouse_dies`, `spouse_leaves`, `child_dies`, `child_<stat>`, `epithet`, `followup`, `world`, `luck`, `death` ("in battle against {enemy}": phrased to follow "died"), `job_perf`, `lose_job`, `credential`.
- **Placeholders:** `{name} {title} {house} {rival} {lord} {monarch} {kingdom} {enemy} {father} {mother} {spouse} {child} {child_son} {heir} {rank} {spouse_word}`. Using `{child}` or `{spouse}` in the event text auto-requires that person to exist.
- The content lint in `test/engine_test.dart` checks unknown keys and placeholders, missing followups, missing categories and fallback outcomes.

---

## 7. Commands

```sh
flutter test                               # 60 tests: engine sim/balance, content lint, save compat,
                                           # systems (estate/people/careers/ads/crown/tree), UI smoke at 360dp,
                                           # portraits, i18n coverage + es/pt layout
flutter analyze
flutter build apk --release                # device test build (real ads in release!)
adb install -r build/app/outputs/flutter-apk/app-release.apk
flutter build appbundle --release          # ONLY when the user asks for a Play build

# Store art
flutter test tool/screenshots_test.dart    # 8 poster screenshots → playstore_release/03_screenshots
python3 tool/png_strip_alpha.py playstore_release/03_screenshots/*.png   # Play needs no alpha
flutter test tool/render_assets_test.dart  # icon + feature graphic → store_listing/
dart run flutter_launcher_icons            # launcher icons from store_listing/icon_1024.png
flutter test tool/portrait_sheet_test.dart --dart-define=OUT=/tmp/sheet.png   # portrait contact sheet
```

The `tool/` render tests load fonts themselves (Cinzel, Garamond, and MaterialIcons from the Flutter SDK cache).

---

## 8. Hard-won lessons (do not regress)

1. **Play rejected build 1, "app does not open" (black screen).** `MaterialApp` had no `home`, `routes` or `onGenerateRoute`, only `onGenerateInitialRoutes`, which fails an assertion on the first frame. Fix: `onGenerateRoute` in `main.dart`. `test/app_smoke_test.dart` now builds the real `DynastyApp`.
2. **The v1.2.0 release APK crashed at startup** (`androidx.work.impl.WorkDatabase` could not be created). Google Mobile Ads pulls in work-runtime 2.7.0, whose Room database R8 strips. Fix: `implementation("androidx.work:work-runtime-ktx:2.10.0")` in `android/app/build.gradle.kts` plus a keep rule in `android/app/proguard-rules.pro`. Keep both.
3. **Android Lint crashes on `firebase_core`** (`lintVitalAnalyzeRelease`). The root `android/build.gradle.kts` disables `lintVital*` for plugin modules only.
4. **"Failed to strip debug symbols" warning:** a false alarm on this toolchain (cmdline-tools/apkanalyzer missing). The shipped `.so` files are stripped; the symbols live in BUNDLE-METADATA.
5. **In `flutter test`, `defaultTargetPlatform` is Android.** Ads and the update check gate on `Platform.isAndroid` (the real OS) so tests don't hit missing plugins.
6. **The portrait idle animation loops forever.** UI tests set `FakeAccessibilityFeatures(disableAnimations: true)` so `pumpAndSettle` can finish.
7. **360dp layouts:** use flexible text in rows; the smoke tests run at 1080×2400 @3x.
8. **Store screenshots** must be 24-bit PNG (no alpha). Run `tool/png_strip_alpha.py` after rendering.
9. Old-laptop quirk: `ANDROID_HOME` pointed to a missing folder, while the real SDK is in `~/Library/Android/sdk`. Check `android/local.properties` on the new machine.

---

## 9. New-laptop setup

1. Install Flutter (developed on **3.50.0 stable**; on the original laptop it lives at `~/Documents/flutter_tools/flutter_3_50/bin/flutter`, while the `flutter` on PATH is an older modified 3.38.5 that can't resolve this project's packages), JDK 17+, the Android SDK (platform 36), and an NDK matching Flutter.
2. `git clone https://github.com/mgcodez/dynasty_life_sim.git && cd dynasty_life_sim && flutter pub get`.
3. **Copy the signing files securely from the old laptop** (USB or a password manager, never git or chat):
   - `android/app/upload-keystore.jks`
   - `android/key.properties` (`storeFile=upload-keystore.jks`, passwords, `keyAlias=upload`)

   Without them release builds are debug-signed and Play rejects them. If the key is ever lost, Play App Signing allows an upload-key reset through Play support (it takes days).
4. `flutter test` should show **60 passing**. `flutter analyze` should report no issues.
5. Device: enable wireless debugging on the RMX3868 and `adb pair` / `adb connect`.

---

## 10. Store / release state & kit

`playstore_release/` (see its README, which maps each file to its Play Console field):
- `01_text/`: title (26), short description (79), full description (2781), release notes 1.2.0 (461), A/B variants. ASO keywords: life simulator / life sim, medieval, dynasty, king/kingdom.
- `02_graphics/`: 512 icon, 1024×500 feature graphic, 1024 master. The feature graphic is still the old style and could be restyled to match the new posters.
- `03_screenshots/`: **8 poster screenshots** (themed backdrop, gold headline, tilted phone mockup with the real app screen, chibi character stickers with speech bubbles, badges "220+ EVENTS / 23 CAREERS / 8 RANKS / 40+ TITLES").
- `04_app_bundle/`: git-ignored. Built locally: `dynasty-medieval-life-sim-1.2.0+4.aab`.
- `05_policy/`: `privacy_policy.html` (covers AdMob, Analytics, Crashlytics, consent), `play_console_answers.md` (content rating, Data safety, ads, advertising ID), `app-ads.txt`.
- `06_strategy/`: ASO, growth and revenue strategy.

**State (2026-12-07):** **1.2.0 (code 4) is live**; Play reviews arrived on it. **1.3.0+5** adds king powers, the family tree, adult portraits and two rewarded placements (52 tests, analyze clean). The ad flows were tried with test ads on a debug build and the release APK was launched on an emulator (the user chose the emulator over the phone this time). The AAB `playstore_release/04_app_bundle/dynasty-medieval-life-sim-1.3.0+5.aab` is built but **not uploaded** (the user uploads). Release notes: `01_text/release_notes_1.3.0.txt`. After it is live: set RTDB `appConfig/latestVersion` to "1.3.0" and reply to the three reviewers. The store screenshots still show the old portrait style inside the phone mockups; regenerate only if asked.

**Older state (as of 2026-11-25; partly superseded):**
- The **1.2.0+4 AAB was built before the last fix** (female rank titles: Queen/Countess/etc.). **It must be rebuilt** and device-tested before upload, but only when the user asks.
- Whether 1.2.0 was uploaded is **unknown**. Ask.
- User-side to-dos given:
  - RTDB rules: `{"rules":{"appConfig":{".read":true,".write":false}}}`.
  - After 1.2.0 is live: set `appConfig/latestVersion` to "1.2.0" (keep `requiredVersion` 1.1.0 or lower). Players on 1.0.0 can't receive update prompts, because that version doesn't contain the checker.
  - AdMob: publish a GDPR consent message; host `app-ads.txt` on the developer website.
  - Play Console: Contains ads = Yes; Data safety updated (advertising ID, shared with AdMob); Advertising ID = Yes; re-host the privacy policy; possible foreground-service question (newer WorkManager adds `FOREGROUND_SERVICE`; no specific types are used).

---

**iOS (started 2026-12-23):** code is platform-aware; runs in the iPhone 16 Pro simulator (debug). iPhone-only (`TARGETED_DEVICE_FAMILY = 1`), portrait, bundle `com.mgsofts.medievalLifeSimulator`, team KYK393T938 (Apple Distribution cert is on this Mac). Swift Package Manager, no CocoaPods; the Firebase plugins must share one firebase-ios-sdk version (upgrade them together). Still needed from the user: (1) AdMob iOS app + 4 units → `AdUnits.ios*` and `GADApplicationIdentifier` in `ios/Runner/Info.plist` (currently Google's sample ID; `test/ad_units_test.dart` checks they change together; empty units = no ads in iOS release); (2) Firebase iOS app → `ios/Runner/GoogleService-Info.plist` (added to the Runner target); (3) App Store Connect app → `UpdateCheck.appStoreId`; RTDB keys `appConfig/iosLatestVersion`, `iosRequiredVersion`; (4) optional IDFA explainer message in AdMob (ATT text is in Info.plist). Then: archive, TestFlight on a real iPhone, iPhone 6.9" screenshots, App Privacy answers, submit.

## 11. Roadmap / next steps (in rough priority)

**Plan agreed on 2026-12-22, from the Play reviews (Spanish and Portuguese requests; a realm map showing kingdoms, provinces and their rulers; a longer game with conquest):** (A) Spanish + Portuguese (Brazil) localization: **done in code, not released**. Still to do: a device check in es/pt, localized Play listings (es-419/es-ES, pt-BR). (B) Next: a Realm map of kingdoms and provinces with their rulers, plus conquest and a longer endgame.

1. Upload 1.3.0+5 (built), then reply to the three reviewers and bump `appConfig/latestVersion`. Watch `ad_rewarded` by placement (royalFavour, ancestralBlessing) and AdMob show rate.
2. Ad fill: turn on AdMob bidding sources in the console (some need no SDK); any partner SDK means Data safety, consent and app-ads.txt updates.
3. Restyle the feature graphic to match the poster screenshots.
4. **Retention features** (offered, not built): a Daily Chronicle (seeded daily life with a goal), achievements, streaks.
5. **Depth** (offered): health and illness with treatments, a crime path (thief → outlaw → bandit lord, jail), travel, war campaigns with battle choices.
6. More events (aim for 300+ total; there are 228 now). Use Analytics `event_choice` counts to see which events land.
7. More languages (Turkish and German were also considered), then iOS (needs `GoogleService-Info.plist`; enable iOS in `Analytics.init`, `Ads`, `UpdateCheck`).
8. The paid model (Remove Ads, Sovereign Mode) was **deferred by the user**. Note: `Engine.newDynasty` already supports any `startRank` (0–7) for a future "choose your birth" mode.

Retention targets before spending on user acquisition: D1 ≥ 35%, D7 ≥ 12%, D30 ≥ 4%.
