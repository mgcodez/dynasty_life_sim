# Play Store release kit: Dynasty: Medieval Life Sim

Package `com.mgsofts.medieval_life_simulator` · Version **1.2.0 (build 4)** · Category **Games › Simulation**

Everything needed for the Play Console, in upload order.

| Play Console field | File | Spec check |
|---|---|---|
| **App bundle** (Release › Create new release) | `04_app_bundle/dynasty-medieval-life-sim-1.2.0+4.aab` | Signed with upload key CN=MG Softs ✔ |
| **App name** (30) | `01_text/title.txt` | 26/30 ✔ |
| **Short description** (80) | `01_text/short_description.txt` | 79/80 ✔ |
| **Full description** (4000) | `01_text/full_description.txt` | 2781/4000 ✔ |
| **Release notes** (500) | `01_text/release_notes_1.2.0.txt` | 461/500 ✔ |
| **App icon** 512×512, 32-bit PNG | `02_graphics/app_icon_512x512.png` | ✔ |
| **Feature graphic** 1024×500, 24-bit PNG | `02_graphics/feature_graphic_1024x500.png` | ✔ (no alpha) |
| **Phone screenshots** (2–8, 9:16) | `03_screenshots/01_…08_*.png`, upload **in number order** | 1080×1920, 24-bit ✔ |
| **Privacy policy URL** | Host `05_policy/privacy_policy.html` publicly, paste the link | |
| **App content** questionnaires | `05_policy/play_console_answers.md` | |
| Store listing experiments | `01_text/ab_test_variants.txt` | |
| Strategy (ASO, launch, revenue) | `06_strategy/ASO_growth_and_revenue_strategy.md` | |

Spare: `02_graphics/icon_master_1024x1024.png` (for social media, website, press kit).

## Store settings
- App or game: **Game** · Category: **Simulation** · Free
- Tags (choose up to 5): **Life simulation, Medieval, Text-based, Single player, Offline**
- Contact email: your developer support email (required, shown publicly)
- Countries: all (or tier-1 first: US, UK, CA, AU, DE, Nordics)
- Add store listing translations **English (UK)** and **English (Australia)** with the same text

## Order of operations in Play Console
1. Create app → name, Game, Free, declarations
2. Dashboard › **Set up your app**: privacy policy, app access, ads, content rating, target audience,
   data safety, government apps (answers in `05_policy/`)
3. **Main store listing**: text from `01_text/`, graphics from `02_graphics/`, screenshots from `03_screenshots/`
4. **Production** (or **Closed testing** if your account must test 14 days first) › Create release ›
   upload the `.aab` › paste release notes › **Review release** › **Start rollout**
5. On first upload choose **"Let Google manage and protect your app signing key"** (Play App Signing)

## Regenerate
```sh
flutter test tool/screenshots_test.dart   # screenshots → playstore_release/03_screenshots
flutter test tool/render_assets_test.dart # icon + feature graphic → store_listing/, then copy to 02_graphics
# Play needs screenshots + feature graphic WITHOUT alpha:
python3 tool/png_strip_alpha.py playstore_release/03_screenshots/*.png playstore_release/02_graphics/feature_graphic_1024x500.png
flutter build appbundle --release         # bump version in pubspec.yaml first
```
