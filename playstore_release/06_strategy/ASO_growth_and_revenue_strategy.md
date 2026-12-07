# Dynasty: Medieval Life Sim: ASO, growth and revenue strategy

Goal: maximise installs from search in tier-1 markets (US, UK, CA, AU, DE, Nordics), keep players for
many generations, then turn that engagement into revenue in v1.1. Nothing here guarantees earnings;
these are the levers that move them, in the order that matters.

---

## 1. Keyword strategy

Google Play ranks on **title > short description > full description**, plus install velocity,
ratings and retention. There is no keyword field; the words must live in the text.

| Priority | Keyword | Where it appears |
|---|---|---|
| 1 | life simulator / life sim | Title ("Life Sim"), short description, full description ×4 |
| 1 | medieval | Title, short description, full description ×4 |
| 1 | dynasty | Title, short description, full description ×3 |
| 2 | king / kingdom | Short description, full description ×8 (3 of them "kingdom") |
| 2 | serf to king | Short description, screenshots |
| 3 | text-based, choices, heir, offline, RPG, strategy | Full description |

**Rules followed (policy-safe):** no "#1", "best", "free", "top" or competitor names in any
metadata; no emoji in the title; keywords used in natural sentences (Play demotes stuffing).
Screenshot captions repeat the main keywords, and Google reads text inside screenshots.

**Package name** `com.mgsofts.medieval_life_simulator` carries "medieval life simulator" (small signal,
permanent; can never change).

---

## 2. Conversion (store-page visitors → installs)

1. **Screenshot order is deliberate.** 01 shows a funny choice (the hook), 02 the life story, 03 family,
   04 rise to king, 05 the shareable life card, 06 collection, 07 the dynasty overview. Most users see only
   the first 2–3; those show what makes this game different: humour, choices, generations.
2. **Short description** front-loads "Life simulator" for search and promises the full fantasy
   (serf → king → dynasty).
3. **The first 167 characters** of the full description (shown before "More") are the hook:
   *"Born a serf. Crowned a king. Your bloodline decides."*
4. **Feature graphic** is shown in featured slots and search ads; it carries the name and tagline.
5. **Store listing experiments**: `01_text/ab_test_variants.txt` has ready variants. Run one at a time:
   short description → first screenshot → title → icon. Keep each running 7+ days.

---

## 3. Launch plan (first 30 days)

| Day | Action | Why |
|---|---|---|
| 0 | Release in **all countries** (English listing). Add **en-GB** and **en-AU** listings with the same text (Play treats them as separate locales and they index separately). | More surface, free installs from everywhere for ranking velocity |
| 0 | Ask 20–50 friends/testers to install, **play several lives**, and rate honestly | First ratings and retention signals; never incentivise ratings (policy) |
| 1–7 | Post 3–5 short videos (TikTok, YouTube Shorts, Instagram Reels): "My family went from serfs to kings in 6 generations", "The dumbest death in my dynasty" | This format is how life sims spread; life cards are made for it |
| 1–7 | Post an honest dev post in r/AndroidGaming and r/textgames (follow each subreddit's self-promotion rules) | Early engaged players and feedback |
| 7 | Read Firebase: `life_end` (how lives end), `age_milestone` drop-off, `activity_used` | Find where players get bored |
| 7–14 | Ship **v1.0.1** with fixes + 30 new events | "Recently updated" and fresh-content signals |
| 14–30 | Start store listing experiment #1 (short description) | Compounding conversion gains |

**Retention targets before spending on ads:** D1 ≥ 35%, D7 ≥ 12%, D30 ≥ 4% (Firebase › Retention).
If D1 is low, the first 5 minutes (childhood) are too slow: add more early events and actions.

---

## 4. Ratings (the strongest ranking factor after installs)

- **v1.1:** add the in-app review prompt (`in_app_review` package) at a *happy* moment: after the
  first rank-up or after choosing the first heir, at most once per 30 days, never after a death.
- Reply to every review in the first months, especially negative ones (Play shows replies).

---

## 5. Revenue roadmap (v1.1+)

v1.0 has **no monetization** on purpose: launch fast, learn, then add revenue to a game that retains.

| Stream | Design | Price | Notes |
|---|---|---|---|
| Rewarded ads | "Survive death once", "Re-roll a failed petition", "+1 action this year", "Double harvest" | — | Highest eCPM in US/UK ($10–20+). Daily caps. Players choose them, so they don't hurt retention |
| Interstitials | Only between lives (on the death screen), never during choices; none in the first life | — | Remove-ads IAP turns these off |
| IAP: Remove Ads | Removes interstitials; rewarded perks become instant | **$3.99** | |
| IAP: Sovereign Mode | Choose birth rank, sex, starting stats, house arms | **$4.99** | Your "god mode": strong seller in this genre |
| IAP: Starter Bundle | Remove Ads + Sovereign Mode | **$6.99** | Show after the first death (peak engagement) |
| IAP: Expansions | Event packs: "Crusades & Kingdoms", "Merchant Empire", "Witch Hunts" | **$1.99–2.99** | Content packs drive updates and revenue |

Technical: AdMob with mediation (AppLovin, Unity, Meta) for eCPM; Google UMP consent for EEA/UK;
RevenueCat for IAP. **Before shipping:** update the privacy policy, Data safety (advertising ID: yes),
the "Contains ads" declaration, and re-enable the AD_ID permission in the manifest.

Rough model: with 3 rewarded + 1–2 interstitial views per daily user in tier-1, ~300–500 US/UK daily
players plus IAP can reach a few hundred USD/month. Real numbers depend on retention, so measure first.

---

## 6. Localization (after English proves retention)

1. **German** (highest-value non-English market): listing first, then the game text.
2. French, Spanish (ES + LATAM), Portuguese (BR), Japanese.
A translated *listing* alone lifts installs, but only localize the listing when the game is
localized too, or players leave 1★ "not in my language" reviews.

---

## 7. Content cadence

Ship an update every 2–4 weeks with **new events** (target 300+ total; now 101). Event count is the
biggest driver of replay and D30 retention. Use Firebase `event_choice` counts to see which events
are seen most and write follow-ups for them.

## 8. KPIs to watch weekly

Store listing conversion rate (Play Console › Statistics) · D1/D7/D30 retention · average lives per
user (`life_end` / users) · generations reached · rating average and count · crash-free users
(add Crashlytics in v1.1).
