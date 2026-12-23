import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// Thin wrapper over Firebase Analytics. Every call is a no-op until [init]
/// succeeds, so tests and platforms without Firebase config keep working, and
/// an analytics failure can never break the game.
class Analytics {
  Analytics._();

  static FirebaseAnalytics? _fa;

  static bool get enabled => _fa != null;

  /// Android reads android/app/google-services.json, iOS
  /// ios/Runner/GoogleService-Info.plist. Without it, init fails and is caught.
  static Future<void> init() async {
    if (kIsWeb || (defaultTargetPlatform != TargetPlatform.android && defaultTargetPlatform != TargetPlatform.iOS)) return;
    try {
      await Firebase.initializeApp();
      _fa = FirebaseAnalytics.instance;
      await _fa!.setAnalyticsCollectionEnabled(!kDebugMode);
      // Crash reporting: uncaught Flutter and async errors go to Crashlytics.
      final crashlytics = FirebaseCrashlytics.instance;
      await crashlytics.setCrashlyticsCollectionEnabled(!kDebugMode);
      FlutterError.onError = crashlytics.recordFlutterFatalError;
      PlatformDispatcher.instance.onError = (error, stack) {
        crashlytics.recordError(error, stack, fatal: true);
        return true;
      };
    } catch (e) {
      debugPrint('Analytics disabled: $e');
      _fa = null;
    }
  }

  /// Logs screen views for named routes.
  static List<NavigatorObserver> get observers =>
      _fa == null ? const [] : [FirebaseAnalyticsObserver(analytics: _fa!)];

  static void screen(String name) => _run(() => _fa!.logScreenView(screenName: name));

  static void log(String name, [Map<String, Object>? params]) =>
      _run(() => _fa!.logEvent(name: name, parameters: params));

  /// Records a handled error (shows as non-fatal in Crashlytics).
  static void recordError(Object error, StackTrace? stack, {String? reason}) {
    if (_fa == null) return;
    FirebaseCrashlytics.instance.recordError(error, stack, reason: reason).catchError((Object _) {});
  }

  static void _run(Future<void> Function() f) {
    if (_fa == null) return;
    f().catchError((Object e) => debugPrint('Analytics error: $e'));
  }

  // ---- Game events. Names and params stay small and stable for reporting.

  static void dynastyStarted({required bool customHouse, required bool customName, required String sex, required int rank}) =>
      log('dynasty_start', {'custom_house': customHouse ? 1 : 0, 'custom_name': customName ? 1 : 0, 'sex': sex, 'start_rank': rank});

  static void rankUp(int rank, String rankName, int generation, int age) =>
      log('rank_up', {'rank': rank, 'rank_name': rankName, 'generation': generation, 'age': age});

  static void lifeEnded({
    required int age,
    required String rankName,
    required String cause,
    required String epithet,
    required int generation,
    required int children,
  }) =>
      log('life_end', {
        'age': age,
        'rank_name': rankName,
        'cause': cause.length > 100 ? cause.substring(0, 100) : cause,
        'epithet': epithet,
        'generation': generation,
        'children': children,
      });

  static void heirChosen({required int generation, required int heirAge, required bool cousin}) =>
      log('heir_chosen', {'generation': generation, 'heir_age': heirAge, 'cousin': cousin ? 1 : 0});

  static void dynastyEnded({required int generations, required String highestRank}) =>
      log('dynasty_end', {'generations': generations, 'highest_rank': highestRank});

  static void activity(String id, int age, String rankName) =>
      log('activity_used', {'activity': id, 'age': age, 'rank_name': rankName});

  static void eventChoice(String eventId, int choice) => log('event_choice', {'event_id': eventId, 'choice': choice});

  static void yearsPlayed(int age, int generation) => log('age_milestone', {'age': age, 'generation': generation});

  static void shareLife(String epithet) => log('share', {'content_type': 'life_card', 'item_id': epithet});
}
