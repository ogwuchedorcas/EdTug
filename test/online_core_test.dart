import 'dart:math';

import 'package:edtug/core/models/match_state.dart' show Player;
import 'package:edtug/core/models/question.dart';
import 'package:edtug/core/online/answer_encoder.dart';
import 'package:edtug/core/online/online_deck.dart';
import 'package:edtug/core/online/online_round_view.dart';
import 'package:flutter_test/flutter_test.dart';

MultipleChoiceQuestion q(String id) => MultipleChoiceQuestion(
  id: id,
  subject: 'math',
  topic: 'math_add_subtract',
  questionText: '?',
  options: const ['a', 'b', 'c', 'd'],
  correctIndex: 0,
);

void main() {
  group('encodeTypedAnswer (same table as check_keys.js)', () {
    const table = {
      '17': '17',
      '0.5': '0%2E5',
      '1/2': '1%2F2',
      '3,5': '3%2C5',
      '50%': '50%25',
      '-3': '-3',
      '  Cat ': 'cat',
      'A   B': 'a b',
    };
    table.forEach((input, want) {
      test('"$input" -> "$want"', () => expect(encodeTypedAnswer(input), want));
    });
    for (final bad in ['', '   ', 'é', 'a' * 61]) {
      test('refused: "${bad.length > 10 ? 'a x61' : bad}"', () {
        expect(encodeTypedAnswer(bad), isNull);
      });
    }
    test('60 characters is accepted', () {
      expect(encodeTypedAnswer('a' * 60), 'a' * 60);
    });
  });

  group('OnlineDeck', () {
    final pool = [q('q1'), q('q2'), q('q3')];

    test('turn count follows the 600 ms rule', () {
      expect(turnsFor(const Duration(seconds: 30)), 55);
      expect(turnsFor(const Duration(minutes: 10)), 1005);
    });
    test('every turn holds a question from the pool', () {
      final deck = OnlineDeck.build(
        pool, const Duration(seconds: 30), random: Random(1));
      expect(deck.questions.length, 55);
      expect(deck.questions.every((x) => ['q1', 'q2', 'q3'].contains(x.id)),
          isTrue);
    });
    test('entries are numbered from "1" and match forTurn', () {
      final deck = OnlineDeck.build(
        pool, const Duration(seconds: 30), random: Random(1));
      final entries = deck.toEntries();
      expect(entries.length, 55);
      expect(entries.containsKey('0'), isFalse);
      expect(entries['1'], deck.forTurn(1).id);
      expect(entries['55'], deck.forTurn(55).id);
    });
  });

  group('OnlineRoundView', () {
    OnlineRoundView view({int? endedAt, int p1 = 3, int p2 = 1}) =>
        OnlineRoundView(
          durationMs: 60000, startAtMs: 1000, endedAtMs: endedAt,
          playerOnePoints: p1, playerTwoPoints: p2,
        );

    test('playing before the end', () {
      expect(view().isPlaying(30000), isTrue);
      expect(view().remaining(31000), const Duration(seconds: 30));
    });
    test('not playing at the end, remaining never negative', () {
      expect(view().isPlaying(61000), isFalse);
      expect(view().remaining(99000), Duration.zero);
    });
    test('scores can still change during the claim grace', () {
      expect(view().isFinal(62000), isFalse);
      expect(view().winner(62000), isNull);
    });
    test('final after the claim grace; rope and winner', () {
      expect(view().isFinal(65000), isTrue);
      expect(view().ropePosition, 2);
      expect(view().winner(65000), Player.one);
      expect(view(p1: 0, p2: 2).winner(65000), Player.two);
    });
    test('a tie has no winner', () {
      expect(view(p1: 2, p2: 2).winner(65000), isNull);
    });
    test('ending early stops play and is final at once', () {
      final v = view(endedAt: 20000);
      expect(v.isPlaying(20001), isFalse);
      expect(v.remaining(20001), Duration.zero);
      expect(v.isFinal(20001), isTrue);
      expect(v.winner(20001), Player.one);
    });
  });

  group('whistleDueAtMs', () {
    test('online or unknown -> null', () {
      expect(whistleDueAtMs(true), isNull);
      expect(whistleDueAtMs(null), isNull);
    });
    test('a lost-time -> lost-time + 45 s', () {
      expect(whistleDueAtMs(100000), 145000);
    });
  });
}