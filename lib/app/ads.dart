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
}

/// Where rewarded ads appear. Each has its own ad unit for clean reporting.
enum RewardPlacement { extraAction, secondChance, royalBounty }

/// Consent, loading and showing of ads. Every call is safe when ads are
/// unavailable (tests, no consent, no fill): rewarded buttons simply don't
/// appear because nothing is loaded.
class Ads {
  Ads._();

  static bool _initialized = false;
  static final Map<RewardPlacement, RewardedAd> _rewarded = {};
  static final Set<RewardPlacement> _loading = {};
  static InterstitialAd? _interstitial;
  static DateTime? _lastFullScreen;

  /// Placements with an ad ready. UI listens to show/hide reward buttons.
  static final ready = ValueNotifier<Set<RewardPlacement>>({});

  // The real OS, not defaultTargetPlatform (which is Android inside flutter test).
  static bool get _supported => !kIsWeb && Platform.isAndroid;

  static String _unit(RewardPlacement p) => switch (p) {
        RewardPlacement.extraAction => AdUnits.rewardedExtraAction,
        RewardPlacement.secondChance => AdUnits.rewardedSecondChance,
        RewardPlacement.royalBounty => AdUnits.rewardedRoyalBounty,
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
    for (final p in RewardPlacement.values) {
      _loadRewarded(p);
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

  static void _loadRewarded(RewardPlacement p) {
    if (!_initialized || _rewarded.containsKey(p) || _loading.contains(p)) return;
    _loading.add(p);
    RewardedAd.load(
      adUnitId: _unit(p),
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          _loading.remove(p);
          _rewarded[p] = ad;
          ready.value = {...ready.value, p};
        },
        onAdFailedToLoad: (err) {
          _loading.remove(p);
          debugPrint('Rewarded ${p.name} failed: ${err.message}');
          Future.delayed(const Duration(seconds: 60), () => _loadRewarded(p));
        },
      ),
    );
  }

  static void _loadInterstitial() {
    if (!_initialized || _interstitial != null) return;
    InterstitialAd.load(
      adUnitId: AdUnits.interstitialBetweenLives,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) => _interstitial = ad,
        onAdFailedToLoad: (err) {
          debugPrint('Interstitial failed: ${err.message}');
          Future.delayed(const Duration(seconds: 90), _loadInterstitial);
        },
      ),
    );
  }

  /// Shows the rewarded ad for [p]. Completes with true only if the player
  /// watched it through and earned the reward.
  static Future<bool> showRewarded(RewardPlacement p) async {
    final ad = _rewarded.remove(p);
    ready.value = {...ready.value}..remove(p);
    if (ad == null) return false;
    final done = Completer<bool>();
    var earned = false;
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (a) {
        a.dispose();
        _lastFullScreen = DateTime.now();
        if (!done.isCompleted) done.complete(earned);
        _loadRewarded(p);
      },
      onAdFailedToShowFullScreenContent: (a, err) {
        a.dispose();
        if (!done.isCompleted) done.complete(false);
        _loadRewarded(p);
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
