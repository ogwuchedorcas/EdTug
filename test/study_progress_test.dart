import 'package:edtug/core/models/study_progress.dart';
import 'package:flutter_test/flutter_test.dart';

final day1 = DateTime(2026, 12, 19, 10);
final day1Later = DateTime(2026, 12, 19, 21);
final day2 = DateTime(2026, 12, 20, 9);
final day4 = DateTime(2026, 12, 22, 9);

StudyProgress after(List<DateTime> matches, [StudyProgress? start]) {
  var p = start ?? const StudyProgress();
  for (final t in matches) {
    p = p.recordFinishedMatch(t).$1;
  }
  return p;
}

void main() {
  group('streak: one finished match a day', () {
    test('first match starts a streak of 1', () {
      expect(after([day1]).streak, 1);
    });

    test('accepted: a match the next day adds one', () {
      expect(after([day1, day2]).streak, 2);
    });

    test('refused: a second match the same day does not add one', () {
      expect(after([day1, day1Later]).streak, 1);
    });

    test('refused: missing a day starts again at 1', () {
      expect(after([day1, day2, day4]).streak, 1);
    });

    test('Home shows the streak until a whole day is missed', () {
      final p = after([day1, day2]);
      expect(p.streakOn(day2), 2);
      expect(p.streakOn(DateTime(2026, 12, 21, 8)), 2); // the next day
      expect(p.streakOn(day4), 0); // a day was missed
    });

    test('works across a month end', () {
      final p = after([DateTime(2026, 11, 30, 12), DateTime(2026, 12, 1, 12)]);
      expect(p.streak, 2);
    });
  });

  group('goals: finish one, the next is harder', () {
    test('goal 1 needs 3 matches', () {
      const p = StudyProgress();
      expect(p.goalNumber, 1);
      expect(p.goalTarget, 3);
    });

    test('refused: 2 of 3 matches does not complete the goal', () {
      var p = const StudyProgress();
      p = p.recordFinishedMatch(day1).$1;
      final (next, completed) = p.recordFinishedMatch(day1);
      expect(completed, isFalse);
      expect(next.goalDone, 2);
    });

    test('accepted: the 3rd match completes it and goal 2 asks for 5', () {
      final p = after([day1, day1]);
      final (next, completed) = p.recordFinishedMatch(day1);
      expect(completed, isTrue);
      expect(next.goalNumber, 2);
      expect(next.goalTarget, 5);
      expect(next.goalDone, 0);
    });

    test('the next goal is never easier than a goal the player raised', () {
      final p = const StudyProgress().withGoalTarget(10);
      final done = after(List.filled(10, day1), p);
      expect(done.goalNumber, 2);
      expect(done.goalTarget, greaterThan(10));
    });

    test('after the list, goals grow by 5', () {
      expect(StudyProgress.suggestedTarget(6), 20);
      expect(StudyProgress.suggestedTarget(7), 25);
    });
  });

  group('changing the goal size', () {
    test('accepted: a target above the matches done', () {
      final p = after([day1]).withGoalTarget(8);
      expect(p.goalTarget, 8);
    });

    test('refused: a target at or below the matches done', () {
      final p = after([day1, day1]).withGoalTarget(2);
      expect(p.goalTarget, 3);
    });

    test('choices never include a size already reached', () {
      final p = after([day1, day1]);
      expect(p.targetChoices.every((n) => n > 2), isTrue);
      expect(p.targetChoices, contains(p.goalTarget));
    });
  });

  group('saving', () {
    test('survives a round trip, including the last studied set', () {
      final p = after([day1]).withLastStudied(
        const LastStudied(
          subjectId: 'science',
          topicId: 'set123',
          name: 'Photosynthesis',
          isNotes: true,
        ),
      );
      final back = StudyProgress.fromJson(p.toJson());
      expect(back.streak, 1);
      expect(back.goalDone, 1);
      expect(back.lastStudied?.topicId, 'set123');
      expect(back.lastStudied?.isNotes, isTrue);
    });

    test('broken data falls back to a fresh start', () {
      final back = StudyProgress.fromJson({'streak': 'lots', 'lastStudied': 5});
      expect(back.streak, 0);
      expect(back.lastStudied, isNull);
    });
  });
}
