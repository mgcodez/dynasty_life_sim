// Renders the Play Store phone screenshots (1080x1920): each real app screen is
// captured at phone size and composed into a poster (phone mockup, characters)
// in playstore_release/03_screenshots/. Run with:
//   flutter test tool/screenshots_test.dart
// ignore_for_file: invalid_use_of_visible_for_testing_member
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:medieval_life_simulator/app/death_screen.dart';
import 'package:medieval_life_simulator/app/event_dialog.dart';
import 'package:medieval_life_simulator/app/game_screen.dart';
import 'package:medieval_life_simulator/app/home_screen.dart';
import 'package:medieval_life_simulator/app/portrait.dart';
import 'package:medieval_life_simulator/app/store.dart';
import 'package:medieval_life_simulator/app/theme.dart';
import 'package:medieval_life_simulator/game/engine.dart';
import 'package:medieval_life_simulator/game/models.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'promo_frame.dart';

const _phone = Size(1080, 2400); // real app screen, 20:9
const _poster = Size(1080, 1920); // Play phone screenshot
const _dpr = 3.0;
const _out = 'playstore_release/03_screenshots';

Future<void> _loadFonts() async {
  for (final (family, path) in [('Cinzel', 'assets/fonts/Cinzel.ttf'), ('Garamond', 'assets/fonts/EBGaramond.ttf')]) {
    await (FontLoader(family)..addFont(rootBundle.load(path))).load();
  }
  // The test renderer has no icon font; load the one shipped with the Flutter SDK.
  final flutterRoot = File(Platform.resolvedExecutable).parent.parent.parent.parent.parent.parent.path;
  final icons = File('$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  if (icons.existsSync()) {
    await (FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(icons.readAsBytesSync())))).load();
  }
}

PortraitData _who(String name, String sex, int age, int rank, {int mood = 85}) =>
    PortraitData(seed: PortraitData.seedFor(name), sex: sex, age: age, rank: rank, mood: mood, health: 90, chibi: true);

