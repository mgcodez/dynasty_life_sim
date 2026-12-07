# Life Simulator Game: Concept & Strategy (Flutter, Tier-1 Markets)

Target markets: **United States, United Kingdom, Canada, Australia, Germany, Nordics**, then France, Netherlands, Japan. These countries pay the highest ad rates and buy in-app purchases far more often.

## 1. What BitLife is

BitLife (by Candywriter, 2018) is a text-based life simulator. You're born as a random person, then live a whole life one year at a time.

**Core loop**
1. You start as a baby with random stats: Happiness, Health, Smarts, Looks, plus money and family.
2. Tap **Age +1** to move forward one year.
3. Each year, random events happen with 2–4 choices.
4. Between years, you choose activities: school, jobs, relationships, crime, travel, property, and so on.
5. Choices and luck change your stats and open or close paths.
6. You die. A life summary shows "ribbons" describing the life you lived.
7. You can continue as your child, keeping the family wealth.

**Why it went viral**
- Absurd, funny, sometimes dark events that people screenshot and share.
- Endless replay: every life is different, and players chase "challenge" lives.
- Life summaries and ribbons are natural share moments and collection goals.
- YouTubers and TikTokers made "I tried to become X" challenge videos.
- Very cheap to make: it's text, menus and emoji. The real product is the writing and the event system.

**How it earns**
- Rewarded and interstitial ads.
- One-time purchases: remove ads plus extras, "God Mode" (customize stats), paid packs for careers and items.
- Paid expansions in later updates.

## 2. The honest market reality in tier-1 countries

- **This is the hardest market to break into.** BitLife is popular in the US and UK, and the stores have dozens of clones. A generic "life simulator" will not get noticed.
- **You need a theme BitLife doesn't own.** One strong fantasy, built deeper than BitLife's version of it.
- **The writing must read like a native speaker wrote it.** Tier-1 players notice unnatural English immediately, and humour that doesn't land kills retention. Plan for native-English reviewers (Fiverr or friends abroad) to edit your events.
- **iOS matters.** In the US, iPhone users are roughly half the market and spend more. Since you're on Flutter and already pay for an Apple developer account, launch on both stores.
- **Expect to spend a little on marketing.** Organic discovery in the US is slow. Plan for small paid-ad tests (see section 8) once retention is proven.
- **Don't copy BitLife's name, ribbon names, UI layout, icon or event text.** Mechanics like "age up one year" can't be owned, but copying the look or text invites takedowns.

## 3. Choosing the theme

| Theme | Fantasy | Competition | Fit for generations | Notes |
|---|---|---|---|---|
| **Medieval Dynasty Life** (recommended) | Born a peasant, rise to lord or king, build a family dynasty over centuries | Low, few good mobile ones | Excellent, dynasty *is* the game | Works equally in US, UK, Germany, Nordics; no cultural knowledge needed |
| Pro Athlete Life | Kid to pro star (basketball, soccer, football), fame, contracts, injuries, retirement | Medium | Weak, one career | Big fanbase; must use fictional leagues and teams |
| Influencer / Celebrity Life | Go viral, fame, brand deals, scandals | Medium-high | Weak | Very shareable but trendy; ages fast |
| Mafia / Crime Family Life | Rise through a crime family | Medium | Good | Rating and ad-network limits if too violent |
| Startup Founder Life | Garage to billionaire | Low | Medium | Smaller audience; strong for share screenshots |

**Recommendation: Medieval Dynasty Life.** Working titles: *"Dynasty: Medieval Life"*, *"Crown & Blood"*, *"Lineage"*. Check both stores for name conflicts before choosing.

Why it fits your goals:
- **Generational play is the core**, not an extra. Each life builds the family's name, land, wealth and reputation, so players keep coming back to "one more generation".
- **Endless drama from a few systems**: marriages and alliances, inheritance fights, wars, plagues, famines, betrayals, religion and politics (fictional kingdoms and faiths).
- **Global appeal without localization of culture**: the setting is the same for an American, a Brit or a German.
- **Strong share moments**: a **family tree card** and dynasty summary ("House Ashford: 9 generations, 3 kings, 1 executed for treason").
- **Little art needed**: text, heraldry shields drawn in code, simple medieval-style UI.

The rest of this plan uses the medieval theme. The engine works for any theme in the table, so you can swap later.

