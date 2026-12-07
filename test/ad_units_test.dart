import 'package:flutter_test/flutter_test.dart';
import 'package:medieval_life_simulator/app/ads.dart';

void main() {
  test('debug/test runs never use the real ad units', () {
    // flutter test runs in debug mode, so every placement must be a Google test unit.
    for (final id in [AdUnits.rewardedExtraAction, AdUnits.rewardedSecondChance, AdUnits.rewardedRoyalBounty, AdUnits.interstitialBetweenLives]) {
      expect(id, startsWith('ca-app-pub-3940256099942544/'));
    }
  });
}
