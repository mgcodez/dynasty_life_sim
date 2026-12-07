import 'package:flutter_test/flutter_test.dart';
import 'package:medieval_life_simulator/app/review.dart';
import 'package:medieval_life_simulator/app/store.dart';

void main() {
  final now = DateTime(2026, 12, 1);
  final today = now.millisecondsSinceEpoch ~/ Duration.millisecondsPerDay;

  test('never asks before the first full life', () {
    expect(ReviewPrompt.eligible(Meta(lives: 0), now), isFalse);
    expect(ReviewPrompt.eligible(Meta(lives: 1), now), isTrue);
  });

  test('waits 30 days between asks and stops after 3', () {
    expect(ReviewPrompt.eligible(Meta(lives: 5, reviewAsks: 1, lastReviewDay: today - 10), now), isFalse);
    expect(ReviewPrompt.eligible(Meta(lives: 5, reviewAsks: 1, lastReviewDay: today - 30), now), isTrue);
    expect(ReviewPrompt.eligible(Meta(lives: 5, reviewAsks: 3, lastReviewDay: today - 400), now), isFalse);
  });

  test('meta round-trips the review fields', () {
    final m = Meta.fromJson(Meta(lives: 2, reviewAsks: 2, lastReviewDay: 123).toJson());
    expect([m.reviewAsks, m.lastReviewDay], [2, 123]);
  });
}