**Content rules (Play/App Store policy, ad networks, reputation)**
- Fictional kingdoms, people and religions. No real historical figures or real-world faiths.
- Violence, war and executions exist but are described briefly, never graphically. No sexual content. Target **Teen / 12+**.
- No humour built on stereotypes of any real group.
- Avoid content that would mark the game as "directed at children": that limits ads to low-paying formats and adds COPPA rules.

## 4. Game systems

### 4.1 Character and house
- Stats 0–100: Health, Happiness, Wits, Charm, Strength, Piety, plus hidden ones (Ambition, Luck).
- Rank ladder: Serf → Peasant → Craftsman/Merchant → Knight → Lord → Count → Duke → King.
- **House**: name, heraldry (generated shield), prestige, land, gold, retainers, enemies.
- Family members with their own stats, traits and loyalty.

### 4.2 Life stages
Child → Youth → Adult → Elder → Death. Each stage has different activities and event pools.

### 4.3 Activities menu (between years)
Train (sword, letters, faith), work the land, trade, serve a lord, court someone, arrange marriages for children, build (farm, mill, keep, castle), go on campaign, pilgrimage, plot against rivals. Limited actions per year so choices matter.

### 4.4 Event engine (the heart of the game)
All events are data, not code:

```json
{
  "id": "lord_demands_tax",
  "stage": ["adult"],
  "rank_max": "peasant",
  "weight": 8,
  "conditions": { "gold_min": 20 },
  "cooldown_years": 4,
  "text_key": "ev.lord_tax.text",
  "choices": [
    { "text_key": "ev.lord_tax.pay", "effects": { "gold": -20, "lord_favor": 5 } },
    { "text_key": "ev.lord_tax.hide", "effects": { "gold": 0 }, "chance_followup": { "caught_hiding_gold": 0.35 } },
    { "text_key": "ev.lord_tax.rally", "requires": { "charm_min": 60 }, "effects": { "prestige": 10 }, "chance_followup": { "peasant_revolt": 0.5 } }
  ]
}
```

- Conditions, weights, cooldowns and **follow-up chains** create stories that span years and generations (a grudge your grandfather started comes back).
- Text in localization files per language.
- **Launch target: 500+ events.** Below ~300, players see repeats in their second life and leave.
- Use AI to draft events quickly, but have every one edited by a native English speaker for humour and voice.

### 4.5 World systems (light, all procedural)
- 4–6 fictional kingdoms with rulers who age, die and get replaced.
- Wars, plagues, famines and good harvests as world events that hit everyone.
- Your house's rivals remember what you did to them.

### 4.6 Death, summary and generations
- Death from age, illness, battle, execution, plague.
- **Life summary card** plus **dynasty card** with the family tree, titles held and "epithets" (like "the Bold", "the Cursed", "the Peasant King"). Your own titles, not BitLife's ribbons.
- **Share button** that renders these cards as images. This is your main free marketing.
- Continue as an heir. Inheritance splits, disputes and succession crises make every handover dramatic.

### 4.7 Collection and retention
- 60+ epithets to collect, achievements, a "Hall of Ancestors".
- **Daily Chronicle**: one seeded life per day, same for everyone worldwide ("Born a serf in a plague year: become a knight"). Generated automatically, no live ops.
- Weekly generated goals.

## 5. Monetization (tuned for tier-1 users)

| Type | What | Price / rules |
|---|---|---|
| Rewarded ads | Survive death once, re-roll a failed battle or exam, extra action this year, double harvest | Daily caps via Remote Config |
| Interstitials | Only between lives or every few in-game years | Never during a choice; first life ad-free |
| IAP: Remove Ads | Removes interstitials, rewarded perks become instant | **$3.99** |
| IAP: Sovereign Mode | Choose birth rank, house, starting stats | **$4.99**, your own version of "God Mode" |
| IAP: Expansions | e.g. "Crusades & Kingdoms", "Merchant Empire", "Witch Hunts" event packs | **$1.99–$2.99** each, after launch |
| IAP: Starter Bundle | Remove Ads + Sovereign Mode | **$6.99** |

- Use **ad mediation** (AppLovin MAX or AdMob mediation with AppLovin, Unity, Meta) to raise eCPM. In the US, rewarded ads can pay several times what a single network pays alone.
- In tier-1, IAP can be **half or more of revenue**. Design so paying feels like getting more story, never like removing pain.
- Rough math for ~$350/month: US rewarded eCPM is often $10–20. With 3 rewarded + 2 interstitial views per user per day, a few hundred US daily players can reach it, plus IAP on top. Your actual numbers will depend on retention.