void main() {
  testWidgets('store screenshots', (tester) async {
    SharedPreferences.setMockInitialValues({});
    // Still portraits (no mid-blink captures).
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    await tester.runAsync(_loadFonts);
    tester.view.physicalSize = _phone;
    tester.view.devicePixelRatio = _dpr;
    final store = GameStore();
    await tester.runAsync(store.init);
    Directory(_out).createSync(recursive: true);

    late GlobalKey key;
    late GlobalKey<NavigatorState> nav;

    // Pass 1: the real app at phone size.
    Future<void> frame(Widget screen) async {
      tester.view.physicalSize = _phone;
      key = GlobalKey();
      nav = GlobalKey<NavigatorState>();
      await tester.pumpWidget(RepaintBoundary(
        key: key,
        child: MaterialApp(navigatorKey: nav, debugShowCheckedModeBanner: false, theme: buildTheme(), home: screen),
      ));
      await tester.pump();
    }

    Future<ui.Image> capture() async {
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      return (await tester.runAsync(() async {
        final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
        return b.toImage(pixelRatio: _dpr);
      }))!;
    }

    // Pass 2: compose the poster around that screen and save it.
    Future<void> shot(String name,
        {required String headline,
        required String sub,
        required PromoTheme theme,
        List<Sticker> stickers = const [],
        List<Deco> decos = const [],
        String? badge}) async {
      final screen = await capture();
      tester.view.physicalSize = _poster;
      final pk = GlobalKey();
      await tester.pumpWidget(RepaintBoundary(
        key: pk,
        child: MediaQuery(
          data: const MediaQueryData(size: promoSize, devicePixelRatio: _dpr),
          child: PromoPoster(headline: headline, sub: sub, screen: screen, theme: theme, stickers: stickers, decos: decos, badge: badge),
        ),
      ));
      await tester.pump();
      await tester.runAsync(() async {
        final b = pk.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final img = await b.toImage(pixelRatio: _dpr);
        final data = await img.toByteData(format: ui.ImageByteFormat.png);
        File('$_out/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
      });
    }

    // A third-generation knight in mid-life, married with children: the most
    // representative moment of the game. Fixed seeds keep the shots reproducible.
    GameState? found;
    for (var seed = 1; seed < 3000 && found == null; seed++) {
      final st = Engine.newDynasty(store.content, seed * 7919, houseName: 'Ashford');
      final en = Engine(store.content, st);
      var ok = true;
      while (ok && st.generation < 3) {
        var guard = 0;
        while (st.current.alive && guard++ < 120) {
          en.autoYear();
        }
        final heirs = en.heirs();
        if (heirs.isEmpty) {
          ok = false;
        } else {
          en.succeed(heirs.first);
        }
      }
      if (!ok) continue;
      while (st.current.alive && st.current.age < 34) {
        en.autoYear();
      }
      final p = st.current;
      if (p.alive && p.rank >= 3 && p.rank <= 5 && p.married && p.livingChildren.length >= 2 && st.world.plague == 0) {
        found = st;
      }
    }
    store.state = found!;
    store.engine = Engine(store.content, found);
    final e = store.engine!;
    // A lived-in mid-life: schooled, employed, with holdings (all reachable in play).
    final me = found.current
      ..credentials.addAll({'letters', 'latin'})
      ..job = 'steward'
      ..jobYears = 4
      ..jobPerformance = 74
      ..lastCareerYear = -1; // this year's career move still available
    me.spouse!.bond = 84;
    found.estate.addAll({'farmland': 2, 'workshop': 1, 'vineyard': 1, 'warhorse': 1});
    found.gold = found.gold < 1200 ? 1200 : found.gold;

    Future<void> tab(String label) async {
      await tester.tap(find.widgetWithText(NavigationDestination, label));
      await tester.pump(const Duration(milliseconds: 300));
    }

    // 1. The hook: a funny, dramatic choice.
    await frame(GameScreen(store: store));
    showEventDialog(nav.currentContext!, store, e.eventById('rival_insult')!);
    await shot('01_choices',
        headline: 'MEDIEVAL\nLIFE SIMULATOR',
        sub: 'Every choice shapes your fate',
        theme: PromoTheme.crimson,
        badge: '220+\nEVENTS',
        stickers: [
          Sticker(_who('Godric', 'm', 30, 3, mood: 15), const Offset(2, 486), size: 74, says: 'How DARE they?!', tilt: -0.06),
          Sticker(_who('Isolde', 'f', 26, 6), const Offset(4, 238), size: 60, says: 'Duel! Duel!', bubbleLeft: true, tilt: 0.06),
        ],
        decos: const [
          Deco(Icons.local_fire_department, Offset(30, 200), size: 34, color: Color(0xFFFFB74D), tilt: -0.2),
          Deco(Icons.auto_awesome, Offset(316, 470), size: 26),
        ]);

    // 2. The core loop.
    await frame(GameScreen(store: store));
    await shot('02_life_story',
        headline: 'LIVE A\nWHOLE LIFE',
        sub: 'From cradle to crown, one year at a time',
        theme: PromoTheme.amber,
        stickers: [
          Sticker(_who('Pip', 'm', 1, 1), const Offset(4, 180), size: 66, says: 'Goo!', tilt: -0.08),
          Sticker(_who('Old Ulric', 'm', 74, 2, mood: 70), const Offset(4, 480), size: 76, says: 'In my day, the ale was stronger!', bubbleLeft: true, tilt: 0.05),
        ],
        decos: const [
          Deco(Icons.cake, Offset(300, 190), size: 30, color: Color(0xFFFFF1C4), tilt: 0.2),
          Deco(Icons.auto_awesome, Offset(26, 330), size: 24, color: Color(0xFFFFF1C4)),
        ]);

    // 3. Careers.
    await frame(GameScreen(store: store));
    await tab('Career');
    await shot('03_career',
        headline: 'BUILD A\nCAREER',
        sub: 'Farmhand to Lord Chancellor',
        theme: PromoTheme.forest,
        badge: '23\nCAREERS',
        stickers: [
          Sticker(_who('Bram', 'm', 24, 1), const Offset(2, 470), size: 74, says: 'Honest work, honest coin!', tilt: -0.05),
          Sticker(_who('Sabine', 'f', 36, 2), const Offset(4, 258), size: 62, says: 'Business is business.', bubbleLeft: true, tilt: 0.06),
        ],
        decos: const [
          Deco(Icons.toll, Offset(30, 200), size: 30, tilt: -0.15),
          Deco(Icons.toll, Offset(52, 228), size: 22, tilt: 0.3),
          Deco(Icons.school, Offset(310, 460), size: 30, color: Color(0xFFFAF3E3)),
        ]);

    // 4. Family and heirs.
    await frame(GameScreen(store: store));
    await tab('People');
    await shot('04_family',
        headline: 'MARRY &\nRAISE HEIRS',
        sub: 'Every bond shapes the next generation',
        theme: PromoTheme.purple,
        stickers: [
          Sticker(_who('Rosamund', 'f', 24, 4), const Offset(2, 200), size: 66, says: 'Will you marry me?', tilt: -0.06),
          Sticker(_who('Wynn', 'f', 7, 2), const Offset(4, 470), size: 64, says: 'Again! Again!', bubbleLeft: true, tilt: 0.06),
        ],
        decos: const [
          Deco(Icons.favorite, Offset(318, 200), size: 30, color: Color(0xFFFF6B8B), tilt: 0.2),
          Deco(Icons.favorite, Offset(24, 430), size: 22, color: Color(0xFFFF6B8B), tilt: -0.2),
          Deco(Icons.favorite, Offset(300, 560), size: 18, color: Color(0xFFFF6B8B)),
        ]);

    // 5. Estate.
    await frame(GameScreen(store: store));
    await tab('Estate');
    await shot('05_estate',
        headline: 'GROW YOUR\nESTATE',
        sub: 'Farms, mills & castles your heirs inherit',
        theme: PromoTheme.royal,
        stickers: [
          Sticker(_who('Lord Corwin', 'm', 44, 4), const Offset(2, 480), size: 76, says: 'Pass the wine. The GOOD wine.', tilt: -0.05),
          Sticker(_who('Agnes', 'f', 30, 1, mood: 70), const Offset(4, 210), size: 58, says: 'Is that a castle?!', bubbleLeft: true, tilt: 0.07),
        ],
        decos: const [
          Deco(Icons.castle, Offset(26, 210), size: 34, color: Color(0xFFF2D27A)),
          Deco(Icons.toll, Offset(316, 470), size: 28, tilt: 0.25),
          Deco(Icons.toll, Offset(300, 500), size: 20),
        ]);

    // 6. The climb.
    await frame(GameScreen(store: store));
    await tab('Realm');
    await tester.drag(find.byType(ListView).last, const Offset(0, -200));
    await shot('06_rise_to_king',
        headline: 'FROM SERF\nTO KING',
        sub: 'Scheme, joust and seize the throne',
        theme: PromoTheme.crimson,
        badge: '8\nRANKS',
        stickers: [
          Sticker(_who('Tobin', 'm', 22, 0, mood: 40), const Offset(2, 490), size: 70, says: 'One day…', tilt: -0.04),
          Sticker(_who('King Magnus', 'm', 50, 7), const Offset(4, 250), size: 70, says: 'Bow. No, lower.', bubbleLeft: true, tilt: 0.05),
        ],
        decos: const [
          Deco(Icons.emoji_events, Offset(30, 200), size: 32, tilt: -0.15),
          Deco(Icons.auto_awesome, Offset(318, 520), size: 24),
        ]);

    // 7. Death and the shareable life card.
    var guard = 0;
    while (store.state!.current.alive && guard++ < 120) {
      e.autoYear();
    }
    await frame(DeathScreen(store: store));
    await shot('07_legacy',
        headline: 'DEATH IS\nNOT THE END',
        sub: 'Your heir carries on the bloodline',
        theme: PromoTheme.night,
        stickers: [
          Sticker(_who('Elder Hale', 'm', 78, 4, mood: 70), const Offset(2, 470), size: 74, says: 'Make me proud.', tilt: -0.05),
          Sticker(_who('Linnea', 'f', 16, 4), const Offset(4, 230), size: 62, says: 'I will!', bubbleLeft: true, tilt: 0.06),
        ],
        decos: const [
          Deco(Icons.local_florist, Offset(30, 210), size: 28, color: Color(0xFFE8E6E1), tilt: -0.2),
          Deco(Icons.auto_awesome, Offset(316, 470), size: 26),
        ]);

    // 8. Collection: the Hall of Ancestors.
    final s = store.state!;
    store.meta = Meta(
      epithets: {...s.ancestors.map((a) => a.epithet), 'the Bold', 'the Wise', 'the Pious', 'the Merry', 'the Fair'},
      lives: s.ancestors.length + 9,
      dynasties: 2,
      bestGenerations: s.generation,
      bestRank: s.highestRank,
      crowns: 0,
    );
    await frame(HallScreen(store: store));
    await shot('08_hall_of_ancestors',
        headline: 'BECOME A\nLEGEND',
        sub: 'the Bold, the Witch, the Peasant King…',
        theme: PromoTheme.royal,
        badge: '40+\nTITLES',
        stickers: [
          Sticker(_who('Queen Sigrid', 'f', 40, 7), const Offset(2, 480), size: 76, says: 'They will sing of me.', tilt: -0.05),
          Sticker(_who('Sir Percival', 'm', 32, 3), const Offset(4, 250), size: 60, says: 'Call me the Bold!', bubbleLeft: true, tilt: 0.06),
        ],
        decos: const [
          Deco(Icons.emoji_events, Offset(28, 200), size: 32, tilt: -0.15),
          Deco(Icons.auto_awesome, Offset(316, 540), size: 26),
        ]);
  });
}
