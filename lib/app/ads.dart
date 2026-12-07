import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import 'analytics.dart';

/// AdMob unit IDs. Paste the real unit IDs from the AdMob console here.
/// Debug builds and any empty ID fall back to Google's official test units,
/// so testing never risks invalid traffic on the real account.
class AdUnits {
  AdUnits._();

  // App ID (also in android/app/src/main/AndroidManifest.xml):
  // ca-app-pub-1894837382614202~9747209998

  static const _realRewardedExtraAction = 'ca-app-pub-1894837382614202/1929710981';
  static const _realRewardedSecondChance = 'ca-app-pub-1894837382614202/6194464445';
  static const _realRewardedRoyalBounty = 'ca-app-pub-1894837382614202/9088221097';
  static const _realInterstitialBetweenLives = 'ca-app-pub-1894837382614202/7004983237';

  static const _testRewarded = 'ca-app-pub-3940256099942544/5224354917';
  static const _testInterstitial = 'ca-app-pub-3940256099942544/1033173712';

  static String _pick(String real, String test) => (kDebugMode || real.isEmpty) ? test : real;

  static String get rewardedExtraAction => _pick(_realRewardedExtraAction, _testRewarded);
  static String get rewardedSecondChance => _pick(_realRewardedSecondChance, _testRewarded);
  static String get rewardedRoyalBounty => _pick(_realRewardedRoyalBounty, _testRewarded);
  static String get interstitialBetweenLives => _pick(_realInterstitialBetweenLives, _testInterstitial);

  static String rewarded(AdSlot slot) => switch (slot) {
        AdSlot.extraAction => rewardedExtraAction,
        AdSlot.secondChance => rewardedSecondChance,
        AdSlot.royalBounty => rewardedRoyalBounty,
      };
}

/// The rewarded ad units that exist in AdMob. One ad is preloaded per unit.
enum AdSlot { extraAction, secondChance, royalBounty }

/// Where rewarded ads appear. Later placements share an existing unit, so
/// they add no requests; Analytics `ad_rewarded` tells placements apart.
enum RewardPlacement {
  extraAction(AdSlot.extraAction),
  secondChance(AdSlot.secondChance),
  royalBounty(AdSlot.royalBounty),
  royalFavour(AdSlot.extraAction),
  ancestralBlessing(AdSlot.secondChance);

  final AdSlot slot;
  const RewardPlacement(this.slot);
}

/// Consent, loading and showing of ads. Every call is safe when ads are
/// unavailable (tests, no consent, no fill): rewarded buttons simply don't
/// appear because nothing is loaded.
class Ads {
  Ads._();

  static bool _initialized = false;
  static final Map<AdSlot, RewardedAd> _rewarded = {};
  static final Set<AdSlot> _loading = {};
  static final Map<AdSlot, int> _failures = {};
  static final Map<AdSlot, Timer> _retry = {};
  static final Map<AdSlot, DateTime> _lastTry = {};
  static InterstitialAd? _interstitial;
  static bool _interstitialLoading = false;
  static int _interstitialFailures = 0;
  static DateTime? _lastFullScreen;

  /// Placements with an ad ready. UI listens to show/hide reward buttons.
  static final ready = ValueNotifier<Set<RewardPlacement>>({});

  // The real OS, not defaultTargetPlatform (which is Android inside flutter test).
  static bool get _supported => !kIsWeb && Platform.isAndroid;

  /// Wait after the n-th failed load in a row: 30 s, doubling, at most 10 min.
  /// (No-fill retried every minute forever only inflated requests.)
  static Duration retryDelay(int failures) =>
      Duration(seconds: (30 << (failures - 1).clamp(0, 5)).clamp(30, 600));

  /// On-screen offers ask for their ad; a failed slot is retried now instead of
  /// waiting out its backoff, at most every 30 s.
  static void want(RewardPlacement p) {
    final slot = p.slot;
    if (!_initialized || _rewarded.containsKey(slot) || _loading.contains(slot)) return;
    final last = _lastTry[slot];
    if (last != null && DateTime.now().difference(last) < const Duration(seconds: 30)) return;
    // Called from build: load on the next event-loop turn.
    Future(() => _loadRewarded(slot));
  }

  static void _publish() => ready.value = {
        for (final p in RewardPlacement.values)
          if (_rewarded.containsKey(p.slot)) p,
      };