## 6. Tech architecture (Flutter)

Same proven structure as the cricket rebuild:
- `lib/game/`: pure Dart, no Flutter imports. Character, house, world, event engine, condition evaluator, seeded RNG, all tunable values in `tuning.dart`.
- `assets/events/*.json` + `assets/i18n/{en,de,fr,es,ja}/*.json`: all content as data.
- `lib/app/`: UI with a strong medieval identity: parchment and ink palette, serif display font (open-license), heraldry painted with CustomPainter, satisfying "Age +1" animation. Not a template look.
- Versioned JSON save, atomic writes, safe migrations.
- Firebase Analytics, Crashlytics, Remote Config; ad mediation; RevenueCat for IAP on both stores.
- **Privacy**: Google UMP consent for EEA/UK, **App Tracking Transparency prompt on iOS** (affects ad revenue a lot in the US), privacy policy, App Store privacy labels.
- Offline-first, no backend. Fully self-running.
- Tests: event engine (conditions, weights, cooldowns), stats always in range, 10,000 simulated lives and 1,000 simulated dynasties for balance (lifespan, how often each rank is reached, repeats per life).
- Content linter: every event has all language strings, valid conditions, no unreachable events.

## 7. MVP scope

**v1.0 (English only, Android + iOS)**
- All life stages, Age +1, death, heir succession, life and dynasty cards with share images.
- 500+ events, rank ladder to King, marriages, inheritance, wars and plagues.
- Epithets, achievements, Daily Chronicle.
- Rewarded ads with mediation, capped interstitials, Remove Ads and Sovereign Mode IAP.

**v1.1+ (based on launch data)**
- **German** first (highest-value non-English market), then French, Spanish, Japanese.
- Expansion packs.
- More world systems if players play long dynasties.

**Cut first if time runs short**: building depth, pilgrimage, extra kingdoms. Never cut event count, succession drama or the share cards.

## 8. Launch and growth in tier-1 markets

1. **Soft launch** in a cheaper English-speaking market first (Philippines, or Canada/Australia on a small budget) to check retention before spending on the US.
2. **Targets before scaling**: D1 retention 35%+, D7 12%+, D30 4%+. If D1 is low, the first 5 minutes are boring: fix the early events.
3. **App Store Optimization** for the US store: keywords like "life simulator", "medieval", "dynasty", "kingdom"; screenshots that show funny or dramatic event text, not menus.
4. **TikTok and YouTube Shorts**: post your own funny dynasty stories ("My family went from peasants to kings in 6 generations"). This format is what made BitLife spread.
5. **Small paid tests** (Meta or TikTok ads, $100–300): only scale if the cost to get a US player is lower than what that player earns you over their lifetime.
6. **Update with content packs**, not features, every few weeks.

## 9. Prompt to start in Claude Code

```
Create a new Flutter project for a medieval dynasty life simulator (working title "Dynasty: Medieval Life") targeting US, UK, Canada, Australia and Germany on Android and iOS. Read life-simulator-plan.md first and write PLAN.md with architecture, data models, event JSON schema, screens, monetization, privacy (UMP + iOS ATT) and phased milestones. Wait for my approval before writing code.

Constraints: pure-Dart game logic in lib/game/ with no Flutter imports (enforced by a test); all events and text as JSON data with localization from day one (English at launch, German next); seeded deterministic RNG; offline-first; Firebase Analytics/Crashlytics/Remote Config; ad mediation; RevenueCat on both stores; versioned atomic save system; fictional kingdoms, people and religions only; non-graphic violence; Teen / 12+ rating; not directed at children.

Phase 1: character + house + event engine + succession, a 10,000-life and 1,000-dynasty simulation report, and a content linter. Then I'll write the events in batches.
```

## 10. Expectations

No plan guarantees earnings. BitLife's success came from great writing, timing and luck with viral videos, and tier-1 markets are crowded. This plan gives you the best odds: a theme BitLife doesn't own, generational play that brings people back, share cards for free marketing, and a game that runs itself. The deciding factor will be whether the events are genuinely funny and dramatic to native English speakers, so get a small group of US or UK players to try a build before launch.
