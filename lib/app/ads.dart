import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import 'analytics.dart';

/// AdMob unit IDs, per platform (AdMob units belong to one platform's app).
/// Debug builds use Google's official test units, so testing never risks
/// invalid traffic on the real account. A release build whose real ID is
/// empty gets '' and shows no ads (iOS until its units are created).
class AdUnits {
  AdUnits._();

  // App IDs: Android in android/app/src/main/AndroidManifest.xml
  // (ca-app-pub-1894837382614202~9747209998); iOS in ios/Runner/Info.plist
  // (GADApplicationIdentifier; must be the real iOS app ID before iOS ships).

  static const _androidRewardedExtraAction = 'ca-app-pub-1894837382614202/1929710981';
  static const _androidRewardedSecondChance = 'ca-app-pub-1894837382614202/6194464445';
  static const _androidRewardedRoyalBounty = 'ca-app-pub-1894837382614202/9088221097';
  static const _androidInterstitial = 'ca-app-pub-1894837382614202/7004983237';

  // TODO(ios): paste the iOS units from AdMob (app "Dynasty", platform iOS).
  static const iosRewardedExtraAction = '';
  static const iosRewardedSecondChance = '';
  static const iosRewardedRoyalBounty = '';
  static const iosInterstitial = '';

  static const _testRewardedAndroid = 'ca-app-pub-3940256099942544/5224354917';
  static const _testInterstitialAndroid = 'ca-app-pub-3940256099942544/1033173712';
  static const _testRewardedIos = 'ca-app-pub-3940256099942544/1712485313';
  static const _testInterstitialIos = 'ca-app-pub-3940256099942544/4411468910';

  static bool get _ios => !kIsWeb && Platform.isIOS;

  static String _pick(String real, String test) => kDebugMode ? test : real;
  static String _rewarded(String android, String ios) =>
      _ios ? _pick(ios, _testRewardedIos) : _pick(android, _testRewardedAndroid);

  static String get rewardedExtraAction => _rewarded(_androidRewardedExtraAction, iosRewardedExtraAction);
  static String get rewardedSecondChance => _rewarded(_androidRewardedSecondChance, iosRewardedSecondChance);
  static String get rewardedRoyalBounty => _rewarded(_androidRewardedRoyalBounty, iosRewardedRoyalBounty);
  static String get interstitialBetweenLives =>
      _ios ? _pick(iosInterstitial, _testInterstitialIos) : _pick(_androidInterstitial, _testInterstitialAndroid);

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
  static bool get _supported => !kIsWeb && (Platform.isAndroid || Platform.isIOS);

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
    _sessionStart = DateTime.now();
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
    if (AdUnits.rewarded(slot).isEmpty) return;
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
    if (AdUnits.interstitialBetweenLives.isEmpty) return;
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

  /// Between lives: never in the first life, at most every 3 minutes,
  /// and never right after a rewarded ad.
  static Future<void> maybeShowBetweenLives({required int livesLived}) async {
    if (_interstitial == null || livesLived < 2) return;
    final last = _lastFullScreen;
    if (last != null && DateTime.now().difference(last) < const Duration(minutes: 3)) return;
    await _showInterstitial('between_lives');
  }

  static DateTime _sessionStart = DateTime.now();
  static int _yearsSinceInterstitial = 0;

  /// In play, on AGE +1: at most once every [playYears] in-game years, never in
  /// the first [playGap] of a session, and at least [playGap] after any other
  /// full-screen ad (rewarded or interstitial).
  static const playYears = 10;
  static const playGap = Duration(minutes: 3);

  static bool playAdDue({required int yearsSince, required Duration sinceSessionStart, Duration? sinceLastFullScreen}) =>
      yearsSince >= playYears &&
      sinceSessionStart >= playGap &&
      (sinceLastFullScreen == null || sinceLastFullScreen >= playGap);

  /// Call once per AGE +1 tap, before the year is played.
  static Future<void> maybeShowDuringPlay() async {
    _yearsSinceInterstitial++;
    if (_interstitial == null) return;
    final now = DateTime.now();
    final last = _lastFullScreen;
    if (!playAdDue(
      yearsSince: _yearsSinceInterstitial,
      sinceSessionStart: now.difference(_sessionStart),
      sinceLastFullScreen: last == null ? null : now.difference(last),
    )) {
      return;
    }
    await _showInterstitial('age_up');
  }

  static Future<void> _showInterstitial(String placement) async {
    final ad = _interstitial;
    if (ad == null) return;
    _interstitial = null;
    _yearsSinceInterstitial = 0;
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
    Analytics.log('ad_interstitial', {'placement': placement});
    _loadInterstitial();
  }
}