  /// Gathers consent (UMP: shown only where required, e.g. EEA/UK), then
  /// starts the SDK and preloads ads. Call once after the first frame.
  static Future<void> init() async {
    if (!_supported || _initialized) return;
    final consent = Completer<void>();
    ConsentInformation.instance.requestConsentInfoUpdate(
      ConsentRequestParameters(),
      () async {
        await ConsentForm.loadAndShowConsentFormIfRequired((error) {
          if (error != null) debugPrint('Consent form: ${error.message}');
          if (!consent.isCompleted) consent.complete();
        });
      },
      (error) {
        debugPrint('Consent info update failed: ${error.message}');
        if (!consent.isCompleted) consent.complete();
      },
    );
    await consent.future.timeout(const Duration(seconds: 20), onTimeout: () {});
    if (!await ConsentInformation.instance.canRequestAds()) return;
    await MobileAds.instance.initialize();
    _initialized = true;
    for (final slot in AdSlot.values) {
      _loadRewarded(slot);
    }
    _loadInterstitial();
  }

  /// True when the player must be offered a way to change consent (EEA/UK).
  static Future<bool> privacyOptionsRequired() async {
    if (!_supported) return false;
    try {
      return await ConsentInformation.instance.getPrivacyOptionsRequirementStatus() ==
          PrivacyOptionsRequirementStatus.required;
    } catch (_) {
      return false;
    }
  }

  static Future<void> showPrivacyOptions() async {
    await ConsentForm.showPrivacyOptionsForm((error) {
      if (error != null) debugPrint('Privacy options: ${error.message}');
    });
  }

  static void _loadRewarded(AdSlot slot) {
    if (!_initialized || _rewarded.containsKey(slot) || _loading.contains(slot)) return;
    _retry.remove(slot)?.cancel();
    _loading.add(slot);
    _lastTry[slot] = DateTime.now();
    RewardedAd.load(
      adUnitId: AdUnits.rewarded(slot),
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          _loading.remove(slot);
          _failures.remove(slot);
          _rewarded[slot] = ad;
          _publish();
        },
        onAdFailedToLoad: (err) {
          _loading.remove(slot);
          final n = (_failures[slot] ?? 0) + 1;
          _failures[slot] = n;
          debugPrint('Rewarded ${slot.name} failed ($n): ${err.message}');
          _retry[slot] = Timer(retryDelay(n), () => _loadRewarded(slot));
        },
      ),
    );
  }

  static void _loadInterstitial() {
    if (!_initialized || _interstitial != null || _interstitialLoading) return;
    _interstitialLoading = true;
    InterstitialAd.load(
      adUnitId: AdUnits.interstitialBetweenLives,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          _interstitialLoading = false;
          _interstitialFailures = 0;
          _interstitial = ad;
        },
        onAdFailedToLoad: (err) {
          _interstitialLoading = false;
          _interstitialFailures++;
          debugPrint('Interstitial failed ($_interstitialFailures): ${err.message}');
          Timer(retryDelay(_interstitialFailures), _loadInterstitial);
        },
      ),
    );
  }

  /// Shows the rewarded ad for [p]. Completes with true only if the player
  /// watched it through and earned the reward.
  static Future<bool> showRewarded(RewardPlacement p) async {
    final slot = p.slot;
    final ad = _rewarded.remove(slot);
    _publish();
    if (ad == null) return false;
    final done = Completer<bool>();
    var earned = false;
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (a) {
        a.dispose();
        _lastFullScreen = DateTime.now();
        if (!done.isCompleted) done.complete(earned);
        _loadRewarded(slot);
      },
      onAdFailedToShowFullScreenContent: (a, err) {
        a.dispose();
        if (!done.isCompleted) done.complete(false);
        _loadRewarded(slot);
      },
    );
    await ad.show(onUserEarnedReward: (_, _) => earned = true);
    final result = await done.future;
    Analytics.log('ad_rewarded', {'placement': p.name, 'earned': result ? 1 : 0});
    return result;
  }

  /// Between lives only: never in the first life, at most every 3 minutes,
  /// and never right after a rewarded ad.
  static Future<void> maybeShowBetweenLives({required int livesLived}) async {
    final ad = _interstitial;
    if (ad == null || livesLived < 2) return;
    final last = _lastFullScreen;
    if (last != null && DateTime.now().difference(last) < const Duration(minutes: 3)) return;
    _interstitial = null;
    final done = Completer<void>();
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (a) {
        a.dispose();
        if (!done.isCompleted) done.complete();
      },
      onAdFailedToShowFullScreenContent: (a, err) {
        a.dispose();
        if (!done.isCompleted) done.complete();
      },
    );
    await ad.show();
    await done.future;
    _lastFullScreen = DateTime.now();
    Analytics.log('ad_interstitial', {'placement': 'between_lives'});
    _loadInterstitial();
  }
}
