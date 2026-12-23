import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:medieval_life_simulator/app/ads.dart';

void main() {
  test('debug/test runs never use the real ad units', () {
    // flutter test runs in debug mode, so every placement must be a Google test unit.
    for (final id in [AdUnits.rewardedExtraAction, AdUnits.rewardedSecondChance, AdUnits.rewardedRoyalBounty, AdUnits.interstitialBetweenLives]) {
      expect(id, startsWith('ca-app-pub-3940256099942544/'));
    }
    for (final p in RewardPlacement.values) {
      expect(AdUnits.rewarded(p.slot), startsWith('ca-app-pub-3940256099942544/'));
    }
  });

  test('new placements reuse the three existing rewarded units', () {
    expect(AdSlot.values, hasLength(3));
    expect(RewardPlacement.values.map((p) => p.slot).toSet(), AdSlot.values.toSet());
    expect(RewardPlacement.royalFavour.slot, AdSlot.extraAction);
    expect(RewardPlacement.ancestralBlessing.slot, AdSlot.secondChance);
  });

  test('failed loads back off: 30 s doubling, capped at 10 min', () {
    expect(Ads.retryDelay(1), const Duration(seconds: 30));
    expect(Ads.retryDelay(2), const Duration(minutes: 1));
    expect(Ads.retryDelay(3), const Duration(minutes: 2));
    expect(Ads.retryDelay(5), const Duration(minutes: 8));
    expect(Ads.retryDelay(6), const Duration(minutes: 10));
    expect(Ads.retryDelay(50), const Duration(minutes: 10));
  });

  test('in-play interstitial: every 10 years, not in the first 3 min, 3 min after any full-screen ad', () {
    const m = Duration(minutes: 1);
    expect(Ads.playAdDue(yearsSince: 10, sinceSessionStart: m * 5), isTrue);
    expect(Ads.playAdDue(yearsSince: 9, sinceSessionStart: m * 5), isFalse);
    expect(Ads.playAdDue(yearsSince: 30, sinceSessionStart: m * 2), isFalse);
    expect(Ads.playAdDue(yearsSince: 10, sinceSessionStart: m * 5, sinceLastFullScreen: m * 2), isFalse);
    expect(Ads.playAdDue(yearsSince: 10, sinceSessionStart: m * 5, sinceLastFullScreen: m * 3), isTrue);
  });

  test('iOS: real units and the real AdMob app ID go together', () {
    const units = [AdUnits.iosRewardedExtraAction, AdUnits.iosRewardedSecondChance, AdUnits.iosRewardedRoyalBounty, AdUnits.iosInterstitial];
    final plist = File('ios/Runner/Info.plist').readAsStringSync();
    final appId = RegExp(r'<key>GADApplicationIdentifier</key>\s*<string>([^<]+)</string>').firstMatch(plist)!.group(1)!;
    final usesTestApp = appId.startsWith('ca-app-pub-3940256099942544~');
    // Either all iOS units are still empty (no ads in iOS release) with the
    // Google sample app ID, or all are real and so is the app ID.
    if (units.every((u) => u.isEmpty)) {
      expect(usesTestApp, isTrue);
    } else {
      for (final u in units) {
        expect(u, startsWith('ca-app-pub-1894837382614202/'));
      }
      expect(appId, startsWith('ca-app-pub-1894837382614202~'));
    }
  });
}
