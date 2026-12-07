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
}
