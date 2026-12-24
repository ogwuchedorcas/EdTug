import 'package:edtug/core/engine/match_engine.dart';
import 'package:edtug/core/models/answer.dart';
import 'package:edtug/core/models/match_state.dart';
import 'package:edtug/core/models/question.dart';
import 'package:flutter_test/flutter_test.dart';

MultipleChoiceQuestion q(String id) => MultipleChoiceQuestion(
  id: id,
  subject: 'math',
  topic: 'math_add_subtract',
  questionText: '?',
  options: const ['a', 'b', 'c', 'd'],
  correctIndex: 0,
);

MatchState counting() => MatchEngine.start(
  firstForOne: q('1'),
  firstForTwo: q('2'),
  duration: const Duration(minutes: 2),
  countdownFrom: 3,
);

/// Runs the countdown until play starts.
MatchState playing() {
  var s = counting();
  while (s.isCountingDown) {
    s = MatchEngine.countdownTick(s);
  }
  return s;
}

void main() {
  group('pre-match countdown (frame 22)', () {
    test('starts counting down from 3', () {
      final s = counting();
      expect(s.status, MatchStatus.countdown);
      expect(s.countdown, 3);
    });

    test('goes 3, 2, 1, Go (0), then playing', () {
      var s = counting();
      final seen = <int>[s.countdown];
      while (s.isCountingDown) {
        s = MatchEngine.countdownTick(s);
        if (s.isCountingDown) seen.add(s.countdown);
      }
      expect(seen, [3, 2, 1, 0]);
      expect(s.isPlaying, isTrue);
    });

    test('without a countdown the match starts playing straight away', () {
      final s = MatchEngine.start(
        firstForOne: q('1'),
        firstForTwo: q('2'),
        duration: const Duration(minutes: 2),
      );
      expect(s.isPlaying, isTrue);
    });

    test('refused: the clock does not move during the countdown', () {
      final s = MatchEngine.tick(counting(), const Duration(seconds: 1));
      expect(s.remaining, const Duration(minutes: 2));
    });

    test('accepted: the clock moves once playing', () {
      final s = MatchEngine.tick(playing(), const Duration(seconds: 1));
      expect(s.remaining, const Duration(minutes: 1, seconds: 59));
    });

    test('refused: answers during the countdown are ignored', () {
      final s = MatchEngine.answer(
        counting(),
        Player.one,
        const ChoiceAnswer(0),
        q('3'),
      );
      expect(s.playerOne.score, 0);
      expect(s.playerOne.answered, 0);
    });

    test('accepted: a correct answer scores once playing', () {
      final s = MatchEngine.answer(
        playing(),
        Player.one,
        const ChoiceAnswer(0),
        q('3'),
      );
      expect(s.playerOne.score, 1);
      expect(s.playerOne.answered, 1);
    });

    test('countdownTick does nothing once playing or finished', () {
      final p = playing();
      expect(MatchEngine.countdownTick(p).status, MatchStatus.playing);
      final f = MatchEngine.end(p);
      expect(MatchEngine.countdownTick(f).status, MatchStatus.finished);
    });
  });
}
