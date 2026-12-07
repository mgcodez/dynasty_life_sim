import 'package:flutter/foundation.dart';
import 'package:in_app_review/in_app_review.dart';

import 'analytics.dart';
import 'store.dart';

/// Asks for a Play rating at a happy moment. Google also rate-limits the
/// sheet, so this is a request, not a guarantee that it appears.
class ReviewPrompt {
  ReviewPrompt._();

  static const _minDaysBetween = 30;
  static const _maxAsks = 3;

  /// Eligible once the player has finished at least one life, at most every
  /// 30 days and 3 times in total.
  static bool eligible(Meta meta, DateTime now) {
    if (meta.lives < 1 || meta.reviewAsks >= _maxAsks) return false;
    final today = now.millisecondsSinceEpoch ~/ Duration.millisecondsPerDay;
    return meta.lastReviewDay == 0 || today - meta.lastReviewDay >= _minDaysBetween;
  }

  static Future<void> maybeAsk(GameStore store, {required String reason}) async {
    final now = DateTime.now();
    if (!eligible(store.meta, now)) return;
    store.meta
      ..reviewAsks += 1
      ..lastReviewDay = now.millisecondsSinceEpoch ~/ Duration.millisecondsPerDay;
    await store.save();
    try {
      final review = InAppReview.instance;
      if (await review.isAvailable()) {
        Analytics.log('review_prompt', {'reason': reason});
        await review.requestReview();
      }
    } catch (e) {
      debugPrint('Review prompt unavailable: $e');
    }
  }
}
